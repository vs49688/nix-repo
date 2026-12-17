// Tests for ./index.ts.
//
// Run with:  bun test   (from this directory)
//
// The loader treats every `extensions/*.ts` file as an extension, and only
// `extensions/*/index.ts` inside a directory, so this file sits next to the
// extension without being loaded as one.
//
// Pi injects `typebox` (and the @earendil-works/* modules) into extensions via
// its own alias map, so a standalone test has no node_modules to resolve them
// from. Only `Type.Object` is used, so stub just that.
import { describe, expect, mock, test } from "bun:test";

mock.module("typebox", () => ({
  Type: { Object: (properties: Record<string, unknown>) => ({ type: "object", properties }) },
}));

const { default: contextGauge } = await import("./index.ts");

// ─── harness ──────────────────────────────────────────────────────────────
type Usage = { tokens: number | null; contextWindow: number; percent?: number | null };
type Sent = { message: any; options: any };

/** A reading shaped like Pi's ContextUsage, with a consistent percent. */
function usage(tokens: number, contextWindow: number): Usage {
  return { tokens, contextWindow, percent: (tokens / contextWindow) * 100 };
}

function harness(initial?: Usage) {
  let current = initial;
  const events = new Map<string, (event: any, ctx: any) => unknown>();
  const sent: Sent[] = [];
  const pi: any = {
    on: (type: string, handler: (event: any, ctx: any) => unknown) => events.set(type, handler),
    registerTool: (tool: any) => { pi.tool = tool; },
    registerCommand: (name: string, options: any) => { pi.command = { name, ...options }; },
    sendMessage: (message: any, options: any) => sent.push({ message, options }),
  };
  contextGauge(pi);

  const notified: Array<{ message: string; type?: string }> = [];
  const ctx: any = {
    getContextUsage: () => current,
    model: { contextWindow: 1_000_000 },
    ui: { notify: (message: string, type?: string) => notified.push({ message, type }) },
  };

  return {
    pi, events, sent, notified, ctx,
    setUsage: (next?: Usage) => { current = next; },
    start: () => events.get("session_start")!({ type: "session_start", reason: "startup" }, ctx),
    turn: () => events.get("turn_end")!({ type: "turn_end" }, ctx),
    run: () => pi.tool.execute("call-1", {}, undefined, undefined, ctx),
  };
}

// ══════════════════════════════════════════════════════════════════════════
describe("context_usage tool", () => {
  test("reports tokens, window and percentage", async () => {
    const h = harness(usage(38173, 1_000_000));
    const result = await h.run();
    expect(result.content[0].text).toBe("3.8% used — 38,173 / 1,000,000 tokens");
    expect(result.details).toEqual({ tokens: 38173, window: 1_000_000, pct: 3.8173 });
  });

  test("uses the SDK's `percent` field", async () => {
    const h = harness({ tokens: 100, contextWindow: 1000, percent: 42 });
    const result = await h.run();
    expect(result.content[0].text).toBe("42.0% used — 100 / 1,000 tokens");
    expect(result.details.pct).toBe(42);
  });

  test("ignores a stray `percentage` field (regression: field was renamed)", async () => {
    const h = harness({ tokens: 100, contextWindow: 1000, percentage: 42 } as unknown as Usage);
    const result = await h.run();
    expect(result.content[0].text).toBe("10.0% used — 100 / 1,000 tokens");
  });

  test("computes the percentage when `percent` is null", async () => {
    const h = harness({ tokens: 250, contextWindow: 1000, percent: null });
    const result = await h.run();
    expect(result.content[0].text).toBe("25.0% used — 250 / 1,000 tokens");
  });

  test("handles zero tokens", async () => {
    const h = harness(usage(0, 1000));
    const result = await h.run();
    expect(result.content[0].text).toBe("0.0% used — 0 / 1,000 tokens");
  });

  test("says the size is unknown right after a compaction (tokens null)", async () => {
    const h = harness({ tokens: null, contextWindow: 1_000_000, percent: null });
    const result = await h.run();
    expect(result.content[0].text).toContain("right after a compaction");
  });

  test("says usage is unavailable when there is no reading at all", async () => {
    const h = harness(undefined);
    const result = await h.run();
    expect(result.content[0].text).toContain("no model is active");
  });
});

