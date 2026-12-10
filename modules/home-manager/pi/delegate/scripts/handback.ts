import { renameSync, writeFileSync } from "node:fs";
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";

export default function handback(pi: ExtensionAPI): void {
  const run = process.env.PI_DELEGATE_RUN;
  if (!run) return;
  let held = process.env.PI_DELEGATE_MODE === "hold";
  let ready: { leaf: string; text: string } | undefined;

  function finish(ctx: ExtensionContext) {
    if (!ready || !ctx.isIdle() || ctx.hasPendingMessages() || ready.leaf !== ctx.sessionManager.getLeafId()) {
      ctx.ui.notify("Wait for a completed answer on this branch before handing back.", "warning");
      return;
    }
    // Only the wrapper publishes answer.md, after Pi and timeout exit cleanly.
    writeFileSync(`${run}/answer.pending.tmp`, `${ready.text}\n`, { mode: 0o600 });
    renameSync(`${run}/answer.pending.tmp`, `${run}/answer.pending`);
    ctx.shutdown();
  }

  pi.on("session_start", (_event, ctx) => {
    ctx.ui.notify(held ? "Session held. Use /handback when finished." : "This delegate exits after answering. Use /hold to keep it open.", "info");
  });
  pi.registerCommand("hold", {
    description: "Keep this delegate open until /handback",
    handler: async (_args, ctx) => {
      held = true;
      ctx.ui.notify("Session held. Use /handback when finished.", "info");
    },
  });
  pi.registerCommand("handback", {
    description: "Return this branch’s settled answer to the lead and exit",
    handler: async (_args, ctx) => finish(ctx),
  });
  pi.on("before_agent_start", () => { ready = undefined; });
  pi.on("agent_settled", (event, ctx) => {
    ready = undefined;
    const leaf = ctx.sessionManager.getLeafId();
    const message = ctx.sessionManager.buildSessionProjection().messages.at(-1);
    if (!event.aborted && leaf && message?.role === "assistant" && message.stopReason === "stop"
      && !message.content.some(block => block.type === "toolCall")) {
      const text = message.content.flatMap(block => block.type === "text" ? [block.text] : []).join("\n").trim();
      if (text) ready = { leaf, text };
    }
    if (held) {
      ctx.ui.notify(ready ? "Answer ready. Continue here or /handback." : "No completed answer. Retry or /quit.", ready ? "info" : "warning");
    } else if (ready) {
      finish(ctx);
    } else {
      ctx.shutdown(); // No pending answer: the wrapper reports failure, not a stale success.
    }
  });
}
