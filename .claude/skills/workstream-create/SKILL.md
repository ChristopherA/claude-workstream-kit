---
name: workstream-create
description: >-
  Creates a workstream: a short interview, then workstream.md and ACTIVE.md
  written from templates and committed.
  WHEN: the user says "create workstream", "new workstream", "/workstream-create",
  or describes multi-session work that needs durable tracking.
  WHEN NOT: single-session tasks (just do them); adding tasks to an existing
  workstream (edit its workstream.md); closing (use /workstream-close).
---

# Workstream Create

Formats and conventions: `.claude/rules/workstreams-rule.md`. Templates: `templates/` in this skill directory.

Before starting, check `.state/workstreams/` for an existing workstream that already covers this work, and the subject's own documentation wherever this project keeps it — a master doc, a design note, a meta directory — because the workstreams are not necessarily where a project's thinking lives: a closure tag holds whatever the closed workstream held, which may be a conformance pass rather than the subject's analysis. If either plausibly covers it, surface it and ask before creating a duplicate.

## Move 1 — Interview

Ask one question at a time, only for ground the request has not already covered, and let each answer shape the next. Required ground:

1. **Purpose** — what this is, what done means, and what it must NOT do (the template's scope boundaries; ask, don't infer them). If the answer fits a single session, recommend skipping the workstream.
2. **Type** — explore / feature / fix / project / maintain / docs, and a short kebab-case name.
3. **Deletion criteria** — the verifiable conditions that gate closure. Push for checkable phrasings (artifact exists, test passes, decision documented).
4. **First tasks** — the first phase's tasks plus its `#G-` checkpoint. Don't over-plan: explore/ and maintain/ workstreams discover their scope through practice; an explore/ workstream should reach a user checkpoint within 2-3 sessions — if it can't be phrased that way, propose splitting it. An intake task that waits on another project's output names in its own description what the deliverable must carry: a bare "receive X from Y" reads as tracked on both sides and is not, because the two tasks were written independently and only the receiver knows what the thing has to contain.

Use AskUserQuestion when presenting choices (type, split proposals); use prose for open questions (purpose, criteria).

## Move 2 — Write the files

Create `.state/workstreams/<type>/<name>/workstream.md` from `templates/workstream.md` with the interview content, the critical-path line filled with the order the interview gave and nothing else. Quote the user's request under `## Asked` as they said it, trimmed but never paraphrased: Purpose is your paraphrase, and every later check that reads it -- review's done condition, close's presentation -- inherits whatever drifted when you wrote it, so the Asked text is what it is held against. A `maintain` workstream gets no Completion phase: leave the template's `### Completion (CL)` block out, because it never closes -- the kit's scripts already read it as never closing -- and three CL tasks left in it stay open and counted for its whole life; if one is ever retired, `/workstream-close` runs those steps itself. Each phase code you mint is new vocabulary for any sweep the project runs over what it publishes (the rule's Task IDs convention): where the instructions this session runs under name a sweep that checks task IDs before a push, run a line holding the new code (`#XX-1`) through it before writing the file, and if the sweep does not flag it, say so at creation and name the list the code must join, since an unlisted code passes every later sweep as clean. Load-bearing material from the conversation goes INTO the file (Purpose, Decisions, Open Questions) — never into side files that won't survive.

Update `.state/ACTIVE.md` (template: `templates/ACTIVE.md`, the shape of an empty one: where the file already holds state, change its pointer, Now and Next, and keep its standing caveats and any Blocker still open, which may be written nowhere else): point it at the new workstream with the first task, unless another workstream is currently active — then ask which should be active as its OWN question after the review gate's approval, never as a third option on the approval question: those are two dimensions, and a composite option forces a redo.

Where the pointer moves off another workstream, write its resume point into THAT workstream's file, on the line of its next open task, or in its Purpose when it is also being paused, because Next is rewritten at every capture.

## Move 3 — Review gate

Before showing it, trace the Asked text: take each thing it asks for and name the task or deletion criterion that covers it. Anything with no home is added, or named out of scope in Purpose -- never dropped silently, because condensing a request into tasks loses items far more often than it invents them, and a missing item leaves nothing behind to notice.

Show the drafted workstream.md by reproducing its content in the message itself. Printing it from a tool call does not show it to anyone: that output is displayed to you and not reliably to the user, so an agent can satisfy "show the draft" to its own eyes and present a gate the user cannot review. A summary of the draft is not the draft — the user is approving specific wording, and paraphrase is exactly what a review gate exists to bypass. Then the user approves or directs edits; iterate until approved.

## Move 4 — Commit

Commit the new state files, with the resume point written in the workstream the pointer left. Then STOP — never auto-start the first task; the user chooses when work begins (suggest `/workstream-work` when they're ready).
