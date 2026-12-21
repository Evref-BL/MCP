# Configuring Every Server

You configure every MCP server you run in one file, `config.json`, whatever
started its image. It lives in MCP's folder of your configuration:

- `$XDG_CONFIG_HOME/pharo-mcp/config.json` when `XDG_CONFIG_HOME` is an
  absolute path;
- else `%APPDATA%\pharo-mcp\config.json` on Windows;
- else `~/.config/pharo-mcp/config.json`.

It is the folder of [`otel.env`](observability.md), which configures
telemetry.

The file has one section for each thing a server offers: tools, prompts and
resources.

```json
{
  "tools": {
    "remove": ["evaluate"],
    "advertise": ["test_coverage_run"],
    "unadvertise": ["critique_run"]
  },
  "prompts": {
    "add": [
      {
        "name": "review",
        "description": "Review one class.",
        "arguments": [{ "name": "class", "required": true }],
        "messages": [{ "role": "user", "text": "Review {{class}} and say what you would change." }]
      }
    ]
  },
  "resources": {
    "remove": ["pharo://image/metadata"],
    "add": [
      { "uri": "file:///Users/me/conventions.md", "mimeType": "text/markdown" },
      { "uri": "notes://team", "text": "We name tests after the behaviour they check." }
    ]
  }
}
```

A server reads the file when it starts, and again when an image saved with a
running server starts again. A running server keeps what it has until then.

## Removing

`remove` takes entries out of the server's catalog. Name a tool or a prompt
by its name, a resource by its URI, and a resource template by its URI
template. `"*"` names every entry, also those of packages loaded after the
server started.

A removed tool is not in `tools/list`, `tool_search` and `tool_get` do not
find it, and no client can call it. A removed prompt or resource is not
listed, and no client can get or read it. `"remove": "*"` in `tools` leaves a
server no tools, not even `tool_search`.

## Advertising tools

A tool in the catalog is **registered**: callable by name, and found with
`tool_search` and `tool_get`. An **advertised** tool is also in `tools/list`,
the list a client shows a model up front.
[Shaping the server's surface](building-on-mcp.md#shaping-the-servers-surface)
says which tools are advertised by default.

`advertise` and `unadvertise` move tools across those defaults. A name in both
lists keeps its default. `"*"` names every tool, and a name written out wins
over it. This lists every tool but one:

```json
{
  "tools": {
    "advertise": "*",
    "unadvertise": ["critique_run"]
  }
}
```

A tool you remove cannot be advertised.

## Adding prompts and resources

`add` defines prompts and resources in the file itself.

A prompt needs a `name`. It may have a `title`, a `description`, `arguments`
and `messages`.

- An argument has a `name`, and may have a `description` and
  `"required": true`.
- A message has a `role`, `user` or `assistant`, and a `text`. The role is
  `user` when you leave it out.
- In a text, `{{class}}` stands for the value of the argument `class`, or for
  nothing when a client does not give one. Other braces stay as you wrote
  them.

A resource needs a `uri`. It may have a `name`, a `title`, a `description`
and a `mimeType`. Write the URI as it reads: an accented letter or a space
needs no escape. The server lists it in the form clients send back: escaped,
and for a `file:` URI, without a host or `.` and `..` segments.

- With a `text`, the resource answers that text.
- Without one, its URI is a `file:` URI, and the resource answers the text of
  that file. The server reads the file each time a client reads the
  resource, so an edit shows at once. While the file is missing, the
  resource is listed, and reading it answers that the resource is not found.

`remove` applies to what the server finds in its image, never to what `add`
adds. So `"remove": "*"` with an `add` list leaves exactly your entries. An
entry you add replaces one of the same name or URI. When two entries you add
have the same name or URI, the first one counts.

Tools take no `add`. Loading a package is what adds a tool: a server serves
every tool class its image holds. To have your own tools in every image, load
your project into each image.

## What a server's code chose

The file changes a server's defaults, not what its code chose:

- An entry the code adds (`addTool:`, `addPrompt:`, `addResource:`) stays,
  even when the file removes it.
- A tool the code gives as a class or an instance to advertise it stays.
- When the code adds an entry under a name or URI the file adds, the code's
  entry is served.
- A catalog built with `onlyTools:`, `onlyPrompts:` or `onlyResources:` is
  exactly what its code says, and the file changes nothing in it.

[Building on MCP](building-on-mcp.md) shows these calls.

## How the file is read

Nothing in the file stops a server.

- A file that is missing, cannot be read, or is not a JSON object changes
  nothing.
- A name no entry has changes nothing, since the entry may come from a project
  the image does not load.
- A single value stands for a list of one, and a message may be a plain text,
  which is a user's message.
- An entry that makes no sense is left out: a prompt with no name, or with a
  message of another role or with no text; a resource with no URI, with a
  URI that is not valid Unicode, or with neither a text nor a `file:` URI.

Earlier releases read the tools' lists from `tools.json` in the same folder.
Move them into `config.json`, under `tools`. A server reads `tools.json` only
when `config.json` has no `tools` section.
