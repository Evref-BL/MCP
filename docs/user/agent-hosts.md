# Agent Hosts

`npx @evref-bl/pharo-mcp install`, run in a project, writes three things there:

- the guide, `pharo.AGENTS.md`, and the skills, beside it in `skills/`;
- a block in the host's instructions file telling the agent to read the guide
  when the task uses Pharo, replaced on the next install and leaving the rest
  of the file alone;
- the server's entry, `pharo` at `http://127.0.0.1:4000`, in the host's
  project MCP file. A file that exists keeps its other keys and its line
  endings. One that does not parse, such as JSON with comments, or that names
  another `pharo` server, is refused before anything is written, with the
  entry to put in by hand.

With no `--host`, it writes the conventions most hosts read: the skills in
`.agents/skills`, the guide pointed to from `AGENTS.md`, and the server in a
root `.mcp.json`. A host that reads the first two but not `.mcp.json` takes
the server in its own MCP settings, as Streamable HTTP at
`http://127.0.0.1:4000`.

A host that keeps them elsewhere takes `--host`, as its documentation places
them:

| `--host` | Guide and skills | Instructions | Server |
| --- | --- | --- | --- |
| *(none)* | `.agents` | `AGENTS.md` | `.mcp.json` |
| `claude` | `.claude` | `CLAUDE.md` | `.mcp.json` |
| `codex` | `.codex` | `AGENTS.md` | `.codex/config.toml` |
| `opencode` | `.opencode` | `AGENTS.md` | `opencode.json` or `opencode.jsonc` |
| `copilot` | `.github` | `AGENTS.md` | `.mcp.json` |
| `cursor` | `.agents` | `AGENTS.md` | `.cursor/mcp.json` |
| `devin` | `.agents` | `AGENTS.md` | `.devin/mcp_config.json` |
| `factory` | `.agents` | `AGENTS.md` | `.factory/mcp.json` |
| `gemini` | `.agents` | `GEMINI.md` | `.gemini/settings.json` |
| `antigravity` | `.agents` | `AGENTS.md` | `.agents/mcp_config.json` |
| `junie` | `.agents` | `AGENTS.md` | `.junie/mcp/mcp.json` |
| `kiro` | `.kiro` | `AGENTS.md` | `.kiro/settings/mcp.json` |
| `qwen` | `.agents` | `AGENTS.md` | `.qwen/settings.json` |
| `amp` | `.agents` | `AGENTS.md` | `.amp/settings.json` |
| `zed` | `.agents` | `AGENTS.md` | `.zed/settings.json` |
| `juggler` | `.agents` | `AGENTS.md` | `.juggler/mcp.json` |

Some hosts start a project's server only once the project is trusted or the
server approved, such as Codex, Amp, Zed and Juggler; the host asks, or
`install` says how.

OpenCode reads both `opencode.json` and `opencode.jsonc`, comments included,
and merges them: the entry goes into the one that lists the server already,
else the one that is plain JSON, else a new file beside one with comments. A
file with comments that lists it is left to you, with the entry to put in its
place. The entry goes under `mcp.servers`, which OpenCode reads since 1.18.24,
or directly under `mcp` in a file that already lists its servers there.

If the image serves on another port, change the address in the entry.

Node integrations with a transport of their own install the guide, the skills
and the block without the server's entry:

```js
import { installGuidance } from "@evref-bl/pharo-mcp";

installGuidance({ cwd: process.cwd() });
```

It takes the same `host`. An integration that places the files itself reads
them from `templateDirectory()`, the package's `templates` directory, which
holds `pharo.AGENTS.md`, the guide, and `pharo-skills/<name>/SKILL.md`, the
skills. The guide routes to the skills as `skills/<name>/SKILL.md`; an
integration that installs them under other paths rewrites those routes.

An integration that writes entries of its own reads the hosts from
`@evref-bl/pharo-mcp/hosts`: for each, the directory an install writes skills
to and others it reads them from, its instructions file, where it reads
servers, and its entry for a server over HTTP or started as a local command.

```js
import { hosts } from "@evref-bl/pharo-mcp/hosts";

hosts.gemini.local(["my-server", "mcp"]); // { command: "my-server", args: ["mcp"] }
```

`@evref-bl/pharo-mcp/host-config` adds such an entry to a host's server file
as `install` does. It edits the file's text, JSON or TOML, and leaves reading
and writing the file to the integration. `serverFile` picks which of the
host's files a server of that name goes into: the one that lists it already,
so that a host merging its files never takes keys of two entries.
`addServerEntry` answers that file's text with the entry added, or undefined
when the file holds it already, keys a person added to it included. A TOML file keeps everything else it holds, comments
included. A JSON file is written again from its keys and values as JSON reads
them, in its own indentation and line endings, so a key written twice, the
place of keys that are integers and the digits of a number too large for a
double are not kept. A file that does not parse, that names another server of that
name, or whose servers cannot take one more where they are, throws a
`ServerEntryRefusal` whose message shows the entry to put in by hand, and
says whether it goes in place of the server the file lists or beside its
other servers; its `instruction` says which.

```js
import fs from "node:fs";
import { hosts } from "@evref-bl/pharo-mcp/hosts";
import { addServerEntry, serverFile } from "@evref-bl/pharo-mcp/host-config";

const { servers } = hosts.codex;
const read = (file) => (fs.existsSync(file) ? fs.readFileSync(file, "utf8") : undefined);
const file = serverFile(servers, read, "my-server");
const text = addServerEntry(read(file), { servers, name: "my-server", entry: hosts.codex.local(["my-server", "mcp"]), file });
if (text !== undefined) {
  fs.writeFileSync(file, text);
}
```

An integration that upgrades its own server passes `replace: true`. An entry
of that name then takes the new entry's keys that say how to reach the
server, those `transportKeys` lists, such as `command`, `args` and `url`, and
keeps every other key it sets, such as a timeout, where it is; the new
entry's other keys are added where it sets none. The keys only the other way
to reach the server takes, a command or a URL, go too, as the host's
`servers.transports` lists them, such as `env` for an entry with a URL. In
TOML that entry is a table, whose subtables stay unless they hold a key that
goes; an entry written inline or as dotted keys is refused unless it holds the
new one already. In JSON, an entry at the older place a host still reads moves
to its own.
