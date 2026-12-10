import { execFile, spawn } from "node:child_process";
import { once } from "node:events";
import { accessSync, constants, realpathSync, statSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join, resolve } from "node:path";
import { promisify } from "node:util";
import type { ExtensionAPI, ExtensionToolContext } from "@earendil-works/pi-coding-agent";
import { DelegateLifecycle, type RunCheck } from "./lifecycle.ts";

const readTools = ["read", "grep", "find", "ls"];
export const baseTools = [...readTools, "bash", "edit", "write"];
const presets = {
  scout: { model: "openai/gpt-6.2-sol", thinking: "medium", tools: readTools },
  planner: { model: "openai/gpt-6.2-astra", thinking: "high", tools: readTools },
  worker: { model: "deepseek/deepseek-flash", thinking: "high", tools: baseTools },
} as const;
interface Params {
  action: "start" | "check" | "cancel" | "release"; task?: string; id?: string; waitMs?: number;
  preset?: keyof typeof presets; model?: string; thinking?: ExtensionToolContext["thinkingLevel"]; budget?: string; worktree?: string;
  tools?: string[]; resources?: { skill?: string; codemode?: boolean; web?: boolean };
  transport?: "auto" | "detached" | "supervised" | "hold"; rexSession?: string;
}
interface Config {
  clampThinkingLevel: typeof import("@earendil-works/pi-ai/compat").clampThinkingLevel;
  runner: string; timeoutBin: string; rexCommand?: string; rexTimeoutMs?: number;
  stateRoot?: string; agentDir?: string;
}

const shellQuote = (arg: string) => `'${arg.replaceAll("'", "'\\''")}'`;
const exec = promisify(execFile);
async function rex(config: Config, args: string[], signal?: AbortSignal) {
  const { stdout } = await exec(config.rexCommand ?? "rex", ["--autostart=false", ...args], {
    timeout: config.rexTimeoutMs ?? 5000, signal, maxBuffer: 1024 * 1024, encoding: "utf8",
  });
  return JSON.parse(stdout);
}
async function rexSession(p: Params, config: Config, signal?: AbortSignal): Promise<string | undefined> {
  if (p.transport === "detached") {
    if (p.rexSession) throw new Error("Detached transport does not use Rex");
    return;
  }
  if (p.rexSession) {
    let found = false;
    try { found = (await rex(config, ["list", "--json"], signal)).sessions.some((s: {session_id: string}) => s.session_id === p.rexSession); }
    catch { /* An explicit target must be verified, not replaced. */ }
    if (!found) throw new Error("Requested Rex session is not available");
    return p.rexSession;
  }
  if (process.env.REX_BLOCK) {
    try {
      const pane = await rex(config, ["whoami", "--json"], signal);
      if (pane.block_id === process.env.REX_BLOCK && typeof pane.session_id === "string") return pane.session_id;
    } catch { /* Auto uses detached; explicit supervision uses a manual command. */ }
  }
}
function resourceArgs(p: Params, agentDir: string) {
  const args: string[] = [], tools: string[] = [];
  const name = p.resources?.skill;
  if (name !== undefined && !/^[a-z0-9][a-z0-9-]*$/.test(name)) throw new Error("Skill must be an installed skill name");
  const skill = name ? join(agentDir, "skills", name, "SKILL.md") : null;
  const web = !!p.resources?.web, codemode = web || !!p.resources?.codemode;
  function installed(file: string) {
    try { accessSync(file, constants.R_OK); if (statSync(file).isFile()) return file; } catch { /* below */ }
    throw new Error(`Requested resource is not installed or readable: ${file}`);
  }
  if (skill) args.push("--skill", installed(skill));
  if (codemode) { args.push("-e", "builtin:codemode"); tools.push("codemode"); }
  if (web) { args.push("-e", installed(join(agentDir, "extensions", "web", "index.ts"))); tools.push("web_search", "web_fetch"); }
  return { args, tools, resources: { skill, codemode, web } };
}
function runInfo(check: RunCheck) {
  const { metadata: { version: _version, sessionId: _session, ...choices }, ...state } = check;
  return { ...choices, ...state };
}
function result(action: Params["action"], message: string, fields: Record<string, unknown> = {}, ok = true) {
  return { content: [{ type: "text" as const, text: message }], isError: !ok,
    details: { action, ok }, structuredContent: { action, ok, message, ...fields } };
}
function beforeDispatch(signal?: AbortSignal) {
  if (signal?.aborted) throw new Error("delegate start aborted before dispatch");
}

