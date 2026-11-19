#!/usr/bin/env node

"use strict";

const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");
const packageJson = require("../package.json");
const manifest = require("./manifest.json");

const packageRoot = path.resolve(__dirname, "..");
const versions = Object.fromEntries(
  fs.readFileSync(path.join(packageRoot, "versions.env"), "utf8")
    .split(/\r?\n/)
    .filter((line) => line && !line.startsWith("#"))
    .map((line) => line.split("=", 2)),
);

if (packageJson.version !== manifest.wowVersion) {
  throw new Error(`package version ${packageJson.version} does not match ${manifest.wowVersion}`);
}
for (const [field, expected] of Object.entries({
  wowVersion: versions.WOW_VERSION,
  codexVersion: versions.UPSTREAM_VERSION,
  upstreamTag: versions.UPSTREAM_TAG,
  upstreamCommit: versions.UPSTREAM_COMMIT,
  patchset: versions.PATCHSET_VERSION,
  releaseTag: `v${versions.WOW_VERSION}`,
})) {
  if (manifest[field] !== expected) {
    throw new Error(`manifest ${field} ${manifest[field]} does not match ${expected}`);
  }
}
const patchDigests = ["wow.patch", "guardian.patch", "cyber-prompts.patch"].map((name) => {
  const contents = fs.readFileSync(path.join(packageRoot, "patches", name));
  return crypto.createHash("sha256").update(contents).digest("hex");
});
const patchSha256 = crypto.createHash("sha256")
  .update(`${patchDigests.join("\n")}\n`)
  .digest("hex");
if (manifest.patchSha256 !== patchSha256) {
  throw new Error(`manifest patch SHA-256 ${manifest.patchSha256} does not match ${patchSha256}`);
}
const expectedTargets = [
  "aarch64-apple-darwin",
  "aarch64-pc-windows-msvc",
  "aarch64-unknown-linux-gnu",
  "x86_64-apple-darwin",
  "x86_64-pc-windows-msvc",
  "x86_64-unknown-linux-gnu",
];
for (const target of expectedTargets) {
  const asset = manifest.assets[target];
  if (!asset || !asset.file.startsWith(`wow-runtime-${target}.`)) {
    throw new Error(`missing or invalid manifest entry for ${target}`);
  }
  if (process.env.WOW_REQUIRE_RELEASE_HASHES === "1" && !/^[a-f0-9]{64}$/.test(asset.sha256 || "")) {
    throw new Error(`missing release SHA-256 for ${target}`);
  }
}
for (const relative of ["postinstall.js", "bin/wow.js", "manifest.json", "finalize-manifest.js"]) {
  if (!fs.existsSync(path.join(__dirname, relative))) {
    throw new Error(`missing npm package file: npm/${relative}`);
  }
}
for (const relative of ["profiles/wow.config.toml", "prompts/system.md"]) {
  if (!fs.existsSync(path.join(__dirname, "..", relative))) {
    throw new Error(`missing package default: ${relative}`);
  }
}
console.log(`validated ${packageJson.name}@${packageJson.version} for ${expectedTargets.length} targets`);
