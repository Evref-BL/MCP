# Agent Guide For MCP-Pharo

This repository implements the image-side MCP server for Pharo. These rules are
for developing MCP itself; users of a released server should start with
`docs/user/getting-started.md` or install the published template package.

## Read First

- Image, Tonel, Iceberg and Git are separate states. Do not infer live-image
  behavior from Tonel source alone.
- Prefer dedicated Pharo MCP tools over `evaluate`, and find them with the
  host's tool search, or with `tool_search` where the image lists it.
- Use live images or externally mutating workflows only with an approved image,
  repository, and cleanup boundary.

## Context Loading

- Before MCP source, tests, schemas, packaging, developer docs, or
  verification: read `docs/developing-mcp.md`.
- Before Pharo source changes: read
  `templates/pharo-skills/pharo-coding/SKILL.md`.
- Before changing how a tool answers: read `docs/user/tool-reference.md`,
  which says how the tools answer and what they do when a call is not simply
  a success.
- For a tool's own contract, ask the server with `tool_get`.
- `templates/` holds the guidance this repository installs into other
  projects: the guide, and in `pharo-skills/` the skills with their own
  triggers. It says nothing about this project in particular.
- That guidance and `README.md` describe behavior, not the implementation as it
  stands. Counting the classes in a group, the tools in a package or the
  entries in a page, and listing the advertised tools, all go stale without
  failing anything. Name what answers the question — the baseline group,
  `tools/list`, the tool's own contract through `tool_get` — and leave the
  number to whoever asks. A number is fine in a test whose assertion states it.

## Project Facts

- Source: `src/`; baseline: `src/BaselineOfMCP/BaselineOfMCP.class.st`.
- Supported versions and the checks to run: `docs/developing-mcp.md`.

## Issues and pull requests

Read `CONTRIBUTING.md` before opening either. `gh issue create --body` and
`gh pr create --body` skip the forms in `.github/`: write their headings
yourself.
