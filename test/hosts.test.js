import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import { hosts, serversPlace, valueAt } from "../node/hosts.js";

const url = "http://127.0.0.1:4000";
const command = ["npx", "--yes", "server", "mcp"];

test("the package exports the hosts as @evref-bl/pharo-mcp/hosts", async () => {
  assert.equal((await import("@evref-bl/pharo-mcp/hosts")).hosts, hosts);
});

test("the hosts module imports nothing, so a copy of it runs as it is", () => {
  const source = fs.readFileSync(new URL("../node/hosts.js", import.meta.url), "utf8");
  assert.doesNotMatch(source, /^\s*import\b|\bfrom\s*["']|\bimport\(|\brequire\(/m);
});

test("the hosts are frozen, so an importer changes no install", () => {
  assert.throws(() => hosts.claude.servers.path.push("nested"), TypeError);
  assert.throws(() => { hosts.opencode.servers.older.keys.enabled = false; }, TypeError);
  assert.throws(() => { hosts.zed = {}; }, TypeError);
});

for (const [name, host] of Object.entries(hosts)) {
  test(`${name} says where it reads everything, and how it reaches a server`, () => {
    assert.equal(typeof host.name, "string");
    assert.notEqual(host.skills.length, 0);
    for (const directory of [...host.skills, host.instructions, ...host.servers.files]) {
      assert.equal(path.posix.normalize(directory), directory);
      assert.equal(path.posix.isAbsolute(directory), false);
    }
    assert.ok(["json", "toml"].includes(host.servers.format));
    assert.notEqual(host.servers.path.length, 0);
    assert.ok(Object.values(host.http(url)).includes(url));
    const local = host.local(command);
    assert.ok(local.command === command[0] || local.command === command);
    assert.equal(JSON.stringify(local).includes(JSON.stringify(url)), false);
  });

  test(`${name} says which keys only one way of reaching a server takes, and its entries set one`, () => {
    const { local, http } = host.servers.transports;
    const only = (keys, other) => keys.filter((key) => !other.includes(key));
    assert.ok(only(http, local).some((key) => Object.hasOwn(host.http(url), key)));
    assert.ok(only(local, http).some((key) => Object.hasOwn(host.local(command), key)));
  });
}

test("a file keeps its servers at the host's place", () => {
  const { servers } = hosts.opencode;
  assert.deepEqual(serversPlace(servers, {}, "pharo"), { path: ["mcp", "servers"], keys: {} });
  assert.deepEqual(serversPlace(servers, { mcp: { pharo: {} } }, "pharo"), { path: ["mcp", "servers"], keys: {} });
  assert.deepEqual(serversPlace(servers, { mcp: { timeout: {}, other: {} } }, "pharo"), { path: ["mcp", "servers"], keys: {} });
  assert.deepEqual(serversPlace(hosts.agents.servers, { other: {} }, "pharo"), { path: ["mcpServers"], keys: {} });
});

test("a file listing servers at the older place keeps them there", () => {
  assert.deepEqual(serversPlace(hosts.opencode.servers, { mcp: { other: {} } }, "pharo"), {
    path: ["mcp"],
    keys: { enabled: true },
  });
});

test("valueAt follows a path, and stops where a key is missing", () => {
  assert.equal(valueAt({ a: { b: 1 } }, ["a", "b"]), 1);
  assert.equal(valueAt({ a: 1 }, ["a", "b"]), undefined);
  assert.equal(valueAt({ "amp.mcpServers": 2 }, ["amp.mcpServers"]), 2);
});
