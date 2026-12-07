import assert from "node:assert/strict";
import test from "node:test";
import { addServerEntry, serverFile, ServerEntryRefusal } from "../node/host-config.js";
import { hosts } from "../node/hosts.js";

const url = "http://127.0.0.1:4000";
const json = hosts.agents.servers;
const toml = hosts.codex.servers;
const entry = { type: "http", url };
const codexEntry = hosts.codex.http(url);
const table = '[mcp_servers.pharo]\nenabled = true\nrequired = true\nurl = "http://127.0.0.1:4000"\ntool_timeout_sec = 1800\n';

function addJson(text, options = {}) {
  return addServerEntry(text, { servers: json, name: "pharo", entry, ...options });
}

function addToml(text, options = {}) {
  return addServerEntry(text, { servers: toml, name: "pharo", entry: codexEntry, ...options });
}

function refusal(pattern) {
  return (error) => error instanceof ServerEntryRefusal && pattern.test(error.message);
}

test("the package exports the editing as @evref-bl/pharo-mcp/host-config", async () => {
  assert.equal((await import("@evref-bl/pharo-mcp/host-config")).addServerEntry, addServerEntry);
});

test("a JSON file that does not exist is written from the host's base", () => {
  const written = addServerEntry(undefined, { servers: hosts.opencode.servers, name: "pharo", entry });
  assert.deepEqual(JSON.parse(written), { $schema: "https://opencode.ai/config.json", mcp: { servers: { pharo: entry } } });
});

test("a JSON file keeps its byte order mark, its line endings and its indentation", () => {
  const text = '\uFEFF{\r\n    "mcpServers": {\r\n        "other": {}\r\n    }\r\n}\r\n';
  assert.equal(
    addJson(text),
    '\uFEFF{\r\n    "mcpServers": {\r\n        "other": {},\r\n        "pharo": {\r\n            "type": "http",\r\n            "url": "http://127.0.0.1:4000"\r\n        }\r\n    }\r\n}\r\n',
  );
});

test("an empty JSON file is one written from nothing", () => {
  assert.deepEqual(JSON.parse(addJson("")), { mcpServers: { pharo: entry } });
  assert.deepEqual(JSON.parse(addJson("\uFEFF\n").slice(1)), { mcpServers: { pharo: entry } });
});

test("a JSON file holding the entry, keys of a person's own included, is left as it is", () => {
  assert.equal(addJson(JSON.stringify({ mcpServers: { pharo: { url, type: "http", headers: {} } } })), undefined);
});

test("a JSON entry is looked up among the file's own keys only", () => {
  const written = addServerEntry('{"mcpServers": {}}', { servers: json, name: "constructor", entry });
  assert.deepEqual(JSON.parse(written).mcpServers, { constructor: entry });
});

test("JSON the entry cannot go into is refused, with the entry to add by hand", () => {
  assert.throws(() => addJson("// mine\n{}"), refusal(/\.mcp\.json: it is not plain JSON[\s\S]*"mcpServers"/));
  assert.throws(() => addJson("[]"), refusal(/it is not a JSON object/));
  assert.throws(() => addJson('{"mcpServers": []}'), refusal(/its mcpServers is not an object/));
  assert.throws(() => addJson('{"mcpServers": {"pharo": {"url": "http://elsewhere"}}}', { file: "mine.json" }), refusal(/^Refusing to change mine\.json: it names another pharo server/));
});

test("a TOML file that does not exist is the entry's table", () => {
  assert.equal(addToml(undefined), table);
});

test("a TOML table is appended in the file's line endings, its own lines kept as they are", () => {
  const text = '\uFEFF# mine\r\n[mcp_servers.other]\r\nurl = "http://other"\r\n\r\n';
  assert.equal(addToml(text), `\uFEFF# mine\r\n[mcp_servers.other]\r\nurl = "http://other"\r\n\r\n${table.replace(/\n/g, "\r\n")}`);
});

