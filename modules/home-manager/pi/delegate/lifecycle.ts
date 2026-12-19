import { spawnSync } from "node:child_process";
import { createHash, randomUUID } from "node:crypto";
import {
  closeSync, existsSync, fstatSync, mkdirSync, openSync, readFileSync, readdirSync, readSync,
  realpathSync, renameSync, rmSync, statSync, unlinkSync, writeFileSync,
} from "node:fs";
import { homedir } from "node:os";
import { isAbsolute, join, relative, sep } from "node:path";
import { setTimeout as sleep } from "node:timers/promises";

type Transport = "managed" | "supervised" | "hold";
type State = "prepared" | "running" | "succeeded" | "failed" | "withdrawn" | "interrupted" | "ambiguous";
type Resources = { skill: string | null; codemode: boolean; web: boolean };
interface Metadata {
  version: 1; id: string; sessionId: string; createdAt: string; persistentHold?: boolean;
  repo: string; worktree: string | null; writable: boolean;
  model: string; thinking: string; tools: string[]; budget: string; transport: Transport; resources: Resources;
}
type Input = Pick<Metadata, "sessionId" | "repo" | "model" | "thinking" | "tools" | "budget"> & {
  handoff: string; transport?: Transport; resources?: Resources;
};
type Run = { dir: string; metadata: Metadata };
export interface RunCheck {
  id: string; metadata: Metadata; state: State; terminal: boolean; success: boolean; detail: string; partial: boolean;
  held: boolean; exitCode?: number; answer?: string; truncated?: boolean; resultPath?: string;
}
const ID = /^[A-Za-z0-9](?:[A-Za-z0-9._-]{0,126}[A-Za-z0-9])?$/;
const fileOptions = { mode: 0o600 };

function errno(error: unknown, code: string) { return (error as NodeJS.ErrnoException)?.code === code; }
function read(path: string) {
  try { return readFileSync(path, "utf8"); }
  catch (error) { if (!errno(error, "ENOENT")) throw error; }
}
export const isHeld = (dir: string) => read(join(dir, "control")) === "held";
export function claimControl(dir: string, intent: "held" | "stopping") {
  const path = join(dir, "control");
  try { writeFileSync(path, intent, { ...fileOptions, flag: "wx" }); return true; }
  catch (error) { if (!errno(error, "EEXIST")) throw error; return read(path) === intent; }
}
function json(path: string) {
  const text = read(path);
  if (text === undefined) return;
  try { return JSON.parse(text); }
  catch { throw new Error("Invalid delegate record"); }
}
function publish(path: string, value: string) {
  const tmp = `${path}.${randomUUID()}.tmp`;
  writeFileSync(tmp, value, fileOptions);
  renameSync(tmp, path);
}
function privateDir(dir: string) {
  mkdirSync(dir, { recursive: true, mode: 0o700 });
  if ((statSync(dir).mode & 0o077) !== 0) throw new Error("Delegate state directory is not private");
  return dir;
}
function checkedId(id: string) {
  if (typeof id !== "string" || !ID.test(id)) throw new Error("Invalid delegate identifier");
  return id;
}
function worktreeFor(repo: string) {
  const git = spawnSync("git", ["-C", repo, "rev-parse", "--show-toplevel"], {
    encoding: "utf8", stdio: ["ignore", "pipe", "ignore"], env: {
      PATH: process.env.PATH, GIT_CONFIG_NOSYSTEM: "1", GIT_CONFIG_GLOBAL: "/dev/null", GIT_OPTIONAL_LOCKS: "0",
    },
  });
  const top = git.stdout?.trimEnd();
  if (git.status === 0 && top && isAbsolute(top) && !top.includes("\n") && existsSync(join(top, ".git"))) {
    const tree = realpathSync(top), sub = relative(tree, repo);
    if (sub !== ".." && !sub.startsWith(`..${sep}`) && !isAbsolute(sub)) return tree;
  }
  throw new Error("Writable delegation requires a Git worktree");
}
function preview(path: string) {
  const maxBytes = 16 * 1024;
  let fd: number;
  try { fd = openSync(path, "r"); }
  catch (error) { if (errno(error, "ENOENT")) return; throw error; }
  try {
    const truncated = fstatSync(fd).size > maxBytes;
    const chunk = Buffer.alloc(maxBytes), decoder = new TextDecoder();
    for (;;) {
      const n = readSync(fd, chunk, 0, maxBytes, null);
      const text = decoder.decode(chunk.subarray(0, n), { stream: !!n }).trim();
      if (!n || text) return { text, truncated };
    }
  } finally { closeSync(fd); }
}

