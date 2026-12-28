// Replays, against a running MCP server, the shapes of `evaluate` calls whose
// code brings the classes it uses: loads, new classes and misspelled names.
// For each it prints how many calls the work took. A call refused for an
// undeclared variable is sent again in two parts, as an agent does.
//
//   node scripts/replay-load-shapes.mjs http://localhost:4000/mcp
//
// Run it on an image without the change and on one with it to compare them.
// It writes small Tonel projects to a temporary directory, and removes them
// and what the image loaded of them.

import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const url = process.argv[2];
if (!url) {
  console.error('usage: node scripts/replay-load-shapes.mjs <server url>');
  process.exit(2);
}

let id = 0;
async function evaluate(code) {
  const response = await fetch(url, {
    method: 'POST',
    headers: { 'content-type': 'application/json', accept: 'application/json, text/event-stream' },
    body: JSON.stringify({
      jsonrpc: '2.0',
      id: ++id,
      method: 'tools/call',
      params: { name: 'evaluate', arguments: { code } },
    }),
  });
  const { result, error } = await response.json();
  if (error) throw new Error(error.message);
  return { failed: result.isError === true, text: result.content[0].text };
}

const root = mkdtempSync(join(tmpdir(), 'mcp-replay-'));
const stamp = `Zz${Date.now().toString(36)}`;

// A project of one package and two classes, with names no image has yet. The
// keys differ by more than a letter, or one looks like a misspelling of another.
function project(key) {
  const name = `${stamp}${key}`;
  const src = join(root, name, 'src');
  const write = (pkg, cls, superclass, methods = '') => {
    mkdirSync(join(src, pkg), { recursive: true });
    writeFileSync(join(src, pkg, 'package.st'), `Package { #name : '${pkg}' }\n`);
    writeFileSync(
      join(src, pkg, `${cls}.class.st`),
      `Class {\n\t#name : '${cls}',\n\t#superclass : '${superclass}',\n\t#category : '${pkg}',\n\t#package : '${pkg}'\n}\n${methods}`,
    );
  };
  write(name, `${name}Shape`, 'Object', `\n{ #category : 'accessing' }\n${name}Shape >> area [\n\n\t^ 42\n]\n`);
  write(name, `${name}Circle`, `${name}Shape`);
  write(
    `BaselineOf${name}`,
    `BaselineOf${name}`,
    'BaselineOf',
    `\n{ #category : 'baselines' }\nBaselineOf${name} >> baseline: spec [\n\n\t<baseline>\n\tspec for: #common do: [ spec package: '${name}' ]\n]\n`,
  );
  writeFileSync(join(src, '.properties'), "{\n\t#format : #tonel\n}\n");
  const load = (how = 'load') =>
    `Metacello new baseline: '${name}'; repository: 'tonel://${src}'; ${how}.`;
  return { name, shape: `${name}Shape`, circle: `${name}Circle`, load };
}

const a = project('Alpine');
const b = project('Boreal');
const c = project('Coastal');
const d = project('Desert');
const e = project('Estuary');
const f = project('Forest');
const made = `${stamp}Made`;
const table = `${stamp}Table`;
const classIn = (name) => `Object << #${name} package: '${stamp}New'; install.`;

// `parts` are the calls an agent falls back to. `mistake` marks a name that is
// wrong: its call must fail, before anything ran unless `late` is set.
const shapes = [
  { title: 'load, then use', parts: [a.load(), `${a.shape} new area`] },
  { title: 'load a group, use in a block', parts: [b.load("load: #( 'default' )"), `(1 to: 2) collect: [ :i | ${b.shape} new area + i ]`] },
  { title: 'load in a handler, use two', parts: [`[ ${c.load()} ] on: Warning do: [ :w | w resume ].`, `{ ${c.shape} selectors. ${c.circle} superclass }`] },
  { title: 'new class, then use', parts: [classIn(made), `${made} new printString`] },
  {
    title: 'classes from a table, then use',
    parts: [`#( #( Object ${table} ) ) do: [ :each | (Smalltalk at: each first) << each second package: '${stamp}New'; install ].`, `${table} new printString`],
  },
  { title: 'load, misspelled known class', mistake: true, parts: [d.load(), 'OrderedColection new'] },
  { title: 'new class, misspelled', mistake: true, parts: [classIn(`${stamp}Other`), `${stamp}Othr new`] },
  { title: 'misspelled class alone', mistake: true, parts: ['Smalltalk os.', 'Dictionnary new'] },
  { title: 'misspelled class before a load', mistake: true, parts: [`${e.shape} new.`, e.load()] },
  { title: 'load that lacks the class', mistake: true, late: true, parts: [f.load(), `${f.name}Square new`] },
];

const marker = `${stamp}Ran`;
let wrong = 0;
let total = 0;
try {
  for (const shape of shapes) {
    await evaluate(`Smalltalk globals removeKey: #${marker} ifAbsent: [ nil ]`);
    const first = await evaluate(`Smalltalk globals at: #${marker} put: true.\n${shape.parts.join('\n')}`);
    const ran = (await evaluate(`Smalltalk globals includesKey: #${marker}`)).text === 'true';
    let calls = 1;
    let note;
    if (shape.mistake) {
      note = first.failed ? `fails, ${ran ? 'after what precedes it ran' : 'nothing ran'}` : 'DOES NOT FAIL';
      if (!first.failed || (ran && !shape.late)) wrong++;
    } else {
      if (first.failed) {
        if (!first.text.includes('Undeclared variable')) throw new Error(first.text);
        for (const part of shape.parts) {
          const answer = await evaluate(part);
          calls++;
          if (answer.failed) throw new Error(answer.text);
        }
      }
      total += calls;
      note = first.failed ? 'refused, then done in two calls' : 'done';
    }
    console.log(`${String(calls).padStart(2)}  ${shape.title.padEnd(34)}${note}`);
  }
  console.log(`${total} calls for the ${shapes.filter((s) => !s.mistake).length} shapes without a mistake; ${wrong} mistakes answered wrongly`);
} finally {
  await evaluate(
    `Smalltalk globals removeKey: #${marker} ifAbsent: [ nil ].
(PackageOrganizer default packages select: [ :each | each name includesSubstring: '${stamp}' ]) do: [ :each | each removeFromSystem ].
MCWorkingCopy allWorkingCopies select: [ :each | each packageName includesSubstring: '${stamp}' ] thenDo: [ :each | each unregister ]`,
  );
  rmSync(root, { recursive: true, force: true });
}
process.exitCode = wrong === 0 ? 0 : 1;