test("a TOML table this appended is held on the next run", () => {
  const nested = { command: "server", args: ["mcp", "a b"], env: { "MY KEY": "x" }, enabled: true };
  const servers = { ...toml, path: ["mcp_servers"] };
  const written = addServerEntry("[other]\nkey = 1\n", { servers, name: "my server", entry: nested });
  assert.match(written, /^\[mcp_servers\."my server"\]\ncommand = "server"\nargs = \["mcp", "a b"\]\nenv = \{ "MY KEY" = "x" \}\nenabled = true\n$/m);
  assert.equal(addServerEntry(written, { servers, name: "my server", entry: nested }), undefined);
});

test("a TOML server written as a key of its servers' table is the entry", () => {
  const inline = '[mcp_servers]\npharo = { enabled = true, required = true, url = "http://127.0.0.1:4000", tool_timeout_sec = 1800 }\n';
  assert.equal(addToml(inline), undefined);
  assert.equal(addToml('mcp_servers.pharo = { enabled = true, required = true, url = "http://127.0.0.1:4000", tool_timeout_sec = 1800 }\n'), undefined);
  const dotted = '[mcp_servers]\npharo.enabled = true\npharo.required = true\npharo.url = "http://127.0.0.1:4000"\npharo.tool_timeout_sec = 1800\n';
  assert.equal(addToml(dotted), undefined);
  assert.throws(() => addToml(inline.replace("4000", "4001")), refusal(/another pharo server[\s\S]*\[mcp_servers\.pharo\]/));
});

test("a TOML table ends at the next table or array of tables", () => {
  const text = [
    "[mcp_servers.pharo]",
    "enabled = true",
    "required = true",
    'url = "http://127.0.0.1:4000"',
    "tool_timeout_sec = 1800",
    "[[skills.config]]",
    'url = "elsewhere"',
    "[profile]",
    'url = "elsewhere"',
    "",
  ].join("\n");
  assert.equal(addToml(text), undefined);
});

test("a TOML value over several lines is read whole", () => {
  const text = [
    "[mcp_servers.pharo]",
    "enabled = true",
    "required = true",
    "url = 'http://127.0.0.1:4000'",
    "tool_timeout_sec = 1_800",
    "env_vars = [",
    '  "A", # mine',
    '  "B",',
    "]",
    'notes = """',
    "[mcp_servers.pharo]",
    'url = "http://elsewhere"',
    '"""',
    "",
  ].join("\n");
  assert.equal(addToml(text), undefined);
});

test("a TOML header inside a multi-line string is text, not a table", () => {
  for (const quote of ['"""', "'''"]) {
    const text = `notes = ${quote}\n[mcp_servers.pharo]\nurl = "http://elsewhere"\n${quote}\n`;
    assert.equal(addToml(text), `${text}\n${table}`);
  }
});

test("a backslash ending a line of a multi-line string is read, spaces after it included", () => {
  const text = 'notes = """one \\\t \n   two \\t three"""\n';
  assert.equal(addToml(text), `${text}\n${table}`);
  assert.throws(() => addToml(`notes = """\\${"\t".repeat(100_000)}x"""\n`), refusal(/it is not TOML this reads/));
});

test("TOML the table cannot go into is refused, with the table to add by hand", () => {
  assert.throws(() => addToml("mcp_servers = { other = { url = \"x\" } }\n"), refusal(/its mcp_servers is not a table it can add to[\s\S]*\[mcp_servers\.pharo\]/));
  assert.throws(() => addToml('mcp_servers = "none"\n'), refusal(/its mcp_servers is not a table/));
  assert.throws(() => addToml("[[mcp_servers]]\nname = 1\n"), refusal(/its mcp_servers is not a table/));
  assert.throws(() => addToml('[mcp_servers\nurl = "x"\n'), refusal(/it is not TOML this reads: expected \] on line 1/));
  assert.throws(() => addToml('notes = """\nnever closed\n'), refusal(/it is not TOML this reads/));
});

