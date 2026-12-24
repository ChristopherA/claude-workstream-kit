# Claude Workstream Kit

A standalone, portable workstream system for [Claude Code](https://docs.anthropic.com/en/docs/claude-code). Copy it into any project and that project gains durable, git-versioned work tracking that survives `/clear`, `/compact`, session ends, and account moves — with zero dependency on user-level (`~/.claude/`) configuration.

Designed for frontier agentic models (Fable-, Opus-, and Sonnet-class): principle-level instructions instead of step enumerations, `/goal`-driven autonomous sessions, and delegation to subagents that inherit the session's model (a read-only scout, a bounded worker, a fresh-context verifier).

## Why workstreams

A Claude Code session is ephemeral. Its context vanishes at `/clear`, gets rounded off by auto-compaction, and dies with a closed terminal or a move to another machine. The work usually is not ephemeral: a feature lands across a week of sessions, a migration takes a dozen, a research question evolves for a month. Every session that starts without durable state pays a reconstruction tax — re-explaining the goal, re-discovering what was decided and why, sometimes re-litigating choices that were already settled.

Claude Code ships several capabilities that each cover a slice of this, and several community patterns cover other slices. None of them give you project-scoped work state that lives in your repository:

| Approach | Survives /clear + compaction | Lives in your repo | Moves with the repo | Resume pointer + closure |
|---|---|---|---|---|
| Re-explain each session | no | — | — | no |
| Growing CLAUDE.md | yes | yes | yes | no |
| Harness Tasks / plan mode | session-scoped | no | no | no |
| Harness memory | yes | no (account-side) | no | lessons, not work state |
| GitHub Issues / PRs | yes | service-side | needs network + auth | partial |
| SPEC.md in the repo | yes | yes | yes | no |
| **Workstreams (this kit)** | yes | yes | yes | yes |

A workstream is the missing row: the goal, the task backlog, the decisions with their reasoning, and the conditions for being done — as two small markdown files committed to git, where they survive everything the harness can do and travel with the repo like tests or docs. The full argument, including what each alternative is genuinely good at and what a much larger predecessor system taught us to leave out, is in [docs/design.md](docs/design.md).

## What is a workstream?

A workstream is a unit of multi-session work — a feature, an exploration, a migration — tracked in two small markdown files committed to your repo:

- `.state/workstreams/<type>/<name>/workstream.md` — everything durable about the work: purpose, task backlog (checkboxes, phase-prefixed IDs), decisions with reasoning, learnings, and the deletion criteria that gate closure.
- `.state/ACTIVE.md` — the per-project session pointer: which workstream is active, the current task, what's next, what's blocked.

Because the state is plain files in git, it is portable across machines, accounts, and time. Nothing lives in harness-local storage.

## What the kit ships

| Piece | Files |
|---|---|
| Conventions | `.claude/CLAUDE.md`, `.claude/rules/workstreams-rule.md` |
| Lifecycle skills | `.claude/skills/workstream-create/`, `workstream-work/`, `workstream-capture/`, `workstream-review/`, `workstream-extract/`, `workstream-close/` |
| Cross-project handoffs | `.claude/skills/handoff/` |
| Cross-workstream status | `.claude/skills/workstream-status/` (read-only, on demand) |
| Upgrade | `.claude/skills/workstream-upgrade/` -- the order around `install.sh` (refresh, preview, stop on a local edit, stash after the preview, apply, commit, restore) |
| Measures | `.claude/scripts/workstream-record.py` -- every measurement the skills ask for as a sub-command (`record`, `cites`, `refs`, `paths`, `decay`, `git`, `fires`, `bare-ids`, `self-check`), with no write path; over `workstream_state.py`, the shared folder and patterns |
| Rewrites | `.claude/scripts/workstream-rewrite.py` -- every mechanical rewrite (`elide`, which replaces a long completion note with a pointer to the commit holding it, `rotate`, `archive`, and `reflow` for one paragraph of wrapped prose), dry-run by default, refusing when the structure it preserves has changed |
| Delegate agents | `.claude/agents/scout.md`, `worker.md`, `verifier.md` -- each inherits the session's model |
| Session resume | `.claude/hooks/session-start.sh` + `settings.json` hook registration |
| Gloss check | `.claude/hooks/bare-id-guard.py`, a Stop hook and a PreToolUse hook on `AskUserQuestion`: a turn whose final message mentions a task, gate, Decision, Learning or Open Question ID with no gloss (`#QX-37 (the phase split question)`) is handed back once with the bare ids named, and a question dialog carrying one is refused once before it is shown; the same detector runs over state files as `bare-ids` and prints in the session-start hook; `.claude/hooks/gloss-reminder.sh`, a UserPromptSubmit hook, adds one line of the rule to every prompt for the messages earlier in a turn, which the Stop check never reads |
| Boundary capture | `.claude/skills/workstream-capture/` |
| State seed | `.state-seed/` in the kit, installed as `.state/` (ACTIVE.md, PROJECT.md, workstreams/, handoffs/) |
| Status line | `.claude/scripts/status-line.sh`, registered set-if-absent by `install.sh` |
| Glance | `.claude/skills/workstream-glance/` -- `/workstream-glance` prints the status line's readings into the conversation, for a view that shows no status line |

What the kit deliberately does NOT carry — use the native capability instead:

| Need | Native capability |
|---|---|
| Within-session step tracking | Harness Tasks / plan mode |
| Incremental lesson capture | Harness memory |
| Planning | Plan mode + plan files |
| Keep-working discipline | `/goal` (the workstream-work skill derives the condition) |
| Recurring work | `/loop`, `/schedule` |
| Distribution/updates | Re-run `install.sh` (`/workstream-upgrade` is that order); plugin packaging is a planned follow-up |

The conventions, the CLAUDE.md block and the rule, load into every session in a project that installs the kit, so the kit keeps those two files under 30,000 bytes together. It keeps the two skills most sessions load, `workstream-work` and `workstream-capture`, under 28,000.

## Install

Clone the kit and run its installer against your project:

```sh
git clone https://github.com/ChristopherA/claude-workstream-kit
claude-workstream-kit/install.sh /path/to/your/project
```

Idempotent: safe to re-run for updates. It copies the `.claude/` payload, removes any payload file a later kit retired (`RETIRED_PAYLOAD` in `install.sh` lists them) and any hook registration retired with one, seeds `.state/` (never overwriting existing state, and staging the files it seeds when the project is a git repository, so your next commit carries them), merges the kit's hook registrations (SessionStart; Stop and PreToolUse on AskUserQuestion for the gloss check; UserPromptSubmit for the gloss reminder) into the project's `settings.json` (or tells you what to add), records the kit checkout's path as the `WORKSTREAM_KIT_DIR` env entry in `.claude/settings.local.json`, which it adds to `.claude/.gitignore` when the project's ignores do not already cover it, since the path is one machine's (the session-start hook reads it to report the installed version against the checkout; without it that line is simply absent; `--record-kit-dir <path>` records a checkout other than the one the script runs from), adds `__pycache__/` to `.claude/.gitignore` when the project's own ignores do not cover Python bytecode there, adds `worktrees/` there likewise when they do not cover `.claude/worktrees/`, where Claude Code keeps a session's own worktree, so the upgrade's stash and commit never take one, and stamps the installed version and source commit. A re-run stops rather than overwriting a payload file you edited locally, so an unrouted improvement is not lost by re-running without looking (`--force` discards it deliberately). Run it with `--dry-run` (alias `--check`) first to see exactly what a real run would change; it writes nothing and exits non-zero when anything is out of sync (1 for drift or a behind stamp, 3 when the payload cannot be tracked in your project).

If your project already has a `.claude/CLAUDE.md`, the kit's conventions are appended under a marker block instead of overwriting. An update replaces only what stands between the two marker lines, and refuses, naming the line, when it cannot tell that block from your own lines: a marker missing, doubled or altered.

### Payload visibility

The payload has to be trackable by your project's git, because the whole point is that the work tracking travels with the repo. If your `.gitignore` hides `.claude/`, the install still writes every file and none of it can be committed — so `--dry-run` reports them as `untrackable` and exits 3 instead of saying "In sync", and a real run names them and withdraws its own "commit the new files" advice.

That combination is worth naming, because it presents as success: `.state/` is seeded separately from the payload, so a project that tracks `.state/` while ignoring `.claude/` gets the case where **the state travels and the machinery does not**. A clone on another machine holds `ACTIVE.md` and `workstream.md` with no session hook, no rule, and no skills — readable as text, with nothing operating on them.

One trap when relaxing the pattern: a bare `settings.json` line, common in a secrets denylist, matches `.claude/settings.json` at any depth, and **the last matching pattern wins**, so the negation has to come after the entry it undoes:

```gitignore
settings.json                 # denylist entry
!.claude/settings.json        # negation AFTER it -- the payload file is trackable
```

Reversing those two lines leaves the file ignored.

### What the overwrite refusal does and does not cover

A re-run refuses to overwrite a payload file you edited locally, and `--force` discards it deliberately. That guarantee covers `install.sh` and **cannot cover the same file arriving over git**, because git's protection against clobbering a working-tree file does not extend to an ignored one.

Run as a paired collision, differing only in whether the path is ignored: with `.claude/` ignored, a local hand-edited payload file shows nothing in `git status`, and `git pull` reports a fast-forward, exits 0, and the local content is gone — no error, no conflict, no prompt. With the identical collision on a path that is merely untracked, `git pull` refuses with "untracked working tree files would be overwritten by merge", exits 1, and the content survives. Ignoring the path is exactly what removes the protection.

Tracking the payload is therefore not only how the kit travels; it is the condition that restores git's own safety net under it.

## Upgrading

There is no sync layer: upgrading is re-running `install.sh` from a newer copy, and your `.state/` is never overwritten — a seed file that is missing is restored and staged, and nothing else there is read or written. Always update by running the installer, not by hand-copying files. There is no push: a project upgrades when a session next opens it and the session-start hook's `Kit:` line reports the installed version behind the kit checkout's, and that line says what to run — `/workstream-upgrade`, the kit's own skill, is the order around the installer that the rest of this section explains. A release that changes what sessions WRITE — the disposition-marker list, a state-file shape — names that in its release message, so a project reading the gap knows the upgrade is more than text. The installer runs under `#!/bin/sh`, so it is immune to the macOS interactive `cp -i` / `mv -i` aliases that silently no-op a copy in a non-interactive shell and leave you thinking an update applied when it did not.

Preview first with `--dry-run` (alias `--check`). It compares the kit against your project file by file, reports what a real run would change, and exits without writing — with the verdict in its exit code: 0 in sync, 1 drift or a behind stamp (the expected code before an upgrade, so do not chain it with `&&`), 2 usage, 3 a payload your git cannot track:

```sh
./install.sh --dry-run /path/to/your/project   # preview, writes nothing
./install.sh           /path/to/your/project   # apply
```

Paste this to your agent:

> Upgrade the claude-workstream-kit in this project. If I have a local clone of github.com/ChristopherA/claude-workstream-kit, `cd` there and `git pull`; otherwise clone it. Run its `install.sh --dry-run` against this project's root and show me the report. If it looks right, run it again without `--dry-run`, show me the diff to `.claude/` and anything the installer staged under `.state/`, and commit them.

### What the dry run reports

For each kit-managed file it prints one line:

- **in sync** — your copy matches the kit.
- **instance-behind** — your copy is an older kit version; a real run updates it. Safe to apply.
- **instance-ahead** — your copy was edited locally and matches no kit version. Port it back into the kit before you apply.
- **instance-unplaced** — your copy is exactly what your project's recorded source commit shipped, but that commit is not in the history of the kit you hold: an unreleased build newer than your checkout, or one a history rewrite left behind. It is not a local edit. When the recorded source carries your checkout's version and sits on no branch of it, the dry run says the source is unplaced and a real run refuses: fetch or pull the kit and re-run, or, if your checkout is current and holds that build's rewritten replacement, pass `--force` to install it.

The `instance-ahead` case is why the dry run exists. An improvement made directly to an installed copy is invisible until something compares it against the kit. A real run refuses to overwrite such a file: it lists what it found and exits non-zero, so the loss cannot happen by simply not looking. Route the edit into the kit, or pass `--force` to discard it deliberately.

The version and source stamps are checked too:

- **stamp-behind** — the payload matches the kit, but the recorded version is behind or the `.source` stamp is missing. A real run updates only the stamp, so it is safe to apply. It still exits non-zero, so a fleet upgrade that keys on the exit code does not skip a project that is a release behind on nothing but its stamp.

A source commit merely older than the kit you hold, while the version matches, is reported as currency rather than drift: the dry run stays in sync and exits zero, because between releases the `.source` stamp is provenance to compare, not a required update (see Version and source stamps below).

### Version and source stamps

Each install writes two stamps under `.claude/`:

- `workstream-kit.version` — the kit's `VERSION` at install.
- `workstream-kit.source` — the exact source commit installed from (`source:` short SHA, `ref:` `git describe`).

They certify which kit release and which commit produced the payload now on disk. They do **not** certify that the payload is unmodified since install (local edits leave the stamp untouched — `--dry-run` reports them, and a real run refuses to overwrite them), nor that it is the newest kit (a stamp records the source at install time; compare its `source:` commit against the kit you hold to judge currency). The version can read current while the payload sits a commit or two behind: installing from a mid-stream checkout does this, and so does a content change shipped under an unchanged version number. Recording the source commit alongside the version is what makes that difference visible.

### Versioning

While the kit is pre-1.0, `VERSION` moves by the kind of change a release carries:

- a new SKILL bumps the minor version (`0.4.0` to `0.5.0`) -- a new capability the kit did not have, not merely a large change;
- everything else bumps the patch version (`0.5.0` to `0.5.1`), including rule and skill text however substantial the diff: reworded guidance is a clarification, not a feature;
- the major version stays at `0`.

`VERSION` marks curated releases. Between releases the `workstream-kit.source` stamp records the exact commit, so a project installed from a mid-stream checkout still reports precise provenance even when the version number has not moved.

A release is soft until its tag reaches the remote. While `git ls-remote --tags origin` does not show it, approved work arriving late folds into the pending release — re-cutting costs a deleted local tag and a reset. The release commit is the TIP of the range being published: a fix approved after it is reordered ahead of it before the tag is cut, because `install.sh` reports its version from `git describe`, and a tag below the tip has every consumer installing from `main` read as commits past the release. Once the tag is public, the same work takes a new patch release instead, because a project may already have installed from it.

A release that changes the kit's model of itself — a skill added or removed, a lifecycle boundary moved, a move retired — reads `docs/design.md` against the release diff before the tag is cut and fixes what the release falsified. A rationale document is cited more often than it is opened and produces no diff at the moment it becomes wrong. Other releases owe no such pass.

Every release owes a different pass: before it is declared, each cut's fixes run live, from the checkout, against a real workstream, and what the run finds folds into the release or is queued with the release named. The pass converges in ROUNDS: a fix built in response to one round is untested code until the next, so a round that produces fixes owes another, targeted at the paths those fixes touch, and the release is declared only by a round that produces none. One cut's own fix misfired within an hour of shipping and was found only because an unrelated run happened to follow; across that day eight live runs found thirteen defects that nineteen green suites had not. A live run finds what suites, fresh-context reads and a holistic review cannot — an interaction between two skills' texts, an instruction that returns noise against the template's shared codes, a script report against its reader — because those read each artifact alone and a run reads them together.

Findings are triaged by severity, and only the first two classes justify a release on their own: **data loss**, a rewrite that changes or drops what a record says; **blocking false alarm**, a check that refuses correct work; **false pass**, a check that misses a defect; and **cosmetic**, such as a stray separator, an unpaired `**` or a gloss form. A false pass or a cosmetic finding waits in the queue for the next batch. Each finding carries its class from the moment it is recorded, so the question is settled before anyone asks whether it is worth a cut. Without the triage every finding pulls a release, and every release is one more first run of new code on prose nobody has read.

A release reaches consumers in two steps. First it SETTLES: from the release, a `/workstream-extract` runs in a few named consumers, chosen for prose the steward's test corpus under-represents, and finds no data loss. Only then may a sweep upgrade the rest; until it settles, a consumer upgrades when it chooses to. The release record names the consumers it settled in and what their extracts found. A sweep run the day a release is cut makes every consumer's next extract that release's first run on its prose, and a corrupting rewrite then reaches every consumer before anyone has read one result.

Kit commit messages carry no workstream task IDs. The repository is public, the steward's pre-push sweep reads the commit messages in the range, and a `#XX-N` trailer found at re-cut time costs a rebuild of every commit after it; the task-to-commit map belongs on the task line in the steward's workstream, which is where it is read.

## Status line

The kit ships a self-contained status line that shows `project » branch » workstream` and the percent of context remaining before auto-compaction, reading the active workstream from `.state/ACTIVE.md`. Beside that percentage it shows tokens in context against a fixed smart zone, `NN% of zone`, green through 100%, yellow past it and red from 200%, since on a large window auto-compaction is far past the size models reason well at; `WORKSTREAM_KIT_SMART_ZONE_K` sets the zone in thousands of tokens (default 150; 0 hides the figure). It also writes a per-session context JSON to `/tmp` that sessions read for context-budget decisions. It needs only `jq`. The other dependency in the payload is `python3`, which the measuring skills -- status, review, extract, close, capture, work -- run through the two scripts above; the session-start hook prints the drain's symptoms when it is on the path and its plain roster otherwise, so a project without python loses the measures and keeps the conventions.

Install registers it in `settings.json` automatically — but only when no `statusLine` is already set, so a status line you already run is never overridden. Remove it by deleting the `statusLine` block from `.claude/settings.json` — but note a later re-install will register it again once the slot is empty, so to stay opted out across updates, point `statusLine` at your own command instead of leaving the slot absent.

claude.ai/code, the Claude app and a phone under Remote Control show no status line, so `/workstream-glance` prints its readings into the conversation: line 1, the model, the percent left before auto-compaction and the smart-zone figure with each colour as a word, the installed kit version, and how old the reading is. It runs `status-line.sh --glance`, the status line's own script, through the same functions the status line renders with, and reads the figures from the record the status line wrote for this session -- so a change to how the status line reads a figure changes the glance with it, and a session no status line has drawn (a cloud session) gets line 1 and the kit version with one line saying why there is no reading.

## Lifecycle

1. **Create** — `/workstream-create`: a short interview (purpose, deletion criteria, first tasks), then the two state files are written and committed. Work never auto-starts.
2. **Status** — `/workstream-status`: reads every workstream, paused ones included, and states where the project is — a roster with each workstream's next task, the critical paths that run across workstreams, what is waiting on the user, and where the state files disagree with each other, each disagreement quoted from both sides with the skill that owns the fix. Read-only and on demand: it writes nothing and asks nothing. Project context comes only from `.state/PROJECT.md`, the project's own list of its unique skills and context files.
3. **Work** — `/workstream-work`: derives a `/goal` condition from the active backlog phase (mechanical checks: checkbox counts, test exit codes, commit presence), states the autonomous-session boundaries, and works the backlog — delegating scans to the scout, bounded packets to the worker, and verification to the verifier. Every progress claim cites its evidence. Stops at `#G-` user checkpoints.
4. **Capture** — `/workstream-capture`: at a session boundary (`/clear`, `/compact`, or a pause), sweep the session for anything decided, learned, or flagged that is not yet durable, route each finding, update the resume pointer, and commit state. Nothing that reaches the model runs before `/clear` -- SessionStart fires only after it -- so this is the sweep that would otherwise be skipped.
5. **Review** — `/workstream-review`: periodic re-coherence for a long-running workstream — detect drift between the backlog and the accumulated decisions/learnings, scan for what is recorded and no longer true, surface stale framing assumptions, refresh the critical path, and audit cross-workstream placement, restructuring behind user gates. Runs on drift signals, not a schedule.
6. **Extract** — `/workstream-extract`: the periodic drain, for a workstream that has accreted rather than drifted — durable content out to permanent homes, completed phases moved to an in-file archive, a file that has outgrown draining rotated to a tag, standing criteria re-checked against current evidence. In a file that does not rotate, long completion notes can give way to pointers at the commit that holds them. It is the half of closure that never needed an ending, which is why a `maintain` workstream that never closes still gets it. Runs on accretion symptoms, and under a close.
7. **Hand off** — `/handoff`: write a self-contained item file into another project's `.state/handoffs/`; receive by triaging your own inbox.
8. **Close** — `/workstream-close`: narrative summary, extraction delegated to `/workstream-extract`, per-criterion evidence at the user gate, then archive (one line in `.state/workstreams/ARCHIVE.md`, a git tag, the directory removed). Asked to close a workstream with no closure milestone, it offers extraction instead.
9. **Upgrade** — `/workstream-upgrade`: when the session-start hook reports the installed version behind the kit checkout's — refresh the checkout, preview, stop on any locally edited payload file, stash after the preview, apply, commit the kit-owned changes, restore.

## Reporting a gap in the kit

Report it as your user- or project-level instructions direct; with none, open an issue on this repository. That includes an edit you made to an installed payload file because you needed the behaviour now — the right immediate move, and one nothing routes afterward: report it the same session, with the diff, since the edit is invisible between upgrades, blocks your next upgrade under the overwrite refusal, and leaves every other consumer without it. A version stamp cannot see an in-place edit; only comparing the file's content against the kit can. Do not send a handoff into this repository: it is itself kit-installed, so it carries a tracked `.state/handoffs/` inbox, and a handoff committed there is committed to a public repository — while handoffs routinely name the private projects they come from. The inbox stays tracked because an uncommitted handoff does not reach the receiver's other machines, so the destination is documented rather than the inbox disabled.

## Running the tests

Each suite under `tests/` is a POSIX shell script run with `sh`, from anywhere: `sh tests/<name>-acceptance.sh`. No suite is executable by mode, so `./tests/<name>.sh` is refused for all of them alike. Each builds its own fixture in a temporary directory, prints a `PASS` or `FAIL` line per check, and exits 0 only when every check passes. `va3-acceptance.sh` is the exception in kind: it drives three `claude -p` sessions against a throwaway project, needs a logged-in Claude Code, and takes ten minutes or more, so its header says what it needs before it runs.

## Team-scale alternative

For teams that want handoffs with notifications, search, and ownership, GitHub Issues with cross-repo references (`owner/repo#N`) are the right tool; this kit's file-based handoffs are optimized for single-operator multi-project accounts.

## License

[BSD-2-Clause-Patent](LICENSE) — BSD 2-Clause with a patent grant.