interface Proc { pid: number; ppid: number; pgid: number; uid: number; stat: string; started: string; command: string }
function processes() {
  const ps = spawnSync("ps", ["-axo", "pid=,ppid=,pgid=,uid=,stat=,lstart=,command="], {
    encoding: "utf8", env: { ...process.env, LC_ALL: "C" },
  });
  if (ps.error || ps.status !== 0 || !ps.stdout?.trim()) return;
  const table = new Map<number, Proc>();
  for (const line of ps.stdout.trim().split("\n")) {
    const m = line.trim().match(/^(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\S+)\s+(\w{3}\s+\w{3}\s+\d{1,2}\s+\d\d:\d\d:\d\d\s+\d{4})\s+(.*)$/);
    if (m) table.set(+m[1], { pid: +m[1], ppid: +m[2], pgid: +m[3], uid: +m[4], stat: m[5], started: m[6], command: m[7] });
  }
  return table;
}
function pid(text?: string) {
  const n = Number(text);
  return /^[1-9]\d*$/.test(text?.trim() ?? "") && Number.isSafeInteger(n) ? n : undefined;
}
function gone(n: number) {
  try { process.kill(n, 0); return false; }
  catch (error) { return errno(error, "ESRCH"); }
}
function processesGone(dir: string) {
  const wrapper = pid(read(join(dir, "wrapper.pid")));
  if (!wrapper || !gone(wrapper)) return false;
  const text = read(join(dir, "child.pid")), child = pid(text);
  return child ? gone(child) && gone(-child) : text === "not-started\n";
}
const hasArg = (proc: Proc, arg: string) => ` ${proc.command} `.includes(` ${arg} `);
const owns = (proc: Proc | undefined, dir: string) => proc && proc.uid === process.getuid?.() && hasArg(proc, dir);
function verifiedDescendants(table: Map<number, Proc>, group: number) {
  return [...table.values()].filter(p => {
    if (p.pid === group || p.pgid !== group || p.uid !== process.getuid?.() || p.stat.startsWith("Z")) return false;
    const seen = new Set<number>();
    for (let parent = p.ppid; parent && !seen.has(parent); parent = table.get(parent)?.ppid ?? 0) {
      if (parent === group) return true;
      seen.add(parent);
    }
    return false;
  });
}
function escalate(group: number, tracked: Proc[]) {
  const table = processes();
  if (!table) return "process state unavailable";
  if (table.has(group) && !table.get(group)!.stat.startsWith("Z")) return "timeout is still live";
  for (const previous of tracked) {
    const p = table.get(previous.pid);
    if (p && !p.stat.startsWith("Z") && (p.uid !== previous.uid || p.pgid !== group || p.started !== previous.started))
      return "a verified descendant changed identity";
  }
  const survivors = [...table.values()].filter(p => p.pgid === group && !p.stat.startsWith("Z"));
  if (survivors.some(p => !tracked.some(previous => previous.pid === p.pid))) return "unverified group member; not signalled";
  for (const p of survivors) {
    try { process.kill(p.pid, "SIGKILL"); }
    catch (error) { if (!errno(error, "ESRCH")) return "could not signal a verified descendant"; }
  }
  return survivors.length ? "signalled verified survivors" : "no verified survivors";
}

