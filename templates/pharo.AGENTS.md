# Pharo MCP Agent Guide

Use the `pharo` MCP server whenever a task depends on the running image.
Preserve unrelated changes, and say which live check you could not run rather
than letting source stand in for it. The tools say how to use them: their
descriptions before a call, their answers after it.

## Read First

- Write Pharo code in the image, not in its files: read
  `skills/pharo-coding/SKILL.md` before the first change.
- An image takes one writer: it has no branches, so two agents in it share
  every edit.
- A checkout takes one writer too: when another agent, or an image the user
  works in, writes the same one, work in a worktree of it.
- Before exporting or committing, read `skills/pharo-image-sync/SKILL.md`.