test("the server file is the one that lists the server, else one the host cannot read, else the first that parses, else the first that does not exist", () => {
  const { servers } = hosts.opencode;
  const files = (texts) => (file) => texts[file];
  assert.equal(serverFile(servers, files({}), "pharo"), "opencode.json");
  assert.equal(serverFile(servers, files({ "opencode.json": "{ // mine\n}", "opencode.jsonc": "\uFEFF{}" }), "pharo"), "opencode.jsonc");
  assert.equal(serverFile(servers, files({ "opencode.jsonc": "{ // mine\n}" }), "pharo"), "opencode.json");
  assert.equal(serverFile(servers, files({ "opencode.json": "{ // mine\n}", "opencode.jsonc": "{ // mine\n}" }), "pharo"), "opencode.json");
  const listed = '{\n  // mine\n  "mcp": { "pharo": { "type": "local", "command": ["old"], "enabled": true }, },\n}\n';
  assert.equal(serverFile(servers, files({ "opencode.json": listed }), "pharo"), "opencode.json");
  assert.equal(serverFile(servers, files({ "opencode.json": "{}", "opencode.jsonc": listed }), "pharo"), "opencode.jsonc");
  assert.equal(serverFile(servers, files({ "opencode.json": "{}", "opencode.jsonc": listed }), "other"), "opencode.json");
  assert.equal(serverFile(servers, files({ "opencode.json": "{}", "opencode.jsonc": listed })), "opencode.json");
  const inStrings = '{ "$schema": "https://opencode.ai/config.json", /* a "quoted" note */ "mcp": { "servers": { "x": { "url": "http://a//b,}" } } } }';
  assert.equal(serverFile(servers, files({ "opencode.json": "{}", "opencode.jsonc": inStrings }), "x"), "opencode.jsonc");
  assert.equal(serverFile(servers, files({ "opencode.json": "{ not json", "opencode.jsonc": "{}" }), "pharo"), "opencode.json");
  const twoToml = { files: ["first.toml", "second.toml"], format: "toml", path: ["servers"] };
  assert.equal(serverFile(twoToml, files({ "first.toml": "[broken", "second.toml": "[servers]\n" }), "pharo"), "first.toml");
  assert.equal(serverFile(twoToml, files({ "first.toml": "[servers]\n", "second.toml": "[servers.pharo]\nurl = 'x'\n" }), "pharo"), "second.toml");
});

test("a refusal over a server the file lists says to put the entry in its place, not to add it", () => {
  const { servers } = hosts.opencode;
  const listed = '{\n  // mine\n  "mcp": { "pharo": { "type": "local", "command": ["old"], "enabled": true } }\n}\n';
  assert.throws(() => addServerEntry(listed, { servers, name: "pharo", entry: { type: "remote", url }, file: "opencode.json", replace: true }),
    refusal(/it is not plain JSON\. Put this entry in place of its pharo server by hand:/));
  assert.throws(() => addServerEntry("{ // mine\n}", { servers, name: "pharo", entry: { type: "remote", url }, file: "opencode.json", replace: true }),
    refusal(/it is not plain JSON\. Add this entry by hand:/));
  assert.throws(() => addJson('{"mcpServers": {"pharo": {"url": "http://other"}}}'), refusal(/it names another pharo server\. Put this entry in place of its pharo server by hand:/));
  assert.throws(() => addToml('[mcp_servers.pharo]\nurl = "http://other"\n'), refusal(/Put this entry in place of its pharo server by hand:/));
  assert.throws(() => replaceToml('[mcp_servers]\npharo = { url = "http://other" }\n'), (error) =>
    error instanceof ServerEntryRefusal && error.instruction === "Put this entry in place of its pharo server by hand");
});

const local = (command) => hosts.codex.local(command);

function replaceToml(text, command = ["new-server", "mcp"]) {
  return addServerEntry(text, { servers: toml, name: "pharo", entry: local(command), replace: true });
}

test("replacing a JSON entry takes the new transport, and keeps every other key in its place", () => {
  const text = '{\r\n  "mcpServers": {\r\n    "pharo": {\r\n      "headers": { "A": "1" },\r\n      "type": "http",\r\n      "url": "http://old",\r\n      "timeout": 5\r\n    }\r\n  }\r\n}\r\n';
  const entry = { type: "http", url, timeout: 60, oauth: {} };
  const written = addServerEntry(text, { servers: json, name: "pharo", entry, replace: true });
  assert.deepEqual(Object.entries(JSON.parse(written).mcpServers.pharo), [
    ["headers", { A: "1" }],
    ["type", "http"],
    ["url", url],
    ["timeout", 5],
    ["oauth", {}],
  ]);
  assert.doesNotMatch(written, /[^\r]\n/);
  assert.equal(addServerEntry(written, { servers: json, name: "pharo", entry, replace: true }), undefined);
});

