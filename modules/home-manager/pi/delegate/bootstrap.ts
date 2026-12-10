import { clampThinkingLevel, StringEnum } from "@earendil-works/pi-ai";
import { Type } from "typebox";
import { baseTools, createDelegateTool } from "@delegateSource@/index.ts";

const optional = Type.Optional;
const action = StringEnum(["start", "check", "cancel", "release"]);
const parameters = Type.Object({
  action, task: optional(Type.String({ description: "Handoff for start; no transcript is copied." })),
  id: optional(Type.String()), waitMs: optional(Type.Integer({ minimum: 0, maximum: 30000 })),
  preset: optional(StringEnum(["scout", "planner", "worker"])), model: optional(Type.String({ description: "Exact provider/model" })),
  thinking: optional(StringEnum(["off", "minimal", "low", "medium", "high", "xhigh", "max"])),
  transport: optional(StringEnum(["auto", "detached", "supervised", "hold"])), rexSession: optional(Type.String()),
  worktree: optional(Type.String()), budget: optional(Type.String({ description: "Positive GNU timeout duration (default 300s)" })),
  tools: optional(Type.Array(StringEnum(baseTools), { minItems: 1 })),
  resources: optional(Type.Object({ skill: optional(Type.String({ description: "Installed skill name" })),
    codemode: optional(Type.Boolean()), web: optional(Type.Boolean()) }, { additionalProperties: false })),
}, { additionalProperties: false });
const handle = Type.Object({ id: Type.String(), state: Type.String(), answer: optional(Type.String()),
  command: optional(Type.String()), resultPath: optional(Type.String()) }, { additionalProperties: true });

export default function (pi) {
  pi.registerTool({ ...createDelegateTool(pi, { runner: "@runner@", timeoutBin: "@timeout@", clampThinkingLevel }), parameters,
    outputSchema: Type.Object({ action, ok: Type.Boolean(), message: Type.String(), run: optional(handle),
      runs: optional(Type.Array(handle)), started: optional(Type.Boolean()), cancelled: optional(Type.Boolean()), released: optional(Type.Boolean()) }, { additionalProperties: true }) });
}
