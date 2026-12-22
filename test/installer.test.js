import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { spawnSync } from "node:child_process";
import test from "node:test";
import { fileURLToPath } from "node:url";
import { valueAt } from "../node/hosts.js";
import { hostNames, install, installGuidance, templateDirectory } from "../node/installer.js";

function temporaryProject() {
  return fs.mkdtempSync(path.join(os.tmpdir(), "pharo-mcp-"));
}

function removeProject(project) {
  fs.rmSync(project, { recursive: true, force: true });
}

function readJson(project, file) {
  return JSON.parse(fs.readFileSync(path.join(project, file), "utf8"));
}

const url = "http://127.0.0.1:4000";

// Each host as its own documentation says, 2026-12-03: where the guide and the
// skills go, which instructions file points to the guide, and the server entry
// of its project MCP file. `undefined` is the default, for any other host.
const hosts = {
  default: { host: undefined, directory: ".agents", guide: "AGENTS.md", file: ".mcp.json", key: ["mcpServers"], entry: { type: "http", url } },
  claude: { directory: ".claude", guide: "CLAUDE.md", file: ".mcp.json", key: ["mcpServers"], entry: { type: "http", url } },
  codex: { directory: ".codex", guide: "AGENTS.md", file: ".codex/config.toml" },
  opencode: { directory: ".opencode", guide: "AGENTS.md", file: "opencode.json", key: ["mcp", "servers"], entry: { type: "remote", url } },
  copilot: { directory: ".github", guide: "AGENTS.md", file: ".mcp.json", key: ["mcpServers"], entry: { type: "http", url } },
  cursor: { directory: ".agents", guide: "AGENTS.md", file: ".cursor/mcp.json", key: ["mcpServers"], entry: { url } },
  devin: { directory: ".agents", guide: "AGENTS.md", file: ".devin/mcp_config.json", key: ["mcpServers"], entry: { url } },
  factory: { directory: ".agents", guide: "AGENTS.md", file: ".factory/mcp.json", key: ["mcpServers"], entry: { type: "http", url } },
  gemini: { directory: ".agents", guide: "GEMINI.md", file: ".gemini/settings.json", key: ["mcpServers"], entry: { httpUrl: url } },
  antigravity: {
    directory: ".agents",
    guide: "AGENTS.md",
    file: ".agents/mcp_config.json",
    key: ["mcpServers"],
    entry: { url, timeoutSeconds: 1800 },
  },
  junie: { directory: ".agents", guide: "AGENTS.md", file: ".junie/mcp/mcp.json", key: ["mcpServers"], entry: { url } },
  kiro: { directory: ".kiro", guide: "AGENTS.md", file: ".kiro/settings/mcp.json", key: ["mcpServers"], entry: { url } },
  qwen: { directory: ".agents", guide: "AGENTS.md", file: ".qwen/settings.json", key: ["mcpServers"], entry: { httpUrl: url } },
  amp: { directory: ".agents", guide: "AGENTS.md", file: ".amp/settings.json", key: ["amp.mcpServers"], entry: { url } },
  zed: { directory: ".agents", guide: "AGENTS.md", file: ".zed/settings.json", key: ["context_servers"], entry: { url } },
  juggler: {
    directory: ".agents",
    guide: "AGENTS.md",
    file: ".juggler/mcp.json",
    key: ["mcpServers"],
    entry: { transport: "http", url },
  },
};

function hostOf(name) {
  return "host" in hosts[name] ? hosts[name].host : name;
}

// Codex reads a skill's agents/openai.yaml, from .codex/skills and .agents/skills.
// codex debug prompt-input lists the skills of both, codex-cli 0.155.0.
function readsOpenAiMetadata(directory) {
  return directory === ".codex" || directory === ".agents";
}