// ══════════════════════════════════════════════════════════════════════════
describe("/context command", () => {
  test("dumps the formatted reading plus the raw object", async () => {
    const h = harness({ tokens: 12345, contextWindow: 100000, percent: 12.345 });
    expect(h.pi.command.name).toBe("context");

    await h.pi.command.handler("", h.ctx);

    expect(h.notified).toHaveLength(1);
    expect(h.notified[0].type).toBe("info");
    expect(h.notified[0].message).toContain("12.3% used — 12,345 / 100,000 tokens");
    expect(h.notified[0].message).toContain('"percent":12.345');
  });
});

// ══════════════════════════════════════════════════════════════════════════
describe("per-turn readings", () => {
  test("are off unless the command turns them on", async () => {
    const h = harness(usage(100, 1000));
    await h.start();
    h.setUsage(usage(950, 1000));
    await h.turn();
    expect(h.sent).toHaveLength(0);
  });

  test("report usage once it has moved by the floor", async () => {
    const h = harness(usage(100, 1000));
    await h.start();
    await h.pi.command.handler("on", h.ctx);

    h.setUsage(usage(102, 1000)); // 10.2%: +0.2 points, below the floor
    await h.turn();
    expect(h.sent).toHaveLength(0);

    h.setUsage(usage(108, 1000)); // 10.8%: +0.8 points from the last report
    // Δ is measured from the last message (100 tokens), not the skipped turn.
    await h.turn();
    expect(h.sent).toHaveLength(1);
    expect(h.sent[0].message.content).toBe(
      "[context-gauge] 10.8% used, 892 tokens left (Δ +8 tokens). " +
        "This is the authoritative measurement; it supersedes any estimate you have formed.",
    );
    expect(h.sent[0].options).toEqual({ triggerTurn: false });
  });

  test("reports usage across former thresholds", async () => {
    const h = harness(usage(100, 1000));
    await h.start();
    await h.pi.command.handler("on", h.ctx);
    h.setUsage(usage(550, 1000));
    await h.turn();

    expect(h.sent).toHaveLength(1);
    expect(h.sent[0].message.content).toContain("55.0% used");
    expect(h.sent[0].message.content).not.toContain("Context waypoint");
  });

  test("high usage reports a normal reading without a wrap-up hint", async () => {
    const h = harness(usage(100, 1000));
    await h.start();
    await h.pi.command.handler("on", h.ctx);
    h.setUsage(usage(850, 1000));
    await h.turn();

    expect(h.sent).toHaveLength(1);
    expect(h.sent[0].message.content).toContain("85.0% used");
    expect(h.sent[0].message.content).not.toContain("Context waypoint");
    expect(h.sent[0].message.content).not.toContain("Consider compacting");
  });

  test("say so when the baseline was reset by a window change", async () => {
    const h = harness(usage(100, 1000));
    await h.start();
    await h.pi.command.handler("on", h.ctx);
    h.setUsage({ tokens: 500, contextWindow: 2000, percent: 25 });
    await h.turn();
    expect(h.sent).toHaveLength(1);
    expect(h.sent[0].message.content).toContain("(baseline reset)");
  });

  test("`off` stops them again", async () => {
    const h = harness(usage(100, 1000));
    await h.start();
    await h.pi.command.handler("on", h.ctx);
    await h.pi.command.handler("off", h.ctx);
    h.setUsage(usage(950, 1000));
    await h.turn();
    expect(h.sent).toHaveLength(0);
  });
});

describe("reading availability", () => {
  test("off silences lost readings and leaves manual access available", async () => {
    const h = harness(usage(100, 1000));
    await h.start();
    await h.pi.command.handler("on", h.ctx);
    await h.pi.command.handler("off", h.ctx);
    h.setUsage(undefined);
    await h.turn();
    expect(h.sent).toHaveLength(0);
    expect((await h.run()).content[0].text).toContain("no model is active");
    h.setUsage(usage(950, 1000));
    await h.pi.command.handler("", h.ctx);
    expect(h.notified.at(-1)!.message).toContain("95.0% used");
  });

  test("on reports loss once and resumes when the reading returns", async () => {
    const h = harness(usage(100, 1000));
    await h.start();
    await h.pi.command.handler("on", h.ctx);
    h.setUsage(undefined);
    await h.turn();
    await h.turn();
    expect(h.sent).toHaveLength(1);
    expect(h.sent[0].message.content).toContain("treat usage as unknown");
    expect(h.sent[0].options).toEqual({ triggerTurn: false });
    h.setUsage(usage(100, 1000));
    await h.turn();
    expect(h.sent).toHaveLength(2);
    expect(h.sent[1].message.content).toContain("10.0% used");
  });
});