function inspect(run: Run, includeAnswer = false): RunCheck {
  const { dir, metadata } = run;
  let partial = false, held = true;
  function result(state: State, detail: string, extra?: Pick<RunCheck, "exitCode" | "answer" | "truncated" | "resultPath">): RunCheck {
    const terminal = ["withdrawn", "succeeded", "failed", "interrupted"].includes(state);
    if ((state === "failed" || state === "interrupted") && shellRisk(run)) detail += "; bash may have left background processes";
    return { id: metadata.id, metadata, state, detail, terminal, success: state === "succeeded", partial, held, ...extra };
  }
  try {
    // Older supervised children held only in memory. Treat them as held after reload.
    held = metadata.transport === "hold" || (metadata.transport === "supervised" &&
      (metadata.persistentHold !== true || isHeld(dir)));
    const status = read(join(dir, "status"))?.trim();
    partial = (statSync(join(dir, "answer.pending"), { throwIfNoEntry: false })?.size ?? 0) > 0;
    if (status !== undefined) {
      if (!/^\d+$/.test(status)) return result("ambiguous", "malformed status");
      const exitCode = Number(status);
      if (exitCode !== 0) {
        const reason = exitCode === 69 && existsSync(join(dir, "no-task")) ? "exact model unavailable in the isolated child environment" : `exited ${exitCode}`;
        return result("failed", reason + (partial ? "; partial output was not published" : ""), { exitCode });
      }
      const resultPath = join(dir, "answer.md"), answer = preview(resultPath);
      if (!answer?.text) return result("failed", "success status without a nonblank answer", { exitCode });
      return result("succeeded", answer.truncated ? "succeeded; answer is truncated" : "succeeded", {
        exitCode, truncated: answer.truncated, ...(includeAnswer && { answer: answer.text, resultPath }),
      });
    }
    const claim = read(join(dir, "wrapper.pid"))?.trim();
    if (claim === "withdrawn") return result("withdrawn", "withdrawn before launch");
    if (claim !== undefined) {
      const n = pid(claim), table = processes();
      if (!n || !table) return result("ambiguous", "wrapper identity unavailable");
      const wrapper = table.get(n);
      if (wrapper) return owns(wrapper, dir) ? result("running", "wrapper is running") : result("ambiguous", "wrapper identity changed");
      // Publication may have raced the first status read.
      if (existsSync(join(dir, "status"))) return inspect(run, includeAnswer);
    }
    if (existsSync(join(dir, "status.tmp"))) return result("ambiguous", "status publication interrupted");
    if (claim !== undefined) return result("interrupted", "wrapper exited without publishing a status");
    if (!existsSync(join(dir, "handoff.md"))) return result("ambiguous", "handoff missing");
    return result("prepared", existsSync(join(dir, "dispatch")) ? "dispatch requested; launch not yet confirmed" : "prepared; not launched");
  } catch { return result("ambiguous", "run artifacts could not be inspected"); }
}
function shellRisk({ dir, metadata }: Run) {
  return metadata.tools.includes("bash") && !existsSync(join(dir, "no-task"));
}
function reservation(run: Run, check: RunCheck, reviewed = false): string | undefined {
  if (check.state === "withdrawn") return;
  if (!check.terminal || check.state === "interrupted") return `run is ${check.state}; exit not proven`;
  if (!processesGone(run.dir)) return "wrapper or timeout process group is still live or unknown";
  if (!reviewed && !check.success && shellRisk(run)) return `inspect detached processes before the owning session calls release with id ${check.id}`;
}

export class DelegateLifecycle {
  private root: string;
  private timeoutBin: string;
  constructor({ root = join(homedir(), ".local", "state", "pi", "delegate"), timeoutBin }: { root?: string; timeoutBin: string }) {
    this.root = root;
    this.timeoutBin = realpathSync(timeoutBin);
  }

  private load(sessionId: string, id: string): Run {
    const dir = join(this.root, "sessions", checkedId(sessionId), "runs", checkedId(id));
    const m = json(join(dir, "metadata.json"));
    if (m === undefined) throw Object.assign(new Error("Unknown delegated run"), { code: "ENOENT" });
    if (m?.version !== 1 || m.sessionId !== sessionId || m.id !== id || typeof m.repo !== "string" ||
        typeof m.writable !== "boolean" || (m.writable ? typeof m.worktree !== "string" : m.worktree !== null) ||
        !Array.isArray(m.tools) || !m.tools.every((t: unknown) => typeof t === "string") ||
        typeof m.model !== "string" || typeof m.thinking !== "string" || typeof m.budget !== "string" || typeof m.createdAt !== "string" ||
        !["managed", "supervised", "hold"].includes(m.transport) || typeof m.resources?.codemode !== "boolean" ||
        typeof m.resources.web !== "boolean" || !(m.resources.skill === null || typeof m.resources.skill === "string"))
      throw new Error("Invalid metadata for this handle");
    return { dir: realpathSync(dir), metadata: m };
  }

