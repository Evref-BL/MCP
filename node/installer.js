import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { addServerEntry, serverFile } from "./host-config.js";
import { hosts } from "./hosts.js";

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
  const facts = Object.hasOwn(hosts, name) ? hosts[name] : undefined;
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

// A checkout may turn line endings into CRLF: the file is the same.
function sameText(source, target) {
  const text = (file) => fs.readFileSync(file, "utf8").replace(/\r\n/g, "\n");
  return text(source) === text(target);
}

function assertCompatible(plan) {
  const differing = plan
    .filter(({ source, target }) => fs.existsSync(target) && (!fs.statSync(target).isFile() || !sameText(source, target)))
    .map(({ target }) => `  ${target}`);
  if (differing.length > 0) {
    throw new Error(`Refusing to replace files that differ from this release's. Delete those to replace, then install again:\n${differing.join("\n")}`);
  }
}

// Writing through a link to nothing creates its target, wherever it points.
function assertNoLinkToNothing(targets) {
  const dangling = targets
    .filter((target) => fs.lstatSync(target, { throwIfNoEntry: false })?.isSymbolicLink() && !fs.existsSync(target))
    .map((target) => `  ${target}`);
  if (dangling.length > 0) {
    throw new Error(`Refusing to write through symbolic links to nothing. Remove them or create what they point to, then install again:\n${dangling.join("\n")}`);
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

function bridgeContent(directory, eol) {
  return [managedBlock.begin, `When the task uses Pharo, read \`${directory}/pharo.AGENTS.md\` before acting.`, managedBlock.end, ""].join(eol);
}

/** `current` with the block in it, in the line endings it already uses. */
function updatedGuide(current, directory) {
  const starts = current.includes(managedBlock.begin);
  const ends = current.includes(managedBlock.end);
  if (starts !== ends) {
    throw new Error("The existing Pharo MCP instruction block is incomplete.");
  }
  const eol = /\r?\n/.exec(current)?.[0] ?? "\n";
  const block = bridgeContent(directory, eol);
  if (starts) {
    const expression = new RegExp(`${managedBlock.begin}[\\s\\S]*?${managedBlock.end}(?:\\r?\\n)?`);
    return current.replace(expression, () => block);
  }
  return current.trim() ? `${current.trimEnd()}${eol}${eol}${block}` : block;
}

function readText(target) {
  return fs.existsSync(target) ? fs.readFileSync(target, "utf8") : undefined;
}

function guidePlan(cwd, configuration) {
  const target = path.join(cwd, configuration.guide);
  return { target, content: updatedGuide(readText(target) ?? "", configuration.directory) };
}

function writeFile({ target, content }) {
  fs.mkdirSync(path.dirname(target), { recursive: true });
  fs.writeFileSync(target, content);
}

function serverPlan(cwd, configuration) {
  const { servers } = configuration.facts;
  const file = serverFile(servers, (name) => readText(path.join(cwd, name)), "pharo");
  const target = path.join(cwd, file);
  const entry = configuration.facts.http(serverAddress);
  return { file, target, content: addServerEntry(readText(target), { servers, name: "pharo", entry, file: target }) };
}

function prepare(options, direct) {
  const cwd = path.resolve(options.cwd ?? process.cwd());
  const configuration = hostConfiguration(options.host);
  const plan = absolutePlan(cwd, guidancePlan(configuration));
  const guide = guidePlan(cwd, configuration);
  const server = direct ? serverPlan(cwd, configuration) : undefined;
  assertNoLinkToNothing([...plan.map(({ target }) => target), guide.target, ...(server ? [server.target] : [])]);
  assertCompatible(plan);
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
