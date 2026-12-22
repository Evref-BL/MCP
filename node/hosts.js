/**
 * The agent hosts that read a project's skills, instructions and MCP servers
 * from files of their own, each as its documentation, or its source, says.
 * An installer picks among these facts; how it writes, compares or replaces
 * what it finds is its own.
 *
 * - `name`: what the host calls itself.
 * - `skills`: the project directory an install writes skills to, then other
 *   directories the host reads them from.
 * - `instructions`: the instructions file it reads at the project's root.
 * - `servers`: where it reads the project's MCP servers: the `files` it reads,
 *   the one a new entry goes in first, their `format`, the `path` of keys to
 *   the map of servers, and what a file written from nothing starts with,
 *   `base`.
 *   `older`, when present, is a place the host still reads servers from; see
 *   `serversPlace`.
 *   `transports`: the keys an entry takes for each way of reaching a server,
 *   `local` and `http`, that the other way does not; a replacing entry
 *   drops those of the way it does not take.
 * - `http(url)`: its entry for a server it reaches over Streamable HTTP.
 * - `local(command)`: its entry for a server it starts, `command` being the
 *   program and its arguments.
 * - `startsInProject`: it starts a server in the project's directory.
 * - `notice`: what a person still does before it starts the server.
 *
 * `agents` is not a host: it is the conventions most hosts read.
 *
 * The module imports nothing, so a copy of it runs as it is. Its objects are
 * frozen: an importer that changed one would change every install.
 */

const commandAndArgs = (command) => ({ command: command[0], args: command.slice(1) });
const stdio = (command) => ({ type: "stdio", ...commandAndArgs(command) });
const typedHttp = (url) => ({ type: "http", url });
const plainUrl = (url) => ({ url });
const httpUrl = (url) => ({ httpUrl: url });

/** The keys most hosts read for a server they start and for one over HTTP. */
const commonTransports = {
  local: ["command", "args", "env", "envFile", "cwd"],
  http: ["url", "headers"],
};

function json(file, path, transports = commonTransports) {
  return { files: [file], format: "json", path: [path], transports };
}

// httpUrl for Streamable HTTP, url for SSE.
const geminiTransports = { local: commonTransports.local, http: ["httpUrl", "url", "headers"] };

const mcpJson = json(".mcp.json", "mcpServers", {
  local: commonTransports.local,
  http: [...commonTransports.http, "headersHelper", "oauth"],
});

/**
 * Codex gives a server 30 seconds to start and a call 5 minutes: a first
 * start may download the server, and running tests or loading code can take
 * longer.
 */
const codexCallWait = { tool_timeout_sec: 1800 };

/** Antigravity gives a call 3 minutes; running tests or loading code takes longer. */
const antigravityCallWait = { timeoutSeconds: 1800 };

function frozen(value) {
  if (typeof value === "object" && value !== null) {
    Object.values(value).forEach(frozen);
    Object.freeze(value);
  }
  return value;
}

