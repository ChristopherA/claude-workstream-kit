---
name: workstream-upgrade
description: >-
  Upgrades the installed claude-workstream-kit in this project from a kit
  checkout: refresh the checkout, preview with install.sh --dry-run, stop
  on any locally edited payload file, stash uncommitted work AFTER the
  preview, apply, commit the kit-owned changes, restore the stash, then
  show the notes about the kit that the release may have made false.
  WHEN: the session-start hook's `Kit:` line reports the installed
  version behind the kit checkout's; the user says "/workstream-upgrade",
  "upgrade the kit", "update the workstream kit".
  WHEN NOT: a first install (run install.sh from the checkout, README,
  Install); upgrading the kit's own checkout (that is a git pull there);
  porting a local payload edit back into the kit (report it first as
  your user- or project-level instructions direct, else as an issue on
  the kit repository, README, Reporting a gap).
---

# Workstream Upgrade

Upgrading is re-running `install.sh` from a newer kit checkout (README, Upgrading). This skill is the order around that one command, and every step in it exists because the obvious order once lost work. Show the evidence at each step, and STOP and show the user rather than guess when anything is not what the step expects.

## Move 1 — Locate the kit checkout

The path comes from `WORKSTREAM_KIT_DIR` in the `env` of `.claude/settings.local.json`, which `install.sh` recorded when it last ran, or of `.claude/settings.json`, where earlier installs recorded it; an argument the user gives wins over it. If neither names a directory holding `install.sh` and `VERSION`, stop and ask where the checkout is or whether to clone `github.com/ChristopherA/claude-workstream-kit` -- never clone to a path the user did not name, since the recorded path is what every later upgrade reads.

## Move 2 — Refresh the checkout

- `git -C <kit> status --short`. If it is not clean, show the changes and ask before touching it: the user may be working on the kit itself.
- If clean, `git -C <kit> pull --ff-only`. Report the commit before and after and the resulting `VERSION`. A pull that is not a fast-forward means the checkout diverged; stop and show it rather than merge or rebase on the user's behalf.
- A checkout carrying commits past its last tag is an unreleased build; the hook's `Kit:` line says so. Upgrading a project to one is the user's call, said out loud.

## Move 3 — Confirm the target

The target is this project's root, `git rev-parse --show-toplevel`. Show the path. It should carry `.claude/workstream-kit.version`; if it does not, this is a first install rather than an upgrade. When `.claude/` already holds hooks, rules or workstream state of its own, STOP: the project runs another convention, and adopting the kit there is a conversion rather than an install, which this skill does not do -- follow your user- or project-level instructions for converting it, and with none, say so and ask. Otherwise say it is a first install and confirm before continuing.

A version file does not by itself make the target a consumer. Stop and ask when any of these holds:

- The payload under `.claude/` exists but git does not track it (`git ls-files .claude/scripts` prints nothing): a stray copy, and the upgrade commit would add dozens of files rather than the few a release changes.
- `.claude/CLAUDE.md` has no `<!-- workstream-kit:begin -->` block but agent rules of its own: the project may govern its sessions some other way.
- The checkout does not hold its remote's tip (`git ls-remote origin HEAD`, then `git merge-base --is-ancestor <tip> HEAD`): an upgrade committed here lands on history the project's other checkouts have moved past. A target with no `origin` (`git remote` prints nothing) skips this check: its checkout is the only copy.

## Move 4 — Preview, writing nothing

Run `sh <kit>/install.sh --dry-run <project root>` and show the whole report (README, What the dry run reports). The preview's exit code is part of the report, not a failure: 0 in sync, 1 drift or a behind stamp (the expected code before any upgrade), 2 usage, 3 a payload the target's git cannot track — so never chain it with `&&`, and read the code as a finding. Then act on it:

- **In sync** -- nothing to upgrade. Report that and stop.
- Any file marked **instance-ahead** -- STOP. It was edited locally and matches no kit version, so a real run would overwrite a local improvement; the installer refuses, and `--force` would not. List each and ask how to handle it (report it to the kit and port it, or discard the local edit) before applying anything.
- An **installed source unplaced** line, or any file marked **instance-unplaced** -- STOP. The project was installed from a build at this checkout's version that this checkout holds on no branch: a newer build it has not fetched, or one a history rewrite left behind. Fetch or pull the kit checkout and preview again; pass `--force` only when the checkout is current and holds that build's rewritten replacement, since for a newer build it is a downgrade.
- A **kit block cannot be read** line on `.claude/CLAUDE.md` -- STOP. A marker line is missing, doubled or altered, so the installer cannot tell the kit's lines from the project's and refuses, with `--force` too. Show the user the line it names, repair the markers with them, commit that repair, since Move 5 stashes what is uncommitted and would bring the fault back, and preview again.
- Only **instance-behind**, **would create**, **stamp-behind** and no-op merges -- a safe upgrade. Continue.