  prepare(input: Input) {
    const { sessionId, handoff, model, thinking, tools, budget, transport = "managed",
      resources = { skill: null, codemode: false, web: false } } = input;
    checkedId(sessionId);
    if (!/^\d+(?:\.\d+)?[smhd]?$/.test(budget) || !(parseFloat(budget) > 0)) throw new Error("Expected a positive deadline");
    const writable = tools.some(t => ["bash", "edit", "write"].includes(t));
    const repo = realpathSync(input.repo);
    if (!statSync(repo).isDirectory()) throw new Error("Expected a working directory");
    const worktree = writable ? worktreeFor(repo) : null;
    const id = randomUUID();
    const metadata: Metadata = { version: 1, id, sessionId, persistentHold: true, createdAt: new Date().toISOString(), repo, worktree,
      writable, tools, model, thinking, budget, transport, resources };
    let dir = privateDir(this.root);
    for (const part of ["sessions", sessionId, "runs", id]) dir = privateDir(join(dir, part));
    dir = realpathSync(dir);
    try {
      writeFileSync(join(dir, "handoff.md"), handoff.endsWith("\n") ? handoff : handoff + "\n", fileOptions);
      if (worktree) writeFileSync(join(dir, "writer-tree"), worktree + "\n", fileOptions);
      publish(join(dir, "metadata.json"), JSON.stringify(metadata));
      if (worktree) this.withWriterClaim(worktree, (path, claim) => {
        if (claim) {
          const owner = this.load(claim.sessionId, claim.runId);
          if (owner.metadata.worktree !== worktree) throw new Error("Invalid writer claim");
          const reason = reservation(owner, inspect(owner));
          if (reason) throw new Error(`Worktree already has a delegated writer (${claim.runId}): ${reason}`);
        }
        publish(path, JSON.stringify({ version: 1, worktree, runId: id, sessionId, createdAt: metadata.createdAt }));
      });
    } catch (error) { rmSync(dir, { recursive: true, force: true }); throw error; }
    return { dir, metadata, id };
  }

  private withWriterClaim<T>(tree: string, fn: (path: string, claim?: { sessionId: string; runId: string }) => T): T {
    const path = join(privateDir(join(this.root, "writers")), createHash("sha256").update(tree).digest("hex"));
    const guard = path + ".guard";
    // Never steal a guard on age alone: its owner may just be asleep.
    try { writeFileSync(guard, String(process.pid), { ...fileOptions, flag: "wx" }); }
    catch (error) { if (errno(error, "EEXIST")) throw new Error("Writer claim is busy"); throw error; }
    try {
      const claim = json(path);
      if (claim !== undefined && (claim?.version !== 1 || claim.worktree !== tree ||
          typeof claim.sessionId !== "string" || typeof claim.runId !== "string")) throw new Error("Invalid writer claim");
      return fn(path, claim);
    } finally { unlinkSync(guard); }
  }

  check(session: string, id: string) { return inspect(this.load(session, id), true); }

  list(session: string) {
    const dir = join(this.root, "sessions", checkedId(session), "runs");
    let entries;
    try { entries = readdirSync(dir, { withFileTypes: true }); }
    catch (error) { if (errno(error, "ENOENT")) return []; throw error; }
    return entries.flatMap(e => {
      if (!e.isDirectory() || !ID.test(e.name)) return [];
      let run: Run;
      try { run = this.load(session, e.name); }
      catch (error) { if (errno(error, "ENOENT")) return []; throw error; }
      const { state, success, exitCode } = inspect(run);
      const { id, createdAt, writable, worktree, model, transport } = run.metadata;
      return [{ id, createdAt, writable, worktree, model, transport, state, success, exitCode }];
    }).sort((a, b) => b.createdAt.localeCompare(a.createdAt));
  }

  async wait(session: string, id: string, { timeoutMs, signal }: { timeoutMs: number; signal?: AbortSignal }) {
    const run = this.load(session, id), start = Date.now();
    while (!signal?.aborted && !existsSync(join(run.dir, "status"))) {
      const claim = read(join(run.dir, "wrapper.pid"));
      const wrapper = pid(claim);
      if (claim?.trim() === "withdrawn" || (wrapper && gone(wrapper))) break;
      const remaining = start + timeoutMs - Date.now();
      if (remaining <= 0) break;
      try { await sleep(Math.min(100, remaining), undefined, { signal }); }
      catch (error) { if (!signal?.aborted) throw error; break; }
    }
    const check = inspect(run, true);
    const aborted = !check.terminal && !!signal?.aborted;
    const waitedMs = Date.now() - start;
    return { check, aborted, waitedMs, timedOut: !aborted && !check.terminal && waitedMs >= timeoutMs };
  }

