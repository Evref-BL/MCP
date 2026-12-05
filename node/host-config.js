/**
 * Adding a named MCP server entry to the file a host reads its servers from,
 * JSON or TOML, where the host's `servers`, as `hosts.js` gives them, place
 * it. It edits text, not files: the caller reads a file, and writes what this
 * answers.
 *
 * A file keeps everything else it holds: its other keys, its byte order mark
 * and its line endings, and in TOML its comments and layout, the entry being
 * appended as a table of its own. A file that already holds the entry, every
 * key of it set as given, is left as it is: keys a person added to it are
 * theirs. A file this cannot add the entry to is refused with
 * `ServerEntryRefusal`, which shows the entry to add by hand.
 */

import { serversPlace, valueAt } from "./hosts.js";

/** Why a file was left as it was, with the entry to add by hand. */
export class ServerEntryRefusal extends Error {
  constructor(file, reason, byHand) {
    super(`Refusing to change ${file}: ${reason}. Add this entry by hand:\n${byHand}`);
    this.name = "ServerEntryRefusal";
    this.file = file;
    this.reason = reason;
    this.byHand = byHand;
  }
}

/**
 * The file of `servers.files` an entry goes into. A host reading several reads
 * them all, so it is the first that exists and parses, else the first that
 * does not exist yet; with neither, the first, which refuses. `read(file)`
 * answers the text of a file, undefined for one that does not exist.
 */
export function serverFile(servers, read) {
  const texts = new Map(servers.files.map((file) => [file, read(file)]));
  return servers.files.find((file) => texts.get(file) !== undefined && parses(texts.get(file), servers))
    ?? servers.files.find((file) => texts.get(file) === undefined)
    ?? servers.files[0];
}

/**
 * `text` with the server `name` added as `entry`, where `servers` places it:
 * undefined when it holds that entry already. A file that does not exist,
 * `text` undefined, is written from `servers.base`. Throws
 * `ServerEntryRefusal` for a text that does not parse, that names another
 * server `name`, or whose servers cannot take one more where they are; `file`
 * names it there.
 */
export function addServerEntry(text, { servers, name, entry, file = servers.files[0] }) {
  const edit = servers.format === "toml" ? tomlWithEntry : jsonWithEntry;
  return edit(text, { servers, name, entry, file });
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

function jsonWithEntry(text, { servers, name, entry, file }) {
  if (text === undefined) {
    return jsonText(withValueAt(servers.base ?? {}, servers.path, { [name]: entry }), 2);
  }
  const shownAt = (place) => JSON.stringify(withValueAt({}, place.path, { [name]: { ...entry, ...place.keys } }), null, 2);
  const refuse = (reason, place = { path: servers.path, keys: {} }) => new ServerEntryRefusal(file, reason, shownAt(place));
  const { body, ...kept } = layout(text);
  let content;
  try {
    content = parseJson(body, servers);
  } catch {
    throw refuse("it is not plain JSON");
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
  const named = namedEntry(content, servers, place, name, entry);
  if (named) {
    if (holdsEntry(named.found, named.wanted)) {
      return undefined;
    }
    throw refuse(`it names another ${name} server`, place);
  }
  const listed = valueAt(content, place.path) ?? {};
  const added = withValueAt(content, place.path, { ...listed, [name]: { ...entry, ...place.keys } });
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

function tomlWithEntry(text, { servers, name, entry, file }) {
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
  if (found !== undefined) {
    if (holdsEntry(found, entry)) {
      return undefined;
    }
    throw new ServerEntryRefusal(file, `it names another ${name} server`, table);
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

/**
 * What a TOML text defines: its `root` table, and the tables written `inline`,
 * which nothing may add to. It reads TOML 1.0 and 1.1 to tell where each key
 * is, not to validate: a key defined twice is taken as written last. A date or
 * time is kept as the text it is written as.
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
      } else if (take(/[ \t]*\r?\n/y) !== undefined) {
        take(/[ \t\r\n]*/y);
      } else {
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
  };

  let current = root;
  for (;;) {
    blank();
    if (at >= text.length) {
      return { root, inline };
    }
    if (text[at] !== "[") {
      keyValue(current, false);
      endOfLine();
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
