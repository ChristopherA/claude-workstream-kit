# Workstream Close -- the failures behind the moves

Each heading names a move in SKILL.md; the text under it is the narrative the move's one-line reason condenses, kept verbatim from the skill as it read before the split. Read a section when its move is doubted. Nothing here adds a step.

## Why this skill exists

Draining the record is not closure's own work. `/workstream-extract` owns it and runs periodically whether or not anything is ending; what stays here is what only an ending needs — the narrative, the gate, and the archive.

## Move 1 — Is this a closure at all?

A `maintain` workstream, or any whose criteria are standing health conditions rather than an exit, has no closure milestone to reach. A request to close one is usually right about the need and wrong about the operation: the file has grown unreadable and ending it is the reflex.

Say so, and offer `/workstream-extract` instead — it drains the record, moves completed phases to an in-file archive, and re-checks the standing criteria, which is what the request was after. Closing a continuous identity to escape its accumulated record is churn, and the successor inherits the accumulation within a few cycles. Proceed below only if the user, told that, still wants the workstream ended.

The opposite case is a closure that does not look like one. A workstream ABSORBED by a decision taken elsewhere — its scope carried on by a successor rather than finished — is a closure too, and runs this skill rather than being declared closed in the successor's Decisions: the declaration is container-level, and only Move 2's map checks it at the task level.

## Move 2 — Narrative summary

What remains open after archive and where each open item goes — as a task-level map, a list with one open task per line, each named against the successor task that now holds it or dropped by name, never a container-level statement that the scope moved: an absorbed workstream's tasks vanish from the working tree the moment its directory is removed, so a task the map missed is unrecoverable by reading. The map is made of task lines, so it can be empty, correct, and still miss work: one closure's map had no open task while a Decision approved a direction whose steps nobody had written as tasks, and a choice waiting on the user sat only in ACTIVE.md, which the archive step resets. Both were found because the closing session happened to read the Decisions and ACTIVE.md by hand, so the move now asks for both.

## Move 3 — Extraction (delegated)

Run `/workstream-extract`. It dispositions every Learning and Open Question as applied, handed off, or dropped; verifies each recorded disposition against the named file rather than trusting it; sweeps outward for findings belonging to other workstreams or projects; moves durable artifacts out of `.state/`; dispositions any `notes.md` beside workstream.md; and gathers the per-criterion evidence Move 4 needs. Its Moves 2 and 3 are skipped under a close: the tag becomes the record's only home, and a note condensed or elided before it is a hop away for anyone who returns to it.

Two things only an ending has. The first constrains that run and its closure path states it too; the second is yours to do once it returns.

**This is the last run.** Nothing may be deferred to a later pass, because there is no later pass: an insight not routed now dies in the tag. A disposition that names a future task in THIS workstream is not a disposition here — extract's periodic mode tolerates one, and closure does not. Read with extract's outward sweep, which routes findings owed elsewhere to that workstream's Backlog with provenance, the two texts once refused a routed entry: the first closure under the split skills carried three Learnings and an Open Question ROUTED to open tasks in another live workstream, each destination line naming the source. Those ARE dispositions, and `cites` on the destination is the check.

**Sweep inward.** Extract sweeps outward, for findings this workstream owes elsewhere. Closure also has to sweep the other direction, because other workstreams have already written down what they expect from this one and archiving breaks those references. `rg --hidden` the state tree and any docs for this workstream's name and its task-ID prefixes, then read each hit for which way it points. A reference naming one of these tasks as a SOURCE ("routed from ...") survives fine: the tag preserves what it points at. One naming it as a BLOCKER ("blocked on #XX-N") loses its referent the moment the directory is removed, and the next session has no way to know which tag to look in. Carry every live dependency to a durable home first — usually as its own task in the workstream that depends on it — and re-point the reference there.

The `rg --hidden` sweep is now the record script's `cites` sub-command, which walks the tree by python (no ignore file, no skipped dot-directory), folds wrapped blocks before matching, and reports the hold verb preceding each hit, which is the direction the sentence above asks you to read.

## Move 4 — Deletion-criteria gate (USER decides)

For each deletion criterion, show the criterion and the evidence Move 3 gathered — file, commit, or command output — in the message itself, since output printed from a tool call is displayed to you and not reliably to the user. A criterion parked against a downstream gate counts only if that gate names it — extract's Move 4 checks that at the destination rather than taking the declaration's word, so an unnamed one arrives here as unsatisfied. What is left to judge is whether the evidence answers the criterion, and a criterion whose whole point is a judgment call is not discharged by a receiving task's mechanical checks.

## Move 5 — Archive

