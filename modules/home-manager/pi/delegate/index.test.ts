import { launch, timeoutBin } from "./fixtures.ts";
import { setTimeout as sleep } from "node:timers/promises";
import { afterAll, beforeEach, expect, test } from "vitest";
import { execFileSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import type { ExtensionAPI, ExtensionToolContext } from "@earendil-works/pi-coding-agent";
import { createDelegateTool } from "./index.ts";

const root = realpathSync(mkdtempSync(join(tmpdir(), "pi-delegate-tool-")));
const runner = join(root, "run.sh"), rex = join(root, "rex"), stateRoot = join(root, "state");
const readTools = ["read", "grep", "find", "ls"], allTools = [...readTools, "bash", "edit", "write"];
const originalBlock = process.env.REX_BLOCK;
const read = (file: string) => readFileSync(file, "utf8");
const dir = (id: string) => join(stateRoot, "sessions", "parent", "runs", id);
const args = (id: string) => read(join(dir(id), "argv")).trimEnd().split("\n");
execFileSync("git", ["init", "-q", root]);
writeFileSync(runner, `case $1 in --*) run=$2;; *) run=$1;; esac
printf '%s\\n' "$@" > "$run/argv"\n`);
writeFileSync(rex, `#!/bin/sh
printf '%s\\n' "$*" >> "$0.calls"
case $2 in
  whoami) echo '{"session_id":"here","block_id":"mine"}';;
  list) echo '{"sessions":[{"session_id":"named"}]}';;
  window) [ ! -f "$0.slow" ] || sleep 1; echo '{"window_id":"tab","block_ids":["new-pane"]}';;
esac\n`, { mode: 0o700 });
beforeEach(() => {
  delete process.env.REX_BLOCK;
  rmSync(stateRoot, { recursive: true, force: true });
  rmSync(rex + ".slow", { force: true });
  writeFileSync(rex + ".calls", "");
});
afterAll(() => {
  if (originalBlock === undefined) delete process.env.REX_BLOCK; else process.env.REX_BLOCK = originalBlock;
  rmSync(root, { recursive: true, force: true });
});

function parent({ active = allTools, callable = active, approve, rexTimeoutMs = 2000 }:
  { active?: string[]; callable?: string[]; approve?: boolean; rexTimeoutMs?: number } = {}) {
  const tool = createDelegateTool({ getActiveTools: () => active } as ExtensionAPI, {
    runner, stateRoot, rexCommand: rex, rexTimeoutMs, agentDir: root, timeoutBin,
    clampThinkingLevel: (m, level) => m.reasoning ? level : "off",
  });
  const ctx = {
    cwd: root, model: { provider: "test", id: "model" }, thinkingLevel: "medium",
    modelRegistry: { find: (_provider: string, id: string) => id !== "missing" && { reasoning: id !== "plain" } },
    sessionManager: { getSessionId: () => "parent" }, tools: callable.map(name => ({ name })),
    hasUI: approve !== undefined, ui: approve === undefined ? undefined : { confirm: async () => approve },
  } as unknown as ExtensionToolContext;
  type Params = Parameters<typeof tool.execute>[1];
  async function call(p: Params, signal?: AbortSignal) {
    const r = await tool.execute("fixture", p, signal, undefined, ctx);
    return { ...r.structuredContent, text: r.content[0].text, isError: r.isError } as typeof r.structuredContent & {
      text: string; isError: boolean; run: { id: string; command: string; answer?: string }; runs: { id: string; answer?: string }[];
    };
  }
  return { call, start: (options: Partial<Params> = {}) => call({ action: "start", task: "Trace the setting.", transport: "supervised", ...options }) };
}

test("headless presets respect caller capabilities and dispatch writers without approval", async () => {
  const p = parent();
  process.env.REX_BLOCK = "mine";
  for (const [preset, model, thinking, tools] of [
    ["scout", "openai/gpt-6.2-sol", "medium", readTools],
    ["planner", "openai/gpt-6.2-astra", "high", readTools],
    ["worker", "deepseek/deepseek-flash", "high", allTools],
  ] as const) expect((await p.start({ preset })).run).toMatchObject({ started: true, model, thinking, tools, writable: preset === "worker" });
  expect((await parent().start({ preset: "worker", tools: ["grep"] })).run).toMatchObject({ writable: false, tools: ["grep"] });
  expect((await parent({ active: ["read"] }).start({ preset: "worker" })).run).toMatchObject({ tools: ["read"] });
  await expect(parent({ active: ["read"] }).start({ tools: ["bash"] })).rejects.toThrow("not available to the caller");
  expect((await p.start({ preset: "planner", model: "test/plain" })).run).toMatchObject({ model: "test/plain", thinking: "off" });
  await expect(p.start({ model: "test/missing" })).rejects.toThrow("Exact model");
});

test("manual hold quotes the requested worktree and loads only requested resources", async () => {
  const repo = join(root, "someone's checkout"); mkdirSync(repo);
  const skill = join(root, "skills/review/SKILL.md"), web = join(root, "extensions/web/index.ts");
  mkdirSync(join(root, "skills/review"), { recursive: true }); mkdirSync(join(root, "extensions/web"), { recursive: true });
  symlinkSync(runner, skill); symlinkSync(runner, web);
  const p = parent({ active: ["read", "codemode"], callable: ["read", "web_search", "web_fetch"] });
  const { run } = await p.start({ worktree: repo, resources: { skill: "review", web: true }, transport: "hold" });
  expect(existsSync(join(dir(run.id), "argv"))).toBe(false);
  execFileSync("sh", ["-c", run.command]);
  expect(args(run.id)).toEqual(["--keep-open", dir(run.id), repo, "test/model", "medium", "read,codemode,web_search,web_fetch", "300s",
    "--skill", skill, "-e", "builtin:codemode", "-e", web]);
  expect(read(join(dir(run.id), "handoff.md"))).toContain(skill);
  await expect(p.start({ resources: { skill: "../elsewhere" } })).rejects.toThrow("installed skill name");
  await expect(parent().start({ resources: { web: true } })).rejects.toThrow("not available to the caller");
});

test("detached never probes Rex; auto falls back when pane identity mismatches", async () => {
  const p = parent({ active: ["read"] });
  process.env.REX_BLOCK = "not-mine";
  for (const transport of ["detached", "auto"] as const) {
    const { run } = await p.start({ transport });
    for (let i = 0; i < 100 && !existsSync(join(dir(run.id), "argv")); i++) await sleep(10);
    expect(args(run.id)).toEqual([dir(run.id), root, "test/model", "medium", "read", "300s"]);
    expect(read(rex + ".calls")).toBe(transport === "auto" ? "--autostart=false whoami --json\n" : "");
  }
});

test("Rex uses the verified or explicitly named session without taking focus", async () => {
  process.env.REX_BLOCK = "mine";
  const p = parent();
  for (const rexSession of [undefined, "named"]) {
    const target = rexSession ?? "here";
    const { run } = await p.start({ transport: "auto", rexSession });
    expect(run).toMatchObject({ transport: "supervised", rex: { sessionId: target, windowId: "tab", blockId: "new-pane" } });
    expect(read(rex + ".calls")).toContain(`-s ${target} -c ${root} --focus=false --interactive --json -- sh ${runner} --supervised`);
    expect(JSON.parse(read(join(dir(run.id), "tab.json"))).blockId).toBe("new-pane");
  }
  await expect(p.start({ rexSession: "missing" })).rejects.toThrow("not available");
});

test("an ambiguous Rex launch retains its handle without fallback", async () => {
  process.env.REX_BLOCK = "mine"; writeFileSync(rex + ".slow", "");
  const r = await parent({ rexTimeoutMs: 100 }).start();
  expect(r).toMatchObject({ isError: true, run: { state: "prepared" } });
  expect(r.text).toContain("may already");
  expect(existsSync(join(dir(r.run.id), "wrapper.pid"))).toBe(false);
  expect(existsSync(join(dir(r.run.id), "argv"))).toBe(false);
});

test("a resumed parent retrieves the answer by ID, never in the listing", async () => {
  const { run } = await parent().start();
  writeFileSync(join(dir(run.id), "answer.md"), "persisted answer"); writeFileSync(join(dir(run.id), "status"), "0\n");
  mkdirSync(dir("never-published"));
  const resumed = parent();
  const checked = await resumed.call({ action: "check", id: run.id });
  expect(checked.run.answer).toBe("persisted answer");
  expect(checked.text).toContain("persisted answer");
  const { runs } = await resumed.call({ action: "check" });
  expect(runs.map(r => r.id)).toEqual([run.id]); expect(runs[0]).not.toHaveProperty("answer");
});

test("an unstarted writer can be withdrawn headlessly; only live held runs ask before stopping", async () => {
  const p = parent(), stop = parent({ approve: false });
  await expect(p.call({ action: "start", task: "Do not start" }, AbortSignal.abort())).rejects.toThrow("aborted before dispatch");
  expect((await p.call({ action: "check" })).runs).toEqual([]);
  const prepared = await p.start({ preset: "worker", transport: "hold" });
  expect(await p.call({ action: "cancel", id: prepared.run.id })).toMatchObject({ cancelled: true, released: true });
  const { run } = await p.start({ preset: "worker" });
  const wrapper = launch(["sh", "-c", "read -r line", "sh", dir(run.id)], { stdin: true });
  try {
    writeFileSync(join(dir(run.id), "wrapper.pid"), `${wrapper.pid}\n`);
    const cancel = { action: "cancel", id: run.id } as const;
    expect(await p.call(cancel)).toMatchObject({ cancelled: false, message: "Unverified timeout process" });
    writeFileSync(join(dir(run.id), "control"), "held");
    await expect(p.call(cancel)).rejects.toThrow("is held");
    expect(await stop.call(cancel)).toMatchObject({ cancelled: false, run: { state: "running" } });
    rmSync(join(dir(run.id), "control"));
    const meta = join(dir(run.id), "metadata.json");
    const legacy = JSON.parse(read(meta)); delete legacy.persistentHold;
    writeFileSync(meta, JSON.stringify(legacy));
    await expect(p.call(cancel)).rejects.toThrow("is held");
  } finally { wrapper.stdin.end(); await wrapper.exited; }
});
