# Tool Reference

How this server answers, and what it does when a call is not simply a success.
What a tool takes is in its own schema, which the host loads or `tool_get`
gives: read it there, not from here.

## Reading An Answer

A call answers text: the summary first, then any warnings, then the payload as
lines. A record opens with what it names: a method the way Pharo writes it,
`MCPTool>>batchSummaryNoun` or `MCPTool class>>toolName` on the class side, or
a class, package, file or variable by its name alone. The fields that identify
it follow on the same line as `key=value` pairs, and a value carrying spaces is
quoted, as in `protocol="private - results"`. A list of plain values is
bracketed, as in `required: [name, slotName]`; a list whose values have lines
of their own, such as stack frames, gives each value its own lines under the
list's label. Other text with its own lines follows under its own label.

A result does not repeat itself: what the summary states in prose, and what a
record already says another way, is left out of the lines.

The same payload is carried as `structuredContent` where the server is
configured to send it, with `data` on success and `error` on failure, the call
then also carrying the protocol's own `isError`.

## Paging

A page is the tool's own size, chosen for what one of its entries costs to
read, so a page of classes is shorter than a page of repositories. When another
page exists, the summary names the offset to ask for: call the same tool again
with that `offset`. With structured content, `data` also carries `nextOffset`.

When the hits of `critique_run` fill more than one page, the first page also
says how many there are in all and how many each rule has, under `hitsByRule`
in `data`. To read the hits of one rule, name it in `ruleClasses`. A run over
the whole image, or over a scope with too many methods to count in one call,
gives no total: it stops when its page is full, and that page is shorter. A
later page goes on with the run of the page before, as long as no code changed
since. After a change, the rules run again from the start.

After a small change, name the methods it touched in `scope.methods`, each as
`Class>>selector`, to run the rules on them alone. The rules on classes and
packages do not run for them.

`critique_run` answers within a minute. When its time limit stops the rules
first, the page holds the hits found by then and says how many rules are done.
The next page goes on from there. When there is no hit yet, the call is refused,
and the same call made again goes on. All pages together hold what one run of
all the rules finds. The calls run their rules one after another, in the order
they came, and the image takes other calls meanwhile. A call that waited for
the others during all of its time is refused, and runs no rule. A call whose
client closed its connection stops.

A search answers what identifies each hit, not everything known about it.
`repository_search` says how many packages a repository holds rather than
naming them, which `package_search` answers.
So does the answer of a tool that acts on a repository, `repository_attach` for
example, when the packages are too many to name: `data` then carries
`packageCount` instead of `packages`.

A tool that acts on a repository takes the name it is registered under. A
worktree is registered under the name of its folder, so the name of its project
is accepted too: the name its remote gives it, or its baseline's when the
checkout has only one, in any case. A repository registered under exactly that
name comes first when it has a checkout; Pharo registers its own projects
without one. When several checkouts are of that project, the call is refused
and names each with its location; `location` chooses one.

## Several Targets At Once

A tool that acts on one target also takes a list where it names it, runs once
per value and applies every other argument to each. A list of one is answered
as that value alone. Given more, every target is attempted: the summary says
how many succeeded, `data` carries one entry per target under `results` in
request order, and an entry that failed carries its own `error`. The call is
flagged `isError` only when every target failed.

A tool that acts on a set takes its list whole, and its answer has no
`results`. A removal given several names removes them together, as one change,
or removes none of them.

`class_update` and `method_update` are the opposite case: they take the whole
change to one target. `class_update` checks every part before it makes the
first, so a refused call changes nothing: correct it, or add `force: true`, and
give it whole again. `method_update` stops at the first part that fails. Should
a part of either fail after others were made, the answer says which parts were
applied and which were not.

## Warnings Are Not Failures

Pharo signals a notification for a remark rather than a fault, and every
`Warning` is one. The tool boundary resumes them with the value the image would
have produced and the call proceeds, so a deprecated send, or an undeclared
variable during a load, does not fail it.

The code a call runs may have handlers of its own, and they come first, as
without a tool. This includes what the image does with a notification that
nobody handles: an error or another notification it signals then goes to the
handlers of the code, and to the tool only when none of them takes it.

`RBRefactoringWarning` is the exception, and so is `class_remove`'s refusal of a
class something still needs. They report a change that breaks something, so
they stop the call; the message names every impact and says whether `force`
gets past it, and with structured content the error also carries
`impactMessages`, `howToProceed` and `forceSupported`. Send the same request
with `force: true` only when the impacts are acceptable; forced warnings come
back in the normal `warnings`.

The text of an error or a warning can print a whole collection, as a wrong
index does. A long one keeps its beginning and its end, and says between them
how many characters it leaves out: `[cut: ... characters left out]`. The code
that needs the whole text handles the error itself and reads it there.

A method can compile and still answer critiques. They are review evidence about
code that now exists, not a transport failure. Their line numbers count the
method as stored, which `method_get` shows, and a critique names its rule class
only when `method_rewrite` can apply that rule.

## Methods A Trait Defines

