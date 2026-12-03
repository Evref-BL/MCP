import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

/** Where the image's server listens, as the templates and every entry below name it. */
export const serverAddress = "http://127.0.0.1:4000";

/**
 * Where a server entry goes in a JSON file: under `key`, as `pharo`, with
 * `base` the content of a file written from nothing.
 */
function jsonServer(file, key, entry, base = {}) {
  return { kind: "json", file, key, entry, base };
}

const claudeShape = { type: "http", url: serverAddress };

/**
 * The hosts, each as the files it documents: `directory` holds the guide and
 * the skills, `guide` is the instructions file the block pointing to the
 * guide goes into, `server` the project file naming the server. The default,
 * `agents`, writes the conventions most hosts read.
 */
const hosts = {
  agents: {
    directory: ".agents",
    guide: "AGENTS.md",
    server: jsonServer(".mcp.json", "mcpServers", claudeShape),
  },
  claude: {
    directory: ".claude",
    guide: "CLAUDE.md",
    server: jsonServer(".mcp.json", "mcpServers", claudeShape),
  },
  codex: {
    directory: ".codex",
    guide: "AGENTS.md",
    server: { kind: "toml", file: ".codex/config.toml", template: ".codex/config.toml", table: "[mcp_servers.pharo]" },
  },
  opencode: {
    directory: ".opencode",
    guide: "AGENTS.md",
    server: jsonServer("opencode.json", "mcp", { type: "remote", url: serverAddress, enabled: true }, {
      $schema: "https://opencode.ai/config.json",
    }),
  },
  copilot: {
    directory: ".github",
    guide: "AGENTS.md",
    server: jsonServer(".mcp.json", "mcpServers", claudeShape),
  },
  cursor: {
    directory: ".agents",
    guide: "AGENTS.md",
    server: jsonServer(".cursor/mcp.json", "mcpServers", { url: serverAddress }),
  },
  devin: {
    directory: ".agents",
    guide: "AGENTS.md",
    server: jsonServer(".devin/mcp_config.json", "mcpServers", { url: serverAddress }),
  },
  factory: {
    directory: ".agents",
    guide: "AGENTS.md",
    server: jsonServer(".factory/mcp.json", "mcpServers", claudeShape),
  },
  gemini: {
    directory: ".agents",
    guide: "GEMINI.md",
    server: jsonServer(".gemini/settings.json", "mcpServers", { httpUrl: serverAddress }),
  },
  junie: {
    directory: ".agents",
    guide: "AGENTS.md",
    server: jsonServer(".junie/mcp/mcp.json", "mcpServers", { url: serverAddress }),
  },
  kiro: {
    directory: ".kiro",
    guide: "AGENTS.md",
    server: jsonServer(".kiro/settings/mcp.json", "mcpServers", { url: serverAddress }),
  },
  qwen: {
    directory: ".agents",
    guide: "AGENTS.md",
    server: jsonServer(".qwen/settings.json", "mcpServers", { httpUrl: serverAddress }),
  },
  amp: {
    directory: ".agents",
    guide: "AGENTS.md",
    server: jsonServer(".amp/settings.json", "amp.mcpServers", { url: serverAddress }),
    notice: "Amp starts a project's server once approved: run `amp mcp approve pharo`.",
  },
  zed: {
    directory: ".agents",
    guide: "AGENTS.md",
    server: jsonServer(".zed/settings.json", "context_servers", { url: serverAddress }),
  },
};

/** The default host, for an install that names none. */
export const defaultHost = "agents";

/** The hosts an install may name, the default first. */
export const hostNames = Object.keys(hosts);

const managedBlock = {
  begin: "<!-- pharo-mcp:begin -->",
  end: "<!-- pharo-mcp:end -->",
};

export function templateDirectory() {
  return path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../templates");
}

function hostConfiguration(host = defaultHost) {
  const configuration = hosts[String(host).trim().toLowerCase()];
  if (!configuration) {
    throw new Error(`Unknown agent host: ${host}. Use one of ${hostNames.join(", ")}, or name none for any other host.`);
  }
  return configuration;
}

function filesIn(directory) {
  return fs.readdirSync(directory, { withFileTypes: true }).flatMap((entry) => {
    const source = path.join(directory, entry.name);
    return entry.isDirectory() ? filesIn(source) : [source];
  });
}

// A skill's agents/openai.yaml is Codex's, which reads .codex/skills and .agents/skills.
function readsOpenAiMetadata(configuration) {
  return configuration.directory === ".codex" || configuration.directory === ".agents";
}

function directoryPlan(sourceRelativePath, targetRelativePath, configuration) {
  const sourceDirectory = path.join(templateDirectory(), sourceRelativePath);
  return filesIn(sourceDirectory).filter((source) =>
    readsOpenAiMetadata(configuration) || !source.endsWith(`${path.sep}agents${path.sep}openai.yaml`)
  ).map((source) => ({
    source,
    target: path.join(targetRelativePath, path.relative(sourceDirectory, source)),
  }));
}

function guidancePlan(configuration) {
  return [
    {
      source: path.join(templateDirectory(), "pharo.AGENTS.md"),
      target: path.join(configuration.directory, "pharo.AGENTS.md"),
    },
    ...directoryPlan("pharo-skills", path.join(configuration.directory, "skills"), configuration),
  ];
}

function absolutePlan(cwd, plan) {
  return plan.map(({ source, target }) => ({ source, target: path.resolve(cwd, target) }));
}

