// Load a Pi extension package the way Pi does, without a model: Pi's own loader
// resolves the manifest, transpiles a TypeScript entry, and imports every
// runtime dependency. A fresh HOME and no NODE_PATH keep the host's own
// node_modules from satisfying anything, so a package that forgot a runtime
// dependency fails here rather than in a session.
//
// Usage: node check-load.mjs <package-dir> <pi-coding-agent-store-path> [tool...]
//
// Any tool names listed after the two paths must be registered by the loaded
// extension; that is the part which distinguishes "imported" from "works".

import { mkdtempSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

function fail(message) {
  console.error(`error: ${message}`);
  process.exit(1);
}

const [packageDir, piDir, ...expectedTools] = process.argv.slice(2);
if (!packageDir || !piDir) fail("expected <package-dir> <pi-coding-agent-store-path>");

const piMonorepo = join(piDir, "lib", "node_modules", "pi-monorepo");
const { discoverAndLoadExtensions } = await import(
  pathToFileURL(join(piMonorepo, "dist", "core", "extensions", "loader.js"))
);
const { createEventBus } = await import(pathToFileURL(join(piMonorepo, "dist", "core", "event-bus.js")));

const manifest = JSON.parse(readFileSync(join(packageDir, "package.json"), "utf8"));
if (!(manifest.pi?.extensions?.length > 0)) fail("package.json declares no pi.extensions");

// The package directory is what a local packages entry points at, so let Pi's
// own discovery read the manifest. Empty cwd/agent dirs keep it to this package.
const workDir = mkdtempSync(join(tmpdir(), "pi-extension-check-"));
const loaded = await discoverAndLoadExtensions([packageDir], workDir, join(workDir, "agent"), createEventBus());

if (loaded.errors.length > 0) fail(`loader errors: ${JSON.stringify(loaded.errors)}`);
if (loaded.extensions.length !== 1) fail(`expected one extension, loaded ${loaded.extensions.length}`);

const registered = new Set();
for (const extension of loaded.extensions) {
  const tools = extension.tools ?? [];
  for (const tool of tools) registered.add(typeof tool === "string" ? tool : tool.name);
}

const missing = expectedTools.filter((tool) => !registered.has(tool));
if (missing.length > 0) {
  fail(`tools not registered: ${missing.join(", ")} (registered: ${[...registered].join(", ") || "none"})`);
}

console.log(
  `loaded ${manifest.name ?? packageDir} from ${packageDir}: 1 extension, ` +
    `${registered.size} tool(s)${expectedTools.length ? `, asserted ${expectedTools.join(", ")}` : ""}`,
);
