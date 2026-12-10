import { expect, test } from "bun:test";
import { existsSync, mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import handback from "./scripts/handback.ts";

function fixture(mode: string, check: (f: ReturnType<typeof session>) => void) {
  const run = mkdtempSync(join(tmpdir(), "pi-handback-"));
  const saved = [process.env.PI_DELEGATE_RUN, process.env.PI_DELEGATE_MODE];
  process.env.PI_DELEGATE_RUN = run;
  process.env.PI_DELEGATE_MODE = mode;
  try { check(session(run)); }
  finally {
    for (const [i, key] of ["PI_DELEGATE_RUN", "PI_DELEGATE_MODE"].entries()) {
      if (saved[i] === undefined) delete process.env[key]; else process.env[key] = saved[i];
    }
    rmSync(run, { recursive: true, force: true });
  }
}
function session(run: string) {
  type Handler = (event: unknown, ctx: ExtensionContext) => void;
  const handlers: Record<string, Handler> = {};
  handback({
    on: (name: string, fn: Handler) => { handlers[name] = fn; },
    registerCommand: (name: string, cmd: { handler: Handler }) => { handlers[name] = cmd.handler; },
  } as unknown as ExtensionAPI);
  const state = { leaf: "a", pending: false, shutdowns: 0, messages: [] as unknown[] };
  const ctx = {
    isIdle: () => true, hasPendingMessages: () => state.pending,
    sessionManager: { getLeafId: () => state.leaf, buildSessionProjection: () => ({ messages: state.messages }) },
    ui: { notify() {} }, shutdown: () => { state.shutdowns++; },
  } as unknown as ExtensionContext;
  const path = join(run, "answer.pending");
  return { state, emit: (name: string, event = {}) => handlers[name](event, ctx),
    answer: () => existsSync(path) ? readFileSync(path, "utf8") : undefined };
}
const answer = { role: "assistant", stopReason: "stop", content: [{ type: "thinking", thinking: "private" }, { type: "text", text: "result" }] };

test("automatic handback publishes only successfully settled terminal text", () => {
  for (const [last, aborted, expected] of [
    [answer, false, "result\n"], [answer, true, undefined],
    [{ ...answer, stopReason: "length" }, false, undefined], [{ ...answer, stopReason: "error" }, false, undefined],
    [{ ...answer, content: [{ type: "toolCall" }] }, false, undefined], [{ ...answer, content: [] }, false, undefined],
    [{ role: "user" }, false, undefined],
  ] as const) fixture("auto", ({ state, emit, answer: output }) => {
    state.messages = [answer, last];
    emit("agent_settled", { aborted });
    expect(output()).toBe(expected);
    expect(state.shutdowns).toBe(1);
  });
});

test("a held session requires explicit handback of the latest settled branch", () => {
  for (const mode of ["hold", "auto"]) fixture(mode, ({ state, emit, answer: output }) => {
    if (mode === "auto") emit("hold");
    state.messages = [answer];
    emit("agent_settled");
    state.leaf = "different branch"; emit("handback");
    state.leaf = "a"; state.pending = true; emit("handback");
    state.pending = false; emit("before_agent_start"); emit("handback");
    emit("agent_settled", { aborted: true }); emit("handback");
    expect(output()).toBeUndefined();
    expect(state.shutdowns).toBe(0);
    emit("agent_settled"); emit("handback");
    expect(output()).toBe("result\n");
    expect(state.shutdowns).toBe(1);
  });
});
