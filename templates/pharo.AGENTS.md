# Pharo MCP Agent Guide

Use the `pharo` MCP server whenever a task depends on the running image.
Preserve unrelated changes, and say which live check you could not run rather
than letting source stand in for it. The tools say how to use them: their
descriptions before a call, their answers after it.

## Read First

- An image takes one writer: it has no branches, so two agents in it share
  every edit.
- A checkout takes one writer too: when another agent, or an image the user
  works in, writes the same one, work in a worktree of it.

## Workflow

1. Inspect with read-only calls.
2. Verify identity before a risky change.
3. Make the narrowest change in the image.
4. Run focused tests.
5. Before exporting or committing: `skills/pharo-image-sync/SKILL.md`.
