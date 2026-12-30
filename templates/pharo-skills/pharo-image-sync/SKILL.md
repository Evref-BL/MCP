---
name: pharo-image-sync
description: Move code between a live Pharo image and its Tonel files, and tell the two apart. Use before exporting image changes, after a checkout moves under the image, before saying what is or is not committed, and whenever Iceberg, the image and the files disagree.
---

# Pharo Image Sync

The image holds objects, the repository holds files, and Iceberg holds its own
idea of both. A clean `git status` does not mean the image is clean, and an
Iceberg diff does not mean anything was written to disk.

Git itself is ordinary shell work. These tools only cross the boundary between
the image and the files.

## What Is Committed

The user may commit through Iceberg at any time, and nothing tells you. What
you remember changing is not evidence that it is uncommitted, so ask before
calling anything unsaved or at risk.

- `git log` in the checkout says what was committed. Iceberg commits are
  ordinary git commits, so it answers even when the image does not.
- `repository_search` with `isModified` names the repositories and packages
  Iceberg marks as changed since the commit the image refers to; its commits
  and diffs read only those. Committing, adopting HEAD, reloading, and the
  first export after a commit made with git recompute the marks against HEAD;
  other exports leave them as they are. A mark
  says where to look, not that something differs: an edit that was undone, or
  a test that compiled and removed a method, leaves one too.
- `repository_change_list` names the packages that really differ from the
  files, and the files git sees changed. Anything not committed is in one of
  them. It compares the packages Iceberg marks and those whose files git sees
  changed, or every package once git moved HEAD outside the image. It warns
  when HEAD changed something the image lacks. For an image older than its
  checkout, see below what it names.
- To know whether one change is committed, compare `method_get` with the
  class's file at `HEAD` (`git show HEAD:<path>`).

`git status` cannot answer for the image: Iceberg writes files only when it
commits or exports, so the checkout stays clean while the image holds changes.

## Out Of The Image

1. Verify which repository you are about to write to: `repository_search` for
   its location, branch and packages, then `repository_identity_verify` with
   what you expect, which fails rather than guessing.
2. Read the image-side diff with `repository_change_list` before writing
   anything.
3. `repository_export` writes the repository's packages from the image, in
   the checkout's format, with the line ends and the order of methods each file
   has. It names the files that changed and anything else left uncommitted, which it counts
   instead before the branch's first commit. It stages and commits nothing.
   It writes only the packages the repository registers. Add a package you created to the
   repository with `repository_update addPackages`, then declare it in the
   baseline.
4. Read what it wrote with `git diff`. Export writes what the image holds,
   which includes anything loaded into it that you did not put there.
   What the image could not load stays in the files, such as a class whose
   superclass it lacks: the answer names it under `kept`. Load what is
   missing, then call `repository_reload`. To remove that code, delete it from
   the files.
5. Commit with `repository_commit` or with git. After a commit of its export
   made with git, the image continues from that commit by itself. When HEAD
   changed something the image lacks, as after a pull or in an image started
   again from an older save, `repository_export`, `repository_commit` and
   `repository_change_discard` refuse and name it. `repository_reload` loads
   the files and drops what only the image holds. To keep both, compile what
   the image lacks from the files. To keep only the image's version, call
   `repository_head_adopt`.

### From An Image Older Than Its Checkout

An image of Pharo was built from one commit of Pharo, and a checkout of Pharo
is most often at a newer one. Do not reload to bring the image up to date: it
runs on these packages. `repository_export` and `repository_commit` compare the
image with the commit it was built from, and write only what changed in the
image since. The files keep what others changed. The same holds for a project
the image was built with, such as Spec, once its checkout is attached with
`repository_attach`.

- `repository_change_list` names as modified only the packages that the image
  changed since that commit. It says apart in which other packages the files
  hold other code than the image. An export leaves those as they are.
- When the image and the files both changed a method or a class, or one
  changed a class that the other removed, they refuse and name it. Compile in
  the image what both should hold, then call `repository_head_adopt`, and
  export again: what the image changed is then written over the files.
- When the clone lacks the commit the image was built from, as a shallow clone
  does, they refuse and give the `git fetch` that brings it.
- A sparse checkout gets the files of the changed classes, also those outside
  the directories it keeps. Git then also sees the files of removed classes as
  deleted.

## Into The Image

A checkout that moves under a running image leaves it running the old code.
After a branch switch, a pull, a merge, a rebase or another image's export,
`repository_reload` loads the packages from the files again.

In a sparse checkout, it leaves alone each package whose files Git left out,
and names it. Such a package stays as the image has it, and can be older than
HEAD. A later export writes only what the image changed there, and keeps what
others changed. To load the package, first bring its files with
`git sparse-checkout add`. A package whose files are gone for another reason
stops the reload, and nothing is loaded.

Reloading can leave classes behind in `Undeclared` when a superclass moved,
with subclasses still parented to an obsolete one. The symptom is tests failing
on classes nobody edited. Load that package again by name to repair it.
Until then, `repository_export` and `repository_commit` refuse and name the
classes, as they do after a superclass was removed.

## Stop And Ask

Stop when two registrations claim the same packages, when the branch, source
directory or package membership is not what you expect, when a head is detached
or missing, or when Iceberg and the files disagree for no reason you can name.
Resolving real divergence, or discarding image changes, is the user's call.

## Report

Say what the image held, what was written, which files changed, and what you
did not verify.
