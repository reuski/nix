import { appendFileSync } from "node:fs";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

export default function progress(pi: ExtensionAPI): void {
  const show = (line: string) => {
    try {
      appendFileSync("/dev/tty", line + "\n");
    } catch {
      // Progress is best effort; never change the worker's result.
    }
  };
  pi.on("turn_start", ({ turnIndex }) => show(`Turn ${turnIndex + 1}`));
  pi.on("tool_execution_start", ({ toolName }) => show(`  Tool: ${toolName.replace(/[^\w.-]/g, "?")}`));
}
