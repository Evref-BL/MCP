#!/usr/bin/env node

import { install, hostNames, serverAddress } from "../node/installer.js";

function usage() {
  return `Usage: pharo-mcp install [--host <${hostNames.slice(1).join("|")}>]`;
}

/** The host the arguments name, undefined for none, or null when they cannot be read. */
function hostOf([command, ...options]) {
  if (command !== "install") {
    return null;
  }
  if (options.length === 0) {
    return undefined;
  }
  if (options.length === 1 && options[0].startsWith("--host=")) {
    return options[0].slice("--host=".length) || null;
  }
  return options.length === 2 && options[0] === "--host" && options[1] ? options[1] : null;
}

const host = hostOf(process.argv.slice(2));

if (host === null) {
  console.error(usage());
  process.exitCode = 2;
} else {
  try {
    const result = install({ host });
    const lines = [
      `Installed the Pharo guide and skills in ${result.directory}, pointed to from ${result.guide}, and the pharo server in ${result.server}, in ${result.cwd}.`,
    ];
    if (host === undefined) {
      lines.push(`A host that does not read ${result.server} takes the server in its own MCP settings: ${serverAddress}, over Streamable HTTP.`);
    }
    if (result.notice) {
      lines.push(result.notice);
    }
    console.log(lines.join("\n"));
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
