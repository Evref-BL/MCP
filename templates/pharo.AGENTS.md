# Pharo MCP Agent Guide

Use the `pharo` MCP server whenever a task depends on the running image.
Preserve unrelated changes, and say which live check you could not run rather
than letting source stand in for it.

## Read First

- Look tools up rather than recall them, with the host's tool search, or with
  `tool_search` and `tool_get` where the image lists them.
- Prefer the least-mutating dedicated tool; `evaluate` only when none
  fits.
- Image, Tonel, Iceberg and Git are separate states; none proves anything
  about another.
- An image takes one writer: it has no branches, so two agents in it share
  every edit.
- A checkout takes one writer too: when another agent, or an image the user
  works in, writes the same one, work in a worktree of it.
- Changes live in the running image until `save`, or a tool that stops it,
  saves it.
- The user may commit through Iceberg unseen: ask the image and the checkout
  before calling any work uncommitted.

## Context Loading

- Changing Pharo code: the project's coding guidance, or else
  [Pharo coding](pharo-references/pharo-coding.md).
- Reading an answer closely, rewriting methods, or acting on a warning:
  [tool reference](pharo-references/tool-reference.md).
- Loading a project, or checking a checkout on another Pharo version:
  `skills/pharo-project-load/SKILL.md`.
- Moving code between the image and its files, or saying what is committed:
  `skills/pharo-image-sync/SKILL.md`.
- Reproducing smalltalkCI or GitHub failures: `skills/pharo-ci-repro/SKILL.md`.
- Profiling: `skills/pharo-code-profiling/SKILL.md`.
- An image that takes no calls, or what a stop without saving lost:
  `skills/pharo-mcp-recovery/SKILL.md`.

## Workflow

1. Inspect with read-only calls.
2. Verify identity before a risky change.
3. Make the narrowest change in the image.
4. Run focused tests.
5. Use the image-sync skill before exporting or committing.
6. Before opening a pull request or an issue, read the repository's
   CONTRIBUTING and templates and fill them in: `gh pr create --body` skips
   the template. Describe the problem, how to reproduce it and the fix, in
   short sentences and bullets.
