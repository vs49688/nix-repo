import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";

export default function selfCompact(pi: ExtensionAPI) {
  let generation = 0;
  let justResumed = false;

  // A new run or session owns its own continuation. In particular, a prompt
  // queued in the TUI during compaction may already have started a run.
  pi.on("agent_start", () => { generation++; });
  pi.on("session_shutdown", () => { generation++; });
  pi.on("session_compact_failed", (event) => {
    if (event.reason === "manual" && event.aborted) generation++;
  });

  pi.registerTool({
    name: "compact_context",
    label: "Compact Context",
    description:
      "Request manual /compact and resume unfinished work. Check context_usage first. " +
      "Call alone at a task boundary. Do not repeat immediately after compaction.",
    promptSnippet: "Compact the current session and resume unfinished work",
    parameters: Type.Object({
      instructions: Type.Optional(Type.String({ description: "Optional focus for /compact" })),
    }),
    async execute(_id, { instructions }, _signal, _onUpdate, ctx) {
      // One-shot hosts dispose the session when the interrupted prompt returns.
      if (ctx.mode === "print" || ctx.mode === "json") {
        throw new Error("Self-compaction needs a persistent Pi session. Continue without compacting.");
      }
      if (justResumed) {
        throw new Error("Compaction was just attempted. Continue the task before requesting it again.");
      }
      return {
        content: [{ type: "text", text: "Compaction requested for the end of this turn." }],
        details: { instructions: instructions?.trim() || undefined },
      };
    },
  });

  // Wait for the entire tool batch to be recorded. AgentSession.compact()
  // aborts the run and waits for idle, so never await it from inside the run.
  pi.on("turn_end", (event, ctx) => {
    justResumed = false;
    if (event.outcome !== "completed" || ctx.signal?.aborted) return;
    const request = event.toolResults.find((r) => r.toolName === "compact_context" && !r.isError);
    if (!request) return;

    const run = generation;
    function resume(content: string) {
      if (generation !== run || !ctx.isIdle()) return;
      justResumed = true;
      pi.sendMessage(
        { customType: "self-compact", content, display: false },
        { triggerTurn: true },
      );
    }

    ctx.compact({
      customInstructions: (request.details as { instructions?: string })?.instructions,
      onComplete: () => resume("Compaction complete. Resume unfinished work, respecting any new user instructions."),
      onError: (error) => resume(`Compaction failed: ${error.message}. Continue without retrying compaction.`),
    });
  });
}
