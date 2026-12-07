/**
 * Adding a named MCP server entry to the file a host reads its servers from,
 * JSON or TOML, where the host's `servers`, as `hosts.js` gives them, place
 * it. It edits text, not files: the caller reads a file, and writes what this
 * answers.
 *
 * A TOML file keeps everything else it holds, its comments and layout
 * included: the entry is appended as a table of its own, or edited in its own
 * lines. A JSON file is written again from its keys and values as JSON reads
 * them, in its own indentation, so what that reading does not keep is lost: a
 * key written twice, the place of keys that are integers, the digits of a
 * number too large for a double. Both keep their byte order mark and line
 * endings. A file that already holds the entry, every key of it set as given,
 * is left as it is: keys a person added to it are theirs. A file this cannot
 * add the entry to is refused with `ServerEntryRefusal`, which shows the entry
 * to put in by hand.
 *
 * An entry of that name that sets its keys otherwise is refused, unless the
 * edit replaces it: then the keys that say how to reach the server,
 * `transportKeys`, are the new entry's, every other key it sets is kept where
 * it is, and the new entry's other keys are added where it sets none. The keys
 * only another way to reach the server takes, as the host's
 * `servers.transports` says, go too.
 */

import { serversPlace, valueAt } from "./hosts.js";

/**
 * Why a file was left as it was, with the entry to put in by hand: in place
 * of the server of that name the file `holds`, or added when it holds none.
 */
export class ServerEntryRefusal extends Error {
  constructor(file, reason, byHand, holds) {
    const instruction = holds === undefined ? "Add this entry by hand" : `Put this entry in place of its ${holds} server by hand`;
    super(`Refusing to change ${file}: ${reason}. ${instruction}:\n${byHand}`);
    this.name = "ServerEntryRefusal";
    this.file = file;
    this.reason = reason;
    this.instruction = instruction;
    this.byHand = byHand;
  }
}

/**
 * The file of `servers.files` the server `name` goes into. A host reading
 * several merges them, so a server they list twice would take keys of both:
 * it is the file that lists it already, read as the host reads it, comments
 * included; else one the host cannot read, which refuses and says why; else
 * the first that parses, else the first that does not exist yet; with
 * neither, the first, which refuses. `read(file)` answers the text of a file,
 * undefined for one that does not exist.
 */
export function serverFile(servers, read, name) {
  const texts = new Map(servers.files.map((file) => [file, read(file)]));
  const existing = servers.files.filter((file) => texts.get(file) !== undefined);
  const readings = new Map(existing.map((file) => [file, hostReading(texts.get(file), servers)]));
  return existing.find((file) => name !== undefined && listsServer(readings.get(file), servers, name))
    ?? existing.find((file) => readings.get(file) === undefined)
    ?? existing.find((file) => parses(texts.get(file), servers))
    ?? servers.files.find((file) => texts.get(file) === undefined)
    ?? servers.files[0];
}

/** The keys that say how an entry reaches its server, which a replacing entry's take the place of. */
export const transportKeys = Object.freeze(["type", "command", "args", "url", "httpUrl", "serverUrl", "uri", "transport"]);

/**
 * `text` with the server `name` added as `entry`, where `servers` places it:
 * undefined when it holds that entry already. A file that does not exist,
 * `text` undefined, is written from `servers.base`. With `replace`, an entry
 * of that name that sets its keys otherwise is replaced as the module says,
 * and moved from the older place a host still reads to its own. Throws
 * `ServerEntryRefusal` for a text that does not parse, that names another
 * server `name` and is not to replace it, or whose servers cannot take one
 * more where they are; `file` names it there.
 */
export function addServerEntry(text, { servers, name, entry, file = servers.files[0], replace = false }) {
  const edit = servers.format === "toml" ? tomlWithEntry : jsonWithEntry;
  return edit(text, { servers, name, entry: defined(entry), file, replace });
}

// A key set to undefined is one JSON leaves out and TOML cannot write.
function defined(value) {
  if (Array.isArray(value)) {
    return value.map(defined);
  }
  return isObject(value)
    ? Object.fromEntries(Object.entries(value).filter(([, item]) => item !== undefined).map(([key, item]) => [key, defined(item)]))
    : value;
}

