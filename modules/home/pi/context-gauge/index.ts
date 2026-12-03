// ~/.pi/agent/extensions/context-gauge/index.ts
//
// Surfaces Pi's internal context accounting to the agent.
//  - context_usage tool: on-demand
//  - band messages: passive, fired once per band crossing
//  - /context command: human-visible, also dumps the raw reading
//  - /context on|off: per-turn readings for this session only

import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";

// ─── knobs ────────────────────────────────────────────────────────────────
// Override the bands with `--context-gauge-bands=50,60,70,80,90`.
const DEFAULT_BANDS = [50, 60, 70, 80, 90];
const BANDS_FLAG = "context-gauge-bands";
// Bands at or above this get a "wrap up" hint appended to the waypoint.
const HINT_FROM_BAND = 80;
// Per-turn mode stays quiet until usage has moved this far, so a long session
// gets one line every few turns rather than one per turn.
const PER_TURN_FLOOR = 0.5;
// ──────────────────────────────────────────────────────────────────────────

type Reading = { tokens: number; window: number; pct: number };
type Delta = { tokens: number; pct: number };

function read(ctx: ExtensionContext): Reading | undefined {
  const raw = ctx.getContextUsage();
  // `tokens` is null right after a compaction, before the next LLM response.
  if (!raw || typeof raw.tokens !== "number") return undefined;

  const { tokens, contextWindow, percent } = raw;
  const pct = percent ?? (tokens / contextWindow) * 100;

  return { tokens, window: contextWindow, pct };
}

function format(r: Reading): string {
  return (
    `${r.pct.toFixed(1)}% used — ` +
    `${r.tokens.toLocaleString()} / ${r.window.toLocaleString()} tokens`
  );
}

function remaining(r: Reading): string {
  return `${Math.max(0, r.window - r.tokens).toLocaleString()} tokens left`;
}

/**
 * A delta is only meaningful between readings of the same window that did not
 * go backwards: a window change (model switch, /reload) and a drop in usage
 * (compaction, branch switch) both reset the baseline rather than report a
 * negative movement that means nothing.
 */
function deltaFor(previous: Reading | undefined, current: Reading): Delta | undefined {
  if (!previous || previous.window !== current.window) return undefined;
  if (current.tokens < previous.tokens) return undefined;
  return { tokens: current.tokens - previous.tokens, pct: current.pct - previous.pct };
}

function deltaSuffix(previous: Reading | undefined, delta: Delta | undefined): string {
  if (!previous) return "";
  if (!delta) return " (baseline reset)";
  return ` (Δ +${delta.tokens.toLocaleString()} tokens)`;
}

/** read() comes back empty for two different reasons; say which. */
function unavailableText(ctx: ExtensionContext): string {
  return ctx.getContextUsage()
    ? "Context size is unknown right after a compaction — it should be available " +
        "again after the next model response."
    : "Context usage is unavailable — no model is active, or its context window is " +
        "unknown.";
}

/**
 * Emitted passively when a reading stops being available. Saying nothing would
 * make "no measurement" indistinguishable from "nothing changed", which is how
 * an estimate gets mistaken for a measurement.
 */
const LOST_TEXT =
  "[context-gauge] Context reading unavailable — treat usage as unknown rather " +
  "than estimating; it returns after the next model response.";

function parseBands(value: unknown): number[] {
  if (typeof value !== "string") return DEFAULT_BANDS;
  const parsed = value
    .split(",")
    .map((part) => Number(part.trim()))
    .filter((n) => Number.isFinite(n) && n > 0 && n <= 100);
  return parsed.length > 0 ? [...new Set(parsed)].sort((a, b) => a - b) : DEFAULT_BANDS;
}

function bandFor(pct: number, bands: readonly number[]): number | undefined {
  return [...bands].reverse().find((b) => pct >= b);
}

function waypointText(
  r: Reading,
  band: number,
  previous: Reading | undefined,
  delta: Delta | undefined,
): string {
  const left = `${Math.max(0, 100 - r.pct).toFixed(0)}% left`;
  const hint =
    band >= HINT_FROM_BAND ? " Consider compacting or handing off to a new session." : "";
  return (
    `[context-gauge] Context waypoint: ${format(r)} (${left})` +
    `${deltaSuffix(previous, delta)}.${hint}`
  );
}

function readingText(
  r: Reading,
  previous: Reading | undefined,
  delta: Delta | undefined,
): string {
  return (
    `[context-gauge] ${r.pct.toFixed(1)}% used, ${remaining(r)}${deltaSuffix(previous, delta)}. ` +
    // Experiment: does naming the reading authoritative change whether the agent
    // reasons from it or from its own estimate? Nothing else about this message,
    // its frequency or the waypoint text is part of the change.
    "This is the authoritative measurement; it supersedes any estimate you have formed."
  );
}