for (const [name, { directory, guide }] of Object.entries(hosts)) {
  test(`installGuidance installs the ${name} guidance and no server`, () => {
    const project = temporaryProject();
    try {
      fs.writeFileSync(path.join(project, guide), "# Existing instructions\n");

      const result = installGuidance({ host: hostOf(name), cwd: project });

      assert.equal(result.directory, directory);
      assert.ok(fs.existsSync(path.join(project, directory, "pharo.AGENTS.md")));
      assert.ok(fs.existsSync(path.join(project, directory, "skills", "pharo-image-sync", "SKILL.md")));
      for (const skill of fs.readdirSync(path.join(project, directory, "skills"))) {
        assert.equal(
          fs.existsSync(path.join(project, directory, "skills", skill, "agents", "openai.yaml")),
          readsOpenAiMetadata(directory),
        );
      }
      assert.doesNotMatch(fs.readFileSync(path.join(project, directory, "pharo.AGENTS.md"), "utf8"), /https?:\/\//);
      const instructions = fs.readFileSync(path.join(project, guide), "utf8");
      assert.match(instructions, /^# Existing instructions/);
      assert.match(instructions, new RegExp(`${directory.replace(".", "\\.")}/pharo\\.AGENTS\\.md`));
      assert.equal(fs.existsSync(path.join(project, "pharo-skills")), false);
      assert.equal(fs.existsSync(path.join(project, hosts[name].file)), false);
    } finally {
      removeProject(project);
    }
  });
}

for (const [name, { file, key, entry }] of Object.entries(hosts)) {
  test(`install writes the ${name} server entry, and again changes nothing`, () => {
    const project = temporaryProject();
    try {
      install({ host: hostOf(name), cwd: project });
      const written = fs.readFileSync(path.join(project, file), "utf8");
      if (key) {
        assert.deepEqual(valueAt(readJson(project, file), key).pharo, entry);
      } else {
        assert.equal(
          written,
          '[mcp_servers.pharo]\nenabled = true\nrequired = true\nurl = "http://127.0.0.1:4000"\ntool_timeout_sec = 1800\n',
        );
      }

      install({ host: hostOf(name), cwd: project });
      assert.equal(fs.readFileSync(path.join(project, file), "utf8"), written);
    } finally {
      removeProject(project);
    }
  });
}

test("install with no host is the default", () => {
  const project = temporaryProject();
  try {
    assert.equal(install({ cwd: project }).host, "agents");
    assert.ok(fs.existsSync(path.join(project, ".agents/skills/pharo-coding/SKILL.md")));
  } finally {
    removeProject(project);
  }
});

test("install adds its server beside the servers a JSON file already names", () => {
  const project = temporaryProject();
  try {
    fs.writeFileSync(
      path.join(project, ".mcp.json"),
      JSON.stringify({ mcpServers: { other: { command: "other" } }, kept: true }),
    );

    install({ cwd: project });

    assert.deepEqual(readJson(project, ".mcp.json"), {
      mcpServers: { other: { command: "other" }, pharo: { type: "http", url } },
      kept: true,
    });
  } finally {
    removeProject(project);
  }
});

test("install takes a pharo entry with its keys in another order, and keys of a person's own, as its own", () => {
  const project = temporaryProject();
  try {
    const written = JSON.stringify({ mcp: { servers: { pharo: { url, timeout: { tool: 60000 }, type: "remote" } } } });
    fs.writeFileSync(path.join(project, "opencode.json"), written);

    install({ host: "opencode", cwd: project });

    assert.equal(fs.readFileSync(path.join(project, "opencode.json"), "utf8"), written);
  } finally {
    removeProject(project);
  }
});

test("install takes the pharo entry an earlier release wrote in OpenCode's older shape as its own", () => {
  const project = temporaryProject();
  try {
    const written = JSON.stringify({ mcp: { pharo: { type: "remote", url, enabled: true } } });
    fs.writeFileSync(path.join(project, "opencode.json"), written);

    install({ host: "opencode", cwd: project });

    assert.equal(fs.readFileSync(path.join(project, "opencode.json"), "utf8"), written);
  } finally {
    removeProject(project);
  }
});

test("install adds its server in OpenCode's older shape to a file listing servers that way", () => {
  const project = temporaryProject();
  try {
    fs.writeFileSync(path.join(project, "opencode.json"), JSON.stringify({ mcp: { other: { type: "local", command: ["other"] } } }));

    install({ host: "opencode", cwd: project });

    assert.deepEqual(readJson(project, "opencode.json").mcp, {
      other: { type: "local", command: ["other"] },
      pharo: { type: "remote", url, enabled: true },
    });
  } finally {
    removeProject(project);
  }
});

test("install leaves a commented opencode.json that lists the server, rather than list it twice in a new opencode.jsonc", () => {
  const project = temporaryProject();
  try {
    const written = '{\n  // mine\n  "mcp": { "pharo": { "type": "local", "command": ["old"], "enabled": true } }\n}\n';
    fs.writeFileSync(path.join(project, "opencode.json"), written);

    assert.throws(() => install({ host: "opencode", cwd: project }), /Put this entry in place of its pharo server by hand/);

    assert.equal(fs.readFileSync(path.join(project, "opencode.json"), "utf8"), written);
    assert.equal(fs.existsSync(path.join(project, "opencode.jsonc")), false);
  } finally {
    removeProject(project);
  }
});

test("install writes to opencode.jsonc when the project has that file", () => {
  const project = temporaryProject();
  try {
    fs.writeFileSync(path.join(project, "opencode.jsonc"), JSON.stringify({ mcp: { timeout: { startup: 5000 } } }));

    const result = install({ host: "opencode", cwd: project });

    assert.equal(result.server, "opencode.jsonc");
    assert.equal(fs.existsSync(path.join(project, "opencode.json")), false);
    assert.deepEqual(readJson(project, "opencode.jsonc").mcp, {
      timeout: { startup: 5000 },
      servers: { pharo: { type: "remote", url } },
    });
  } finally {
    removeProject(project);
  }
});

test("install writes opencode.json beside an opencode.jsonc with comments, as OpenCode reads both", () => {
  const project = temporaryProject();
  try {
    const commented = '{\n  // mine\n  "model": "anthropic/claude",\n}\n';
    fs.writeFileSync(path.join(project, "opencode.jsonc"), commented);

    const result = install({ host: "opencode", cwd: project });

    assert.equal(result.server, "opencode.json");
    assert.equal(fs.readFileSync(path.join(project, "opencode.jsonc"), "utf8"), commented);
    assert.deepEqual(readJson(project, "opencode.json").mcp, { servers: { pharo: { type: "remote", url } } });
  } finally {
    removeProject(project);
  }
});

test("install refuses another pharo server before writing anything", () => {
  const project = temporaryProject();
  try {
    fs.writeFileSync(path.join(project, ".mcp.json"), JSON.stringify({ mcpServers: { pharo: { url: "http://127.0.0.1:4001" } } }));

    assert.throws(() => install({ cwd: project }), /another pharo server[\s\S]*"url": "http:\/\/127\.0\.0\.1:4000"/);
    assert.equal(fs.existsSync(path.join(project, "AGENTS.md")), false);
    assert.equal(fs.existsSync(path.join(project, ".agents")), false);
  } finally {
    removeProject(project);
  }
});

test("install refuses a settings file that is not plain JSON, naming the entry to add", () => {
  const project = temporaryProject();
  try {
    fs.mkdirSync(path.join(project, ".zed"));
    fs.writeFileSync(path.join(project, ".zed/settings.json"), "// Zed settings\n{}\n");

    assert.throws(() => install({ host: "zed", cwd: project }), /not plain JSON[\s\S]*"context_servers"/);
    assert.equal(fs.existsSync(path.join(project, "AGENTS.md")), false);
  } finally {
    removeProject(project);
  }
});

test("install appends its table to a Codex configuration naming other servers", () => {
  const project = temporaryProject();
  try {
    fs.mkdirSync(path.join(project, ".codex"));
    fs.writeFileSync(path.join(project, ".codex/config.toml"), "[mcp_servers.other]\nurl = \"http://other\"\n");

    install({ host: "codex", cwd: project });

    const written = fs.readFileSync(path.join(project, ".codex/config.toml"), "utf8");
    assert.match(written, /^\[mcp_servers\.other\]\nurl = "http:\/\/other"\n\n\[mcp_servers\.pharo\]/);
  } finally {
    removeProject(project);
  }
});

test("install takes the Codex table an earlier release wrote as its own, with keys a person added", () => {
  const project = temporaryProject();
  try {
    fs.mkdirSync(path.join(project, ".codex"));
    const written = [
      "[mcp_servers.pharo]",
      "enabled = true",
      "required = true",
      'url = "http://127.0.0.1:4000"',
      "# Codex gives up on a call after 60 seconds unless told otherwise.",
      "tool_timeout_sec = 1800",
      "startup_timeout_sec = 30",
      'env = { KEPT = "yes" }',
      "",
      "[[skills.config]]",
      'path = "x"',
      "enabled = false",
      "",
    ].join("\n");
    fs.writeFileSync(path.join(project, ".codex/config.toml"), written);

    install({ host: "codex", cwd: project });

    assert.equal(fs.readFileSync(path.join(project, ".codex/config.toml"), "utf8"), written);
  } finally {
    removeProject(project);
  }
});

test("install refuses a Codex configuration naming another pharo server", () => {
  const project = temporaryProject();
  try {
    fs.mkdirSync(path.join(project, ".codex"));
    fs.writeFileSync(path.join(project, ".codex/config.toml"), "[mcp_servers.pharo]\nurl = \"http://127.0.0.1:4001\"\n");

    assert.throws(() => install({ host: "codex", cwd: project }), /another pharo server/);
    assert.equal(fs.existsSync(path.join(project, "AGENTS.md")), false);
  } finally {
    removeProject(project);
  }
});

test("install takes a Codex server written as a key of mcp_servers as its own, and refuses another", () => {
  const project = temporaryProject();
  try {
    fs.mkdirSync(path.join(project, ".codex"));
    const written = '[mcp_servers]\npharo = { enabled = true, required = true, url = "http://127.0.0.1:4000", tool_timeout_sec = 1800 }\n';
    fs.writeFileSync(path.join(project, ".codex/config.toml"), written);

    install({ host: "codex", cwd: project });
    assert.equal(fs.readFileSync(path.join(project, ".codex/config.toml"), "utf8"), written);

    fs.writeFileSync(path.join(project, ".codex/config.toml"), written.replace("4000", "4001"));
    assert.throws(() => install({ host: "codex", cwd: project }), /another pharo server/);
  } finally {
    removeProject(project);
  }
});

test("install reads a value over several lines in the Codex table as one", () => {
  const project = temporaryProject();
  try {
    fs.mkdirSync(path.join(project, ".codex"));
    const written = [
      "[mcp_servers.pharo]",
      "enabled = true",
      "required = true",
      'url = "http://127.0.0.1:4000"',
      "tool_timeout_sec = 1800",
      "env_vars = [",
      '  "PHARO_HOME",',
      "]",
      'notes = """',
      "[mcp_servers.pharo]",
      '"""',
      "",
    ].join("\n");
    fs.writeFileSync(path.join(project, ".codex/config.toml"), written);

    install({ host: "codex", cwd: project });

    assert.equal(fs.readFileSync(path.join(project, ".codex/config.toml"), "utf8"), written);
  } finally {
    removeProject(project);
  }
});

test("install reads a server file with a byte order mark, and an empty one, and keeps their line endings", () => {
  const project = temporaryProject();
  try {
    fs.writeFileSync(path.join(project, ".mcp.json"), '\uFEFF{\r\n  "mcpServers": {}\r\n}\r\n');
    install({ cwd: project });
    const written = fs.readFileSync(path.join(project, ".mcp.json"), "utf8");
    assert.match(written, /^\uFEFF\{\r\n {2}"mcpServers": \{\r\n {4}"pharo": \{\r\n/);
    assert.doesNotMatch(written, /[^\r]\n/);

    fs.writeFileSync(path.join(project, ".mcp.json"), "");
    install({ cwd: project });
    assert.deepEqual(readJson(project, ".mcp.json"), { mcpServers: { pharo: { type: "http", url } } });
  } finally {
    removeProject(project);
  }
});

test("install keeps the line endings of the instructions file, and a second run leaves it as it is", () => {
  const project = temporaryProject();
  try {
    fs.writeFileSync(path.join(project, "AGENTS.md"), "# Mine\r\n");

    install({ cwd: project });
    const written = fs.readFileSync(path.join(project, "AGENTS.md"), "utf8");
    assert.equal(
      written,
      "# Mine\r\n\r\n<!-- pharo-mcp:begin -->\r\nWhen the task uses Pharo, read `.agents/pharo.AGENTS.md` before acting.\r\n<!-- pharo-mcp:end -->\r\n",
    );

    fs.writeFileSync(path.join(project, "AGENTS.md"), `${written}After\r\n`);
    install({ cwd: project });
    assert.equal(fs.readFileSync(path.join(project, "AGENTS.md"), "utf8"), `${written}After\r\n`);
  } finally {
    removeProject(project);
  }
});

test("a second install leaves the instructions file as the first wrote it", () => {
  const project = temporaryProject();
  try {
    fs.writeFileSync(path.join(project, "CLAUDE.md"), "# Mine\n");
    install({ host: "claude", cwd: project });
    const written = fs.readFileSync(path.join(project, "CLAUDE.md"), "utf8");

    install({ host: "claude", cwd: project });

    assert.equal(fs.readFileSync(path.join(project, "CLAUDE.md"), "utf8"), written);
  } finally {
    removeProject(project);
  }
});

test("install refuses an incomplete instruction block before writing anything", () => {
  const project = temporaryProject();
  try {
    fs.writeFileSync(path.join(project, "AGENTS.md"), "# Mine\n<!-- pharo-mcp:begin -->\n");

    assert.throws(() => install({ cwd: project }), /instruction block is incomplete/);
    assert.equal(fs.existsSync(path.join(project, ".agents")), false);
  } finally {
    removeProject(project);
  }
});

test("install refuses a server file whose servers are not an object", () => {
  const project = temporaryProject();
  try {
    fs.writeFileSync(path.join(project, ".mcp.json"), JSON.stringify({ mcpServers: [] }));

    assert.throws(() => install({ cwd: project }), /its mcpServers is not an object[\s\S]*"pharo"/);
    assert.equal(fs.existsSync(path.join(project, "AGENTS.md")), false);
  } finally {
    removeProject(project);
  }
});

test("install takes installed files whose line endings a checkout changed as its own", () => {
  const project = temporaryProject();
  try {
    installGuidance({ cwd: project });
    const guide = path.join(project, ".agents/pharo.AGENTS.md");
    fs.writeFileSync(guide, fs.readFileSync(guide, "utf8").replace(/\r?\n/g, "\r\n"));

    installGuidance({ cwd: project });

    assert.match(fs.readFileSync(guide, "utf8"), /\r\n/);
  } finally {
    removeProject(project);
  }
});

test("install refuses installed files that differ from their templates, naming each, before writing anything", () => {
  const project = temporaryProject();
  try {
    installGuidance({ cwd: project });
    const changed = [".agents/pharo.AGENTS.md", ".agents/skills/pharo-coding/SKILL.md"].map((file) => path.join(project, file));
    for (const file of changed) {
      fs.appendFileSync(file, "Mine.\n");
    }
    fs.rmSync(path.join(project, "AGENTS.md"));

    assert.throws(
      () => installGuidance({ cwd: project }),
      (error) => /^Refusing to replace files that differ/.test(error.message) && changed.every((file) => error.message.includes(file)),
    );
    assert.equal(fs.existsSync(path.join(project, "AGENTS.md")), false);
  } finally {
    removeProject(project);
  }
});

test("install refuses to write through a symbolic link to nothing", (t) => {
  const project = temporaryProject();
  const outside = `${project}-outside`;
  try {
    try {
      fs.symlinkSync(outside, path.join(project, "AGENTS.md"));
    } catch (error) {
      if (error.code === "EPERM") {
        t.skip("this account cannot create symbolic links");
        return;
      }
      throw error;
    }

    assert.throws(() => install({ cwd: project }), /symbolic links to nothing[\s\S]*AGENTS\.md/);
    assert.equal(fs.existsSync(outside), false);
    assert.equal(fs.existsSync(path.join(project, ".agents")), false);
  } finally {
    removeProject(project);
  }
});

test("install refuses a host it does not know, even one named like a property every object has", () => {
  for (const host of ["nope", "constructor", "__proto__"]) {
    assert.throws(() => install({ host, cwd: os.tmpdir() }), /^Error: Unknown agent host/);
  }
});

// The guide routes agents to skills by path.
test("every path the guide routes to exists among the templates", () => {
  const guide = fs.readFileSync(path.join(templateDirectory(), "pharo.AGENTS.md"), "utf8");
  const routes = [...guide.matchAll(/skills\/[\w./-]+\.md/g)].map(([route]) => route);
  assert.notEqual(routes.length, 0);
  for (const route of routes) {
    assert.ok(fs.existsSync(path.join(templateDirectory(), route.replace(/^skills\//, "pharo-skills/"))), route);
  }
});

const cli = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../bin/pharo-mcp.js");

function runCli(project, ...args) {
  return spawnSync(process.execPath, [cli, ...args], { cwd: project, encoding: "utf8", env: { ...process.env } });
}

test("CLI installs the default into the current directory and says where the server is", () => {
  const project = temporaryProject();
  try {
    const result = runCli(project, "install");
    assert.equal(result.status, 0, result.stderr);
    assert.ok(fs.existsSync(path.join(project, ".agents/skills/pharo-project-load/SKILL.md")));
    assert.match(result.stdout, /http:\/\/127\.0\.0\.1:4000/);
  } finally {
    removeProject(project);
  }
});

test("CLI installs for the host it names", () => {
  const project = temporaryProject();
  try {
    const result = runCli(project, "install", "--host", "opencode");
    assert.equal(result.status, 0, result.stderr);
    assert.deepEqual(readJson(project, "opencode.json"), {
      $schema: "https://opencode.ai/config.json",
      mcp: { servers: { pharo: { type: "remote", url } } },
    });
    assert.ok(fs.existsSync(path.join(project, ".opencode/skills/pharo-project-load/SKILL.md")));
  } finally {
    removeProject(project);
  }
});

test("CLI takes the host however it is written, and says what that host still needs", () => {
  const project = temporaryProject();
  try {
    const result = runCli(project, "install", "--host=Amp");
    assert.equal(result.status, 0, result.stderr);
    assert.match(result.stdout, /amp mcp approve pharo/);
    assert.deepEqual(readJson(project, ".amp/settings.json")["amp.mcpServers"].pharo, { url });
  } finally {
    removeProject(project);
  }
});

test("CLI refuses a command line it cannot read", () => {
  const result = runCli(os.tmpdir(), "install", "--host");
  assert.equal(result.status, 2);
  assert.match(result.stderr, /^Usage: pharo-mcp install \[--host </);
});

test("CLI says an unknown host is unknown, and fails", () => {
  const result = runCli(os.tmpdir(), "install", "--host", "constructor");
  assert.equal(result.status, 1);
  assert.match(result.stderr, /^Unknown agent host: constructor\./);
});

test("the agent hosts page names every host an install takes", () => {
  const page = fs.readFileSync(path.resolve(templateDirectory(), "../docs/user/agent-hosts.md"), "utf8");
  for (const host of hostNames.slice(1)) {
    assert.match(page, new RegExp(`^\\| \`${host}\` \\|`, "m"), host);
  }
});