test("replacing a JSON entry that changes the way to reach the server drops the keys only the old way takes", () => {
  const text = JSON.stringify({ mcpServers: { pharo: { type: "stdio", command: "old", args: ["x"], env: { A: "1" }, cwd: "/tmp", timeout: 5 } } });
  const written = addServerEntry(text, { servers: json, name: "pharo", entry, replace: true });
  assert.deepEqual(JSON.parse(written).mcpServers.pharo, { type: "http", url, timeout: 5 });
  const back = addServerEntry(written, { servers: json, name: "pharo", entry: hosts.agents.local(["new"]), replace: true });
  assert.deepEqual(JSON.parse(back).mcpServers.pharo, { type: "stdio", command: "new", args: [], timeout: 5 });
});

test("replacing adds a missing JSON entry, and moves one from the older place a host reads", () => {
  assert.deepEqual(JSON.parse(addJson('{"mcpServers": {"other": {}}}', { replace: true })).mcpServers, { other: {}, pharo: entry });
  const { servers } = hosts.opencode;
  const older = JSON.stringify({ mcp: { pharo: { type: "local", command: ["old"], enabled: true, environment: { A: "1" }, timeout: 5000 } } });
  const written = addServerEntry(older, { servers, name: "pharo", entry: { type: "remote", url }, replace: true });
  assert.deepEqual(JSON.parse(written), { mcp: { servers: { pharo: { type: "remote", url, timeout: 5000 } } } });
});

test("replacing a TOML table rewrites its transport under its header, and keeps its other lines and subtables", () => {
  const text = [
    "[mcp_servers.pharo]",
    "# mine",
    'command = "old" # was',
    "args = [",
    '  "old",',
    "]",
    "startup_timeout_sec = 30",
    "",
    "[mcp_servers.pharo.env]",
    'KEPT = "yes"',
    "",
    "[[skills.config]]",
    'path = "x"',
    "",
  ].join("\r\n");
  const written = replaceToml(text);
  assert.equal(
    written,
    [
      "[mcp_servers.pharo]",
      'command = "new-server"',
      'args = ["mcp"]',
      "tool_timeout_sec = 1800",
      "# mine",
      "startup_timeout_sec = 30",
      "",
      "[mcp_servers.pharo.env]",
      'KEPT = "yes"',
      "",
      "[[skills.config]]",
      'path = "x"',
      "",
    ].join("\r\n"),
  );
  assert.equal(replaceToml(written), undefined);
});

test("replacing a TOML entry replaces a subtable of a transport key, and gives a table made only of subtables its header", () => {
  assert.equal(
    replaceToml('[mcp_servers.pharo]\nurl = "http://old"\n\n[mcp_servers.pharo.transport]\nkind = "x"\n\n[mcp_servers.pharo.env]\nA = "1"\n'),
    '[mcp_servers.pharo]\ncommand = "new-server"\nargs = ["mcp"]\nstartup_timeout_sec = 60\ntool_timeout_sec = 1800\n\n[mcp_servers.pharo.env]\nA = "1"\n',
  );
  assert.equal(
    replaceToml('[mcp_servers.pharo.env]\nA = "1"\n'),
    '[mcp_servers.pharo.env]\nA = "1"\n\n[mcp_servers.pharo]\ncommand = "new-server"\nargs = ["mcp"]\nstartup_timeout_sec = 60\ntool_timeout_sec = 1800\n',
  );
});

test("replacing leaves a TOML entry written inline that holds the replacement, and refuses one that does not", () => {
  const inline = '[mcp_servers]\npharo = { command = "new-server", args = ["mcp"], startup_timeout_sec = 60, tool_timeout_sec = 1800, env = { A = "1" } }\n';
  assert.equal(replaceToml(inline), undefined);
  assert.throws(() => replaceToml(inline, ["other"]), refusal(/in a form this does not replace[\s\S]*\[mcp_servers\.pharo\]/));
  assert.throws(() => replaceToml('[mcp_servers]\npharo.command = "old"\n'), refusal(/in a form this does not replace/));
});