export const hosts = frozen({
  agents: {
    name: "any host",
    skills: [".agents/skills"],
    instructions: "AGENTS.md",
    servers: mcpJson,
    http: typedHttp,
    local: stdio,
  },
  claude: {
    name: "Claude Code",
    skills: [".claude/skills"],
    instructions: "CLAUDE.md",
    servers: mcpJson,
    http: typedHttp,
    local: stdio,
  },
  codex: {
    name: "Codex",
    skills: [".codex/skills", ".agents/skills"],
    instructions: "AGENTS.md",
    servers: {
      files: [".codex/config.toml"],
      format: "toml",
      path: ["mcp_servers"],
      // Codex refuses its whole configuration for a key of the other way.
      transports: {
        local: ["command", "args", "env", "env_vars", "cwd"],
        http: ["url", "bearer_token", "bearer_token_env_var", "http_headers", "env_http_headers", "oauth_resource"],
      },
    },
    // Required, so that a session started while the server is down says so.
    http: (url) => ({ enabled: true, required: true, url, ...codexCallWait }),
    local: (command) => ({ ...commandAndArgs(command), startup_timeout_sec: 60, ...codexCallWait }),
    startsInProject: true,
  },
  opencode: {
    name: "OpenCode",
    skills: [".opencode/skills", ".agents/skills"],
    instructions: "AGENTS.md",
    servers: {
      files: ["opencode.json", "opencode.jsonc"],
      format: "json",
      path: ["mcp", "servers"],
      base: { $schema: "https://opencode.ai/config.json" },
      // Its older shape: servers directly under mcp, which keeps no other key
      // the newer shape has there, each switched on by `enabled`. Every
      // version reads it; the newer shape, OpenCode 1.18.24 and later.
      older: { path: ["mcp"], newer: ["servers", "timeout"], keys: { enabled: true } },
      transports: { local: ["command", "environment"], http: ["url", "headers", "oauth"] },
    },
    http: (url) => ({ type: "remote", url }),
    local: (command) => ({ type: "local", command }),
    startsInProject: true,
  },
  copilot: {
    name: "Copilot",
    skills: [".github/skills"],
    instructions: "AGENTS.md",
    servers: mcpJson,
    http: typedHttp,
    local: stdio,
  },
  cursor: {
    name: "Cursor",
    skills: [".agents/skills"],
    instructions: "AGENTS.md",
    servers: json(".cursor/mcp.json", "mcpServers"),
    http: plainUrl,
    local: stdio,
  },
  devin: {
    name: "Devin",
    skills: [".agents/skills"],
    instructions: "AGENTS.md",
    servers: json(".devin/mcp_config.json", "mcpServers"),
    http: plainUrl,
    local: commandAndArgs,
  },
  factory: {
    name: "Factory Droid",
    skills: [".agents/skills"],
    instructions: "AGENTS.md",
    servers: json(".factory/mcp.json", "mcpServers"),
    http: typedHttp,
    local: stdio,
  },
  gemini: {
    name: "Gemini CLI",
    skills: [".agents/skills"],
    instructions: "GEMINI.md",
    servers: json(".gemini/settings.json", "mcpServers", geminiTransports),
    http: httpUrl,
    local: commandAndArgs,
  },
  antigravity: {
    name: "Antigravity",
    skills: [".agents/skills"],
    instructions: "AGENTS.md",
    servers: json(".agents/mcp_config.json", "mcpServers", {
      local: commonTransports.local,
      // url, or serverUrl in its older entries.
      http: [...commonTransports.http, "serverUrl", "oauth"],
    }),
    http: (url) => ({ url, ...antigravityCallWait }),
    local: (command) => ({ ...commandAndArgs(command), ...antigravityCallWait }),
  },
  junie: {
    name: "Junie",
    skills: [".agents/skills"],
    instructions: "AGENTS.md",
    servers: json(".junie/mcp/mcp.json", "mcpServers"),
    http: plainUrl,
    local: commandAndArgs,
    startsInProject: true,
  },
  kiro: {
    name: "Kiro",
    skills: [".kiro/skills"],
    instructions: "AGENTS.md",
    servers: json(".kiro/settings/mcp.json", "mcpServers"),
    http: plainUrl,
    local: commandAndArgs,
  },
  qwen: {
    name: "Qwen Code",
    skills: [".agents/skills"],
    instructions: "AGENTS.md",
    servers: json(".qwen/settings.json", "mcpServers", geminiTransports),
    http: httpUrl,
    local: commandAndArgs,
  },
  amp: {
    name: "Amp",
    skills: [".agents/skills"],
    instructions: "AGENTS.md",
    // One key, dot included: Amp's settings are flat.
    servers: json(".amp/settings.json", "amp.mcpServers"),
    http: plainUrl,
    local: commandAndArgs,
    notice: "Amp starts a project's server once approved: run `amp mcp approve pharo`.",
  },
  zed: {
    name: "Zed",
    skills: [".agents/skills"],
    instructions: "AGENTS.md",
    servers: json(".zed/settings.json", "context_servers"),
    http: plainUrl,
    local: commandAndArgs,
    // Its source starts a server in the worktree, and sends no roots.
    startsInProject: true,
  },
  juggler: {
    name: "Juggler",
    skills: [".agents/skills", ".juggler/skills"],
    instructions: "AGENTS.md",
    servers: json(".juggler/mcp.json", "mcpServers", {
      local: ["command", "args", "env"],
      http: ["url", "headers", "oauth"],
    }),
    // Both say their transport, so that an entry replacing another's changes it.
    http: (url) => ({ transport: "http", url }),
    local: (command) => ({ transport: "stdio", ...commandAndArgs(command) }),
    notice: "Juggler starts a project's server once trusted: trust it in Settings, MCP servers.",
  },
});

function isObject(value) {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

/** The value at `path` in `config`, undefined where a key is missing. */
export function valueAt(config, path) {
  return path.reduce((value, key) => (isObject(value) ? value[key] : undefined), config);
}

/**
 * Where a server file, as parsed, keeps its servers: the `path` of keys to
 * them, and the `keys` an entry takes there besides the host's own. That is
 * the host's place, or its older one for a file that already lists servers
 * there, other than `name`, and nothing of the newer shape.
 */
export function serversPlace(servers, config, name) {
  const { older } = servers;
  const there = older ? valueAt(config, older.path) : undefined;
  const listsOlder = isObject(there)
    && !older.newer.some((key) => key in there)
    && Object.keys(there).some((key) => key !== name);
  return listsOlder ? { path: older.path, keys: older.keys } : { path: servers.path, keys: {} };
}
