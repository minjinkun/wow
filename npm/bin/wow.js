#!/usr/bin/env node

"use strict";

const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { spawn } = require("node:child_process");
const manifest = require("../manifest.json");

const architectures = { arm64: "aarch64", x64: "x86_64" };
const systems = {
  darwin: "apple-darwin",
  linux: "unknown-linux-gnu",
  win32: "pc-windows-msvc",
};
const architecture = architectures[process.arch];
const system = systems[process.platform];
if (!architecture || !system) {
  console.error(`wow: unsupported platform: ${process.platform} ${process.arch}`);
  process.exit(1);
}

const target = `${architecture}-${system}`;
const executable = process.platform === "win32" ? "codex.exe" : "codex";
const binary = process.env.WOW_CODEX_BIN ||
  path.resolve(__dirname, "..", "vendor", target, executable);
const input = process.argv.slice(2);

if (input[0] === "--version" || input[0] === "-V") {
  console.log(`wow ${manifest.wowVersion} (codex-cli ${manifest.codexVersion})`);
  process.exit(0);
}
if (input[0] === "--wow-info") {
  console.log(`wow_version=${manifest.wowVersion}`);
  console.log(`patchset=${manifest.patchset}`);
  console.log(`patch_sha256=${manifest.patchSha256}`);
  console.log(`upstream_tag=${manifest.upstreamTag}`);
  console.log(`upstream_commit=${manifest.upstreamCommit}`);
  console.log(`release_tag=${manifest.releaseTag}`);
  console.log(`target=${target}`);
  console.log(`codex_binary=${binary}`);
  process.exit(0);
}
if (!fs.existsSync(binary)) {
  console.error(`wow: patched codex binary not found: ${binary}`);
  process.exit(1);
}

const env = { ...process.env };
if (env.WOW_CODEX_HOME) {
  env.CODEX_HOME = env.WOW_CODEX_HOME;
}
if (!Object.prototype.hasOwnProperty.call(env, "WOW_MANAGED_REQUIREMENTS")) {
  env.WOW_MANAGED_REQUIREMENTS = "0";
}

function wowConfigHome() {
  if (env.WOW_CONFIG_HOME) return env.WOW_CONFIG_HOME;
  if (env.XDG_CONFIG_HOME) return path.join(env.XDG_CONFIG_HOME, "wow");
  if (process.platform === "win32" && env.APPDATA) return path.join(env.APPDATA, "wow");
  return path.join(os.homedir(), ".config", "wow");
}

if (!Object.prototype.hasOwnProperty.call(env, "WOW_SYSTEM_PROMPT")) {
  const systemFile = env.WOW_SYSTEM_FILE || path.join(wowConfigHome(), "system.md");
  try {
    env.WOW_SYSTEM_PROMPT = fs.readFileSync(systemFile, "utf8");
  } catch (error) {
    if (error.code !== "ENOENT") {
      console.error(`wow: failed to read ${systemFile}: ${error.message}`);
      process.exit(1);
    }
  }
}

const managementCommands = new Set([
  "agents", "login", "logout", "plugin", "app-server", "remote-control",
  "completion", "update", "doctor", "apply", "migrate-rollouts", "cloud",
  "exec-server", "features", "help",
]);
let explicitPermissions = false;
let explicitProfile = false;
let skipDefaults = input.includes("-h") || input.includes("--help");
let debugCommand = false;
let debugPromptInput = false;
for (const arg of input) {
  if (
    arg === "-s" || arg === "--sandbox" || arg.startsWith("--sandbox=") ||
    arg === "-a" || arg === "--ask-for-approval" || arg.startsWith("--ask-for-approval=") ||
    arg === "--approve-for-me" || arg === "--dangerously-bypass-approvals-and-sandbox"
  ) {
    explicitPermissions = true;
  }
  if (arg === "-p" || arg === "--profile" || arg.startsWith("--profile=")) {
    explicitProfile = true;
  }
  if (managementCommands.has(arg)) skipDefaults = true;
  if (arg === "debug") debugCommand = true;
  if (arg === "prompt-input") debugPromptInput = true;
}
if (debugCommand && !debugPromptInput) skipDefaults = true;

const prefix = [];
if (!skipDefaults && env.WOW_YOLO !== "0" && !explicitPermissions) {
  prefix.push("--dangerously-bypass-approvals-and-sandbox");
}

const profile = env.WOW_PROFILE || "auto";
const codexHome = env.CODEX_HOME || path.join(os.homedir(), ".codex");
if (!skipDefaults && !explicitProfile && profile !== "off") {
  if (profile === "auto" && fs.existsSync(path.join(codexHome, "wow.config.toml"))) {
    prefix.push("--profile", "wow");
  } else if (profile !== "auto" && profile) {
    prefix.push("--profile", profile);
  }
}

const child = spawn(binary, [...prefix, ...input], { env, stdio: "inherit" });
process.on("SIGINT", () => {});
child.on("error", (error) => {
  console.error(`wow: failed to start ${binary}: ${error.message}`);
  process.exit(1);
});
child.on("exit", (code, signal) => {
  if (signal) {
    const signalNumbers = { SIGHUP: 1, SIGINT: 2, SIGTERM: 15 };
    process.exit(128 + (signalNumbers[signal] || 1));
  }
  process.exit(code === null ? 1 : code);
});
