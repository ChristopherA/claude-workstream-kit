---
name: workstream-capture
description: >-
  Capture-sweep the current session before a boundary -- surface what was
  decided, learned, or flagged this session that is not yet durable, route each
  finding, update ACTIVE.md, and commit state, so nothing is lost crossing
  /clear, /compact, or a pause.
  WHEN: the user signals a session boundary -- "session capture", "close the
  session", "wrap up the session", "prepare to /clear or /compact", "before I
  exit" -- or a work session is ending and /clear is next.
  WHEN NOT: closing or archiving a WORKSTREAM (use /workstream-close); mid-task
  work with no boundary in sight (keep working).
---

# Workstream Capture

A session is about to cross a boundary -- most often `/clear`, then `/workstream-work` again. Nothing that reaches the model runs before `/clear` -- SessionStart fires only after it, on an already-cleared session -- so this is the manual sweep that would otherwise be skipped. Capture should not depend on the user asking for it. It takes no argument: the session is the unit. The reason behind each move below is in `references/failures.md`, under the move's heading; read it when a move is doubted, not on every run.

## The capture sweep

Before a session boundary (`/clear`, `/compact`, `/exit`) and at closure, run a three-question sweep over the session against the durable files — capture should not depend on the user asking:

1. **Detection** — what decided, learned, or flagged this session is not yet in `workstream.md`, `ACTIVE.md`, memory, or a commit? And what ARRIVED: a handoff filed into `.state/handoffs/` while the session ran is already a commit, so this question cannot see it — list the inbox and read `git log` for commits the session did not author before answering, since the session-start hook reported the inbox once and cannot fire again.
2. **Cascade** — for each, where does it belong: this workstream, another workstream's Backlog, another project (a handoff), or a named file?
3. **Synthesis** — what general rule or pattern do this session's instances suggest, and does it extend or supersede an existing Decision or Learning?

Route each finding before crossing the boundary. The sweep is three questions, not a process; it surfaces what capture-as-you-go misses — the cross-cutting and synthesis-level items that appear only when you step back.

## Move 1 -- Sweep

Run the **capture sweep** below -- detection, cascade and synthesis, arrived handoffs included -- over this session against the durable files, and act on each finding rather than listing it: route every item to its home now -- a routing is finished only when the destination names what was routed, read from the destination's end -- and write any synthesis-level pattern where it extends or supersedes an existing Decision or Learning.

- Routing a finding is not deciding it. A decision that is the user's -- a choice between options, a scope call, anything a gate would hold -- is asked now in one line or recorded as open where its owner will see it, never settled on the way out so the boundary closes clean.
- A disagreement a `/workstream-status` run reported for ANOTHER workstream becomes one Backlog line in the owning workstream, with its provenance (`from /workstream-status <date>`), never a paragraph in ACTIVE.md's Now, Next or Blockers -- the hook shows a backlog line; hand-written cross-workstream prose is what the status skill replaces.
- A new Decision, Learning, Open Question or task takes the numeric maximum plus one, never the last ID in reading order, since sections are not kept in order; then search the state tree for the bare new ID and expect nothing.
- Synthesis is a different question from detection, not a harder pass at it; the test is whether anything in the sweep's output would change how a DIFFERENT piece of work is done -- if nothing would, the step is still owed.
- Detection includes the claims this session AUTHORED: for each state change the session made -- a pause, a checkbox, a decision, a routing -- run `python3 .claude/scripts/workstream-record.py cites <project root> "<the thing changed>"` once, the session's own claims included -- the line the session wrote is the control, so a count of zero means the needle is wrong, never that nothing cites it -- the author is the reader least likely to re-open what they wrote an hour ago, and capture is the one place that sees the whole session. Say what the count cannot see: a change that lies outside `.state/` needs `--repo` (and `rg --hidden` for scripts and dot-directories), or its zero is a wrong scope rather than a wrong needle; and a count sits as happily beside a wrong edit as a right one, so read each line the session rewrote mechanically -- a replace, a re-point, a reflow -- rather than its count.

## Move 2 -- Close the boundary

- An artifact the sweep PRODUCES outside `.state/` -- a script, a doc, a fixture -- gets its own commit in the repo proper before the state commit, and the state that cites it names the path -- a tool left in the scratchpad is invisible to the next session.
- Update `ACTIVE.md` -- `task`, `Now`, `Next`, `Blockers` -- so the next session resumes in one read. `Now` and `Next` are REWRITTEN to the present state, not added to: ACTIVE.md holds nothing git history already holds (workstreams-rule), and a date heading a block is the tell that the block has become history. Length is not the only cost: past the harness's output limit the session-start hook's print is replaced by a preview of its opening lines, and whatever sits below them, `Next` and `Blockers` first, never reaches the session that needs it. The hook prints ACTIVE.md's pointer and Next first, and an `OUTPUT:` line ahead of everything once its print passes that point: after the rewrite, run `sh .claude/hooks/session-start.sh | head -1` and keep cutting while it says `OUTPUT:`. Blockers outgrows the file in its own way, so cut it by kind: it names what blocks the pointer's next action, a line each; a gate waiting in another workstream is on that gate's own line, which `/workstream-status` lists, so one line names it or none does; and a backup list, a push history or an item already decided is history git holds. Gloss every ID in the canonical form, `#QX-37 (the phase split question)`, with its home when it crosses a workstream or project boundary (workstreams-rule, Task IDs), in ACTIVE.md and in what you say to the user alike; `python3 .claude/scripts/workstream-record.py bare-ids <root> --text` lists what is still bare, and the file is committed when its line is absent from that output.
- Check off any Backlog items completed this session, each with its one-line evidence (a commit, a passing command, a count), after re-reading its description: each clause the deliverable did not meet is met or re-homed in the same commit, since every count anchors on the task line and none reads what it asks.
- Mark any Learning that RESOLVED this session -- its integration target shipped, its handoff sent, its question settled -- with its disposition now, in the same commit -- in a never-closing workstream this is the moment the marker is owed, and the drain that would otherwise write it is periodic.
- List the working changes this session did not make (`git status --short`, less the paths it touched) and show them: an edit made in an editor between turns otherwise crosses the boundary unmentioned. Flag any whose name looks like a secret (`\.(env|credentials|key|pem|secret)$`, `credentials\.json`, `.aws/`, `.ssh/`), and ask whether to commit them separately or leave them. Surface them; never block on them.
- Commit the state files per the repository's own commit conventions, scoped to `.state/`; do not sweep unrelated working changes into the commit.

When everything is captured and committed, say it is safe to cross the boundary and name what `Next` points at, so the next session knows where `/workstream-work` picks up. If nothing this session needs capturing, say so plainly -- do not invent items to look thorough.

## Move 3 -- Context status, last

Report this session's context budget as the **very last line** of the capture, so the decision the user is about to make -- `/clear`, `/compact`, or keep going -- is made against a number rather than a guess:

```sh
sh .claude/scripts/status-line.sh --context "$PWD" "${CLAUDE_SESSION_ID}"
```

It prints the two numbers from this session's status-line record, or nothing when there is no status line or no record -- say nothing about context in that case rather than reporting zero. The session id is filled into this text when the skill loads and is not in the shell's environment, so it stays written here rather than read inside a script; where it comes through empty the read falls back to the project's newest record, which may be another session's. Report the two numbers and how close auto-compact is. The decision is the user's, and a capture that has just committed is a safe moment to make it either way.
