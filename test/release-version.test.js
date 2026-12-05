import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import { fileURLToPath } from "node:url";

const script = fileURLToPath(new URL("../.github/scripts/check-release-version.sh", import.meta.url));
const isolated = { ...process.env, GIT_CONFIG_GLOBAL: os.devNull, GIT_CONFIG_NOSYSTEM: "1" };

function git(cwd, ...args) {
  const result = spawnSync("git", ["-c", "user.name=test", "-c", "user.email=test@example.com", ...args], { cwd, encoding: "utf8", env: isolated });
  assert.equal(result.status, 0, result.stderr);
}

/** A commit tagged `tag` whose code declares `version`, with no version reader of its own. */
function release(repository, version, tag) {
  fs.mkdirSync(path.join(repository, "src/MCP"), { recursive: true });
  fs.writeFileSync(path.join(repository, "src/MCP/MCP.class.st"), `MCP class >> version [\n\n\t^ '${version}'\n]\n`);
  git(repository, "add", "-A");
  git(repository, "commit", "-q", "-m", version);
  git(repository, "tag", tag);
  return spawnSync("bash", [script, tag], { cwd: repository, encoding: "utf8", env: isolated });
}

// A Windows checkout may give the script CRLF line endings, which bash refuses.
test("the release check reads a tag older than its version reader, and compares the whole version", { skip: process.platform === "win32" }, () => {
  const repository = fs.mkdtempSync(path.join(os.tmpdir(), "pharo-mcp-release-"));
  try {
    git(repository, "init", "-q");

    const released = release(repository, "1.2.3", "v1.2.3");
    assert.equal(released.status, 0, released.stderr);
    assert.match(released.stdout, /declares 1\.2\.3/);

    const prerelease = release(repository, "1.2.4-rc.1", "v1.2.4");
    assert.equal(prerelease.status, 1);
    assert.match(prerelease.stderr, /declares version 1\.2\.4-rc\.1/);
  } finally {
    fs.rmSync(repository, { recursive: true, force: true });
  }
});
