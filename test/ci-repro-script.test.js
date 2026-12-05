import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import path from "node:path";
import test from "node:test";
import { templateDirectory } from "../node/installer.js";

const script = path.join(templateDirectory(), "pharo-skills/pharo-ci-repro/scripts/run-smalltalkci-docker.sh");

// A Windows checkout may give the script CRLF line endings, which bash refuses.
test("the smalltalkCI script refuses an option given last without its value", { skip: process.platform === "win32" }, () => {
  for (const option of ["--repo", "--attempts", "--docker-platform"]) {
    const result = spawnSync("bash", [script, "--repo", ".", option], { encoding: "utf8", timeout: 5000 });
    assert.equal(result.status, 2, `${option}: ${result.error ?? result.stderr}`);
    assert.match(result.stderr, new RegExp(`^${option} needs a value`));
  }
});
