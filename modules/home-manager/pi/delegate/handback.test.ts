import { expect, test } from "bun:test";
import { existsSync, mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import handback from "./scripts/handback.ts";
import { claimControl } from "./lifecycle.ts";

function fixture(mode: string, check: (f: ReturnType<typeof session>) => void) {
  const run = mkdtempSync(join(tmpdir(), "pi-handback-"));
  const keys = ["PI_DELEGATE_RUN", "PI_DELEGATE_MODE", "PI_DELEGATE_BUDGET", "PI_DELEGATE_START"];
  const saved = keys.map(key => process.env[key]);
  process.env.PI_DELEGATE_BUDGET = "1.5m";
  process.env.PI_DELEGATE_START = "1800000000";
  process.env.PI_DELEGATE_RUN = run;
  process.env.PI_DELEGATE_MODE = mode;
  try { check(session(run)); }
  finally {
    for (const [i, key] of keys.entries()) {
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
  const state = { leaf: "a", pending: false, shutdowns: 0, notice: "", messages: [] as unknown[] };
  const ctx = {
    isIdle: () => true, hasPendingMessages: () => state.pending,
    sessionManager: { getLeafId: () => state.leaf, buildSessionProjection: () => ({ messages: state.messages }) },
    ui: { notify(text: string) { state.notice = text; } }, shutdown: () => { state.shutdowns++; },
  } as unknown as ExtensionContext;
  const path = join(run, "answer.pending");
  return { run, state, emit: (name: string, event = {}) => handlers[name](event, ctx),
    answer: () => existsSync(path) ? readFileSync(path, "utf8") : undefined };
}
const answer = { role: "assistant", stopReason: "stop", content: [{ type: "thinking", thinking: "private" }, { type: "text", text: "result" }] };

test("automatic handback publishes only successfully settled terminal text", () => {
  for (const [last, aborted, expected] of [
    [answer, false, "result\n"], [answer, true, undefined],
    [{ ...answer, stopReason: "length" }, false, undefined],
    [{ ...answer, content: [{ type: "toolCall" }] }, false, undefined], [{ ...answer, content: [] }, false, undefined],
    [{ role: "user" }, false, undefined],
  ] as const) fixture("auto", ({ state, emit, answer: output }) => {
    state.messages = [answer, last];
    emit("agent_settled", { aborted });
    expect(output()).toBe(expected);
    expect(state.shutdowns).toBe(1);
  });
});

test("/hold and unattended cancellation cannot both take control", () => {
  for (const stopFirst of [true, false]) fixture("auto", ({ run, state, emit }) => {
    if (stopFirst) expect(claimControl(run, "stopping")).toBe(true);
    emit("hold");
    expect(state.notice).toContain(stopFirst ? "cannot be held" : "Session held");
    expect(claimControl(run, "stopping")).toBe(stopFirst);
    state.messages = [answer]; emit("agent_settled");
    expect(state.shutdowns).toBe(stopFirst ? 1 : 0);
  });
});

test("a held session requires explicit handback of the latest settled branch", () => {
  fixture("hold", ({ state, emit, answer: output }) => {
    emit("session_start");
    const deadline = new Date(1800000090000).toLocaleString();
    expect(state.notice).toContain(deadline);
    state.messages = [answer]; emit("agent_settled");
    expect(state.notice).toContain(deadline);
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