export default function (pi: ExtensionAPI) {
  let lastBand: number | undefined;
  let lastReading: Reading | undefined;
  // Delta baseline: the last reading a message reported, not the last turn. A
  // per-turn line that appears every few turns should say how much moved since
  // the previous message, or the number understates the gap it is showing.
  let lastEmitted: Reading | undefined;
  let lastPerTurnPct: number | undefined;
  let perTurn = false;

  pi.registerFlag(BANDS_FLAG, {
    description: "Comma-separated context-usage percentages that emit a waypoint",
    type: "string",
    default: DEFAULT_BANDS.join(","),
  });

  // CLI flag values are applied only after extensions finish loading, so read
  // the flag at session start (which also fires on /reload) rather than here.
  let bands = DEFAULT_BANDS;

  // Seed rather than fire on load: a resumed session should not announce a
  // band it crossed before you got here.
  pi.on("session_start", async (_event, ctx) => {
    bands = parseBands(pi.getFlag(BANDS_FLAG));
    const r = read(ctx);
    lastBand = r ? bandFor(r.pct, bands) : undefined;
    lastReading = r;
    lastEmitted = r;
    lastPerTurnPct = r?.pct;
  });

  pi.registerTool({
    name: "context_usage",
    label: "Context Usage",
    description:
      "Report how much of the model's context window is currently used: tokens " +
      "consumed, the window size, and the percentage. Worth calling before " +
      "starting work that will consume a lot of context.",
    promptSnippet: "Report current context window usage (tokens and percentage)",
    parameters: Type.Object({}),
    async execute(_toolCallId, _params, _signal, _onUpdate, ctx) {
      const r = read(ctx);
      if (!r) {
        return {
          content: [{ type: "text", text: unavailableText(ctx) }],
          details: {},
        };
      }
      return {
        content: [{ type: "text", text: format(r) }],
        details: { ...r },
      };
    },
  });

  pi.on("turn_end", async (_event, ctx) => {
    const r = read(ctx);

    if (!r) {
      // Report the loss once, then stay quiet until a reading returns.
      if (lastReading) {
        lastReading = undefined;
        lastBand = undefined;
        lastPerTurnPct = undefined;
        pi.sendMessage(
          {
            customType: "context-gauge",
            content: LOST_TEXT,
            display: true,
            details: {},
          },
          { triggerTurn: false },
        );
      }
      return;
    }

    const previous = lastEmitted;
    const delta = deltaFor(previous, r);
    lastReading = r;

    const band = bandFor(r.pct, bands);
    const previousBand = lastBand;
    lastBand = band;

    // Fire only on an upward crossing. Falling back below the lowest band
    // resets silently, so a second crossing (after a compaction or branch
    // switch) still reports. A jump over several bands reports the highest.
    const crossed = band !== undefined && (previousBand === undefined || band > previousBand);

    // In per-turn mode the running line has usually said the same thing moments
    // earlier -- turn_end fires per assistant message, not per user turn -- so a
    // waypoint is only worth its own message when it carries the wrap-up hint.
    const waypoint = crossed && (!perTurn || band >= HINT_FROM_BAND);

    if (waypoint) {
      lastEmitted = r;
      lastPerTurnPct = r.pct;
      pi.sendMessage(
        {
          customType: "context-gauge",
          content: waypointText(r, band, previous, delta),
          display: true,
          details: { band, ...r },
        },
        // triggerTurn: false routes this through Pi's passive custom-message
        // path: it is appended at the turn boundary (never between a tool call
        // and its result) and can never start a turn of its own.
        { triggerTurn: false },
      );
      return;
    }

    if (!perTurn) return;
    if (lastPerTurnPct !== undefined && r.pct - lastPerTurnPct < PER_TURN_FLOOR) return;

    lastEmitted = r;
    lastPerTurnPct = r.pct;
    pi.sendMessage(
      {
        customType: "context-gauge",
        content: readingText(r, previous, delta),
        display: true,
        details: { ...r },
      },
      { triggerTurn: false },
    );
  });

  // Doubles as the probe for the raw shape of getContextUsage().
  pi.registerCommand("context", {
    description:
      "Show current context usage and the raw reading; `on`/`off` toggles a " +
      "per-turn reading for this session",
    handler: async (args, ctx) => {
      const arg = (args ?? "").trim().toLowerCase();

      if (arg === "on" || arg === "off") {
        perTurn = arg === "on";
        lastPerTurnPct = read(ctx)?.pct;
        ctx.ui.notify(`Per-turn context readings ${perTurn ? "on" : "off"}.`, "info");
        return;
      }

      if (arg !== "") {
        ctx.ui.notify("Usage: /context [on|off]", "info");
        return;
      }

      const r = read(ctx);
      const raw = ctx.getContextUsage();
      ctx.ui.notify(
        `${r ? format(r) : "unavailable"}${perTurn ? " (per-turn readings on)" : ""}\n\n` +
          `raw: ${JSON.stringify(raw)}`,
        "info",
      );
    },
  });
}