test("replacing adds a missing TOML entry as adding does", () => {
  assert.equal(replaceToml(undefined), addServerEntry(undefined, { servers: toml, name: "pharo", entry: local(["new-server", "mcp"]) }));
  assert.match(replaceToml("notes = '''\n[mcp_servers.pharo]\n'''\n"), /'''\n\n\[mcp_servers\.pharo\]\ncommand = "new-server"/);
});

test("replacing a Codex server that changes the way to reach it drops the keys only the old way takes", () => {
  const local = [
    "[mcp_servers.pharo]",
    'command = "old"',
    'args = ["x"]',
    'cwd = "/tmp"',
    'env_vars = ["B"]',
    "startup_timeout_sec = 30",
    "",
    "[mcp_servers.pharo.env]",
    'A = "1"',
    "",
  ].join("\n");
  assert.equal(
    addServerEntry(local, { servers: toml, name: "pharo", entry: codexEntry, replace: true }),
    '[mcp_servers.pharo]\nurl = "http://127.0.0.1:4000"\nenabled = true\nrequired = true\ntool_timeout_sec = 1800\nstartup_timeout_sec = 30\n',
  );
  const http = [
    "[mcp_servers.pharo]",
    'url = "http://old"',
    'bearer_token_env_var = "TOKEN"',
    'http_headers = { A = "b" }',
    "tool_timeout_sec = 600",
    "",
    "[mcp_servers.pharo.env_http_headers]",
    'X = "Y"',
    "",
  ].join("\n");
  assert.equal(
    replaceToml(http),
    '[mcp_servers.pharo]\ncommand = "new-server"\nargs = ["mcp"]\nstartup_timeout_sec = 60\ntool_timeout_sec = 600\n',
  );
});

test("replacing an entry that sets keys of both ways keeps only those of the new entry's way", () => {
  const both = JSON.stringify({ mcpServers: { pharo: { type: "http", url: "http://old", headers: { A: "1" }, env: { B: "2" }, timeout: 5 } } });
  assert.deepEqual(
    JSON.parse(addServerEntry(both, { servers: json, name: "pharo", entry: hosts.agents.local(["new"]), replace: true })).mcpServers.pharo,
    { type: "stdio", command: "new", args: [], env: { B: "2" }, timeout: 5 },
  );
  assert.deepEqual(
    JSON.parse(addServerEntry(both, { servers: json, name: "pharo", entry, replace: true })).mcpServers.pharo,
    { type: "http", url, headers: { A: "1" }, timeout: 5 },
  );
  const codex = [
    "[mcp_servers.pharo]",
    'url = "http://old"',
    'bearer_token_env_var = "TOKEN"',
    "tool_timeout_sec = 600",
    "",
    "[mcp_servers.pharo.env]",
    'A = "1"',
    "",
  ].join("\n");
  assert.equal(
    replaceToml(codex),
    '[mcp_servers.pharo]\ncommand = "new-server"\nargs = ["mcp"]\nstartup_timeout_sec = 60\ntool_timeout_sec = 600\n\n[mcp_servers.pharo.env]\nA = "1"\n',
  );
});

test("a key set to undefined is left out of the entry", () => {
  const sparse = { type: "http", url, headers: undefined, oauth: { scope: undefined } };
  const written = addServerEntry(undefined, { servers: json, name: "pharo", entry: sparse });
  assert.deepEqual(JSON.parse(written).mcpServers.pharo, { type: "http", url, oauth: {} });
  assert.equal(addServerEntry(written, { servers: json, name: "pharo", entry: sparse }), undefined);
  const table = addServerEntry(undefined, { servers: toml, name: "pharo", entry: { ...codexEntry, env: undefined } });
  assert.equal(addServerEntry(table, { servers: toml, name: "pharo", entry: codexEntry }), undefined);
});