export function createDelegateTool(pi: ExtensionAPI, config: Config) {
  const runs = new DelegateLifecycle({ root: config.stateRoot, timeoutBin: config.timeoutBin });
  const agentDir = resolve(config.agentDir ?? process.env.PI_CODING_AGENT_DIR ?? join(homedir(), ".pi", "agent"));
  return {
    name: "delegate", label: "Delegate", promptSnippet: "Run a task in a fresh Pi context, optionally with another model.",
    description: "Start a child with a handoff, check it (omit id to list), or cancel an owned run. Defaults to read-only in the caller's directory, in a background Rex tab when available. After inspecting detached processes, release an owned failed writer by id.",
    async execute(_call: string, p: Params, signal: AbortSignal | undefined, _update: unknown, ctx: ExtensionToolContext) {
      const owner = ctx.sessionManager.getSessionId();
      if (p.action === "check") {
        if (!p.id) {
          const list = runs.list(owner);
          return result("check", list.map(r => `${r.id}: ${r.state} (${r.model}, ${r.transport})`).join("\n") || "No delegated runs in this session.", { runs: list });
        }
        const wait = p.waitMs ? await runs.wait(owner, p.id, { timeoutMs: Math.min(p.waitMs, 30000), signal }) : undefined;
        const check = wait?.check ?? runs.check(owner, p.id);
        const note = wait?.aborted || wait?.timedOut ? " Stopped waiting; the child was not stopped." : "";
        const release = check.terminal && check.metadata.writable ? runs.releaseWriter(owner, p.id) : undefined;
        const ownership = release && !release.released ? ` Worktree not free: ${release.reason}.` : "";
        const text = `Run ${p.id}: ${check.detail}.${note}${ownership}` + (check.answer ? `\n\n${check.answer}` : "")
          + (check.truncated ? `\n[Truncated; full answer: ${check.resultPath}]` : "");
        return result("check", text, { run: runInfo(check), ...(release && { released: release.released }), ...(wait && { waitedMs: wait.waitedMs, timedOut: wait.timedOut, aborted: wait.aborted }) }, !["interrupted", "failed"].includes(check.state));
      }
      if (p.action === "release") {
        if (!p.id) throw new Error("Release needs the failed writer’s run id");
        signal?.throwIfAborted();
        const release = runs.releaseWriter(owner, p.id, true);
        return result("release", release.reason, { released: release.released }, release.released);
      }
      if (p.action === "cancel") {
        if (!p.id) throw new Error("Cancel needs a run id");
        const check = runs.check(owner, p.id);
        if (check.terminal) return result("cancel", `Run is ${check.state}; nothing to cancel.`, { cancelled: false, run: runInfo(check) });
        signal?.throwIfAborted();
        if (check.state === "prepared") {
          const w = runs.withdraw(owner, p.id);
          return result("cancel", w.reason, { cancelled: w.withdrawn, released: w.writerReleased, run: runInfo(runs.check(owner, p.id)) }, w.withdrawn);
        }
        if (check.state !== "running") return result("cancel", check.detail, { cancelled: false, run: runInfo(check) }, false);
        if (check.held) {
          if (!ctx.hasUI) throw new Error("This delegate is held. Use /handback in its terminal or confirm cancellation interactively.");
          if (!await ctx.ui.confirm("Stop this held delegate?", `${p.id} is under user control. Edits are not rolled back.`, { signal }))
            return result("cancel", "Not cancelled.", { cancelled: false, run: runInfo(check) });
          signal?.throwIfAborted();
        }
        const stop = await runs.cancel(owner, p.id, check.held);
        return result("cancel", stop.reason, { cancelled: stop.signalled, run: runInfo(stop.check) }, stop.signalled);
      }
      beforeDispatch(signal);
      if (!p.task?.trim()) throw new Error("Start needs a nonblank task");
      const preset = p.preset && presets[p.preset];
      const available = new Set([...pi.getActiveTools(), ...ctx.tools.map(t => t.name)]);
      const base = p.tools ?? (preset?.tools ?? readTools).filter(t => available.has(t));
      if (!base.length || base.some(t => !baseTools.includes(t) || (preset && !preset.tools.includes(t)))) throw new Error("Choose tools from the supported built-ins within the preset");
      const resource = resourceArgs(p, agentDir);
      const tools = [...new Set([...base, ...resource.tools])];
      for (const t of tools) if (!available.has(t)) throw new Error(`Tool ${t} is not available to the caller`);
      const model = p.model ?? preset?.model ?? (ctx.model && `${ctx.model.provider}/${ctx.model.id}`);
      const match = model?.match(/^([^/\s-][^/\s]*)\/(\S+)$/);
      const selected = match && ctx.modelRegistry.find(match[1], match[2]);
      if (!selected) throw new Error(`Exact model ${model ?? "(none)"} is not available to this session`);
      const requested = p.thinking ?? preset?.thinking ?? ctx.thinkingLevel;
      const thinking = config.clampThinkingLevel(selected, requested);
      const repo = realpathSync(resolve(ctx.cwd, p.worktree ?? "."));
      const target = await rexSession(p, config, signal);
      beforeDispatch(signal);
      const transport = p.transport === "hold" ? "hold" : p.transport === "supervised" || target ? "supervised" : "managed";
      const budget = p.budget ?? "300s";
      const handoff = (resource.resources.skill ? `Read the installed skill at ${resource.resources.skill} before starting.\n\n` : "") + p.task;
      const handle = runs.prepare({ sessionId: owner, handoff, model: model!, thinking, tools, resources: resource.resources, repo, budget, transport });
      const scope = `Model: ${model} (${thinking})\nTools: ${tools.join(", ")}\nTransport: ${target ? "Rex / " : ""}${transport}\nDirectory: ${repo}\nWritable: ${handle.metadata.writable ? "yes" : "no"}`;
      const args = [config.runner, ...(transport === "managed" ? [] : [transport === "hold" ? "--keep-open" : "--supervised"]),
        handle.dir, repo, model!, thinking, tools.join(","), budget, ...resource.args];
      const info = () => runInfo(runs.check(owner, handle.id));
      if (signal?.aborted) { runs.withdraw(owner, handle.id); beforeDispatch(signal); }
      if (!target && transport !== "managed") {
        const command = ["sh", ...args].map(shellQuote).join(" ");
        return result("start", `Prepared ${handle.id}; not started. Run in your terminal:\n${command}\n${scope}`, { started: false, run: { ...info(), started: false, command } });
      }
      // A timed-out Rex request may already have launched the runner.
      writeFileSync(join(handle.dir, "dispatch"), target ? "rex\n" : "detached\n", { mode: 0o600 });
      let tab;
      if (target) {
        try {
          const reply = await rex(config, ["window", "new", `delegate-${handle.id.slice(0, 8)}`, "-s", target, "-c", repo, "--focus=false", "--interactive", "--json", "--", "sh", ...args]);
          if (!reply.window_id || !reply.block_ids?.[0]) throw new Error("Incomplete Rex reply");
          tab = { sessionId: target, windowId: reply.window_id, blockId: reply.block_ids[0] };
          writeFileSync(join(handle.dir, "tab.json"), JSON.stringify(tab), { mode: 0o600 });
        } catch {
          return result("start", `Rex may already have launched ${handle.id}. Check this handle; no replacement was launched.`, { run: info() }, false);
        }
      } else {
        try {
          const child = spawn("/bin/sh", args, { cwd: repo, detached: true, stdio: "ignore" });
          await once(child, "spawn"); child.unref();
        } catch { runs.withdraw(owner, handle.id); throw new Error("Detached runner could not start"); }
      }
      return result("start", `Dispatched ${handle.id}.\n${scope}`, { started: true, run: { ...info(), started: true, ...(tab && { rex: tab }) } });
    },
  };
}