function assertCompatible(plan) {
  for (const { source, target } of plan) {
    if (!fs.existsSync(target)) {
      continue;
    }
    if (!fs.statSync(target).isFile() || !fs.readFileSync(source).equals(fs.readFileSync(target))) {
      throw new Error(`Refusing to replace existing file: ${target}`);
    }
  }
}

function copyMissing(plan) {
  for (const { source, target } of plan) {
    if (fs.existsSync(target)) {
      continue;
    }
    fs.mkdirSync(path.dirname(target), { recursive: true });
    fs.copyFileSync(source, target);
    fs.chmodSync(target, fs.statSync(source).mode & 0o777);
  }
}

function bridgeContent(directory) {
  return `${managedBlock.begin}\nWhen the task uses Pharo, read \`${directory}/pharo.AGENTS.md\` before acting.\n${managedBlock.end}\n`;
}

function updatedGuide(current, block) {
  const starts = current.includes(managedBlock.begin);
  const ends = current.includes(managedBlock.end);
  if (starts !== ends) {
    throw new Error("The existing Pharo MCP instruction block is incomplete.");
  }
  if (starts) {
    const expression = new RegExp(`${managedBlock.begin}[\\s\\S]*?${managedBlock.end}\\n?`);
    return current.replace(expression, block);
  }
  return current ? `${current.trimEnd()}\n\n${block}` : block;
}

function guidePlan(cwd, configuration) {
  const target = path.join(cwd, configuration.guide);
  const current = fs.existsSync(target) ? fs.readFileSync(target, "utf8") : "";
  return { target, content: updatedGuide(current, bridgeContent(configuration.directory)) };
}

function writeFile({ target, content }) {
  fs.mkdirSync(path.dirname(target), { recursive: true });
  fs.writeFileSync(target, content);
}

function canonical(value) {
  if (Array.isArray(value)) {
    return value.map(canonical);
  }
  return isObject(value)
    ? Object.fromEntries(Object.keys(value).sort().map((key) => [key, canonical(value[key])]))
    : value;
}

// Equal whatever order a person wrote the keys in.
function sameJson(left, right) {
  return JSON.stringify(canonical(left)) === JSON.stringify(canonical(right));
}

function isObject(value) {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function refusal(target, reason, entry) {
  return new Error(`Refusing to change ${target}: ${reason}. Add this entry by hand:\n${entry}`);
}

/**
 * What a JSON server file becomes with the `pharo` entry: undefined when it
 * holds that entry already. Every other key is kept. Throws, naming the entry
 * to add by hand, for a file that does not parse or whose `pharo` differs.
 */
function jsonServerContent(target, server) {
  const shown = JSON.stringify({ [server.key]: { pharo: server.entry } }, null, 2);
  if (!fs.existsSync(target)) {
    return `${JSON.stringify({ ...server.base, [server.key]: { pharo: server.entry } }, null, 2)}\n`;
  }
  let content;
  try {
    content = JSON.parse(fs.readFileSync(target, "utf8"));
  } catch {
    throw refusal(target, "it is not plain JSON", shown);
  }
  if (!isObject(content) || (server.key in content && !isObject(content[server.key]))) {
    throw refusal(target, `its ${server.key} is not an object`, shown);
  }
  const servers = content[server.key] ?? {};
  if ("pharo" in servers) {
    if (sameJson(servers.pharo, server.entry)) {
      return undefined;
    }
    throw refusal(target, "it names another pharo server", shown);
  }
  return `${JSON.stringify({ ...content, [server.key]: { ...servers, pharo: server.entry } }, null, 2)}\n`;
}

/** The same for Codex's TOML: its table is appended, or found as the template writes it. */
function tomlServerContent(target, server) {
  const table = fs.readFileSync(path.join(templateDirectory(), server.template), "utf8");
  if (!fs.existsSync(target)) {
    return table;
  }
  const current = fs.readFileSync(target, "utf8");
  if (current.split(/\r?\n/).some((line) => line.trim() === server.table)) {
    if (current.includes(table.trimEnd())) {
      return undefined;
    }
    throw refusal(target, "it names another pharo server", table);
  }
  return `${current.trimEnd()}\n\n${table}`;
}

function serverPlan(cwd, configuration) {
  const { server } = configuration;
  const target = path.join(cwd, server.file);
  const content = server.kind === "toml" ? tomlServerContent(target, server) : jsonServerContent(target, server);
  return { target, content };
}

function prepare(options, direct) {
  const cwd = path.resolve(options.cwd ?? process.cwd());
  const configuration = hostConfiguration(options.host);
  const plan = absolutePlan(cwd, guidancePlan(configuration));
  const guide = guidePlan(cwd, configuration);
  assertCompatible(plan);
  const server = direct ? serverPlan(cwd, configuration) : undefined;
  return { configuration, cwd, guide, plan, server };
}

function apply(options, direct) {
  const { configuration, cwd, guide, plan, server } = prepare(options, direct);
  copyMissing(plan);
  writeFile(guide);
  if (server?.content !== undefined) {
    writeFile(server);
  }
  return {
    cwd,
    host: String(options.host ?? defaultHost).trim().toLowerCase(),
    directory: configuration.directory,
    guide: configuration.guide,
    ...(direct ? { server: configuration.server.file } : {}),
    ...(direct && configuration.notice ? { notice: configuration.notice } : {}),
  };
}

/** Write the guide, the skills and the block pointing to the guide, for `host` or, naming none, for any host. */
export function installGuidance(options = {}) {
  return apply(options, false);
}

/** The same, and the server entry in the file the host reads. */
export function install(options = {}) {
  return apply(options, true);
}
