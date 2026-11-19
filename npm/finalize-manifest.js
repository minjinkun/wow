#!/usr/bin/env node

"use strict";

const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");

const releaseDir = path.resolve(process.argv[2] || "release");
const packageRoot = path.resolve(__dirname, "..");
const manifestPath = path.resolve(__dirname, "manifest.json");
const manifest = require(manifestPath);

for (const [target, asset] of Object.entries(manifest.assets)) {
  const checksumPath = path.join(releaseDir, `${asset.file}.sha256`);
  if (!fs.existsSync(checksumPath)) {
    throw new Error(`missing checksum for ${target}: ${checksumPath}`);
  }
  const checksum = fs.readFileSync(checksumPath, "utf8").trim().split(/\s+/)[0].toLowerCase();
  if (!/^[a-f0-9]{64}$/.test(checksum)) {
    throw new Error(`invalid checksum for ${target}: ${checksum}`);
  }
  asset.sha256 = checksum;
}

const patchDigests = ["wow.patch", "guardian.patch", "cyber-prompts.patch"].map((name) => {
  const contents = fs.readFileSync(path.join(packageRoot, "patches", name));
  return crypto.createHash("sha256").update(contents).digest("hex");
});
manifest.patchSha256 = crypto.createHash("sha256")
  .update(`${patchDigests.join("\n")}\n`)
  .digest("hex");

fs.writeFileSync(manifestPath, `${JSON.stringify(manifest, null, 2)}\n`);
console.log(`finalized ${manifestPath} with ${Object.keys(manifest.assets).length} release hashes`);
