---
name: pharo-project-load
description: Load or smoke-test a Pharo project from Tonel, Metacello, or Iceberg and diagnose baseline, branch, source-directory, group, dependency, or version-specific load failures. Use for fresh-image loads, CI-equivalent project loading, and checking a checkout's changes on an image of another Pharo version.
---

# Pharo Project Load

## Context

Before loading, read the project README, baseline, `.smalltalk.ston`, and any
repository-specific agent guidance. In a live image, load with Metacello
through `evaluate`, as below; `repository_attach` registers a checkout without
loading it.

## Workflow

1. Identify the Pharo version, repository URL/path, branch or commit, source
   directory, baseline name, and required load group.
2. Confirm that `BaselineOf<Name>` and the Tonel packages exist under the
   selected source directory. Check that repository URLs and `.project` agree.
3. Load the default baseline first. Specify a group only when project or CI
   configuration requires it.
4. Verify loaded packages/classes and run focused or project tests.
5. Inspect Iceberg state when later edits or export are in scope.

Minimal remote load:

```smalltalk
Metacello new
  baseline: 'MyProject';
  repository: 'github://Owner/MyProject:main/src';
  load
```

For local Tonel, a Git worktree included, use an absolute `tonel:///.../src`
URL. A load leaves a checkout registered with `repository_attach` where it is:
when it names another version of that project, it reads that version from Git
and warns. `repository_reload` brings the checkout's version back, and drops
the changes that only the image holds: export them before such a load.

## A Load Longer Than The Call

`evaluate` stops its code at its time limit, `timeoutSeconds`, whose default
its schema gives, and a limit longer than the client waits loses the answer.
What a stopped load loaded stays loaded: an answer that begins `Evaluation
stopped` leaves the image half loaded, so load again before relying on it. A
load that may take longer runs forked, and writes how it ended to a file:

```smalltalk
| file |
file := FileLocator imageDirectory / 'load-result.txt'.
file ensureDelete.
[ | result |
result := [
	[ Metacello new
		baseline: 'MyProject';
		repository: 'github://Owner/MyProject:main/src';
		load.
	'loaded' ]
		on: Warning
		do: [ :warning | warning resume ] ]
	on: Error
	do: [ :error | error description ].
file writeStreamDo: [ :out | out nextPutAll: result ] ]
	forkAt: Processor userBackgroundPriority
	named: 'project-load'.
file fullName
```

The call answers at once and the image keeps answering while the fork loads.
The file appears when the load ends, holding `loaded` or the error that ended
it; until then a process named `project-load` is alive. The fork resumes
warnings, as `evaluate` does for the code it runs itself. Without that
handler, a warning such as Monticello's about missing dependencies stops the
fork at a debugger, and the file never appears.

## A Checkout On Another Pharo Version

To check a checkout's changes on an image of another Pharo version, keep that
image in step with the checkout:

1. Load the project into it once with Metacello, from the checkout's
   `tonel:///.../src`.
2. `repository_attach` the checkout there as well.
3. After each export, branch switch or pull, call `repository_reload`: it
   loads the files of the packages the image has and removes what they no
   longer define.

Change code in one image and export it; reload the other. For a package or
dependency the baseline gained, reload first, which brings the new baseline,
then load with Metacello again.
The same holds for a group the image lacks, such as the tests: after a reload,
Metacello has the project from the checkout, not from where it was loaded.
Loading again is no substitute for reloading: a Tonel package's version name
never changes, so a repeated Metacello or Monticello load can answer success
and change nothing, and `MCPackageLoader installSnapshot:` keeps what the
files dropped.

## Diagnose By Phase

- Baseline/package not found: verify branch and source directory.
- Missing global/class/selector: compare the project API surface with the
  target Pharo version. Version-specific code belongs in a package the
  baseline loads only where it applies.
- Metacello conflict: the image holds the project, or a library it depends on,
  from another repository or at another version. An image that runs MCP holds
  the libraries MCP loads. Follow the project's documented or CI policy. To take
  the incoming version, send `onConflictUseIncoming; ignoreImage; get` before
  `load`: without the last two, the image can keep its old baseline, and miss
  packages without an error. To keep the image's version, send
  `onConflictUseLoaded`: Metacello then loads what is missing from where it
  has the project. For a library you work on in a worktree, attach the worktree
  and call `repository_reload` first, so that this is the worktree. An upgrade
  needs neither.
- `NotFound` or `KeyNotFound` that names a package, after a conflict: the image
  kept the old baseline of a library. Load that library by itself first, with
  the three messages above, then the project.
- Native or CI-only failure: reproduce once, then use `pharo-ci-repro`.

## Report

Report the Pharo version, repository and revision, source directory, baseline,
group, load result, verification result, and first meaningful failure.
