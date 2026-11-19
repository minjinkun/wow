#!/usr/bin/env node

"use strict";

const crypto = require("node:crypto");
const fs = require("node:fs");
const https = require("node:https");
const os = require("node:os");
const path = require("node:path");
const { spawnSync } = require("node:child_process");
const manifest = require("./manifest.json");

const MAX_REDIRECTS = 10;

function targetTriple() {
  const architectures = { arm64: "aarch64", x64: "x86_64" };
  const systems = {
    darwin: "apple-darwin",
    linux: "unknown-linux-gnu",
    win32: "pc-windows-msvc",
  };
  const architecture = architectures[process.arch];
  const system = systems[process.platform];
  return architecture && system ? `${architecture}-${system}` : null;
}

function download(url, destination, redirects = 0) {
  return new Promise((resolve, reject) => {
    if (redirects > MAX_REDIRECTS) {
      reject(new Error(`too many redirects while downloading ${url}`));
      return;
    }
    const request = https.get(url, {
      headers: {
        Accept: "application/octet-stream",
        "User-Agent": `wow-codex-npm/${require("../package.json").version}`,
      },
    }, (response) => {
      const location = response.headers.location;
      if (response.statusCode >= 300 && response.statusCode < 400 && location) {
        response.resume();
        download(new URL(location, url).toString(), destination, redirects + 1)
          .then(resolve, reject);
        return;
      }
      if (response.statusCode !== 200) {
        response.resume();
        reject(new Error(`download failed with HTTP ${response.statusCode}: ${url}`));
        return;
      }
      const output = fs.createWriteStream(destination, { mode: 0o600 });
      response.pipe(output);
      output.on("finish", () => output.close(resolve));
      output.on("error", reject);
    });
    request.on("error", reject);
  });
}

function sha256(file) {
  const hash = crypto.createHash("sha256");
  hash.update(fs.readFileSync(file));
  return hash.digest("hex");
}

function run(command, args) {
  const result = spawnSync(command, args, { encoding: "utf8", stdio: "pipe" });
  if (result.error) throw result.error;
  if (result.status !== 0) {
    const details = [result.stdout, result.stderr].filter(Boolean).join("\n").trim();
    throw new Error(`${command} failed${details ? `:\n${details}` : ""}`);
  }
  return `${result.stdout || ""}${result.stderr || ""}`.trim();
}

function extract(archive, destination) {
  fs.mkdirSync(destination, { recursive: true });
  if (process.platform === "win32") {
    run("powershell.exe", [
      "-NoLogo", "-NoProfile", "-NonInteractive", "-Command",
      "Expand-Archive -LiteralPath $args[0] -DestinationPath $args[1] -Force",
      archive, destination,
    ]);
  } else {
    run("tar", ["-xzf", archive, "-C", destination]);
  }
}

function installDefaults(packageRoot) {
  const codexHome = process.env.WOW_CODEX_HOME || process.env.CODEX_HOME ||
    path.join(os.homedir(), ".codex");
  const configHome = process.env.WOW_CONFIG_HOME ||
    (process.env.XDG_CONFIG_HOME ? path.join(process.env.XDG_CONFIG_HOME, "wow") :
      process.platform === "win32" && process.env.APPDATA ? path.join(process.env.APPDATA, "wow") :
        path.join(os.homedir(), ".config", "wow"));

  if (process.env.WOW_NPM_SKIP_PROFILE !== "1") {
    fs.mkdirSync(codexHome, { recursive: true });
    fs.copyFileSync(path.join(packageRoot, "profiles", "wow.config.toml"),
      path.join(codexHome, "wow.config.toml"));
  }
  if (process.env.WOW_NPM_SKIP_PROMPT !== "1") {
    fs.mkdirSync(configHome, { recursive: true });
    const target = path.join(configHome, "system.md");
    if (!fs.existsSync(target)) {
      fs.copyFileSync(path.join(packageRoot, "prompts", "system.md"), target);
    }
  }
}

async function main() {
  if (process.env.WOW_NPM_SKIP_DOWNLOAD === "1") {
    console.log("wow: skipped binary download (WOW_NPM_SKIP_DOWNLOAD=1)");
    return;
  }
  const target = targetTriple();
  const asset = target && manifest.assets[target];
  if (!target || !asset) throw new Error(`unsupported platform: ${process.platform} ${process.arch}`);

  const packageRoot = path.resolve(__dirname, "..");
  const vendorDir = path.join(packageRoot, "npm", "vendor", target);
  const binaryName = process.platform === "win32" ? "codex.exe" : "codex";
  const binary = path.join(vendorDir, binaryName);
  const temporary = fs.mkdtempSync(path.join(os.tmpdir(), "wow-codex-npm-"));
  const archive = path.join(temporary, asset.file);
  const checksumFile = `${archive}.sha256`;
  const base = `https://github.com/${manifest.repository}/releases/download/${manifest.releaseTag}`;

  try {
    console.log(`wow: downloading ${asset.file}`);
    await download(`${base}/${asset.file}`, archive);
    await download(`${base}/${asset.file}.sha256`, checksumFile);
    const expected = fs.readFileSync(checksumFile, "utf8").trim().split(/\s+/)[0];
    if (!/^[a-f0-9]{64}$/i.test(expected)) throw new Error("invalid SHA-256 sidecar");
    if (!/^[a-f0-9]{64}$/i.test(asset.sha256 || "")) {
      throw new Error(`package manifest has no release hash for ${target}`);
    }
    if (expected.toLowerCase() !== asset.sha256.toLowerCase()) {
      throw new Error(`release sidecar does not match package manifest for ${asset.file}`);
    }
    const actual = sha256(archive);
    if (actual.toLowerCase() !== asset.sha256.toLowerCase()) {
      throw new Error(`SHA-256 mismatch: expected ${asset.sha256}, received ${actual}`);
    }

    fs.rmSync(vendorDir, { recursive: true, force: true });
    extract(archive, vendorDir);
    if (!fs.existsSync(binary)) throw new Error(`archive did not contain ${binaryName}`);
    if (process.platform !== "win32") fs.chmodSync(binary, 0o755);
    for (const helper of ["codex-code-mode-host", "codex-exec-server"]) {
      const helperPath = path.join(vendorDir, process.platform === "win32" ? `${helper}.exe` : helper);
      if (!fs.existsSync(helperPath)) throw new Error(`archive did not contain ${path.basename(helperPath)}`);
      if (process.platform !== "win32") fs.chmodSync(helperPath, 0o755);
    }

    const version = run(binary, ["--version"]);
    if (!version.includes(manifest.codexVersion)) throw new Error(`unexpected binary version: ${version}`);
    installDefaults(packageRoot);
    console.log(`wow: installed ${manifest.wowVersion} for ${target}`);
  } finally {
    fs.rmSync(temporary, { recursive: true, force: true });
  }
}

main().catch((error) => {
  console.error(`wow postinstall failed: ${error.message}`);
  process.exit(1);
});
