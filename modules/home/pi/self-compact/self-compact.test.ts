// Run with bun test from this directory. Pi normally supplies typebox.
import { expect, mock, test } from "bun:test";

mock.module("typebox", () => ({
  Type: { Object: Object, Optional: Object, String: Object },
}));
const { default: selfCompact } = await import("./index.ts");

function harness() {
  const handlers: Record<string, Function> = {};
  const sendMessage = mock();
  const compact = mock();
  const ctx = { mode: "tui", isIdle: () => true, compact };
  let tool: any;
  selfCompact({
    registerTool(definition: unknown) { tool = definition; },
    on(name: string, handler: Function) { handlers[name] = handler; },
    sendMessage,
  } as any);

  async function request(instructions?: string) {
    const result = await tool.execute("call", { instructions }, undefined, undefined, ctx);
    return { toolName: tool.name, ...result, isError: false };
  }
  function end(toolResults: unknown[], outcome = "completed") {
    handlers.turn_end({ outcome, toolResults }, ctx);
  }
  return { handlers, ctx, request, end, compact, sendMessage };
}

test("one manual request per completed batch, followed by one hidden continuation", async () => {
  const { request, end, compact, sendMessage, handlers } = harness();
  const result = await request("  preserve goals  ");
  expect(compact).not.toHaveBeenCalled();
  end([result, await request()]);
  expect(compact).toHaveBeenCalledTimes(1);
  const options = compact.mock.calls[0][0];
  expect(options.customInstructions).toBe("preserve goals");
  expect(sendMessage).not.toHaveBeenCalled();
  options.onComplete();
  expect(sendMessage).toHaveBeenCalledTimes(1);
  expect(sendMessage).toHaveBeenCalledWith(
    expect.objectContaining({ display: false }), { triggerTurn: true },
  );
  handlers.agent_start();
  await expect(request()).rejects.toThrow("just attempted");
  end([]);
  await request();
});

test("ignore unrelated, failed and aborted calls", async () => {
  const { request, end, compact, sendMessage } = harness();
  const result = await request();
  end([{ ...result, toolName: "read" }]);
  end([{ ...result, isError: true }]);
  end([result], "aborted");
  expect(compact).not.toHaveBeenCalled();
  expect(sendMessage).not.toHaveBeenCalled();
});

for (const reason of ["active", "agent_start", "session_shutdown", "session_compact_failed"]) {
  test(`no stale continuation after ${reason}`, async () => {
    const { request, end, compact, handlers, ctx, sendMessage } = harness();
    end([await request()]);
    const options = compact.mock.calls[0][0];
    if (reason === "active") ctx.isIdle = () => false;
    else handlers[reason]({ reason: "manual", aborted: true });
    if (reason === "session_compact_failed") options.onError(new Error("cancelled"));
    else options.onComplete();
    expect(sendMessage).not.toHaveBeenCalled();
  });
}

test("ordinary failure informs the agent without retrying", async () => {
  const { request, end, compact, sendMessage } = harness();
  end([await request("  ")]);
  const options = compact.mock.calls[0][0];
  expect(options.customInstructions).toBeUndefined();
  options.onError(new Error("session too small"));
  expect(sendMessage.mock.calls[0][0].content).toContain("session too small");
  expect(compact).toHaveBeenCalledTimes(1);
});

test("one-shot sessions keep running without attempting compaction", async () => {
  const { ctx, request, compact } = harness();
  for (ctx.mode of ["print", "json"]) {
    await expect(request()).rejects.toThrow("persistent");
  }
  expect(compact).not.toHaveBeenCalled();
});
