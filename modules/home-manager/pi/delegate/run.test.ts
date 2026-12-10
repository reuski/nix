import { afterAll, expect, test } from "bun:test";
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const root = mkdtempSync(join(tmpdir(), "pi-delegate-"));
const timeout = Bun.which("timeout")!;
const runner = join(root, "run.sh");
writeFileSync(runner, readFileSync(join(import.meta.dir, "scripts/run.sh"), "utf8")
  .replaceAll("@timeout@", timeout).replaceAll("@handback@", join(import.meta.dir, "scripts/handback.ts")));
writeFileSync(join(root, "pi"), `#!/bin/sh
case " $* " in *" --list-models "*) printf '%s\\n' 'fixture model' 'provider model'; exit 0;; esac
if [ -n "$PI_ARGS" ]; then printf '%s\\n' "$@" > "$PI_ARGS"; fi
if [ -n "$PI_DELEGATE_RUN" ]; then
  read -r line || exit 3
  printf '%s' "$line" > "$PI_DELEGATE_RUN/answer.pending"
else
  read -r line || exit 4
  if [ -n "$DELAY" ]; then sleep "$DELAY"; fi
  printf '%s' "$line"
fi
exit "$RC"
`, { mode: 0o700 });
afterAll(() => rmSync(root, { recursive: true, force: true }));

function prepare(task = "result") {
  const dir = mkdtempSync(join(root, "run-"));
  writeFileSync(join(dir, "handoff.md"), `${task}\n`);
  return dir;
}
function start(dir: string, { flags = [] as string[], budget = "3s", tty = false, rc = "0", delay = "", model = "fixture/model", args = [] as string[], env = {} as Record<string, string> } = {}) {
  return Bun.spawn(["/bin/sh", runner, ...flags, dir, root, model, "off", "read", budget, ...args], {
    env: { PATH: `${root}:${process.env.PATH}`, RC: rc, DELAY: delay, ...env },
    ...(tty ? { terminal: { data() {} } } : { stdin: "ignore" as const, stdout: "ignore" as const, stderr: "ignore" as const }),
  });
}
const read = (dir: string, name: string) => existsSync(join(dir, name)) ? readFileSync(join(dir, name), "utf8") : undefined;

test("managed jobs publish only after clean exit; duplicate launch preserves the result", async () => {
  const dir = prepare();
  expect(await start(dir).exited).toBe(0);
  expect(await start(dir).exited).toBe(2);
  expect(read(dir, "status")).toBe("0\n");
  expect(read(dir, "answer.md")).toBe("result");
  for (const [task, options, code] of [["partial", { rc: "3" }, 3], ["  ", {}, 1], ["slow", { budget: "0.1s", delay: "2" }, 124]] as const) {
    const failed = prepare(task);
    expect(await start(failed, options).exited).toBe(code);
    expect(read(failed, "status")).toBe(`${code}\n`);
    expect(read(failed, "answer.md")).toBeUndefined();
  }
});

test("the child selects an exact provider/model without a credential override and keeps opt-in arguments", async () => {
  const dir = prepare("args");
  const argsFile = join(dir, "pi.args");
  const resources = ["--skill", "/installed/review/SKILL.md", "-e", "builtin:codemode"];
  const child = start(dir, { model: "provider/model", args: resources, env: { PI_ARGS: argsFile } });
  expect(await child.exited).toBe(0);
  const args = readFileSync(argsFile, "utf8").split("\n").filter(Boolean);
  expect(args[args.indexOf("--provider") + 1]).toBe("provider");
  expect(args[args.indexOf("--model") + 1]).toBe("model");
  expect(args).toEqual(expect.arrayContaining(resources));
  expect(args).not.toContain("--api-key");
  expect(args).toContain("--no-extensions");
  expect(args).toContain("--no-mcp");
  expect(args).toContain("--no-skills");
});

test("a missing exact model in the launching environment never starts Pi", async () => {
  const dir = prepare();
  expect(await start(dir, { model: "fixture/mod" }).exited).toBe(69);
  expect(existsSync(join(dir, "no-task"))).toBe(true);
  expect(read(dir, "answer.md")).toBeUndefined();
});

test("supervision requires a real terminal and its child can read the keyboard", async () => {
  const flags = ["--supervised"];
  const dir = prepare();
  expect(await start(dir, { flags }).exited).toBe(2);
  expect(read(dir, "status")).toBe("2\n");
  const supervised = prepare();
  const child = start(supervised, { flags, tty: true });
  try {
    child.terminal!.write("steered\n");
    expect(await child.exited).toBe(0);
    expect(read(supervised, "answer.md")).toBe("steered");
  } finally { child.terminal!.close(); }
});
