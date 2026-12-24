import { launch, timeoutBin } from "./fixtures.ts";
import { setTimeout as sleep } from "node:timers/promises";
import { afterAll, expect, test } from "vitest";
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync, statSync, symlinkSync, utimesSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { DelegateLifecycle } from "./lifecycle.ts";

const root = realpathSync(mkdtempSync(join(tmpdir(), "pi-lifecycle-")));
const runner = join(root, "run.sh");
const lc = new DelegateLifecycle({ root, timeoutBin });
const owner = "lead";
const read = (file: string) => readFileSync(file, "utf8");
writeFileSync(runner, read(join(import.meta.dirname, "scripts/run.sh")).replaceAll("@timeout@", timeoutBin)
  .replaceAll("@handback@", join(import.meta.dirname, "scripts/handback.ts")));
writeFileSync(join(root, "pi"), `#!/bin/sh
case " $* " in *" --list-models "*) echo 'fixture model'; exit 0;; esac
read -r line || exit 4
[ -z "$CAPTURE_TREE" ] || git rev-parse --show-toplevel > "$CAPTURE_TREE" || exit 3
[ -z "$TRAP_TERM" ] || trap 'printf partial-output; exit 0' TERM
[ -z "$EDIT" ] || printf 'partial edit' > "$EDIT"
[ -z "$DELAY" ] || sleep "$DELAY"
printf '%s' "$line"\n`, { mode: 0o700 });
afterAll(() => rmSync(root, { recursive: true, force: true }));
function prepare(options: Partial<Parameters<typeof lc.prepare>[0]> = {}) {
  return lc.prepare({ sessionId: owner, handoff: "result", repo: root, tools: ["read"], model: "fixture/model", thinking: "off", budget: "3s", ...options });
}
function start({ dir, metadata: m }: ReturnType<typeof prepare>, env: Record<string, string> = {}) {
  return launch(["sh", runner, dir, m.repo, m.model, m.thinking, m.tools.join(","), m.budget], {
    env: { PATH: `${root}:${process.env.PATH}`, ...env },
  });
}
function gitRepo() {
  const tree = mkdtempSync(join(root, "tree-")); execFileSync("git", ["init", "-q", tree]); return tree;
}
async function until(predicate: () => boolean) {
  const deadline = Date.now() + 4000;
  while (!predicate()) { if (Date.now() > deadline) throw new Error("fixture timed out"); await sleep(10); }
}

test("runs are private, session-scoped, and reject unsafe inputs", () => {
  const run = prepare();
  for (const [path, mode] of [[run.dir, 0o700], [join(run.dir, "handoff.md"), 0o600], [join(run.dir, "metadata.json"), 0o600]] as const)
    expect(statSync(path).mode & 0o777).toBe(mode);
  expect(lc.list("other")).toEqual([]);
  expect(() => lc.check("other", run.id)).toThrow("Unknown delegated run");
  expect(() => lc.check(owner, "../escape")).toThrow("identifier");
  expect(() => prepare({ sessionId: "../escape" })).toThrow("identifier");
  expect(() => prepare({ budget: "0.0s" })).toThrow("positive deadline");
  expect(() => prepare({ tools: ["write"] })).toThrow("Git worktree");
});

test("the writer claim and the child ignore Git redirection", async () => {
  const tree = gitRepo(), other = gitRepo();
  const env = { GIT_WORK_TREE: other, GIT_DIR: join(other, ".git"), GIT_CONFIG_COUNT: "1", GIT_CONFIG_KEY_0: "core.worktree", GIT_CONFIG_VALUE_0: other };
  const saved = Object.fromEntries(Object.keys(env).map(key => [key, process.env[key]]));
  try {
    Object.assign(process.env, env);
    const run = prepare({ repo: tree, tools: ["bash"] });
    const output = join(run.dir, "actual-tree");
    expect(run.metadata.worktree).toBe(tree);
    expect(await start(run, { ...env, CAPTURE_TREE: output }).exited).toBe(0);
    expect(read(output).trim()).toBe(tree);
  } finally {
    for (const [key, val] of Object.entries(saved)) { if (val === undefined) delete process.env[key]; else process.env[key] = val; }
  }
});

test("writer exclusion survives aliases, stale releases, and a delayed launch after withdrawal", async () => {
  const tree = gitRepo(), sub = join(tree, "sub"), alias = join(root, "alias");
  mkdirSync(sub); symlinkSync(tree, alias);
  const first = prepare({ repo: alias, tools: ["edit"] });
  const rival = () => prepare({ repo: sub, sessionId: "other", tools: ["write"] });
  expect(rival).toThrow("already has a delegated writer");
  expect(prepare({ repo: sub }).metadata.worktree).toBeNull();
  expect(await start(first).exited).toBe(0);
  const second = rival();
  expect(lc.releaseWriter(owner, first.id).released).toBe(false);
  expect(rival).toThrow("already has a delegated writer");
  expect(lc.withdraw("other", second.id)).toMatchObject({ withdrawn: true, writerReleased: true });
  expect(await start(second).exited).toBe(2);
  expect(lc.check("other", second.id).state).toBe("withdrawn");
});