const byteOrderMark = "\uFEFF";

/** The text without its byte order mark, the mark, and the line ending it uses first. */
function layout(text) {
  const marked = text.startsWith(byteOrderMark);
  const body = marked ? text.slice(1) : text;
  return { body, mark: marked ? byteOrderMark : "", eol: /\r?\n/.exec(body)?.[0] ?? "\n" };
}

function withLineEndings(text, eol) {
  return eol === "\n" ? text : text.replace(/\n/g, eol);
}

function parses(text, servers) {
  const { body } = layout(text);
  try {
    if (servers.format === "toml") {
      parseToml(body);
    } else {
      parseJson(body, servers);
    }
    return true;
  } catch (error) {
    if (error instanceof SyntaxError || error instanceof TomlSyntax) {
      return false;
    }
    throw error;
  }
}

function isObject(value) {
  return typeof value === "object" && value !== null && !Array.isArray(value);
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
function sameValue(left, right) {
  return JSON.stringify(canonical(left)) === JSON.stringify(canonical(right));
}

/** Whether `found` sets every key of `entry` as it does; other keys are a person's own. */
function holdsEntry(found, entry) {
  return isObject(found) && Object.entries(entry).every(([key, value]) => Object.hasOwn(found, key) && sameValue(found[key], value));
}

/** The way of reaching a server, of `transports`, that an entry sets a key of only that way takes. */
function transportOf(entry, transports) {
  const only = (way) => transports[way].filter((key) => Object.entries(transports).every(([other, keys]) => other === way || !keys.includes(key)));
  return Object.keys(transports).find((way) => only(way).some((key) => Object.hasOwn(entry, key)));
}

/**
 * What an entry replacing another takes the place of: its transport keys, and
 * the keys only another way of reaching the server than the new entry's
 * takes, as `transports` says, whichever way the old entry sets keys of.
 */
function replacedKeys(entry, transports = {}) {
  const is = transportOf(entry, transports);
  const dropped = is ? Object.entries(transports).flatMap(([way, keys]) => way === is ? [] : keys.filter((key) => !transports[is].includes(key))) : [];
  return (key) => transportKeys.includes(key) || dropped.includes(key);
}

/**
 * `found` with `entry` in it, in the order `found` sets its keys: the entry's
 * transport keys in place of the keys `replaced` names, its other keys after
 * them where `found` sets none.
 */
function replacedEntry(found, entry, replaced) {
  const existing = Object.entries(found);
  const kept = existing.filter(([key]) => !replaced(key));
  const transportAt = Math.max(existing.findIndex(([key]) => replaced(key)), 0);
  const transport = Object.entries(entry).filter(([key]) => transportKeys.includes(key));
  const added = Object.entries(entry).filter(([key]) => !transportKeys.includes(key) && !kept.some(([name]) => name === key));
  return Object.fromEntries([...kept.slice(0, transportAt), ...transport, ...kept.slice(transportAt), ...added]);
}

function without(object, keys) {
  return Object.fromEntries(Object.entries(object).filter(([key]) => !keys.includes(key)));
}

/**
 * A file's content as its host reads it, JSON with comments and trailing
 * commas too; undefined for one it cannot read.
 */
function hostReading(text, servers) {
  const { body } = layout(text);
  try {
    return servers.format === "toml" ? parseToml(body).root : parseJson(withoutComments(body), servers);
  } catch (error) {
    if (error instanceof SyntaxError || error instanceof TomlSyntax) {
      return undefined;
    }
    throw error;
  }
}

/** Whether a file's content lists a server `name`, at the host's place or its older one. */
function listsServer(content, servers, name) {
  return [servers.path, servers.older?.path].filter(Boolean).some((path) => {
    const listed = valueAt(content, path);
    return isObject(listed) && Object.hasOwn(listed, name);
  });
}

/** `config` with `value` at the path of `keys`, every other key kept in its place. */
function withValueAt(config, [key, ...rest], value) {
  const inner = rest.length === 0 ? value : withValueAt(isObject(config[key]) ? config[key] : {}, rest, value);
  return { ...config, [key]: inner };
}

// --- JSON ---

/** An empty file is one written from nothing. */
function parseJson(body, servers) {
  return body.trim() === "" ? (servers.base ?? {}) : JSON.parse(body);
}

/** The index after the JSON string that opens at `start`. */
function stringEnd(text, start) {
  let index = start + 1;
  while (index < text.length && text[index] !== '"') {
    index += text[index] === "\\" ? 2 : 1;
  }
  return index + 1;
}

/** JSON with comments and trailing commas made plain JSON, its strings as they are. */
function withoutComments(text) {
  let plain = "";
  for (let index = 0; index < text.length; index += 1) {
    if (text[index] === '"') {
      const end = stringEnd(text, index);
      plain += text.slice(index, end);
      index = end - 1;
    } else if (text.startsWith("//", index)) {
      const end = text.indexOf("\n", index);
      index = (end < 0 ? text.length : end) - 1;
    } else if (text.startsWith("/*", index)) {
      const end = text.indexOf("*/", index + 2);
      index = (end < 0 ? text.length : end + 2) - 1;
    } else {
      plain += text[index];
    }
  }
  // A comma is held with the space after it until what follows says whether
  // it closes nothing.
  let withoutTrailing = "";
  let held;
  for (let index = 0; index < plain.length; index += 1) {
    const char = plain[index];
    if (held !== undefined && /\s/.test(char)) {
      held += char;
      continue;
    }
    if (held !== undefined) {
      withoutTrailing += char === "}" || char === "]" ? held.slice(1) : held;
      held = undefined;
    }
    if (char === '"') {
      const end = stringEnd(plain, index);
      withoutTrailing += plain.slice(index, end);
      index = end - 1;
    } else if (char === ",") {
      held = char;
    } else {
      withoutTrailing += char;
    }
  }
  return withoutTrailing + (held ?? "");
}

/** The indentation a JSON file uses, two spaces when it shows none. */
function indentation(body) {
  return body.match(/\n([ \t]+)"/)?.[1] ?? 2;
}

function jsonText(content, indent) {
  return `${JSON.stringify(content, null, indent)}\n`;
}

/**
 * The `name` entry a file holds already, and what it would be were it the one
 * added: at its place, or at the older place a host still reads.
 */
function namedEntry(content, servers, place, name, entry) {
  for (const { path, keys } of [place, servers.older].filter(Boolean)) {
    const listed = valueAt(content, path);
    if (isObject(listed) && Object.hasOwn(listed, name)) {
      return { found: listed[name], wanted: { ...entry, ...keys } };
    }
  }
  return undefined;
}

function jsonWithEntry(text, { servers, name, entry, file, replace }) {
  if (text === undefined) {
    return jsonText(withValueAt(servers.base ?? {}, servers.path, { [name]: entry }), 2);
  }
  const shownAt = (place) => JSON.stringify(withValueAt({}, place.path, { [name]: { ...entry, ...place.keys } }), null, 2);
  const refuse = (reason, place = { path: servers.path, keys: {} }, holds = undefined) =>
    new ServerEntryRefusal(file, reason, shownAt(place), holds);
  const { body, ...kept } = layout(text);
  let content;
  try {
    content = parseJson(body, servers);
  } catch {
    throw refuse("it is not plain JSON", undefined, listsServer(hostReading(text, servers), servers, name) ? name : undefined);
  }
  if (!isObject(content)) {
    throw refuse("it is not a JSON object");
  }
  const place = serversPlace(servers, content, name);
  const blocked = place.path.findIndex((_, index) => {
    const value = valueAt(content, place.path.slice(0, index + 1));
    return value !== undefined && !isObject(value);
  });
  if (blocked >= 0) {
    throw refuse(`its ${place.path.slice(0, blocked + 1).join(".")} is not an object`, place);
  }
  if (replace) {
    return jsonReplacing(content, { servers, name, entry, place, body, kept });
  }
  const named = namedEntry(content, servers, place, name, entry);
  if (named) {
    if (holdsEntry(named.found, named.wanted)) {
      return undefined;
    }
    throw refuse(`it names another ${name} server`, place, name);
  }
  const listed = valueAt(content, place.path) ?? {};
  const added = withValueAt(content, place.path, { ...listed, [name]: { ...entry, ...place.keys } });
  return kept.mark + withLineEndings(jsonText(added, indentation(body)), kept.eol);
}

/**
 * The JSON with the entry replacing one of its name. One at the older place a
 * host still reads moves to `place`, without the keys only that place takes.
 */
function jsonReplacing(content, { servers, name, entry, place, body, kept }) {
  const { older } = servers;
  const olderListed = older && older.path.join(".") !== place.path.join(".") ? valueAt(content, older.path) : undefined;
  const moves = isObject(olderListed) && Object.hasOwn(olderListed, name);
  const listed = valueAt(content, place.path);
  const here = isObject(listed) && Object.hasOwn(listed, name);
  const found = here ? listed[name] : moves && isObject(olderListed[name]) ? without(olderListed[name], Object.keys(older.keys)) : undefined;
  const existing = isObject(found) ? found : {};
  const wanted = { ...entry, ...place.keys };
  const replaced = replacedEntry(existing, wanted, replacedKeys(wanted, servers.transports));
  if (here && !moves && sameValue(replaced, found)) {
    return undefined;
  }
  const left = moves ? withValueAt(content, older.path, without(olderListed, [name])) : content;
  const added = withValueAt(left, place.path, { ...(valueAt(left, place.path) ?? {}), [name]: replaced });
  return kept.mark + withLineEndings(jsonText(added, indentation(body)), kept.eol);
}

// --- TOML ---

class TomlSyntax extends Error {}

const bareKey = /^[A-Za-z0-9_-]+$/;

function tomlKey(key) {
  return bareKey.test(key) ? key : tomlString(key);
}

// JSON's escapes are TOML's, but for DEL, which TOML wants escaped.
function tomlString(text) {
  return JSON.stringify(text).replace(/\u007f/g, "\\u007F");
}

function tomlValue(value) {
  if (typeof value === "string") {
    return tomlString(value);
  }
  if (typeof value === "boolean") {
    return String(value);
  }
  if (typeof value === "number") {
    return Number.isNaN(value) ? "nan" : Number.isFinite(value) ? String(value) : value > 0 ? "inf" : "-inf";
  }
  if (Array.isArray(value)) {
    return `[${value.map(tomlValue).join(", ")}]`;
  }
  if (isObject(value)) {
    const pairs = Object.entries(value).map(([key, item]) => `${tomlKey(key)} = ${tomlValue(item)}`);
    return pairs.length === 0 ? "{}" : `{ ${pairs.join(", ")} }`;
  }
  throw new TypeError(`TOML has no value for ${value}`);
}

function tomlTable(path, entry) {
  const keys = Object.entries(entry).map(([key, value]) => `${tomlKey(key)} = ${tomlValue(value)}`);
  return `${[`[${path.map(tomlKey).join(".")}]`, ...keys].join("\n")}\n`;
}

/** The value at `path` through tables only, undefined where a key is missing. */
function tomlValueAt(root, path) {
  return path.reduce((value, key) => (isObject(value) && Object.hasOwn(value, key) ? value[key] : undefined), root);
}

function tomlWithEntry(text, { servers, name, entry, file, replace }) {
  const path = [...servers.path, name];
  const table = tomlTable(path, entry);
  if (text === undefined) {
    return table;
  }
  const { body, ...kept } = layout(text);
  let document;
  try {
    document = parseToml(body);
  } catch (error) {
    if (error instanceof TomlSyntax) {
      throw new ServerEntryRefusal(file, `it is not TOML this reads: ${error.message}`, table);
    }
    throw error;
  }
  const found = tomlValueAt(document.root, path);
  if (found !== undefined && replace) {
    return tomlReplacing(body, document, { servers, path, name, entry, found, file, table, kept });
  }
  if (found !== undefined) {
    if (holdsEntry(found, entry)) {
      return undefined;
    }
    throw new ServerEntryRefusal(file, `it names another ${name} server`, table, name);
  }
  // A table header may add to a table, not to an inline table or another value.
  const blocked = servers.path.findIndex((_, index) => {
    const value = tomlValueAt(document.root, servers.path.slice(0, index + 1));
    return value !== undefined && (!isObject(value) || document.inline.has(value));
  });
  if (blocked >= 0) {
    throw new ServerEntryRefusal(file, `its ${servers.path.slice(0, blocked + 1).join(".")} is not a table it can add to`, table);
  }
  const before = body.trimEnd();
  return kept.mark + (before === "" ? "" : `${before}${kept.eol}${kept.eol}`) + withLineEndings(table, kept.eol);
}

function startsWithPath(path, prefix) {
  return prefix.length <= path.length && prefix.every((key, index) => path[index] === key);
}

/**
 * The TOML with the entry replacing one of its name written as a table: its
 * lines setting transport keys, and its subtables of one, give way to the
 * new entry's, written under its header with the new entry's other keys the
 * table sets none of. A table made only of subtables takes its header at the
 * end of the file. An entry written otherwise, inline or as dotted keys, is
 * refused unless it holds the replacement already.
 */
function tomlReplacing(body, document, { servers, path, name, entry, found, file, table, kept }) {
  const existing = isObject(found) ? found : {};
  const replaces = replacedKeys(entry, servers.transports);
  const replaced = replacedEntry(existing, entry, replaces);
  if (sameValue(replaced, found)) {
    return undefined;
  }
  const { statements } = document;
  const elsewhere = statements.some((statement) => statement.header === "array"
    ? startsWithPath(statement.path, path)
    : !statement.header && (startsWithPath(statement.path, path) ? statement.table.length < path.length : startsWithPath(path, statement.path)));
  if (elsewhere || !isObject(found)) {
    throw new ServerEntryRefusal(file, `it writes the ${name} server in a form this does not replace, which this table does`, table, name);
  }
  const removed = statements.filter((statement) =>
    statement.path.length > path.length && startsWithPath(statement.path, path) && replaces(statement.path[path.length]));
  const header = statements.find((statement) => statement.header === "table" && statement.path.length === path.length && startsWithPath(statement.path, path));
  const lines = Object.entries(replaced)
    .filter(([key]) => replaces(key) || !Object.hasOwn(found, key))
    .map(([key, value]) => `${tomlKey(key)} = ${tomlValue(value)}${kept.eol}`)
    .join("");
  // A subtable goes with the blank lines that set it apart.
  const blankBefore = (start) => {
    const line = body.lastIndexOf("\n", start - 2) + 1;
    return start > 0 && /^[ \t]*\r?\n$/.test(body.slice(line, start)) ? blankBefore(line) : start;
  };
  const edits = removed.map(({ header: subtable, start, end }) => ({ start: subtable ? blankBefore(start) : start, end, text: "" }));
  if (header) {
    const newline = body[header.end - 1] === "\n" ? "" : kept.eol;
    edits.push({ start: header.end, end: header.end, text: newline + lines });
  }
  let edited = "";
  let position = 0;
  for (const edit of edits.sort((left, right) => left.start - right.start || left.end - right.end)) {
    edited += body.slice(position, edit.start) + edit.text;
    position = edit.end;
  }
  edited += body.slice(position);
  if (!header) {
    edited = `${edited.trimEnd()}${kept.eol}${kept.eol}[${path.map(tomlKey).join(".")}]${kept.eol}${lines}`;
  }
  // Never write what does not read back as the entry it replaces.
  let reread;
  try {
    reread = tomlValueAt(parseToml(edited).root, path);
  } catch (error) {
    if (!(error instanceof TomlSyntax)) {
      throw error;
    }
  }
  if (!sameValue(reread, replaced)) {
    throw new ServerEntryRefusal(file, `this could not replace its ${name} server`, table, name);
  }
  return kept.mark + edited;
}

/**
 * What a TOML text defines: its `root` table, the tables written `inline`,
 * which nothing may add to, and its `statements`, each header and key with
 * the full path of keys it defines, the `table` a key is written in, and the
 * `start` and `end` of its lines. It reads TOML 1.0 and 1.1 to tell where each
 * key is, not to validate: a key defined twice is taken as written last. A
 * date or time is kept as the text it is written as.
 */
function parseToml(text) {
  let at = 0;
  const root = {};
  const inline = new WeakSet();

  const fail = (what) => {
    throw new TomlSyntax(`${what} on line ${text.slice(0, at).split("\n").length}`);
  };
  const take = (pattern) => {
    pattern.lastIndex = at;
    const match = pattern.exec(text);
    if (match) {
      at = pattern.lastIndex;
    }
    return match?.[0];
  };
  const spaces = () => take(/[ \t]*/y);
  const newline = () => take(/\r?\n/y) !== undefined;
  const blank = () => {
    do {
      spaces();
      take(/#[^\n]*/y);
    } while (newline());
  };
  const endOfLine = () => {
    spaces();
    take(/#[^\n]*/y);
    if (!newline() && at < text.length) {
      fail("expected the end of the line");
    }
  };

  const put = (table, key, value) => {
    Object.defineProperty(table, key, { value, enumerable: true, writable: true, configurable: true });
    return value;
  };
  const child = (table, key, inlined) => {
    if (!Object.hasOwn(table, key)) {
      const made = put(table, key, {});
      if (inlined) {
        inline.add(made);
      }
      return made;
    }
    // A header under an array of tables adds to its last table.
    const value = Array.isArray(table[key]) ? table[key].at(-1) : table[key];
    return isObject(value) ? value : fail(`${key} is not a table`);
  };
  const tableAt = (table, keys, inlined = false) => keys.reduce((inner, key) => child(inner, key, inlined), table);

  const escapes = { b: "\b", t: "\t", n: "\n", f: "\f", r: "\r", e: "\x1b", '"': '"', "\\": "\\" };
  const escaped = () => {
    const char = text[at++];
    if (Object.hasOwn(escapes, char)) {
      return escapes[char];
    }
    const size = { x: 2, u: 4, U: 8 }[char];
    const hex = size ? text.slice(at, at + size) : "";
    const code = parseInt(hex, 16);
    if (!size || !/^[0-9A-Fa-f]+$/.test(hex) || hex.length !== size || code > 0x10ffff || (code >= 0xd800 && code <= 0xdfff)) {
      fail("expected an escape");
    }
    at += size;
    return String.fromCodePoint(code);
  };
  // Up to two quotes may close a multi-line string's content.
  const closing = (quote) => {
    let quotes = 3;
    while (quotes < 5 && text[at + quotes] === quote) {
      quotes++;
    }
    at += quotes;
    return quote.repeat(quotes - 3);
  };
  const basicString = () => {
    at++;
    let value = "";
    for (;;) {
      const char = text[at++];
      if (char === undefined || char === "\n") {
        fail("expected the end of a string");
      }
      if (char === '"') {
        return value;
      }
      value += char === "\\" ? escaped() : char;
    }
  };
  const multilineBasicString = () => {
    at += 3;
    newline();
    let value = "";
    for (;;) {
      if (text.startsWith('"""', at)) {
        return value + closing('"');
      }
      const char = text[at++];
      if (char === undefined) {
        fail("expected the end of a string");
      }
      if (char !== "\\") {
        value += char;
        continue;
      }
      // A backslash ending its line, spaces after it allowed, trims the
      // whitespace up to the next text. Spaces are taken apart from the line
      // end, so that no pattern backtracks over a run of them.
      const escape = at;
      spaces();
      if (newline()) {
        take(/[ \t\r\n]*/y);
      } else {
        at = escape;
        value += escaped();
      }
    }
  };
  const literalString = () => {
    const end = text.indexOf("'", at + 1);
    const line = text.indexOf("\n", at + 1);
    if (end < 0 || (line >= 0 && line < end)) {
      fail("expected the end of a string");
    }
    const value = text.slice(at + 1, end);
    at = end + 1;
    return value;
  };
  const multilineLiteralString = () => {
    at += 3;
    newline();
    const end = text.indexOf("'''", at);
    if (end < 0) {
      fail("expected the end of a string");
    }
    const value = text.slice(at, end);
    at = end;
    return value + closing("'");
  };

  const key = () => {
    const keys = [];
    for (;;) {
      spaces();
      if (text[at] === '"') {
        keys.push(basicString());
      } else if (text[at] === "'") {
        keys.push(literalString());
      } else {
        keys.push(take(/[A-Za-z0-9_-]+/y) ?? fail("expected a key"));
      }
      spaces();
      if (text[at] !== ".") {
        return keys;
      }
      at++;
    }
  };

  const scalar = () => {
    let token = take(/[^\s,\]}#]+/y) ?? fail("expected a value");
    if (/^\d{4}-\d{2}-\d{2}$/.test(token) && /^ \d{2}:/.test(text.slice(at, at + 4))) {
      at++;
      token += ` ${take(/[^\s,\]}#]+/y)}`;
    }
    if (token === "true" || token === "false") {
      return token === "true";
    }
    if (/^[+-]?(?:inf|nan)$/.test(token)) {
      return Number(token.replace("inf", "Infinity").replace("nan", "NaN"));
    }
    if (/^[+-]?\d[\d_]*(?:\.\d[\d_]*)?(?:[eE][+-]?\d[\d_]*)?$|^0x[\dA-Fa-f_]+$|^0o[0-7_]+$|^0b[01_]+$/.test(token)) {
      return Number(token.replace(/_/g, ""));
    }
    return /^\d{4}-\d{2}-\d{2}|^\d{2}:\d{2}/.test(token) ? token : fail("expected a value");
  };
  // Values across lines: an array, and an inline table as TOML 1.1 allows.
  const items = (close, item) => {
    at++;
    for (;;) {
      blank();
      if (text[at] === close) {
        at++;
        return;
      }
      item();
      blank();
      if (text[at] === ",") {
        at++;
      } else if (text[at] !== close) {
        fail(`expected , or ${close}`);
      }
    }
  };
  const value = () => {
    if (text.startsWith('"""', at)) {
      return multilineBasicString();
    }
    if (text.startsWith("'''", at)) {
      return multilineLiteralString();
    }
    switch (text[at]) {
      case '"':
        return basicString();
      case "'":
        return literalString();
      case "[": {
        const array = [];
        items("]", () => array.push(value()));
        return array;
      }
      case "{": {
        const table = {};
        inline.add(table);
        items("}", () => keyValue(table, true));
        return table;
      }
      default:
        return scalar();
    }
  };
  const keyValue = (table, inlined) => {
    const keys = key();
    if (text[at] !== "=") {
      fail("expected =");
    }
    at++;
    spaces();
    put(tableAt(table, keys.slice(0, -1), inlined), keys.at(-1), value());
    return keys;
  };

  const statements = [];
  let current = root;
  let currentPath = [];
  for (;;) {
    blank();
    if (at >= text.length) {
      return { root, inline, statements };
    }
    const start = text.lastIndexOf("\n", at - 1) + 1;
    if (text[at] !== "[") {
      const keys = keyValue(current, false);
      endOfLine();
      statements.push({ table: currentPath, path: [...currentPath, ...keys], start, end: at });
      continue;
    }
    const array = text[at + 1] === "[";
    at += array ? 2 : 1;
    const keys = key();
    if (!text.startsWith(array ? "]]" : "]", at)) {
      fail("expected ]");
    }
    at += array ? 2 : 1;
    endOfLine();
    statements.push({ header: array ? "array" : "table", path: keys, start, end: at });
    currentPath = keys;
    if (!array) {
      current = tableAt(root, keys);
      continue;
    }
    const parent = tableAt(root, keys.slice(0, -1));
    const last = keys.at(-1);
    const elements = Object.hasOwn(parent, last) ? parent[last] : put(parent, last, []);
    if (!Array.isArray(elements)) {
      fail(`${last} is not an array of tables`);
    }
    current = {};
    elements.push(current);
  }
}
