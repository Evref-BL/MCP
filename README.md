# MCP for Pharo

[![Pharo](https://img.shields.io/badge/Pharo-9--15-%23aac9ff.svg)](https://github.com/pharo-project/Pharo)
[![CI](https://github.com/Evref-BL/MCP/actions/workflows/ci.yml/badge.svg?branch=main&event=push)](https://github.com/Evref-BL/MCP/actions/workflows/ci.yml?query=branch%3Amain+event%3Apush)
[![Coverage Status](https://coveralls.io/repos/github/Evref-BL/MCP/badge.svg?branch=main)](https://coveralls.io/github/Evref-BL/MCP?branch=main)

MCP is an in-image [Model Context Protocol](https://modelcontextprotocol.io/)
server for Pharo. It lets MCP clients inspect and change the running image
through Pharo-aware tools for packages, classes, methods, tests, repositories,
change history, debugging, and UI inspection.

MCP works through the Pharo ecosystem—compilation, refactorings, Renraku,
SUnit, Iceberg, Metacello, Epicea, and Spec—rather than patching exported Tonel
files as plain text.

## Supported Versions

Protocol revisions `2025-03-26`, `2025-06-18`, `2025-11-25` and `2026-07-28`
are supported, each answered in its own shape.

## Install And Start

Load MCP in a supported image:

```smalltalk
Metacello new
   baseline: 'MCP';
   repository: 'github://Evref-BL/MCP:v4.x.x/src';
   onConflictUseIncoming;
   load.
```

That loads the `default` group. To choose the groups, send `load:` with their
names in place of `load`. The baseline groups are:

- `Core`: the server, its transport and schema machinery, and the catalog
  tools it dispatches through
- `IDE`: the image tools — classes, methods, packages, tests, critiques,
  repositories, change history, debugging
- `UI`: the world-menu windows and the inspector tabs
- `Telemetry`: the OpenTelemetry backend
- `Tests`: the tests of `Core` and `IDE`; `UI Tests` and `Telemetry Tests` hold
  those of `UI` and `Telemetry`
- `default`: `Core`, `IDE` and `UI`
- `all`: every group, the tests included

An image without a display has no use for `UI` and loads `#( 'Core' 'IDE' )`.
A project embedding the server and serving tools of its own loads `Core` alone,
which leaves out the image tools and everything behind them. Loading its package
is all its tools need: a tool that names itself is in the catalog.
[Building on MCP](docs/user/building-on-mcp.md) walks through
a tool, a resource and a prompt of your own, and shows how a project's baseline
depends on a release of MCP.

Start the Streamable HTTP server:

```smalltalk
MCP startOnPort: 4000.
```

[Getting started](docs/user/getting-started.md#start-and-stop) says what it
answers when the image already has a server there.

Connect a local MCP client to `http://127.0.0.1:4000`. Client configuration
formats differ; see [Getting started](docs/user/getting-started.md) for setup
and first calls.

## Documentation

- [Documentation index](docs/README.md)
- [Getting started](docs/user/getting-started.md)
- [Building on MCP](docs/user/building-on-mcp.md)
- [Configuring every server](docs/user/configuration.md)
- [Observability and UI](docs/user/observability.md)
- [Tool reference](docs/user/tool-reference.md)
- [Agent hosts](docs/user/agent-hosts.md)
- [Developing MCP](docs/developing-mcp.md)

## Agent Templates

Install the guide, the skills and the server's entry into the current
project, for any agent host:

```sh
npx @evref-bl/pharo-mcp install
```

It writes what most hosts read: the skills in `.agents/skills`, the guide
pointed to from `AGENTS.md`, and the server in `.mcp.json`. A host that keeps
them elsewhere, Claude Code among them, takes `--host`; [Agent
hosts](docs/user/agent-hosts.md) lists them, says what each install writes, and
how a Node integration installs the guidance alone.

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) says how to report a problem and propose a
change. Live behavior must be verified in an image; source inspection alone
is not enough. Start with [AGENTS.md](AGENTS.md) and
[Developing MCP](docs/developing-mcp.md).
