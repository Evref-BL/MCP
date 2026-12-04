import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { hosts, serversPlace, valueAt } from "./hosts.js";

/** Where the image's server listens, as every entry names it. */
export const serverAddress = "http://127.0.0.1:4000";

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

/**
 * What an install writes for a host: the skills in its own directory, the
 * guide beside them, the block in its instructions file, and its HTTP entry.
 */
function hostConfiguration(host = defaultHost) {
  const name = String(host).trim().toLowerCase();
  const facts = hosts[name];
  if (!facts) {
    throw new Error(`Unknown agent host: ${host}. Use one of ${hostNames.join(", ")}, or name none for any other host.`);
  }
  const [skills] = facts.skills;
  return { name, facts, skills, directory: path.posix.dirname(skills), guide: facts.instructions };
}

function filesIn(directory) {
  return fs.readdirSync(directory, { withFileTypes: true }).flatMap((entry) => {
    const source = path.join(directory, entry.name);
    return entry.isDirectory() ? filesIn(source) : [source];
  });
}

// A skill's agents/openai.yaml is Codex's.
function readsOpenAiMetadata(configuration) {
  return hosts.codex.skills.includes(configuration.skills);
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
    ...directoryPlan("pharo-skills", configuration.skills, configuration),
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

/** Whether `found` sets every key of `entry` as it does; other keys are a person's own. */
function holdsEntry(found, entry) {
  return isObject(found) && Object.entries(entry).every(([key, value]) => key in found && sameJson(found[key], value));
}

function isObject(value) {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function refusal(target, reason, entry) {
  return new Error(`Refusing to change ${target}: ${reason}. Add this entry by hand:\n${entry}`);
}

/** `config` with `value` at the path of `keys`, every other key kept in its place. */
function withValueAt(config, [key, ...rest], value) {
  const inner = rest.length === 0 ? value : withValueAt(isObject(config[key]) ? config[key] : {}, rest, value);
  return { ...config, [key]: inner };
}

function jsonText(content) {
  return `${JSON.stringify(content, null, 2)}\n`;
}

/**
 * The `pharo` entry a file names already, and what it would be were it this
 * install's: at its place, or at the older place a host still reads.
 */
function namedPharo(content, servers, place, entry) {
  const listed = valueAt(content, place.path);
  if (isObject(listed) && "pharo" in listed) {
    return { found: listed.pharo, wanted: { ...entry, ...place.keys } };
  }
  const { older } = servers;
  const olderListed = older ? valueAt(content, older.path) : undefined;
  if (isObject(olderListed) && "pharo" in olderListed) {
    return { found: olderListed.pharo, wanted: { ...entry, ...older.keys } };
  }
  return undefined;
}

/**
 * What a JSON server file becomes with the `pharo` entry: undefined when it
 * holds that entry already, keys of a person's own included. Every other key
 * is kept. Throws, naming the entry to add by hand, for a file that does not
 * parse or whose `pharo` sets one of the entry's keys otherwise.
 */
function jsonServerContent(target, servers, entry) {
  if (!fs.existsSync(target)) {
    return jsonText(withValueAt(servers.base ?? {}, servers.path, { pharo: entry }));
  }
  const shownAt = (place) => JSON.stringify(withValueAt({}, place.path, { pharo: { ...entry, ...place.keys } }), null, 2);
  let content;
  try {
    content = JSON.parse(fs.readFileSync(target, "utf8"));
  } catch {
    throw refusal(target, "it is not plain JSON", shownAt({ path: servers.path, keys: {} }));
  }
  if (!isObject(content)) {
    throw refusal(target, "it is not a JSON object", shownAt({ path: servers.path, keys: {} }));
  }
  const place = serversPlace(servers, content, "pharo");
  const blocked = place.path.findIndex((_, index) => {
    const value = valueAt(content, place.path.slice(0, index + 1));
    return value !== undefined && !isObject(value);
  });
  if (blocked >= 0) {
    throw refusal(target, `its ${place.path.slice(0, blocked + 1).join(".")} is not an object`, shownAt(place));
  }
  const named = namedPharo(content, servers, place, entry);
  if (named) {
    if (holdsEntry(named.found, named.wanted)) {
      return undefined;
    }
    throw refusal(target, "it names another pharo server", shownAt(place));
  }
  const listed = valueAt(content, place.path) ?? {};
  return jsonText(withValueAt(content, place.path, { ...listed, pharo: { ...entry, ...place.keys } }));
}

// A table's header, or an array of tables' header: both end the table before them.
const tomlHeader = /^\s*\[\[?\s*([^\[\]]+?)\s*\]\]?\s*(?:#.*)?$/;

/** A TOML table's name with its quotes and the spaces around its dots dropped. */
function tomlTableName(line) {
  const header = line.trimStart().startsWith("[[") ? undefined : line.match(tomlHeader);
  return header?.[1].replace(/\s*\.\s*/g, ".").replace(/["']/g, "");
}

function tomlTable(name, entry) {
  const keys = Object.entries(entry).map(([key, value]) => `${key} = ${JSON.stringify(value)}`);
  return `${[`[${name}]`, ...keys].join("\n")}\n`;
}

/**
 * The keys a table's lines set: the value of each plain one, undefined for any
 * other, such as an inline table. Undefined for lines that set no key.
 */
function tomlKeys(lines) {
  const keys = {};
  for (const line of lines) {
    const text = line.trim();
    if (text === "" || text.startsWith("#")) {
      continue;
    }
    const match = text.match(/^["']?([\w-]+)["']?\s*=\s*(.*?)\s*(?:#[^"'\]]*)?$/);
    if (!match) {
      return undefined;
    }
    try {
      keys[match[1]] = JSON.parse(match[2].replace(/^'(.*)'$/, (_, literal) => JSON.stringify(literal)));
    } catch {
      keys[match[1]] = undefined;
    }
  }
  return keys;
}

/** The same for a TOML file: its table is appended, or found holding the entry's keys. */
function tomlServerContent(target, servers, entry) {
  const name = [...servers.path, "pharo"].join(".");
  const table = tomlTable(name, entry);
  if (!fs.existsSync(target)) {
    return table;
  }
  const current = fs.readFileSync(target, "utf8");
  const lines = current.split(/\r?\n/);
  const start = lines.findIndex((line) => tomlTableName(line) === name);
  if (start < 0) {
    return `${current.trimEnd()}\n\n${table}`;
  }
  const next = lines.findIndex((line, index) => index > start && tomlHeader.test(line));
  if (holdsEntry(tomlKeys(lines.slice(start + 1, next < 0 ? undefined : next)), entry)) {
    return undefined;
  }
  throw refusal(target, "it names another pharo server", table);
}

function isPlainJson(target) {
  try {
    JSON.parse(fs.readFileSync(target, "utf8"));
    return true;
  } catch {
    return false;
  }
}

/**
 * The file the entry goes into. A host reading several reads them all, so it
 * is the first that exists and can be edited, else the first that does not
 * exist yet; with neither, the first, which refuses.
 */
function serverFile(cwd, servers) {
  const exists = (file) => fs.existsSync(path.join(cwd, file));
  const editable = (file) => servers.format !== "json" || isPlainJson(path.join(cwd, file));
  return servers.files.find((file) => exists(file) && editable(file))
    ?? servers.files.find((file) => !exists(file))
    ?? servers.files[0];
}

function serverPlan(cwd, configuration) {
  const { servers } = configuration.facts;
  const file = serverFile(cwd, servers);
  const target = path.join(cwd, file);
  const entry = configuration.facts.http(serverAddress);
  const content = servers.format === "toml"
    ? tomlServerContent(target, servers, entry)
    : jsonServerContent(target, servers, entry);
  return { file, target, content };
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
    host: configuration.name,
    directory: configuration.directory,
    guide: configuration.guide,
    ...(direct ? { server: server.file } : {}),
    ...(direct && configuration.facts.notice ? { notice: configuration.facts.notice } : {}),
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
