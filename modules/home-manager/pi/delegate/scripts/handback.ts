import { renameSync, writeFileSync } from "node:fs";
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import { claimControl, isHeld } from "../lifecycle.ts";

export default function handback(pi: ExtensionAPI): void {
  const run = process.env.PI_DELEGATE_RUN;
  if (!run) return;
  const held = () => process.env.PI_DELEGATE_MODE === "hold" || isHeld(run);
  const budget = process.env.PI_DELEGATE_BUDGET!;
  const units: Record<string, number> = { m: 60, h: 3600, d: 86400 };
  const seconds = parseFloat(budget) * (units[budget.slice(-1)] ?? 1);
  const deadline = new Date((Number(process.env.PI_DELEGATE_START) + seconds) * 1000);
  const limit = Number.isFinite(deadline.getTime()) ? `Deadline: ${deadline.toLocaleString()}.` : `Limit: ${budget} from launch.`;
  const holdNotice = `Session held. Use /handback to return the answer. ${limit}`;
  let ready: { leaf: string; text: string } | undefined;

  function finish(ctx: ExtensionContext) {
    if (!ready || !ctx.isIdle() || ctx.hasPendingMessages() || ready.leaf !== ctx.sessionManager.getLeafId()) {
      ctx.ui.notify("Wait for a completed answer on this branch before handing back.", "warning");
      return;
    }
    writeFileSync(`${run}/answer.pending.tmp`, `${ready.text}\n`, { mode: 0o600 });
    renameSync(`${run}/answer.pending.tmp`, `${run}/answer.pending`);
    ctx.shutdown();
  }

  pi.on("session_start", (_event, ctx) => {
    ctx.ui.notify(held() ? holdNotice : "This delegate exits after answering. Use /hold to keep it open.", "info");
  });
  pi.registerCommand("hold", {
    description: "Wait for /handback within the run’s time limit",
    handler: async (_args, ctx) => {
      if (claimControl(run, "held")) ctx.ui.notify(holdNotice, "info");
      else ctx.ui.notify("The lead is stopping this delegate; it cannot be held.", "warning");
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
    if (held()) {
      ctx.ui.notify(`${ready ? "Answer ready. Continue here or /handback." : "No completed answer. Retry or /quit."} ${limit}`, ready ? "info" : "warning");
    } else if (ready) {
      finish(ctx);
    } else {
      ctx.shutdown();
    }
  });
}