A method a class got from a trait is answered by the trait that defines it: a
search names the trait and the classes its method reached, and `method_get`
names the trait before the source. It is the trait's to change, so
`method_compile` stops unless `force` says to override it in this class alone,
and `method_update` and `method_remove` stop with nothing to force. A rewrite
leaves such a method to its origin and names in `skippedTraitMethods` the ones
its rules matched.

## Rewriting

`method_rewrite` takes Smalltalk AST patterns, not regex, and a scope is
required: rewriting everything is something a caller asks for by naming the
packages, not by leaving an argument out.

A metavariable starts with a backquote: `` `x `` stands for a variable, and
`` `@x `` for any expression, however big, so one rule using `` `@receiver ``
rewrites `anObject notNil` and `(anObject foo) notNil` alike. The names must be the same on both sides; a name that appears only in
the replacement is bound to nothing. `confirm` is false by default, and the
preview carries the old and new source of each change, a page at a time. An
apply counts every change it made and names the first page of them.

The rules are applied again to what they produced until nothing more matches,
so a rule that takes one step at a time, such as flattening a chain of
concatenations, previews where it ends.

A replacement may contain its own match, as when a rule wraps an expression in
a block. Such a rule rewrites each place of the original source once, and the
other rules then settle on the result. In a cascade, it rewrites a message when
the replacement is also a message to the same receiver. It leaves the message
as it is otherwise, and `skippedCascadeMethods` names the methods concerned.
Rules that keep matching what the others produce are refused. So is a
replacement that holds its match more than once, when the places of a method
are nested so deep that the result would be too large.

When a replacement has another shape than its match, Pharo formats the whole
method again. The other lines stay as they are when only a selector, a
variable or a literal changes.

```json
{
  "rules": [{ "match": "`@receiver notNil", "replacement": "`@receiver isNotNil" }],
  "scope": { "packages": ["MyPackage"] }
}
```

`ruleClasses` names a rewrite rule instead of writing its patterns out,
Pharo's own included, and a rule that builds its replacement rather than
writing it applies the same way. A rule that reports a critique is never
applied by the tool that compiles: reporting is that tool's job, changing it is
this one's, and the caller asks.

## Mutation And Saving

Mutating tools change the running image only, so closing it discards every
change since its last save, and a mistake costs the session rather than the
image file. `save` writes the image to its file and keeps it running, when a
change should survive; whatever manages the image's lifecycle may also save it
as it stops it.

The change history keeps what a stop or a mistake would cost.
`method_version_list` lists one method's earlier versions and `method_restore`
puts one back. `history_lost_change_list` lists what earlier sessions changed
since the image was last saved, which a crash or a stop without saving lost,
and `history_lost_change_restore` installs it again. A project loaded after that
save is lost too: load it again first, as the answer says. For anything else,
of this session or an earlier one, `history_entry_list` lists the entries,
`history_file_list` the history's files, and `history_entry_apply` or
`history_entry_revert` act on the indexes the list prints; the answer shows
each method's source before and after.

## Code The Image Could Not Load

The files of a repository can define code that the image cannot load: a class
whose superclass, trait or slot class it lacks, or a method that extends such a
class. The image then does not hold that code, but nobody removed it.
`repository_export` and `repository_commit` keep it in the files as it is, and
`repository_change_list` does not count it as a change of the image. All three
say so in the summary, with what is missing, and name the code under `kept` in
`data`. Load what is missing, then call `repository_reload`.

A class that the image removed is deleted from the files, and so is what the
other packages of the repository built on it. When the missing class belongs to
no package of the repository, nothing says whether the image removed it: the
code that needs it is kept. To remove such code, delete it from the files.

## The Escape Hatch

`evaluate` runs arbitrary Smalltalk. Prefer a dedicated tool when one
exists: it validates its input and answers structured data. A warning raised
while the code runs is printed after the value, so a deprecated method's answer
arrives with the deprecation that qualifies it, and so is what the code wrote to
the Transcript. A load skips, instead of asking, a package whose unsaved changes
in the image it would lose, and the packages loaded together with it; the rest
of the load goes on, and the warning says so. To load over the changes, handle
`MCMergeOrLoadWarning` with `load` in the code. A package that had no unsaved
change when the call began is loaded: a load marks a package as changed when
another package takes a class from it. Code that ends on the
Transcript itself answers only what it wrote. As in a Playground, a lowercase
name the code assigns without declaring is a variable of that one call; a name
it only reads stays undeclared.

A method that sends a deprecated name stays as it is, where Pharo by itself may
rewrite it: an export would write that change. Every tool keeps to this, so
`test_run` does, and `repository_reload` when a class it loads initializes
itself. It also holds in the processes that the code forks, even after the call.
It does not hold in the processes that Pharo and the servers start again when the
image is saved, by `save` or by the code: those run as they do without a tool.
The settings of the image for deprecations stay as they are. During a call,
Pharo therefore signals a deprecation before it rewrites, where it may
otherwise rewrite without a signal: a handler of the code then hears one it
would not hear without a tool. To have the method rewritten from Pharo 13 on,
handle `Deprecation` with `resume: deprecation defaultAction` in the code.
Before Pharo 13, put the code in `MCPKeptSenders value: nil during: [ ... ]`.
When Pharo did rewrite a method, `repository_change_list`, `repository_export`
and `repository_commit` name it, as long as its source is the one Pharo wrote.

Code can bring a class and use it in the same call. A class name that nothing
has yet is looked up when the code reaches it, in two cases: the code wrote the
name as a symbol before, as in `Object << #Foo`, or the code loads something
before, as in `Metacello new baseline: 'Foo'; load. Foo new`. Every other
unknown name stops the call before anything runs. So does a name that looks
like a misspelling of one the image has, even after a load; the answer then
names the one it resembles. When a load did not bring the name, the call fails
where the code reads it, and the answer says that the code before it ran.
Before Pharo 12, an unknown class name does not stop a call: it reads as `nil`
until something defines the class.