test("age alone cannot invalidate a writer guard", () => {
  const tree = gitRepo(), writers = join(root, "writers");
  mkdirSync(writers, { recursive: true, mode: 0o700 });
  const guard = join(writers, createHash("sha256").update(tree).digest("hex") + ".guard");
  writeFileSync(guard, "occupied"); utimesSync(guard, 1, 1);
  expect(() => prepare({ repo: tree, tools: ["write"] })).toThrow("claim is busy");
  expect(read(guard)).toBe("occupied");
});

test("only a published, nonblank answer is returned, with a bounded UTF-8 preview", () => {
  const { dir, id } = prepare();
  const answer = join(dir, "answer.md"), status = join(dir, "status");
  writeFileSync(status, "0\n");
  expect(lc.check(owner, id).success).toBe(false);
  writeFileSync(answer, " \n"); expect(lc.check(owner, id).success).toBe(false);
  writeFileSync(answer, "x".repeat(20_000));
  const check = lc.check(owner, id);
  expect(check).toMatchObject({ state: "succeeded", truncated: true, resultPath: answer });
  expect(check.answer?.length).toBe(16 * 1024);
  writeFileSync(answer, "\u2003".repeat(10_000) + "result");
  expect(lc.check(owner, id).answer).toBe("result");
  writeFileSync(status, "124\n");
  expect(lc.check(owner, id).answer).toBeUndefined();
});

test("unknown exit and abnormal bash exit keep ownership; a definitive preflight failure does not", async () => {
  const tree = gitRepo();
  const worker = (model: string) => prepare({ repo: tree, tools: ["bash"], model, budget: "0.3s" });
  const unavailable = worker("fixture/mod");
  expect(await start(unavailable).exited).toBe(69);
  expect(existsSync(join(unavailable.dir, "no-task"))).toBe(true);
  expect(existsSync(join(unavailable.dir, "answer.md"))).toBe(false);
  const bash = worker("fixture/model");
  const edit = join(tree, "partial.txt");
  const child = start(bash, { EDIT: edit, DELAY: "3" });
  expect(await child.exited).toBe(124);
  expect(read(edit)).toBe("partial edit");
  expect(existsSync(join(bash.dir, "answer.md"))).toBe(false);
  expect(lc.releaseWriter(owner, bash.id)).toMatchObject({ released: false, state: "failed" });
  expect(() => worker("fixture/model")).toThrow(`release with id ${bash.id}`);
  expect(() => lc.releaseWriter("other", bash.id, true)).toThrow("Unknown delegated run");
  writeFileSync(join(bash.dir, "wrapper.pid"), `${process.pid}\n`);
  expect(lc.releaseWriter(owner, bash.id, true)).toMatchObject({ released: false, reason: expect.stringContaining("still live") });
  writeFileSync(join(bash.dir, "wrapper.pid"), `${child.pid}\n`);
  expect(lc.releaseWriter(owner, bash.id, true).released).toBe(true);
  expect(lc.releaseWriter(owner, bash.id).released).toBe(true);
  const next = worker("fixture/model");
  expect(lc.releaseWriter(owner, bash.id, true).released).toBe(false);
  expect(lc.releaseWriter(owner, next.id, true).released).toBe(false);

  const orphan = prepare({ repo: gitRepo(), tools: ["edit"] });
  writeFileSync(join(orphan.dir, "wrapper.pid"), `${child.pid}\n`);
  expect(lc.releaseWriter(owner, orphan.id)).toMatchObject({ released: false, state: "interrupted" });
});

test("interrupting a wait leaves the writer live; cancelling it cannot publish trapped TERM output", async () => {
  const tree = gitRepo(), edit = join(tree, "partial.txt");
  const run = prepare({ repo: tree, tools: ["edit"], budget: "10s" });
  const child = start(run, { EDIT: edit, DELAY: "3", TRAP_TERM: "1" });
  try {
    await until(() => existsSync(edit));
    expect((await lc.wait(owner, run.id, { timeoutMs: 10 })).timedOut).toBe(true);
    const wait = await lc.wait(owner, run.id, { timeoutMs: 1000, signal: AbortSignal.timeout(30) });
    expect(wait).toMatchObject({ aborted: true, check: { state: "running" } });
    expect(lc.releaseWriter(owner, run.id).released).toBe(false);
    expect(await lc.cancel(owner, run.id)).toMatchObject({ signalled: true, check: { state: "failed", exitCode: 124, partial: true } });
    expect(existsSync(join(run.dir, "answer.md"))).toBe(false);
    expect(lc.releaseWriter(owner, run.id).released).toBe(true);
  } finally { await child.exited; }
});

test("even a real timeout in the recorded group is not signalled without this run's marker", async () => {
  const run = prepare(), decoyFile = join(run.dir, "decoy.pid");
  const wrapper = launch(["sh", "-c", '"$1" --kill-after=10s 5s sleep 5 & echo $! > "$2"; wait', "sh", timeoutBin, decoyFile, run.dir]);
  let decoy = 0;
  try {
    await until(() => existsSync(decoyFile) && !!read(decoyFile).trim());
    decoy = Number(read(decoyFile));
    writeFileSync(join(run.dir, "wrapper.pid"), String(wrapper.pid)); writeFileSync(join(run.dir, "child.pid"), String(decoy));
    const stop = await lc.cancel(owner, run.id);
    expect(stop.signalled).toBe(false); expect(stop.reason).toContain("run-specific marker");
    expect(() => process.kill(decoy, 0)).not.toThrow();
  } finally { if (decoy) process.kill(decoy, "SIGTERM"); await wrapper.exited; }
});