## Move 5 — Stash uncommitted work, then apply

`git status --short` in the project. If anything is uncommitted, `git stash push -u -m "pre-kit-upgrade"` and report what went in; an empty tree needs no stash, so say that rather than stashing nothing. Name any file under `.state/handoffs/` in that report as a handoff awaiting triage, and do not commit it: it is a sender's filing, the receive's to process, and the hook ages it by its `date:` line, which the stash and pop do not change.

The order is load-bearing: **the stash comes after the preview, never before it.** The dry run's instance-ahead classification is the only thing that surfaces a payload file someone edited locally, and an uncommitted edit is exactly the case it must catch. Stash first and the report comes back clean, the upgrade lands, and the pop drops a stale edit on top of new payload with nothing having noticed. Stash even though the installer refuses to overwrite a locally modified payload file, because that refusal's escape hatch is `--force`, which is safe only against COMMITTED content: a discarded uncommitted edit has no commit to cite and nothing to say it existed.

Then `sh <kit>/install.sh <project root>`. It copies the payload, merges the hook registrations into `settings.json` and moves the kit path out of it into the untracked `settings.local.json` (pass `--record-kit-dir <checkout>` when running from a temporary worktree, so the path recorded is the persistent one), and re-stamps `workstream-kit.version` and `workstream-kit.source`. Existing `.state/` is never overwritten; a seed file that is missing (`.state/PROJECT.md` most often) is restored AND STAGED, so expect it in the index afterwards.

Several projects in one pass do this per project -- stash, apply, commit, restore, then the next. Never carry one stash across two repositories. Each target passes Move 3 on its own, and a target another Claude Code session is working is skipped and named, not upgraded: a commit there lands on a tree that session did not pre-flight.

## Move 6 — Review and commit the kit-owned changes

- Show `git status --short` and the diff to `.claude/`.
- `git add -A -- .claude` first: a release that adds a skill leaves new files untracked, and a pathspec commit skips untracked files.
- Commit ONLY what the kit owns: the `.claude/` payload directories, the kit block in `CLAUDE.md`, `settings.json`, `.claude/.gitignore` when the installer reports adding to it, the two stamp files, and any seed file the installer staged (it prints each as `staged .state/...`). With the stash in place the tree should hold nothing else; anything beyond that is shown to the user, not committed around.
- Message: `Upgrade claude-workstream-kit to <version> (<source sha>)`, in the repository's own commit conventions.
- Do not push; that is a separate decision.

## Move 7 — Restore the stash

`git stash pop`, then `git status --short` to confirm the work came back. A conflict here is a finding rather than a nuisance: the stashed work touched a file the upgrade also changed, which is a locally edited payload file that never reached the kit. Resolve it, then route the edit to the kit the way your user- or project-level instructions direct, or as an issue on the kit repository when they name no route, rather than re-applying it in place, or the same conflict returns at every upgrade.

The session-start hook and the skills are read at the next session start and the next invocation, so a session that upgraded itself keeps running on the old text until then; say so.

## Move 8 — Show the notes the release may have made false

A project writes down how it works around a kit defect while it waits for the fix: a Learning saying to read a check's rows as false positives, an `ACTIVE.md` caveat calling them a kit defect. The upgrade that ships the fix leaves those notes in place, because existing `.state/` is never overwritten, and the next session is then told to dismiss a check that is now right. Search the project's state for the vocabulary such notes use:

```sh
rg -n -i -U -C1 'kit\s+(defect|fix|change)|false\s+positive|until\s+the\s+kit|workaround|fix\s+routed|unconfirmed\s+until\s+a\s+receiver' .state/
```

The terms span line ends (`-U`, `\s+`) because state prose is wrapped and a phrase can straddle two lines. A note that names its fix rather than its defect -- `Fix routed as <task ID> in <the kit's workstream>`, `if the kit fixes it` -- is found by `fix routed` and `kit fix`; one that says who owes the change (`the kit change is <project>'s`) by `kit change`; and a report still written as unanswered by `unconfirmed until a receiver`, the handoff skill's own wording, which every handoff filed uncommitted carries, so pass over one whose paragraph names a receiver that does not look after the kit. Wider terms such as `routed as` alone return a project's routing of its own work, which buries the few notes about the kit. The search reads `.state/` and nothing else: a workaround a project keeps outside it, in Claude Code's project memory or a personal note, is not found, so ask the user whether the project keeps one there and read it if so.

Read each hit's paragraph, since a wrapped line can carry the phrase on one line and the kit on the next, and show the user the hits that are about the kit, beside the version just installed. Most hits are about the project's own work and are passed over. Whether a note is now false is the project's call, so this move reports and edits nothing; a note the user confirms is stale is corrected as ordinary state work, in its own commit.