A line written to the Transcript many times in a row is shown once, with its
count. A Transcript too long for an answer shows each different line once, with
its count, and cuts the longest lines. If that is still too long, it shows the
first lines and those written last, and says how many are left out; a count may
then be too low. To read all of it, have the code write to a file. What a
notification writes there by default, as each step of a load does in an image
with a window, is not shown.

`test_run` takes a `timeoutSeconds` as long as the tests need, hundreds of
seconds for a long suite. A client that reads this argument waits that long for
the answer; a client with a fixed limit loses the answer past that limit. The
tests that had no time to run are listed as arguments for the next call.

A test that is in a call to a library when the time runs out cannot be stopped
there without harm to the image. `test_run` stops it when that call returns.
When the call does not return within a few seconds, the answer comes without
it: it names the test, says that it could not be stopped, and gives the results
so far. That test is stopped once the call returns. The same holds for what a
stopped test still runs, such as its `tearDown`. While a library runs
without calling back into Pharo, the whole image waits, and no tool answers
until it is done.

An evaluation stops at its `timeoutSeconds`; work that takes longer runs in a
process forked at `Processor userBackgroundPriority` that writes its result to
a file, which a later call reads. That process must handle its own errors and
write them to the file too: a headless image quits on an error no one handles,
and loses what it had not saved. Code run to find where its time goes runs
through `profile_run` instead, which runs it as `evaluate` does, under a
sampler.

An evaluation in a call to a library at its limit cannot be stopped there
either. `evaluate`, `profile_run` and `debug_watch` stop it when that call
returns. When the call does not return within a few seconds, the answer comes
without it: it says that the code could not be stopped yet, and where it runs.
The code is stopped once the call returns.

Before it answers, `test_run` tears down the test resources its tests set up,
each within what is left of its `timeoutSeconds`, or a few seconds when less is
left.

A test can change code and leave it changed: a method it compiled in a class of
the project, for example. The next export writes that. So `test_run` and
`test_coverage_run` name the classes and methods that changed while the tests
ran and did not change back, when a registered repository with a checkout holds
their package. What a test puts back is not named. A class that a test removed
and made again is named, even when it has the same code. A class that a test
only moved to another package is not.

The code can call the tools: `MCP callTool: 'class_get' with: { #name ->
'Object' }` answers the tool's result, whose `structuredContent` holds its
summary and data, or its error, and whose `isError` says which. The call goes
as a client's goes: its arguments are checked against the tool's schema, a tool
that changes code waits for the others, and it is recorded within the
`evaluate`, `profile_run` or `debug_watch` call running the code. It may call
any tool, `evaluate` included: code it evaluates runs at the same priority,
with limits of its own, and stopping the code stops the code of the tools it
called. Calls from code nest at most 100 deep. `debug_watch` and `profile_run`
record one call at a time, so a second call while one records answers an
error. Code outside any call, as in a Playground, in a fork or in
a test, calls the one server the image runs, each call on its own; with
several, send `callTool:with:` to the one to call.

Compiling is the case that bites. Method source separates lines with CR, and
the server turns the line endings of every text it receives into CR, while a
bare `compile:` from `evaluate` stores whatever it is given, so source the code
reads from a file keeps its LF and compares unequal to every other method in
the image. Compile with `method_compile`. To keep a method's text
as written rather than formatted, as when restoring it from another branch, pass
`format: false` to `method_compile` instead. To format a method already in the
image, call `method_update` with `format: true` alone.

`method_compile` takes several sources in one call, and its `protocol` files
every one of them there. To file each where it belongs, as when the call adds
methods and replaces others, leave `protocol` out and begin each source with the
line Tonel writes above a method, `{ #category : 'accessing' }`; a replaced
method without one keeps its protocol.

An extension protocol such as `*My-Package` files the method in that package.
When no package has that name yet, the package is created, as `class_create`
creates one. When the name begins with the name of another loaded package,
Pharo files the method there instead, and the answer says so.

A debugger somebody opened is theirs. Read it, act on what it shows with the
ordinary class and method tools, and leave stepping, resuming and terminating
to the person at the debugger.