  withdraw(session: string, id: string) {
    const run = this.load(session, id);
    let { state } = inspect(run);
    if (state === "prepared") {
      // Compete with the shell's noclobber claim. A delayed terminal command must never revive this run.
      try { writeFileSync(join(run.dir, "wrapper.pid"), "withdrawn\n", { ...fileOptions, flag: "wx" }); state = "withdrawn"; }
      catch (error) { if (!errno(error, "EEXIST")) throw error; state = inspect(run).state; }
    }
    if (state !== "withdrawn") return { state, withdrawn: false, writerReleased: false, reason: "Launch already claimed; not withdrawn" };
    const release = this.release(run);
    return { state, withdrawn: true, writerReleased: release.released, reason: release.released ? "Withdrawn before launch" : release.reason };
  }

  private release(run: Run, reviewed = false) {
    const check = inspect(run), { state } = check;
    if (reviewed && (state !== "failed" || !shellRisk(run)))
      return { state, released: false, reason: "Only a failed bash writer can be released after inspection" };
    try {
      const tree = run.metadata.worktree;
      const reason = tree && this.withWriterClaim(tree, (path, claim) => {
        if (!claim) return;
        if (claim.runId !== run.metadata.id || claim.sessionId !== run.metadata.sessionId) return "worktree claim belongs to another run";
        const held = reservation(run, check, reviewed);
        if (held) return held;
        unlinkSync(path);
      });
      return { state, released: !reason, reason: reason || "worktree claim released" };
    } catch { return { state, released: false, reason: "writer claim cannot be verified; retry" }; }
  }

  releaseWriter(session: string, id: string, reviewed = false) {
    return this.release(this.load(session, id), reviewed);
  }

  async cancel(session: string, id: string, stopHeld = false) {
    const run = this.load(session, id), { dir } = run;
    const refused = (reason: string) => ({ signalled: false, reason, check: inspect(run, true) });
    const before = inspect(run);
    if (before.state !== "running") return refused("Run is not live");
    if (before.held && !stopHeld) return refused("Delegate is held; not stopped");
    const table = processes(), wrapper = table?.get(pid(read(join(dir, "wrapper.pid"))) ?? -1);
    const child = table?.get(pid(read(join(dir, "child.pid"))) ?? -1);
    if (!table || !wrapper || !owns(wrapper, dir) || !child || child.uid !== wrapper.uid ||
        child.ppid !== wrapper.pid || child.pgid !== child.pid || child.stat.startsWith("Z")) return refused("Unverified timeout process");
    const exe = child.command.split(/\s+/, 1)[0];
    if (!isAbsolute(exe) || !existsSync(exe) || realpathSync(exe) !== this.timeoutBin || !hasArg(child, "--kill-after=10s"))
      return refused("Not the configured GNU timeout");
    if (!hasArg(child, `--delegate-run ${dir}`)) return refused("Timeout lacks run-specific marker");
    const tracked = verifiedDescendants(table, child.pid);
    if (run.metadata.transport === "supervised" && !stopHeld && !claimControl(dir, "stopping"))
      return refused("Delegate is held; not stopped");
    // Use timeout's expiry path; a child trapping TERM and exiting 0 must not publish a partial answer.
    try { process.kill(child.pid, "SIGALRM"); } catch { return refused("Could not signal the verified timeout"); }
    async function settle(ms: number) {
      const deadline = Date.now() + ms;
      while (Date.now() < deadline && !processesGone(dir)) await sleep(100);
    }
    await settle(12_000);
    let detail = "";
    if (!processesGone(dir)) { detail = `; ${escalate(child.pid, tracked)}`; await settle(2000); }
    const check = inspect(run, true), held = reservation(run, check);
    return { signalled: true, check, reason: `Requested expiry; ${held ?? "wrapper and process group are gone"}${detail}` };
  }
}