After approval, `ls` the workstream directory before removing anything: `workstream.md` is not always the only file there, and whatever else sits beside it needs a disposition (Move 3) rather than a discovery at `git rm`. Then sweep the WHOLE REPO — `rg --hidden` from the project root, `docs/` and the rest included, not only `.state/` — for citations OF this workstream by name and task prefix, and repoint each live one at the archive tag it is about to have (`#XX-N in ws/<name>`), since a name that stops resolving reads exactly like one that resolves: three closures in one session each carried live citations, one of them four, two of those in `docs/` as routing sentences telling a reader where a disposition happens. Move 3's inward sweep carried the DEPENDENCIES; this carries the pointers, and the closing session is the only one that knows the name is going.

A count assert proves the number of hits, never their kind. A closure replaced the closing workstream's name with its archive tag in two other workstreams' files after asserting the expected counts, and one of the replaced lines was not a citation: it was a completion note quoting what `refs` printed, recorded as evidence of a `refs` defect. After the replace the note claimed the tool printed the tag, so the defect record was falsified while the assert passed, and it was caught only by re-reading the note for another reason. A citation is a pointer a reader follows and should resolve to the tag; a quotation — recorded tool output, an error text, a measurement that happens to contain the name — is evidence and stays verbatim, as the rule's frozen-provenance clause already keeps a measurement written inside a completed record. Reading each hit's line before replacing is what tells them apart.

Reset `.state/ACTIVE.md` **only if it names the workstream being closed**: `workstream: none`, `task: none`, fresh Now/Next/Blockers. If it points somewhere else — most often a successor that has already inherited this workstream's residue — leave it and say in the closure notes that it was left, so the deviation is visible rather than inferred. Resetting a live pointer discards the next session's resume target immediately after the closure summary named it.

Push the tag — a separate gate, never folded into the commit above. `ARCHIVE.md` hands a reader a tag NAME and nothing else, so for a closed workstream that tag is the only resolvable route back to a record the working tree no longer holds. The tagged commit ships with the state commits, so the record is reachable by SHA, but no clone can get to the SHA from the ledger: the line reads as resolvable and is not. Pushing is shared-visible, so surface it with the closure summary and push only on the user's go — and while it is unpushed, say plainly in the summary that the ledger line does not resolve outside this machine yet.

**First, is there a remote at all?** `git remote get-url <remote>` failing means there is nowhere to push and nothing to compare against — a repo with no elsewhere, not a defect. Its `ARCHIVE.md` rows are not broken: with no clone anywhere, the tag resolves wherever the repo exists. Say that in the closure summary and skip both the push and the sweep below. Do not run the sweep anyway to see what it says: with no remote it exits 0, sends its `fatal:` to stderr where the pipeline discards it, and prints every local tag as dangling — the doubling below pointed the other way, and worse, because it invents work rather than hiding it. If a remote is ever added, the backfill is owed at that moment: every row that resolved locally becomes machine-local the day the repo acquires an elsewhere.

**Then, does the remote already have the tagged commit?** This is a PRECONDITION to check, not a fact to assume. When it holds, the push adds a ref and nothing else. When it does not, the push publishes that commit and its unpushed ancestors through a tag, without the branch that should carry them — a materially different act, and the user's to decide separately. It is not an exotic case: any repo that closes workstreams faster than it pushes has it.

```sh
git branch -r --contains "$(git rev-list -n1 ws/<name>)"
```

Empty output means the commit is not on the remote. Split the gate rather than offering one list: the ref-only tags as a set, and each tag that would carry unpushed commits on its own, with its count from `git rev-list --count <remote>/<branch>..ws/<name>`, so the user is deciding about publishing history rather than about repairing a pointer. **`git push --dry-run` cannot see this** — it prints `* [new tag]` for both cases — so the containment check is the only pre-flight that catches it.

Take the same moment to catch earlier closures that have been dangling since:

```sh
comm -23 <(git tag -l 'ws/*' | sort) \
         <(git ls-remote --tags <remote> 'refs/tags/ws/*' \
           | sed -n 's|.*refs/tags/\(.*\)|\1|p' | grep -v '\^{}$' | sort)
```

Anything it prints is a closure tag that exists only here. **The `^{}` filter is load-bearing.** An annotated tag appears twice in `ls-remote` output — once as the tag ref, once dereferenced — so an unfiltered remote listing reads roughly double and looks like "the remote has more than local, nothing is missing" even when closure tags have never left this machine.

All three reads are now `workstream-record.py git <root> --tags`: it reports a missing remote as such rather than as every tag dangling, takes the one network call only under `--tags`, and filters the `^{}` dereference itself; its suite fires each of the cases above.
