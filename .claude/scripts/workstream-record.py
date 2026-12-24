#!/usr/bin/env python3
"""workstream-record.py -- the kit's measures, one sub-command each.

Every sub-command reads state files, git, or the environment and prints
what it found. None writes a file, and none scores the session or
infers a judgment the caller names and the user decides -- which
Decisions shipped, whether a criterion holds, whether a gate is ready.
The rewrites live in workstream-rewrite.py, so a read-only skill runs a
tool that cannot write. Standard library only.

Usage:
  workstream-record.py record <project-root>
  workstream-record.py <project-root>            (alias of record)
  workstream-record.py cites <project-root> <needle> [<needle>...]
                             [--repo] [--section <name>] [--exact]
  workstream-record.py refs <project-root>
  workstream-record.py paths <project-root>
  workstream-record.py decay <project-root>
  workstream-record.py git <project-root> [--remote <name|name/branch>] [--tags]
  workstream-record.py fires <project-root> [<type/name>] [--json]
                             [--interval-days <n>]
  workstream-record.py bare-ids <project-root> [--text]
  workstream-record.py bare-ids --stdin [--text]
  workstream-record.py self-check

The bare form is kept because the status and extract skills, the record
suite and consumers' scripts call it. Every sub-command takes its path
explicitly, never a default of the current directory. Exit codes: 0
success, 1 a failed check (self-check), 2 usage or a root with no
.state/ directory. Prints JSON to stdout.

`record` derives the record (workstream-status SKILL.md, Move 2) for
every .state/workstreams/*/*/workstream.md under the root, plus the hold
lines and cross-workstream references in .state/ACTIVE.md, and a
per-field corpus-coverage count.

`cites` is the citation sweep four skills prescribe and none gave a
command for: every block of a .md file under .state/ (of every .md
file in the whole tree minus .git with --repo; scripts and other
non-markdown files are never read, so a --repo zero says nothing about
them -- pair it with `rg --hidden --no-ignore <needle>`) that carries
a needle, folded so a multi-word needle straddling
a wrap still matches, each hit with its file, line, section, the
Backlog ID whose block it sits in, whether it is inside a strike, and
the hold before it in the sentence, one written around it (`until #X
closes`) included. A needle shaped like an ID
matches on word boundaries only, so #BD-1 does not match #BD-10; a whole
family of IDs is swept with `rg --hidden --no-ignore` beside it. Case
is FOLDED by default -- `seven items` finds `Seven items` -- since a
sweep that missed a capitalised instance read as clean; --exact matches
case as written. The output names the mode (`case`) and each needle's
hit count (`counts`): a zero is a finding only beside a needle in the
same call that must match and did, such as the cited block's own ID.
A .md name that is not a readable regular file -- a symlink whose
target is gone -- is left out of the sweep and listed in `skipped`
(and on stderr), so a dead link reads as excluded rather than as
absent, and `files_scanned` counts only the files actually read.

`refs` is the cited-ID resolution the review skill specifies in prose:
every task, gate, D, L and OQ reference in LIVE content -- open backlog
blocks, the critical path, unresolved Open Questions, open and standing
criteria, ACTIVE.md -- classified as defined here, homed and resolved,
homed with the home missing, homed with the home lacking it, homed in
another project, or unhomed; and every HOMED reference in Learnings, Decisions and resolved
Open Questions, whose bare IDs are frozen provenance but whose homes
are claims (those rows carry `section`). A home written BESIDE the ID
-- `in type/name`, `at ws/<tag>`, or inside its gloss -- or directly
before it -- `type/name L2`, `type/name Learning L2` and the run after
it (`... and its L8`) -- is tried first; a home in another project,
`in other-proj's type/name`, is read in that project's checkout beside
this one, and where there is none it is `homed_other_project`, named
and unverifiable here (`project` names it); a home that is not a
workstream -- a template, skill, rule or file written right after the
ID, `#XX-3 in the prune template` -- is `homed_artifact`, named and not
read;
otherwise an ID the file defines is defined here, and ACTIVE.md's own
file is the workstream its `workstream:` line names; otherwise each
home in the sentence is tried, nearest first. An ID with no home of its
own whose sentence offers only homes written beside OTHER IDs is
unhomed (`home_beside` names them), not home-lacking at a neighbour's
home. A tag home is the whole tree at the tag, read with `git`: the
tag-named workstream first, then every workstream file there
(`resolved_in` names the one that defined it). Not references: an ID
inside a code span holding more than the ID (a quoted form), and a
provenance note, `(was <name> <ID>)`. A home is named once per block: a
bare mention AFTER a homed one in the same block inherits its class
and home (`homed_by_line` says which). Placeholders with no digit
(#XX-N) and the literal #G-XX are skipped. Classes with their lines,
never a count.

`paths` is the review skill's cheapest staleness probe: every
path-like token in Decisions and open task blocks -- a token with a `/`
or a known extension, code spans included, URLs and workstream or tag
references excluded -- with whether it exists relative to the root, else
relative to the kit checkout (WORKSTREAM_KIT_DIR in the environment or in
the project's settings.json env, where install.sh records it), or, for a
`~` path, the home directory, and whether it sits in a strike. Each entry
says where it resolved (`resolved_in`: project, kit, absolute, sibling:<name> or null); a
path found only in the kit is also listed under `kit`, since a task in a
kit-using project routinely names the kit's own files. A BARE name
(`CLAUDE.md`, `rules/`: one segment, unanchored) could sit anywhere and
is listed apart under `bare`, never as missing, with `exists` null
rather than false; `missing` holds the anchored, unstruck tokens that
resolve nowhere and is the verdict to read -- a row's `exists` alone is
not. Three shapes that resolve nowhere and are not missing files go
under `unverifiable` instead, each row's `shape` saying which: `name`
(one slash, no extension, a first segment that is no directory here --
owner/repository, a branch or tag, a date range, a word pair),
`template` (a placeholder such as YYYY naming a series) and
`elsewhere` (a path whose first directory is in neither the project
nor the kit, in a block that names another repository by owner/name
or by a sibling checkout's directory name, bare or as `../<name>`). A
path in a block naming a sibling checkout is also read in that sibling,
and found there it resolves (`resolved_in: sibling:<name>`). A missing
path whose first directory exists here stays in `missing`. `learning_targets` reads
every DISPOSITIONED Learning (terminal marker, not struck whole): each
anchored path its disposition cites (from the marker on), whether it
exists here, in the kit, under either one's `.claude/skills/` (as
written or inside one skill) or in a sibling the entry names, and -- for a
file found and an insight quoting an identifier (a backticked span
before the marker that is not a path) -- whether any still occurs there,
`phrase_found` null when there was nothing to test. `targets_missing`
(leaving out a `name` or `template` shape, as above, on the row's
`shape`) and `targets_phrase_absent` are the rows to read in extract's
Move 1.

`decay` is the status skill's critical-path decay compare: for each
workstream, its open task count and, where a critical-path paragraph
exists, the newest commit timestamp among the paragraph's lines (git
blame) against each open task's mint timestamp (the first commit whose
diff adds its `#XX-N:`), reporting every task minted after the
paragraph. Timestamps, never dates, so a task minted the same day but
hours after the paragraph is reported. A paragraph naming no task ID
(gates aside) is `shape: queue`: it states order, a task minted after
it is what it predicts, and only the count (`minted_since`) is
reported, with `minted_after` null rather than an empty list to review.
Any edit to the paragraph re-baselines that compare, so a named path
also reports `unnamed_before`: the open tasks minted at or before its
last edit that it does not name, with the edit's time -- a zero
`minted_since` after an edit is not a path followed. A phase the path
names, by its heading code `(XX)` or as `the XX tasks`, names that
phase's open tasks: they are listed in `covered_by_phase`, the codes in
`phases_named`, and leave `unnamed_before`, which holds only the tasks
nothing in the path reaches.
`status_in_path` lists the status a path holds against the rule's
ORDER ONLY: each checkbox mark, DONE, date (a tag's own date aside)
and commit hash in it, read whether or not the file is measurable.
A workstream.md with uncommitted changes is unmeasurable, not current:
`unmeasurable` names why and `minted_since`, `minted_after` and
`unnamed_before` are null,
never a 0 or [] that reads as a measured answer. `open_tasks` counts
every open task line outside Deletion Criteria, as the hook does, and
a line whose ID the task grammar cannot parse is listed in
`unparsable_ids` rather than dropped.

`git` is the status skill's three git reads -- last-commit date per
state file, and per workstream.md its last review (the newest commit
touching it titled `Review <type/name>: ...` with its own type/name,
the review skill's Move 6 commit; null when none, since a review that
leaves notes in a second workstream did not review that one) and
`unattributed_reviews`, the date and title of each newer `Review `
commit touching it whose title gives no type/name, or no colon and this
one's after another's, for the reader to place, commits ahead of the upstream or the named
remote branch, uncommitted state under .state/ -- and, with --tags, the closure reads:
for every ws/* tag whether its commit is contained in a remote branch,
how many commits the tag would carry that the remote branch lacks, and
whether the tag ref is on the remote. The remote listing is the one
network call, taken only under --tags.

`fires` is the extract skill's firing symptoms as one verdict per
workstream, each symptom named -- and one symptom that is not a drain:
open tasks dated ahead, every open task or gate whose block names a
FUTURE date after `before` or `by` (`re-auth the keys before
2026-12-25`), nearest first, since a hard date sits on neither the
critical path nor ACTIVE.md's Next unless someone reads every open
line; past dates are provenance and are not read. The drain symptoms:
undispositioned Learnings, and among
them a probable misplaced marker (a marker word with its date straight
after it, standing mid-sentence, so the entry scores open), a completed
phase, an open task line outside ## Backlog (appended after the
section ended, which the roster counts and no phase count sees), a
Learning, Open Question or Decision entry outside its own section
(every check for an entry is bounded to its section, so a misfiled one
is exempt from all of them), a
sentence severed inside a wrapped block (a continuation opening
lowercase, after any opening emphasis or square bracket, under a line
ending a sentence, after any closing markup such as `.**` or `.)` --
an insertion landed mid-sentence, and every count still passes), size past the hook's
threshold (quiet while `size_ack: <date>` in the frontmatter holds: 30
days, or until the file grows a quarter past its size at that date),
a notes.md beside the file, a file in the directory the kit
does not know, a STANDING criterion never re-checked, last
re-checked longer ago than the interval (30 days unless
--interval-days says otherwise), or breached at its last re-check. A
criterion's last re-check is its NEWEST stamp, whichever end of the
line it sits at: `HOLDS <date>`, or a breach, `FAILS <date>` (`DOES
NOT HOLD <date>` and `NO LONGER HOLDS <date>` read the same), and a
breach at least as new as the newest HOLDS is a breach. A criterion
whose newest stamp is `UNESTABLISHED <date>` has never held, and fires
nothing: the backlog makes it true, not a drain. Any other criterion --
ticked, or open and not STANDING -- whose newest stamp is a breach
fires as failing at its newest stamp, its checkbox named, since a tick
says when it was met and the stamp says what the last check found.
A deferred Learning (QUEUED, DEFERRED, PENDING) fires when it waits on
nothing live: every task its deferral names -- in the marker's own
sentence, else anywhere in the entry -- is ticked or sits in a paused
or done workstream, or it names no task at all; and while the
workstream reads as closing, every deferred Learning fires, to be
routed before the file is archived. An unresolved Open Question fires when no
live task will resolve it: it names no task, or every task it names
is ticked or sits in a paused or done workstream. A paused workstream is
still measured: the exposed case is the one nobody reads. Prints one
text line per workstream for the session-start hook, JSON with --json.
It says what fires, never who should run the drain.

`bare-ids` is the rule's gloss convention as a check: every task, gate,
Decision, Learning or Open Question ID mentioned in live prose owes a
few words saying what it is, in the canonical form `#QX-37 (the phase
split question)` or `#QX-37 "the phase split question"`, a home allowed
between (`#QX-30 in project/tier (the neutrality sort)`, or a project,
`in other-proj`, `in other-proj's feature/tier`, or `in other-proj's
ws/tag` for a closed one), at the ID's first mention in each
paragraph; a gloss may hold one nested parenthetical, as when it
names a glossed ID itself. Over a project root it reads ACTIVE.md's
body and, for every workstream, the Purpose, the critical path, open
task blocks, unresolved Open Questions and open or STANDING criteria
-- the live content the rule's adoption pass names; completed notes
and Decisions are frozen provenance and are not read. With --stdin it
reads a draft (a status statement, a message) instead, so a skill can
check its own text before delivery; a leading block of flat
frontmatter, `key: value` lines, is skipped there as in ACTIVE.md;
empty or whitespace-only input exits 2, since nothing was checked.
Exempt everywhere: the line that defines the ID, code spans and fenced
blocks, struck spans.
Lists every bare mention with file, line and context; --text prints one
summary line per file that has any, nothing when none has.

`self-check` fires every pattern the record uses at built-in
known-positive and known-negative strings and exits 1 on any miss,
naming the pattern and the string. The status skill runs it before
trusting any zero it is about to report.
"""

import json
import os
import re
import sys

sys.dont_write_bytecode = True  # the scripts dir is a payload install.sh copies whole
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from workstream_state import (  # noqa: E402
    ANY_HEADING_RE, CHECKBOX_ID_RE, CHECKBOX_RE, CROSS_REF_TAG_RE, CROSS_REF_WS_RE,
    DECISION_HEADING_RE, DELETION_DONE_RE, DELETION_OPEN_RE, DONE_GATE_RE, DONE_LINE_RE,
    GATE_LINE_RE, HOLDS_RE, HOLD_RE, ID_RE, LEARNING_RE, LIST_ITEM_RE, PHASE_HEADING_RE,
    SATISFIED_MARK_RE, TASK_CODE_RE, TOP_HEADING_RE, TOTAL_OPEN_RE, with_learning_tails,
    blank_strikes, disposition, extract_section, marker_counts, TERMINAL_RE, find_workstreams, fold_blocks, in_strike,
    git, join_block, line_at, negated, read_lines, require_root, section_of, sentence_span,
    split_sentences, state_files, strip_frontmatter, workstream_id, SIZE_BYTES,
    CROSS_REF_WS_RE as _WS_RE, TASK_ID_RE,
    bare_ids, blank_fences, purpose_paragraphs_for_gloss, TASK_ID_FORM, GATE_ID_FORM, PROJECT_HOME,
    without_comments, open_question, misplaced_markers, HTML_COMMENT_RE,
    CHECKBOX_HASH_RE, BREACH_RE, standing_state, ENTRY_FORMS, open_item_wraps,
    DEFERRED_RE, DEFERRED_DATED_RE, section_bounds,
    UNESTABLISHED_RE, standing_unestablished,
    WS_TYPES, HomeRE, is_home,
)

# A `###` heading under Backlog that declares no code (`### Gates`).
UNCODED_PHASE_RE = re.compile(r'^###\s+(?!.*\([A-Za-z0-9]+(?:\s*/\s*[A-Za-z0-9]+)*\))(.+?)\s*$')

PROG = 'workstream-record.py'


def usage(msg=None):
    if msg:
        sys.stderr.write("%s: %s\n" % (PROG, msg))
    sys.stderr.write(__doc__)
    sys.exit(2)


# --- record: the per-workstream fields -----------------------------------

# Where a Purpose's own prose ends: a critical-path paragraph or heading
# some workstreams keep under Purpose, whose closing sentence names tasks
# and gates rather than a done condition.
PURPOSE_END_RE = re.compile(r'^\s*(?:\*\*Critical path|#{1,6}\s+.*critical path)', re.I)
# A done condition written with a qualifier: `Done for the first release
# means ...`. A bare `done` or `means` is ordinary prose and is not read.
DONE_MEANS_RE = re.compile(r'\b[Dd]one\b[^.;:]*?\bmeans\b')


def purpose_fields(lines):
    """`first`, the Purpose's first sentence, and `done`: the sentence
    carrying `Done means`, else one where `done` leads to `means`, else
    the last sentence of the Purpose's own prose -- the text before any
    critical-path paragraph or heading the section holds."""
    section = extract_section(lines, r'^##\s+Purpose\s*$')
    # An HTML comment is the template's guidance, not the workstream's
    # text: the create template's note under the Purpose placeholder was
    # returned as the done sentence (`-->`) of a filled template.
    _, kept = without_comments('', [text for _, text in section])
    texts = [HTML_COMMENT_RE.sub(' ', text) for text in kept]
    own = []
    for text in texts:
        if PURPOSE_END_RE.match(text):
            break
        own.append(text)
    joined = ' '.join(text.strip() for text in texts if text.strip())
    sentences = split_sentences(joined)
    if not sentences:
        return {"first": "", "done": ""}
    first = sentences[0]
    own_sentences = split_sentences(' '.join(t.strip() for t in own if t.strip())) or sentences
    done = next((s for s in own_sentences if 'Done means' in s),
                next((s for s in own_sentences if DONE_MEANS_RE.search(s)), own_sentences[-1]))
    return {"first": first, "done": done}


def hold_matches(start_no, raw):
    text, starts = join_block(raw, start_no)
    blanked = blank_strikes(text)
    out = []
    for m in HOLD_RE.finditer(blanked):
        if negated(blanked, m.start()):
            continue
        start = max(0, m.start() - 100)
        end = min(len(text), m.end() + 100)
        out.append({"line": line_at(starts, m.start()), "match": m.group(0), "context": text[start:end]})
    return out


def cross_ref_matches(start_no, raw):
    text, starts = join_block(raw, start_no)
    text = blank_strikes(text)
    found = []
    for m in CROSS_REF_WS_RE.finditer(text):
        found.append((m.start(), m.end(), "workstream", m.group(0)))
    for m in CROSS_REF_TAG_RE.finditer(text):
        found.append((m.start(), m.end(), "tag", m.group(0)))
    found.sort(key=lambda t: t[0])

    ids = list(ID_RE.finditer(text))

    out = []
    for start, _end, kind, target in found:
        preceding_id = None
        best_start = -1
        for idm in ids:
            if idm.end() <= start and idm.start() > best_start:
                best_start = idm.start()
                preceding_id = idm.group(0)
        out.append({
            "line": line_at(starts, start),
            "target": target,
            "kind": kind,
            "preceding_id": preceding_id,
        })
    return out


def _join_run(run):
    """(text, start, raw) for consecutive fold_blocks entries, the blank
    lines between them restored so raw is one contiguous span."""
    text = ' '.join(r[2] for r in run)
    raw = []
    for k, (start, _kind, _text, braw) in enumerate(run):
        if k:
            prev = run[k - 1]
            raw.extend([''] * (start - (prev[0] + len(prev[3]))))
        raw.extend(braw)
    return text, run[0][0], raw


def critical_path_field(blocks):
    """The critical path WHOLE: the paragraph beginning `**Critical path`
    with any list items directly after it, or everything under a heading
    naming the critical path up to the next heading. A path whose order
    is a numbered list under a lead paragraph -- `Resequenced ... by
    /workstream-review`, then `1.`, `2.` -- was read as the lead
    paragraph alone, and every check reading the order saw none.
    Returns (joined_text, start_line_no, raw_lines) or ("not found", None, [])."""
    for idx, (start, kind, text, raw) in enumerate(blocks):
        if kind != 'heading' and text.startswith('**Critical path'):
            run = [blocks[idx]]
            for nb in blocks[idx + 1:]:
                if nb[1] != 'item' or CHECKBOX_RE.match(nb[3][0]):
                    break
                run.append(nb)
            return _join_run(run)
    heading_re = re.compile(r'^#{2,6}\s+Critical path\b', re.IGNORECASE)
    for idx, (start, kind, text, _raw) in enumerate(blocks):
        if kind == 'heading' and heading_re.match(text):
            run = []
            for nb in blocks[idx + 1:]:
                if nb[1] == 'heading':
                    break
                run.append(nb)
            if run:
                return _join_run(run)
            break
    return "not found", None, []


def phase_records(lines):
    """Phases under ## Backlog, POSITION-KEYED: a task belongs to the
    heading it sits under, so the per-heading sum plus the outside count
    equals the total by construction and a negative is unrepresentable.
    A task whose code the heading does not declare is reported as a
    mismatch, provenance rather than arithmetic. An UNCODED `###`
    heading (`### Gates`) is a phase of its own with `code` null: it
    ends the coded phase above it, its lines count under it, and it
    declares no code, so a line under it is never a mismatch and a
    code no heading declares is still named in codes_without_heading.
    Each phase carries its
    DONE counts beside the open ones, so a completed phase -- done above
    zero, nothing open -- is visible without a second scan."""
    backlog = extract_section(lines, r'^##\s+Backlog\s*$')
    phases = []
    current = None
    outside = 0
    mismatches = []
    declared_codes = set()
    task_codes = set()
    pending = []
    for line_no, text in backlog:
        m = PHASE_HEADING_RE.match(text)
        if m:
            codes = [c.strip() for c in m.group(2).split('/')]
            declared_codes.update(codes)
            current = {"name": m.group(1), "code": m.group(2),
                       "codes": codes, "open_tasks": 0, "open_gates": 0,
                       "done_tasks": 0, "done_gates": 0}
            phases.append(current)
            continue
        m = UNCODED_PHASE_RE.match(text)
        if m:
            current = {"name": m.group(1), "code": None,
                       "codes": [], "open_tasks": 0, "open_gates": 0,
                       "done_tasks": 0, "done_gates": 0}
            phases.append(current)
            continue
        if DONE_LINE_RE.match(text):
            if current is not None:
                if DONE_GATE_RE.match(text):
                    current["done_gates"] += 1
                else:
                    current["done_tasks"] += 1
            continue
        if not TOTAL_OPEN_RE.match(text):
            continue
        is_gate = bool(GATE_LINE_RE.match(text))
        cm = TASK_CODE_RE.search(text)
        code = cm.group(1) if cm else None
        # A gate's code is ambiguous where a task's is not: `#G-W3a` is
        # phase W3, while `#G-QK2` is the second gate of phase QK. Both
        # readings are carried and the one a heading declares wins.
        cands = [code] if code else []
        if code and is_gate:
            letters = re.match(r'[A-Z]+', code).group(0)
            if letters != code:
                cands.append(letters)
        pending.append((line_no, cands, current))
        if current is None:
            outside += 1
            continue
        if is_gate:
            current["open_gates"] += 1
        else:
            current["open_tasks"] += 1
    for line_no, cands, heading in pending:
        if not cands:
            continue
        local = [c for c in cands if heading is not None and c in heading["codes"]]
        known = [c for c in cands if c in declared_codes]
        code = (local or known or cands[-1:])[0]
        task_codes.add(code)
        if heading is not None and heading["codes"] and not local:
            mismatches.append({"line": line_no, "code": code,
                               "heading": heading["name"], "heading_code": heading["code"]})
    records = [{"name": p["name"], "code": p["code"],
                "open_tasks": p["open_tasks"], "open_gates": p["open_gates"],
                "done_tasks": p["done_tasks"], "done_gates": p["done_gates"]}
               for p in phases]
    codes_without_heading = sorted(task_codes - declared_codes)
    return records, outside, mismatches, codes_without_heading


def continuation_counts(lines):
    """The conformance detector: continuation lines belonging to checkbox
    lines, open and done counted apart. The rule keeps backlog lines and
    deletion criteria on one line, so a continuation that WRAPS an open
    item is one the line-anchored counts cannot see -- flush left always,
    indented unless it is a note (`open_item_wraps`, the reading rotate
    refuses on); under a done item it is usually a completion-note
    block, and every continuation counts."""
    done_cont = 0
    state = None
    for line in lines:
        if line.strip() == '' or ANY_HEADING_RE.match(line) or LIST_ITEM_RE.match(line):
            if CHECKBOX_RE.match(line):
                state = 'open' if DELETION_OPEN_RE.match(line) else 'done'
            else:
                state = None
            continue
        if state == 'done':
            done_cont += 1
    return len(open_item_wraps(lines, DELETION_OPEN_RE)), done_cont


def composition(lines):
    """Bytes per `## ` section, and bytes inside checkbox BLOCKS split
    done/open -- the extract skill's composition report, which decides
    whether an oversized file is a candidate for rotation (mostly finished
    work) or live scope (mostly open work). A checkbox block runs from
    its line to the next blank line or heading, so a completion note
    scores as done. Byte counts include each line's newline. Hand-rolled
    three times in one day this came out three different ways, in the
    direction that decides what to do."""
    sections = {}
    current = '(before the first ## heading)'
    done = 0
    open_ = 0
    state = None
    for line in lines:
        n = len(line.encode('utf-8')) + 1
        if TOP_HEADING_RE.match(line):
            current = line.strip()
        sections[current] = sections.get(current, 0) + n
        if line.strip() == '' or ANY_HEADING_RE.match(line):
            state = None
        elif CHECKBOX_RE.match(line):
            state = 'open' if DELETION_OPEN_RE.match(line) else 'done'
        if state == 'done':
            done += n
        elif state == 'open':
            open_ += n
    ordered = sorted(sections.items(), key=lambda kv: -kv[1])
    return {
        "sections": [{"heading": h, "bytes": b} for h, b in ordered],
        "checkbox_bytes": {
            "done": done,
            "open": open_,
            "done_open_ratio": round(done / open_, 2) if open_ else None,
        },
    }


# A disposition's REFERENT, the cheap cases. The marker says an entry
# left the file; what it points at can still be gone or not yet there.
TARGET_MARKER_WORDS = ('APPLIED', 'ROUTED', 'EXTRACTED', 'SENT', 'HANDED OFF', 'FULFILLED')
NO_TARGET_WORDS = ('APPLIED', 'ROUTED', 'EXTRACTED')
# A path under .state/ naming a file or directory; a handoff file is the
# sanctioned form of HANDED OFF (the receiver's triage is its home), and a
# bare `.state/` is prose about the directory, so neither is a finding.
STATE_PATH_RE = re.compile(r'(?<![\w-])\.state/(?!handoffs/)[\w.-][\w./-]*')
TARGET_TOKEN_RE = re.compile(
    r'[\w.~-]*/[\w./-]+|\b[\w-]+\.(?:md|py|sh|json|txt|ya?ml|toml)\b|#[A-Z][A-Z0-9]*-[0-9]+[a-z]?|#G-[A-Z0-9]+'
    r'|\b[0-9a-f]{7,40}\b|https?://|\b(?:D|L)[0-9]+\b|\bOQ-[0-9]+\b'
)
OUTSIDE_TARGET_RE = re.compile(r'[\w.~-]*/[\w./-]+|\b[\w-]+\.(?:md|py|sh|json|txt|ya?ml|toml)\b|\b[0-9a-f]{7,40}\b|https?://')


def target_flags(text, lines):
    """What a TERMINAL Learning's last disposition points at, in the
    three cases a marker cannot vouch for, as a list of
    {"kind", "detail"}: `state_path`, the last marker's sentence names a
    path under .state/, a file the archive removes; `open_task_here`,
    its only targets are tasks this file defines and at least one is
    still open, so the routing is aspirational until that task runs and
    impossible under a close, since the tag lands first; `no_target`, an
    APPLIED, ROUTED or EXTRACTED entry naming no path, file, ID, commit,
    URL, workstream, tag or `integration target:` phrase anywhere. The score is unchanged: these are
    referent findings beside a form verdict, never a re-score. Measured
    2026-11-11 over 602 terminal Learnings in 104 workstream files: 7
    state_path and 34 same-workstream-task-only, before the open-task
    narrowing; no_target matched none. After the narrowing to an open task
    and to a named path outside the handoff inbox: 13 open_task_here and
    1 state_path, a durable baseline file kept under .state/; once a
    target named in words counts, 7 no_target, each an APPLIED whose
    entry cites nothing it was applied to."""
    body = blank_strikes(text)
    marks = marker_counts(body, TERMINAL_RE)
    if not marks:
        return []
    last = marks[-1]
    s, e = sentence_span(body, last.start())
    sent = body[s:e]
    word = last.group(0)
    out = []
    m = STATE_PATH_RE.search(sent)
    if m:
        out.append({"kind": "state_path", "detail": m.group(0)})
    if word in TARGET_MARKER_WORDS:
        ids = list(dict.fromkeys(TASK_ID_RE.findall(sent)))
        rest = TASK_ID_RE.sub(' ', sent)
        homed = CROSS_REF_WS_RE.search(sent) or CROSS_REF_TAG_RE.search(sent)
        if ids and not homed and not OUTSIDE_TARGET_RE.search(rest):
            defined = [i for i in ids if defines(lines, i)]
            open_ = [i for i in defined
                     if any(re.match(r'^ *- \[ \] ' + re.escape(i) + r'(?![\w-])', l) for l in lines)]
            if len(defined) == len(ids) and open_:
                out.append({"kind": "open_task_here", "detail": ", ".join(open_)})
    # The entry's own ID is not a target: strip the `- L<n>` that opens it.
    own = re.sub(r'^- (?:~~)?L[0-9]+', '', body)
    # A target named in words (`Integration target: the patch README`)
    # is named: the check is for an entry that names none at all.
    if word in NO_TARGET_WORDS and not TARGET_TOKEN_RE.search(own) \
            and not CROSS_REF_WS_RE.search(own) and not CROSS_REF_TAG_RE.search(own) \
            and not re.search(r'integration target:?\s+\S', own, re.IGNORECASE):
        out.append({"kind": "no_target", "detail": word})
    return out


def learnings_field(lines, blocks):
    """Learnings, block-scoped and bounded to ## Learnings: a disposition
    marker on a wrapped continuation counts, and a list item beginning
    `- L` inside a Decision does not -- one scored as a 65th Learning in
    a section holding 64. A marker is told from a MENTION by the rule in
    workstream_state.disposition: sentence-start position plus a date in
    the sentence. Terminal and deferred are reported apart."""
    learnings_lines = {no for no, _t in extract_section(lines, r'^##\s+Learnings\s*$')}
    terminal = 0
    deferred = []
    undispositioned = []
    misplaced = []
    flagged = []
    count = 0
    for start, kind, text, raw in with_learning_tails(lines, blocks):
        if kind == 'item' and LEARNING_RE.match(raw[0]) and start in learnings_lines:
            count += 1
            d = disposition(text)
            if d == 'terminal':
                terminal += 1
                for fl in target_flags(text, lines):
                    flagged.append({"line": start, "id": 'L' + LEARNING_RE.match(raw[0]).group(1),
                                    "kind": fl["kind"], "detail": fl["detail"]})
            elif d == 'deferred':
                deferred.append(text)
            else:
                undispositioned.append(text)
                for word, sent in misplaced_markers(text):
                    misplaced.append({"line": start, "id": 'L' + LEARNING_RE.match(raw[0]).group(1),
                                      "word": word, "sentence": sent})
    return {"count": count, "terminal": terminal, "deferred": deferred,
            "undispositioned": undispositioned, "misplaced_markers": misplaced,
            "target_flags": flagged}


def open_outside_backlog_field(lines):
    """Every open checkbox line (task or gate) whose section is not
    ## Backlog, with its line and ID -- a task the counts cannot see.
    The Deletion Criteria section is exempt: a criterion is a checkbox
    outside the Backlog by design, and one that OPENS with a task ID
    (`- [ ] #QX-30 in project/x names ...`) is a criterion about that
    task, not the task -- a fresh workstream's criteria fired this
    symptom within the hour of the check shipping."""
    sections = section_of(lines)
    out = []
    for i, line in enumerate(lines):
        if not TOTAL_OPEN_RE.match(line):
            continue
        if sections[i] in ('## Backlog', '## Deletion Criteria'):
            continue
        m = CHECKBOX_ID_RE.match(line)
        out.append({"line": i + 1, "id": m.group(2) if m else None,
                    "section": sections[i]})
    return out


def misplaced_entries_field(lines):
    """Every Learning, Open Question or Decision ENTRY (ENTRY_FORMS) that
    sits outside its own section, with its line, ID, kind, the section
    it sits in and the one it belongs in. Every check written for an
    entry is bounded to its section, so an entry filed under another
    heading is EXEMPT from the check meant to catch it: an undispositioned
    Learning under ## Open Questions fired nothing, and three sat there
    in one workstream for a day with every probe reading clean. Fenced
    blocks are skipped, since a file may quote an entry."""
    sections = section_of(lines)
    out = []
    for i, line in enumerate(blank_fences(lines)):
        for kind, rx, home in ENTRY_FORMS:
            m = rx.match(line)
            if m and sections[i] != home:
                out.append({"line": i + 1, "id": m.group(1), "kind": kind,
                            "section": sections[i], "belongs_in": home})
    return out


def unparsable_ids_field(lines):
    """Every Backlog checkbox line that opens with an ID-shaped token the
    task-ID grammar cannot parse (`#P8-V`). The hook counts such a line
    as an open task and every ID-reading call site drops it, so the two
    disagree over the same file with nothing saying why; reporting the
    line is what lets a consumer whose IDs are out of convention learn it
    from the tool rather than from a wrong count."""
    out = []
    for line_no, text in extract_section(lines, r'^##\s+Backlog\s*$'):
        if CHECKBOX_ID_RE.match(text):
            continue
        m = CHECKBOX_HASH_RE.match(text)
        if m:
            out.append({"line": line_no, "token": m.group(1)})
    return out


def build_workstream_record(path, rel_path):
    size_bytes = os.path.getsize(path)
    with open(path, 'r', encoding='utf-8', errors='replace') as f:
        content = f.read()
    lines = content.splitlines()
    blocks = fold_blocks(lines)

    purpose = purpose_fields(lines)

    phases, tasks_outside_phases, code_mismatches, codes_without_heading = phase_records(lines)
    # Deletion Criteria are excluded: a criterion that OPENS with a task
    # ID is a criterion about that task, and counting it here too read
    # one high beside the criteria count -- the hook does the same.
    sections = section_of(lines)
    total_open = sum(1 for i, line in enumerate(lines)
                     if TOTAL_OPEN_RE.match(line) and sections[i] != '## Deletion Criteria')
    # An open task line OUTSIDE ## Backlog -- appended after the section
    # ended, under Decisions or below -- is counted by the hook's roster
    # (which anchors on the line) and by nothing position-keyed: the
    # phases sum fell one short of the roster with no field naming why.
    open_outside_backlog = open_outside_backlog_field(lines)

    first_open_task = None
    for i, line in enumerate(lines):
        if TOTAL_OPEN_RE.match(line):
            first_open_task = {"line": i + 1, "text": line}
            break

    # Open gates: the whole gate BLOCK is read for the dated marker, so a
    # marker on a wrapped continuation is seen and a bare mention is not.
    open_gates_list = []
    for start, kind, text, raw in blocks:
        if kind == 'item' and GATE_LINE_RE.match(raw[0]):
            open_gates_list.append({
                "line": start,
                "text": raw[0],
                "satisfied_text": bool(SATISFIED_MARK_RE.search(text)),
            })

    critical_path, cp_line, cp_raw = critical_path_field(blocks)

    # Hold lines / cross refs. Sources: every open task block and gate
    # block (folded), every phase heading under ## Backlog, and the
    # critical-path paragraph -- each searched as one string.
    sources = []
    for start, kind, text, raw in blocks:
        if kind == 'item' and TOTAL_OPEN_RE.match(raw[0]):
            sources.append((start, raw))
    for line_no, text in extract_section(lines, r'^##\s+Backlog\s*$'):
        if PHASE_HEADING_RE.match(text):
            sources.append((line_no, [text]))
    if critical_path != "not found":
        sources.append((cp_line, cp_raw))
    sources.sort(key=lambda s: s[0])

    hold_lines = []
    cross_refs = []
    for start_no, raw in sources:
        hold_lines.extend(hold_matches(start_no, raw))
        cross_refs.extend(cross_ref_matches(start_no, raw))

    # Latest Decision, bounded to ## Decisions: a `### D<n>` heading
    # elsewhere is a mention, not a decision.
    decision_nums = [int(m.group(1)) for _no, line in extract_section(lines, r'^##\s+Decisions\s*$')
                     for m in [DECISION_HEADING_RE.match(line)] if m]
    latest_decision = {
        "max": max(decision_nums) if decision_nums else None,
        "count": len(decision_nums),
    }

    learnings = learnings_field(lines, blocks)

    deletion_section = extract_section(lines, r'^##\s+Deletion Criteria\s*$')
    # Criteria are read as BLOCKS, the rule's discipline for anything that
    # reads a marker or a hold: the rule keeps each criterion on one line,
    # but a file that breaks the exemption must mis-score nothing -- a
    # consumer's two STANDING criteria with five HOLDS cycles each on
    # continuation lines read as `standing: 0, open: 2` for months, a
    # quiet wrong answer. `wrapped` counts the continuation lines so the
    # breach is visible beside the fields it would have degraded.
    # An HTML comment folded into a criterion is template guidance, so
    # it is dropped before scoring: the create template's STANDING
    # example comment made its placeholder criterion score as a STANDING
    # one, never re-checked and wrapped.
    crit_blocks = [without_comments(text, raw) for _s, kind, text, raw
                   in fold_blocks([t for _n, t in deletion_section]) if kind == 'item']
    deletion_open = sum(1 for text, _r in crit_blocks
                        if DELETION_OPEN_RE.match(text) and 'STANDING' not in text)
    deletion_done = sum(1 for text, _r in crit_blocks if DELETION_DONE_RE.match(text))
    wrapped_criteria = sum(len(raw) - 1 for text, raw in crit_blocks
                           if DELETION_OPEN_RE.match(text) or DELETION_DONE_RE.match(text))
    # STANDING criteria are health conditions, never unmet. Each block's
    # NEWEST stamp, HOLDS or a breach, is its latest re-check
    # (workstream_state.standing_state), and the oldest of those is what a
    # reader needs; a block whose newest stamp is a breach is listed in
    # `standing_breaches`, since an age alone cannot say the last re-check
    # found the condition false.
    standing_lines = [text for text, _r in crit_blocks
                      if DELETION_OPEN_RE.match(text) and 'STANDING' in text]
    holds_dates = []
    never = 0
    breaches = []
    unestablished = []
    for text in standing_lines:
        # Never held: counted apart, and kept out of the re-check age and
        # the breaches, since neither describes a condition not yet true.
        unest = standing_unestablished(text)
        if unest:
            unestablished.append({"date": unest, "text": text[:160]})
            continue
        latest, breach = standing_state(text)
        if latest:
            holds_dates.append(latest)
        else:
            never += 1
        if breach:
            breaches.append({"date": breach, "text": text[:160]})
    # Every OTHER criterion whose newest stamp is a breach: a ticked one,
    # STANDING or not, and an open ordinary one. A ticked criterion
    # stamped FAILS twice read as `standing_breached: 0`, since only open
    # STANDING lines were read; a checkbox says when it was ticked, the
    # newest stamp says what the last check found.
    failing = []
    for text, _r in crit_blocks:
        checked = bool(DELETION_DONE_RE.match(text))
        if not checked and not DELETION_OPEN_RE.match(text):
            continue
        if not checked and 'STANDING' in text:
            continue
        _latest, breach = standing_state(text)
        if breach:
            failing.append({"date": breach, "checked": checked, "text": text[:160]})

    open_cont, done_cont = continuation_counts(lines)

    return {
        "path": rel_path,
        "purpose": purpose,
        "phases": phases,
        "open_total": total_open,
        "tasks_outside_phases": tasks_outside_phases,
        "open_outside_backlog": open_outside_backlog,
        "unparsable_ids": unparsable_ids_field(lines),
        "misplaced_entries": misplaced_entries_field(lines),
        "codes_without_heading": codes_without_heading,
        "code_heading_mismatches": code_mismatches,
        "first_open_task": first_open_task,
        "open_gates": open_gates_list,
        "hold_lines": hold_lines,
        "cross_refs": cross_refs,
        "critical_path": critical_path,
        "latest_decision": latest_decision,
        "learnings": learnings,
        "deletion_criteria": {
            "open": deletion_open, "done": deletion_done,
            "standing": len(standing_lines),
            "standing_oldest_holds": min(holds_dates) if holds_dates else None,
            "standing_never_rechecked": never,
            "standing_breached": len(breaches),
            "standing_breaches": breaches,
            "failing": failing,
            "standing_unestablished": len(unestablished),
            "standing_unestablished_criteria": unestablished,
            "wrapped": wrapped_criteria,
        },
        "wrapped_lines": {"open_items": open_cont, "done_items": done_cont},
        "size_bytes": size_bytes,
        "composition": composition(lines),
        "closing": closing_signal(lines, phases, total_open, deletion_open,
                                  sum(1 for text, _r in crit_blocks
                                      if DELETION_DONE_RE.match(text) and 'STANDING' not in text)),
    }


def closing_signal(lines, phases, total_open, deletion_open, deletion_done):
    """Why the workstream reads as CLOSING, or None: it is not a
    `maintain` workstream, which never closes; its Completion (CL) phase
    has an open task; and either nothing outside it is open, or it has
    deletion criteria that are not STANDING and every one is met. The size
    advice turns on it: a drain thins the record the closure tag will
    hold, and two drains of one closing workstream each reached `carry
    the size to closure` by judgment alone after the SIZE line said to
    drain."""
    if any(re.match(r'^type:\s*maintain\s*$', l) for l in lines[:12]):
        return None
    cl_open = sum(p["open_tasks"] + p["open_gates"] for p in phases
                  if p["code"] and "CL" in [c.strip() for c in p["code"].split('/')])
    if not cl_open:
        return None
    if total_open == cl_open:
        return "only its Completion phase is open"
    if deletion_open == 0 and deletion_done > 0:
        return "every deletion criterion is met"
    return None


def build_active_record(path, rel_path):
    with open(path, 'r', encoding='utf-8', errors='replace') as f:
        content = f.read()
    lines = content.splitlines()
    body = strip_frontmatter(lines)
    body_lines = [text for _no, text in body]
    offset = body[0][0] - 1 if body else 0

    hold_lines = []
    cross_refs = []
    for start, _kind, _text, raw in fold_blocks(body_lines):
        line_no = start + offset
        hold_lines.extend(hold_matches(line_no, raw))
        cross_refs.extend(cross_ref_matches(line_no, raw))

    return {
        "path": rel_path,
        "hold_lines": hold_lines,
        "cross_refs": cross_refs,
    }


def coverage(workstreams):
    """Files in which each field matched at least once. A field at zero
    across a corpus whose files visibly carry the construct is a
    calibration failure of the instrument, not a fact about the project;
    the consuming skill reads a zero here before reading the field."""
    def count(pred):
        return sum(1 for r in workstreams if pred(r))
    return {
        "files": len(workstreams),
        "phases": count(lambda r: bool(r["phases"])),
        "open_gates": count(lambda r: bool(r["open_gates"])),
        "gates_satisfied": count(lambda r: any(g["satisfied_text"] for g in r["open_gates"])),
        "hold_lines": count(lambda r: bool(r["hold_lines"])),
        "cross_refs": count(lambda r: bool(r["cross_refs"])),
        "critical_path": count(lambda r: r["critical_path"] != "not found"),
        "learnings": count(lambda r: r["learnings"]["count"] > 0),
        "learnings_dispositioned": count(
            lambda r: r["learnings"]["terminal"] > 0 or bool(r["learnings"]["deferred"])
        ),
    }


def build_record(root):
    workstreams = [build_workstream_record(p, rel) for p, rel in find_workstreams(root)]
    active_path = os.path.join(root, '.state', 'ACTIVE.md')
    active = None
    if os.path.isfile(active_path):
        active = build_active_record(active_path, os.path.relpath(active_path, root))
    return {"workstreams": workstreams, "active": active, "coverage": coverage(workstreams)}


def cmd_record(args):
    if len(args) != 1:
        usage("record takes exactly one project root")
    root = require_root(args[0], PROG)
    print(json.dumps(build_record(root), indent=2))
    return 0


# --- cites: the citation sweep ----------------------------------------------

def needle_regex(needle, exact=False):
    """An ID-shaped needle matches on word boundaries only, so `#BD-1`
    does not hit `#BD-10` or `#BD-1a`; a prose needle matches across any
    whitespace, which is what a 70-column wrap turns a space into. Case
    is folded unless exact: the needle `seven items` returned 0 hits over
    a file whose only instance was `Seven items`, a falsely clean sweep
    caught only by a known-positive control."""
    flags = 0 if exact else re.IGNORECASE
    if re.fullmatch(r'#[A-Za-z][A-Za-z0-9]*-[0-9]+[a-z]?|#G-[A-Za-z0-9]+|D[0-9]+|L[0-9]+|OQ-[0-9]+', needle):
        return re.compile(r'(?<![\w-])' + re.escape(needle) + r'(?![\w-])', flags)
    return re.compile(r'\s+'.join(re.escape(w) for w in needle.split()), flags)


def hold_before(text, offset):
    """The last hold in the sentence that starts before offset, or None
    -- the direction hint close's inward sweep reads by hand: a block
    naming this ID as a BLOCKER loses its referent when the directory
    goes, one naming it as a source does not. The hold may run past the
    ID: `until #X closes`, `once #X is done` and `only after #X` carry
    the ID inside the match, so the search covers the whole sentence,
    since a search that ended at offset read every such hold as none."""
    s, e = sentence_span(text, offset)
    last = None
    for m in HOLD_RE.finditer(blank_strikes(text), s, e):
        if m.start() >= offset:
            break
        last = m.group(0)
    return last


def cites(root, needles, repo=False, section=None, exact=False):
    regexes = [(n, needle_regex(n, exact)) for n in needles]
    hits = []
    unresolved = []
    files = state_files(root, repo=repo, skipped=unresolved)
    skipped = [{"file": os.path.relpath(p, root), "reason": "not a regular file"}
               for p in unresolved]
    scanned = 0
    for path in files:
        rel = os.path.relpath(path, root)
        try:
            lines = read_lines(path)
        except OSError as e:
            skipped.append({"file": rel, "reason": e.strerror or str(e)})
            continue
        scanned += 1
        sections = section_of(lines)
        for start, kind, _text, raw in fold_blocks(lines):
            sec = sections[start - 1]
            if section is not None and (sec is None or sec[3:].strip() != section):
                continue
            text, starts = join_block(raw, start)
            owner = None
            m = CHECKBOX_ID_RE.match(raw[0])
            if m and sec == '## Backlog':
                owner = m.group(2)
            for needle, rx in regexes:
                for hm in rx.finditer(text):
                    hits.append({
                        "needle": needle,
                        "file": rel,
                        "line": line_at(starts, hm.start()),
                        "section": sec,
                        "owning_id": owner,
                        "struck": in_strike(text, hm.start()),
                        "hold_before": hold_before(text, hm.start()),
                        "context": text[max(0, hm.start() - 80):hm.end() + 80],
                    })
    counts = {n: 0 for n in needles}
    for h in hits:
        counts[h["needle"]] += 1
    for s in skipped:
        sys.stderr.write("%s: cites skipped %s: %s\n" % (PROG, s["file"], s["reason"]))
    return {"needles": needles, "files_scanned": scanned, "repo": repo,
            "section": section, "case": "exact" if exact else "folded",
            "counts": counts, "hits": hits, "skipped": skipped}


def cmd_cites(args):
    repo = False
    exact = False
    section = None
    rest = []
    i = 0
    while i < len(args):
        a = args[i]
        if a == '--repo':
            repo = True
        elif a == '--exact':
            exact = True
        elif a == '--section':
            if i + 1 >= len(args):
                usage("--section needs a value")
            section = args[i + 1]
            i += 1
        elif a.startswith('--'):
            usage("unknown option %s" % a)
        else:
            rest.append(a)
        i += 1
    if len(rest) < 2:
        usage("cites takes a project root and at least one needle")
    root = require_root(rest[0], PROG)
    print(json.dumps(cites(root, rest[1:], repo=repo, section=section, exact=exact), indent=2))
    return 0


# --- refs: do cited IDs resolve where they say they live -------------------

REF_RE = re.compile(
    r'#' + TASK_ID_FORM + r'(?![\w-])|#' + GATE_ID_FORM + r'(?![\w-])|'
    r'(?<![\w/-])D[0-9]+\b|(?<![\w/-])L[0-9]+\b|(?<![\w/-])OQ-[0-9]+\b'
)
PLACEHOLDER_GATE = '#G-XX'


def defines(lines, ref):
    """True when a line in lines DEFINES ref: a checkbox line carrying
    the ID with any word boundary after it (a completed task written
    `- [x] #XX-N (dated note)` is conforming, and a matcher demanding
    the colon scores every one of them undefined), a `### D<n>` heading,
    a `- L<n>` or `- OQ-n` item, struck or not. A `- [>] #XX-N` pointer
    line, some projects' form for a task moved elsewhere, defines it too:
    a tag holding the ID only as that pointer leads the reader onward,
    and reading it as lacking reported a reference that resolves."""
    esc = re.escape(ref)
    if ref.startswith('#'):
        rx = re.compile(r'^ *- \[[ xX>]\] (?:~~)?' + esc + r'(?![\w-])')
    elif ref.startswith('D'):
        rx = re.compile(r'^### ' + esc + r'\b')
    else:
        rx = re.compile(r'^- (?:~~)?' + esc + r'\b')
    return any(rx.match(l) for l in lines)


def _possessive(text, end):
    """True when the name ending at `end` is followed by 's (a closing
    backtick in between is allowed: `project/x`'s)."""
    rest = text[end:end + 3]
    if rest.startswith('`'):
        rest = rest[1:]
    return rest.startswith("'s")


# A home that is not a workstream, written right after the ID: a
# template, skill, rule or file (`#QH-3 in the pruning template`,
# `#QH-4 in `templates/prune.md``). The ID belongs to that artifact, and
# reaching back along the sentence to a workstream named for another
# reason reported it home-lacking there.
ARTIFACT_HOME_RE = re.compile(
    r"`?(?: (?:in|from|of) (?:the |a |an |its |this |that )?"
    r"(?P<a>(?:[A-Za-z0-9][\w.'-]*\s){0,3}?"
    r"(?:template|skill|rule|file|script|hook|checklist|guide|README|document|doc|spec|agent|command|page)s?)\b"
    r"| (?:in|from) `(?P<f>[^`\s]*[/.][^`\s]*)`)")


def artifact_home(text, end):
    m = ARTIFACT_HOME_RE.match(text, end)
    if not m:
        return None
    # A backticked workstream or tag is a home, possessive or not
    # (`in `project/x`'s arithmetic`), never a file.
    if m.group('f') and re.match(HOME_FORM + r'$', m.group('f')):
        return None
    return m.group('a') or m.group('f')


def homes_near(text, start, end):
    """Every workstream or tag named in the ID's sentence, nearest first:
    those after the ID by distance, then those before. This project's
    corpus writes the home after the ID far more often than before, and
    a sentence naming two homes ("#QX-3 lives in project/a ... read as
    #QW-5 in project/b") homes each ID at the wrong one if only the
    nearest is tried, so the caller resolves against each in turn."""
    s, e = sentence_span(text, start)
    # A name followed by an apostrophe-s ("project/x's row") is a
    # possessive, not a home: a bare second mention of an ID whose
    # sentence named only such a possessive was reported home-lacking
    # at the possessive while the block's first mention had resolved.
    def project_of(at):
        lead = OTHER_PROJECT_LEAD_RE.search(text, max(s, at - 80), at)
        return lead.group(1) if lead else None
    homes = [(m.start(), m.group(0), home_kind(m.group(0), project_of(m.start())))
             for m in CROSS_REF_WS_RE.finditer(text, s, e) if not _possessive(text, m.end())]
    homes += [(m.start(), m.group(0), home_kind(m.group(0), project_of(m.start())))
              for m in CROSS_REF_TAG_RE.finditer(text, s, e) if not _possessive(text, m.end())]
    after = sorted((h for h in homes if h[0] >= end), key=lambda h: h[0])
    before = sorted((h for h in homes if h[0] < start), key=lambda h: -h[0])
    out = []
    for _pos, name, kind in after + before:
        if (name, kind) not in out:
            out.append((name, kind))
    return out


def live_blocks(lines):
    """(start_no, raw) for every live block: open checkbox blocks in
    the Backlog, the critical-path paragraph, unresolved Open Questions,
    open and STANDING criteria. A completed task's note is out of scope:
    its bare IDs are frozen provenance."""
    blocks = fold_blocks(lines)
    sections = section_of(lines)
    out = []
    cp_text, cp_line, cp_raw = critical_path_field(blocks)
    for start, kind, text, raw in blocks:
        sec = sections[start - 1]
        if kind != 'item':
            continue
        if sec == '## Backlog' and TOTAL_OPEN_RE.match(raw[0]):
            out.append((start, raw))
        elif sec == '## Open Questions' and open_question(raw):
            out.append((start, raw))
        elif sec == '## Deletion Criteria' and DELETION_OPEN_RE.match(raw[0]):
            out.append((start, raw))
    if cp_line is not None:
        # The path is read whole, so its span can hold several paragraphs;
        # each is its own block here, so no context runs across a break.
        for k, (s, _k, _t, raw) in enumerate(fold_blocks(cp_raw)):
            out.append((cp_line + s - 1, raw))
    out.sort(key=lambda b: b[0])
    return out


class TagReader:
    """Reads workstream files at an archive or rotation tag, both git
    reads, caching per tag. A tag is a WHOLE-TREE snapshot, not a
    workstream: a citation homed at `ws/<name>` whose referent sits in a
    different workstream's file at that tag resolves correctly, and was
    reported home-lacking when only the tag-named workstream was read."""

    def __init__(self, root):
        self.root = root
        self.cache = {}
        self.trees = {}

    def exists(self, tag):
        rc, out = git(['tag', '-l', tag], self.root)
        return rc == 0 and out.strip() == tag

    def _paths(self, tag):
        if tag not in self.trees:
            rc, out = git(['ls-tree', '-r', '--name-only', tag, '--', '.state/workstreams'], self.root)
            self.trees[tag] = [p for p in out.splitlines() if p.endswith('/workstream.md')] if rc == 0 else []
        return self.trees[tag]

    def _show(self, tag, path):
        key = (tag, path)
        if key not in self.cache:
            rc, out = git(['show', '%s:%s' % (tag, path)], self.root)
            self.cache[key] = out.splitlines() if rc == 0 else []
        return self.cache[key]

    def lines_at(self, tag):
        """The tag-named workstream's lines, None when the tree holds no
        such file, 'missing' when the tag is absent."""
        if not self.exists(tag):
            return 'missing'
        name = re.sub(r'-[0-9]{4}-[0-9]{2}-[0-9]{2}$', '', tag[len('ws/'):])
        for p in self._paths(tag):
            if p.endswith('/' + name + '/workstream.md'):
                return self._show(tag, p)
        return None

    def defining_file(self, tag, ref):
        """The path at the tag whose workstream file defines ref -- the
        tag-named workstream first, then every other -- or None."""
        name = re.sub(r'-[0-9]{4}-[0-9]{2}-[0-9]{2}$', '', tag[len('ws/'):])
        paths = sorted(self._paths(tag), key=lambda p: not p.endswith('/' + name + '/workstream.md'))
        for p in paths:
            if defines(self._show(tag, p), ref):
                return p
        return None


HOME_FORM = (r'(?:' + WS_TYPES + r'/[a-z0-9-]+(?:\.[a-z0-9-]+)*'
             r'|ws/[a-z0-9-]+(?:\.[a-z0-9-]+)*)')
# A home written BESIDE the ID -- `#QX-30 in project/tier`, `D17 at ws/old`,
# or inside its gloss, `#QG-91 (the paragraph split, at ws/kit-2026-09-04)`
# -- is what the author said about that ID; a home elsewhere in the
# sentence is a guess about it.
ADJACENT_HOME_RE = HomeRE(
    r"`?(?:'s)?(?: (?:in|at) `?(?:(?P<p>" + PROJECT_HOME + r")`?'s `?)?(?P<h>" + HOME_FORM + r")(?![\w.-])(?!`?'s)"
    r"| \([^()]*?\b(?:in|at) `?(?P<g>" + HOME_FORM + r")(?![\w.-])`?\))",
    groups=('h', 'g'))
# A provenance note -- `(was beta #FL-3.)`, ``(was `#QX-2`)`` -- says
# where an ID CAME FROM, and is history rather than a reference: homing
# it to a name written after it in the block reported correct prose.
PROVENANCE_RE = re.compile(r'\(was [^()]*\)')


def _blank(text, rx):
    return rx.sub(lambda m: ' ' * (m.end() - m.start()), text)


def _blank_quoting_spans(text):
    """A code span that holds an ID and MORE than the ID -- the canonical
    gloss form quoted as an example, a checkbox line quoted as a regex
    repro -- quotes the ID rather than citing it, and is blanked; a span
    that is exactly one ID (`#FS-10`) is a citation and is kept."""
    def sub(m):
        inner = m.group(0)[1:-1]
        if REF_RE.search(inner) and not REF_RE.fullmatch(inner.strip()):
            return ' ' * (m.end() - m.start())
        return m.group(0)
    return re.sub(r'`[^`\n]*`', sub, text)


def home_kind(name, project=None):
    """A home's kind: `tag` or `workstream`, with `@<project>` when the
    home is written in another project (`in other-proj's type/name`)."""
    kind = 'tag' if name.startswith('ws/') else 'workstream'
    return kind + '@' + project if project else kind


# A home in ANOTHER project is written with the project's name and a
# possessive before it: `#QX-3 in other-proj's feature/x (the split)`.
OTHER_PROJECT_LEAD_RE = re.compile(r'(' + PROJECT_HOME + r")`?'s `?$")


# A rotation tag written right after a home -- `#QA-2 in feature/x-y at
# ws/x-y-2026-12-01` -- says where the record lives NOW: the workstream
# names its origin and the tag its current place, so the tag is the home.
# Read the other way, a frozen citation re-pointed at a rotation tag was
# reported home-lacking in the workstream it had left.
THEN_TAG_RE = re.compile(r"`? at (?:tag )?`?(ws/[a-z0-9-]+(?:\.[a-z0-9-]+)*)(?![\w.-])")


def adjacent_home(text, end):
    m = ADJACENT_HOME_RE.match(text, end)
    if not m:
        return None
    if m.group('h') and not m.group('h').startswith('ws/') and not m.group('p'):
        t = THEN_TAG_RE.match(text, m.end())
        if t and is_home(t.group(1)):
            return (t.group(1), 'tag')
    name = m.group('h') or m.group('g')
    return (name, home_kind(name, m.group('p') if m.group('h') else None))


# A home written directly BEFORE the ID binds it as one written beside
# it does: `maintain/x L2`, `maintain/x Learning L2`, and the run that
# follows (`maintain/x Learning L2 (the check) and its L8`). Tried only
# after the homes written after the ID, a missing home before it lost to
# a later one in the same sentence, so the class was right and the home
# it named was another workstream's.
_REF_TOKEN = r'(?:#?[A-Z][A-Z0-9]*-[0-9]+[a-z]?|#G-[A-Z0-9]+|D[0-9]+|L[0-9]+|OQ-[0-9]+)'
PRECEDING_HOME_RE = HomeRE(
    r'(?<![\w./-])(?P<h>' + WS_TYPES + r'/[a-z0-9-]+(?:\.[a-z0-9-]+)*'
    r'|ws/[a-z0-9-]+(?:\.[a-z0-9-]+)*)`?'
    r'(?:\s+(?:Learnings?|Decisions?|tasks?|Open Questions?))?\s+'
    r'(?:' + _REF_TOKEN + r'(?:\s*\([^()]*\))?(?:\s*,\s*(?:and\s+)?|\s+and\s+)(?:its\s+)?)*`?$',
    groups=('h',))


def preceding_home(text, start):
    """The home written directly before the ID starting at `start`, in
    its sentence, or None."""
    s, _e = sentence_span(text, start)
    m = PRECEDING_HOME_RE.search(text, s, start)
    if not m:
        return None
    name = m.group('h')
    return (name, 'tag' if name.startswith('ws/') else 'workstream')


def frozen_blocks(lines):
    """(start_no, raw) for the sections refs reads for HOMED references
    only: Learnings, Decisions, and Open Questions already resolved. Their
    bare IDs are frozen provenance, but a home written there is a claim
    about where the referent lives, and a Learning is where a routing
    citation most often sits: two routed Learnings named tasks a rotation
    had moved, in sections the check never read."""
    sections = section_of(lines)
    live = {s for s, _r in live_blocks(lines)}
    out = []
    for start, kind, _text, raw in fold_blocks(lines):
        if kind == 'heading' or start in live:
            continue
        if sections[start - 1] in ('## Learnings', '## Decisions', '## Open Questions'):
            out.append((start, raw))
    return out


def active_workstream(root, lines):
    """The `workstream:` value of ACTIVE.md's flat frontmatter, or None."""
    if not lines or lines[0].strip() != '---':
        return None
    for line in lines[1:]:
        if line.strip() == '---':
            break
        m = re.match(r'^workstream:\s*(\S+)\s*$', line)
        if m and m.group(1) != 'none':
            return m.group(1)
    return None


def refs(root):
    classes = {"defined_here": [], "homed_resolved": [], "homed_home_missing": [],
               "homed_home_lacks": [], "homed_other_project": [], "homed_artifact": [],
               "unhomed": []}
    tags = TagReader(root)
    other_tags = {}
    file_lines = {}

    def lines_of(path):
        if path not in file_lines:
            file_lines[path] = read_lines(path) if os.path.isfile(path) else None
        return file_lines[path]

    # (path, rel, own_lines, blocks, homed_only)
    sources = []
    for path, rel in find_workstreams(root):
        lines = lines_of(path)
        sources.append((path, rel, lines, live_blocks(lines), False))
        sources.append((path, rel, lines, frozen_blocks(lines), True))
    active = os.path.join(root, '.state', 'ACTIVE.md')
    if os.path.isfile(active):
        alines = lines_of(active)
        body = strip_frontmatter(alines)
        body_lines = [t for _n, t in body]
        offset = body[0][0] - 1 if body else 0
        blocks = [(start + offset, raw) for start, _k, _t, raw in fold_blocks(body_lines)]
        # ACTIVE.md's own workstream is the one its frontmatter names: an
        # ID that workstream defines crosses no boundary and owes no home.
        own = None
        ws = active_workstream(root, alines)
        if ws:
            own = lines_of(os.path.join(root, '.state', 'workstreams', ws, 'workstream.md'))
        sources.append((active, os.path.relpath(active, root), own, blocks, False))

    def resolve(home, kind, ref):
        """(class, resolved_in) for ref at one home. A home in another
        project is read in that project's checkout beside this one when
        one exists there, and is otherwise `homed_other_project`: named
        correctly, unverifiable from here, and no defect."""
        base, _at, project = kind.partition('@')
        where, reader = root, tags
        if project:
            where = os.path.join(os.path.dirname(root), project)
            if not os.path.isdir(os.path.join(where, '.state')):
                return "homed_other_project", None
            reader = other_tags.setdefault(project, TagReader(where))
        if base == 'workstream':
            hlines = lines_of(os.path.join(where, '.state', 'workstreams', home, 'workstream.md'))
            if hlines is None:
                return "homed_home_missing", None
            return ("homed_resolved", None) if defines(hlines, ref) else ("homed_home_lacks", None)
        if not reader.exists(home):
            return "homed_home_missing", None
        found = reader.defining_file(home, ref)
        return ("homed_resolved", found) if found else ("homed_home_lacks", None)

    for path, rel, own_lines, blocks, homed_only in sources:
        for start, raw in blocks:
            text, starts = join_block(raw, start)
            blanked = _blank(_blank_quoting_spans(blank_strikes(text)), PROVENANCE_RE)
            # The rule names a home once per readable unit, and a block
            # is the unit: a homed mention covers every LATER bare
            # mention of the same ID in the block, which inherits its
            # class and home (an earlier bare mention stays unhomed).
            homed_in_block = {}
            # The home written beside each ID in the block: a sentence's
            # home that sits beside ANOTHER ID was written for that ID.
            beside = {}
            for m in REF_RE.finditer(blanked):
                a = adjacent_home(blanked, m.end()) or preceding_home(blanked, m.start())
                if a:
                    beside.setdefault(a, set()).add(m.group(0))
            for m in REF_RE.finditer(blanked):
                ref = m.group(0)
                if ref == PLACEHOLDER_GATE:
                    continue
                entry = {"file": rel, "line": line_at(starts, m.start()), "id": ref,
                         "home": None, "context": text[max(0, m.start() - 60):m.end() + 60]}
                adj = adjacent_home(blanked, m.end()) or preceding_home(blanked, m.start())
                if homed_only:
                    if adj is None:
                        if ref in homed_in_block:
                            cls, home, at = homed_in_block[ref]
                            entry.update(home=home, homed_by_line=at)
                            classes[cls].append(entry)
                        continue
                    candidates = [adj]
                else:
                    if adj is None and own_lines is not None and defines(own_lines, ref):
                        classes["defined_here"].append(entry)
                        continue
                    art = None if adj else artifact_home(blanked, m.end())
                    if art:
                        entry["home"] = art
                        classes["homed_artifact"].append(entry)
                        if ref not in homed_in_block:
                            homed_in_block[ref] = ("homed_artifact", art, entry["line"])
                        continue
                    candidates = homes_near(blanked, m.start(), m.end())
                    if adj:
                        candidates = [adj] + [c for c in candidates if c != adj]
                if not candidates:
                    if ref in homed_in_block:
                        cls, home, at = homed_in_block[ref]
                        entry["home"] = home
                        entry["homed_by_line"] = at
                        classes[cls].append(entry)
                    else:
                        classes["unhomed"].append(entry)
                    continue
                # Resolve against each home, the one written beside the
                # ID first and then the sentence's others nearest first;
                # the one that defines the ID wins. When none does, the
                # first is reported, and every candidate is listed so the
                # reader sees what was tried.
                verdict = None
                for home, kind in candidates:
                    cls, found = resolve(home, kind, ref)
                    if cls == "homed_resolved":
                        verdict = (cls, home, found, kind)
                        break
                    if verdict is None:
                        verdict = (cls, home, None, kind)
                cls, home, found, kind = verdict
                # No home resolved it, and none was written beside it:
                # if every home the sentence offered sits beside another
                # ID, this ID took a home written for its neighbour and is
                # UNHOMED -- reporting it home-lacking there charged the
                # neighbour's home with a defect the prose never claimed.
                if cls != "homed_resolved" and adj is None and all(
                        beside.get(c, set()) - {ref} for c in candidates):
                    entry["home_beside"] = sorted(set().union(*(beside[c] for c in candidates)) - {ref})
                    classes["unhomed"].append(entry)
                    continue
                entry["home"] = home
                project = kind.partition('@')[2]
                if project:
                    entry["project"] = project
                if found:
                    entry["resolved_in"] = found
                if len(candidates) > 1:
                    entry["candidates"] = [h for h, _k in candidates]
                if homed_only:
                    entry["section"] = section_of(own_lines)[start - 1]
                classes[cls].append(entry)
                if ref not in homed_in_block:
                    homed_in_block[ref] = (cls, home, entry["line"])
    return {"classes": classes}


def cmd_refs(args):
    if len(args) != 1:
        usage("refs takes exactly one project root")
    root = require_root(args[0], PROG)
    print(json.dumps(refs(root), indent=2))
    return 0


# --- paths: do the paths a Decision or open task names still exist ----------

PATH_TOKEN_RE = re.compile(r'`[^`]+`|[^\s`()\[\],;"\'<>]+')
KNOWN_EXT = ('.md', '.py', '.sh', '.json', '.txt', '.yaml', '.yml', '.toml',
             '.c', '.h', '.js', '.ts', '.html', '.css', '.csv', '.gitignore')
URL_RE = re.compile(r'^[a-z]+://|^[\w.-]+@[\w.-]+:')
# A word pair like and/or, read/write or D1/D2: neither side a path
# segment (no dot, dash, underscore or digit) or both sides IDs.
WORD_PAIR_RE = re.compile(r'^[A-Za-z]+(?:/[A-Za-z]+)+$|^[0-9./]+$')
ID_PAIR_RE = re.compile(r'^(?:#?[A-Z][A-Z0-9]*-?[0-9]+[a-z]?|D[0-9]+|L[0-9]+)(?:/(?:#?[A-Z][A-Z0-9]*-?[0-9]+[a-z]?|D[0-9]+|L[0-9]+))+$')


def path_tokens(text):
    """(offset, token) for every path-like token in text."""
    out = []
    for m in PATH_TOKEN_RE.finditer(text):
        raw = m.group(0)
        # A code span holding whitespace is a command; its words are
        # tokens in their own right (`git show ws/x:docs/a.md`).
        for tok in raw.strip('`').split():
            tok = tok.rstrip('.,;:')
            if tok.endswith('~~'):
                tok = tok[:-2]
            if tok.startswith('~~'):
                tok = tok[2:]
            if not tok or URL_RE.match(tok):
                continue
            # A `rev:path` token (a tag, a commit) names the path after
            # the colon; a `file:line` citation keeps its file.
            if ':' in tok and not re.search(r':[0-9]+(?:-[0-9]+)?$', tok):
                tok = tok.split(':', 1)[1]
            if _path_token(tok):
                out.append((m.start(), tok))
    return out


def _path_token(tok):
    if True:
        if CROSS_REF_WS_RE.fullmatch(tok) or CROSS_REF_TAG_RE.fullmatch(tok):
            return False
        looks = '/' in tok or tok.endswith(KNOWN_EXT)
        if not looks:
            return False
        if WORD_PAIR_RE.match(tok) or ID_PAIR_RE.match(tok):
            return False
        if tok.startswith('#') or tok.startswith('--') or any(c in tok for c in '*<>{}$'):
            return False  # a glob, a metavariable, an expansion
        if re.match(r'^/[A-Za-z-]+$', tok):  # a slash command, /workstream-status
            return False
        return True


def anchored(tok):
    """A token that names a place: absolute, home-relative, dot-relative,
    or two or more segments. A bare `CLAUDE.md` or `rules/` names a
    file that could sit anywhere."""
    if tok.startswith(('/', '~', '.')):
        return True
    parts = [p for p in tok.split('/') if p]
    return len(parts) >= 2


def kit_dir(root):
    """The kit checkout a project installed from: WORKSTREAM_KIT_DIR in
    the environment, else the same key in the project's
    settings.local.json env, which install.sh writes, else in its
    settings.json, where installs before the move wrote it. None when
    none names a directory."""
    cand = os.environ.get('WORKSTREAM_KIT_DIR')
    for name in ('settings.local.json', 'settings.json'):
        if cand:
            break
        try:
            with open(os.path.join(root, '.claude', name)) as fh:
                cand = (json.load(fh).get('env') or {}).get('WORKSTREAM_KIT_DIR')
        except (OSError, ValueError, AttributeError):
            cand = None
    if cand and os.path.isdir(cand):
        return cand
    return None


def path_resolves(root, tok, kit):
    """Where the token resolves: 'absolute' for a `/` or `~` path that
    exists, 'project' under the root, 'kit' under the kit checkout when
    the root lacks it, None when nowhere. A relative path in a task that
    names a kit file (`tests/x.sh`, `install.sh`) was reported missing
    from the project while it existed in the checkout the project
    installed from -- ten of eleven rows on one review."""
    tok = re.sub(r':[0-9]+(?:-[0-9]+)?$', '', tok)  # a `file:line` citation
    if tok.startswith('~'):
        return 'absolute' if os.path.exists(os.path.expanduser(tok)) else None
    if tok.startswith('/'):
        return 'absolute' if os.path.exists(tok) else None
    if os.path.exists(os.path.join(root, tok)):
        return 'project'
    if kit and os.path.exists(os.path.join(kit, tok)):
        return 'kit'
    return None


# A filename template naming a dated or numbered series:
# `docs/audit-YYYY-MM-DD.md`, `notes/XX-review.md`.
PLACEHOLDER_RE = re.compile(r'YYYY|(?<![A-Za-z])(?:MM|DD|XX)(?![A-Za-z])')
# A name with one slash and no extension: owner/repository, a branch or
# tag, a range such as 2026-07-24/25, a pair such as go/no-go.
REPO_SHAPE_RE = re.compile(r'[A-Za-z0-9][\w.-]*/[A-Za-z0-9][\w.-]*')


def sibling_repos(root):
    """Names of the git checkouts beside the project root, the projects a
    task most often names when a path lives in another repository."""
    parent = os.path.dirname(os.path.abspath(root))
    me = os.path.basename(os.path.abspath(root))
    try:
        names = os.listdir(parent)
    except OSError:
        return []
    return sorted(n for n in names if n != me and len(n) > 2
                  and os.path.exists(os.path.join(parent, n, '.git')))


def first_dir_here(root, kit, tok):
    first = tok.split('/', 1)[0]
    return bool(first) and (os.path.isdir(os.path.join(root, first))
                            or bool(kit and os.path.isdir(os.path.join(kit, first))))


def repo_shaped(root, kit, tok):
    return (tok.count('/') == 1 and REPO_SHAPE_RE.fullmatch(tok) is not None
            and not tok.endswith(KNOWN_EXT) and not first_dir_here(root, kit, tok))


def unverifiable_shape(root, kit, tok, names_other):
    """Why a token that resolves nowhere is not a missing file: None for a
    genuine miss, else 'template' (a placeholder naming a series),
    'name' (one slash, no extension and a first segment that is no
    directory here: an owner/repository, a branch or tag, a date range or
    a word pair) or 'elsewhere' (a path whose first
    directory is in neither the project nor the kit, in a block that
    names another repository). A missing path whose first directory
    exists here stays missing: it is most likely one a task will create."""
    if tok.startswith(('/', '~')):
        return None
    if PLACEHOLDER_RE.search(tok):
        return 'template'
    if repo_shaped(root, kit, tok):
        return 'name'
    if names_other and not first_dir_here(root, kit, tok[2:] if tok.startswith('./') else tok):
        return 'elsewhere'
    return None


# A phrase a Learning's insight carries that its destination should
# still hold: a backticked span of six characters or more that is not
# itself a path -- an identifier, a flag, a quoted rule word. A
# double-quoted span is prose quoting prose, and a first cut that read
# those called a third of real destinations stale.
TARGET_PHRASE_RE = re.compile(r'`([^`\n]{6,})`')


def target_phrases(text):
    out = []
    for m in TARGET_PHRASE_RE.finditer(text):
        ph = m.group(1).strip()
        if '/' in ph and ' ' not in ph:
            continue  # a path, checked as one
        # A stray backtick pairs the wrong spans and captures prose; an
        # identifier is short.
        if len(ph) > 60 or len(ph.split()) > 4 or ph[0] in '(,;.' or ph[-1] in '(,;':
            continue
        out.append(ph)
    return out


def skill_resolves(root, kit, tok):
    """(resolved_in, file path) for a target written relative to a skills
    directory -- `<skill>/references/x.md`, or `references/x.md` inside
    one skill -- in the project, else the kit; (None, None) when no
    skill holds it. A skill's references are a Learning's commonest
    destination, and read from the root a third of real targets were
    called missing that sat there."""
    t = re.sub(r':[0-9]+(?:-[0-9]+)?$', '', tok)
    for base, label in ((root, 'project'), (kit, 'kit')):
        if not base:
            continue
        sk = os.path.join(base, '.claude', 'skills')
        if not os.path.isdir(sk):
            continue
        if os.path.exists(os.path.join(sk, t)):
            return label, os.path.join(sk, t)
        for d in sorted(os.listdir(sk)):
            if os.path.exists(os.path.join(sk, d, t)):
                return label, os.path.join(sk, d, t)
    return None, None


def phrase_in(fpath, phrases):
    try:
        with open(fpath, encoding='utf-8', errors='replace') as f:
            body = ' '.join(f.read().split()).lower()
    except OSError:
        return None
    return any(' '.join(ph.split()).lower() in body for ph in phrases)


def paths(root):
    entries = []
    targets = []
    kit = kit_dir(root)
    siblings = sibling_repos(root)
    # A sibling is named bare or as `../<name>`, whose `/` the plain
    # lookbehind refused, so a block naming one that way read as naming
    # no other repository.
    sibling_re = (re.compile(r'(?:(?<=\.\./)|(?<![\w/.-]))(%s)(?![\w-])' % '|'.join(map(re.escape, siblings)))
                  if siblings else None)
    parent = os.path.dirname(os.path.abspath(root))
    for path, rel in find_workstreams(root):
        lines = read_lines(path)
        sections = section_of(lines)
        for start, kind, _text, raw in fold_blocks(lines):
            sec = sections[start - 1]
            if kind == 'heading':
                continue
            # A dispositioned Learning's targets: each anchored path it
            # cites should exist, and still hold a phrase the entry quotes,
            # so extract's full sweep (Move 1) is the cheap path rather
            # than the one skipped.
            lm = LEARNING_RE.match(raw[0]) if sec == '## Learnings' else None
            if lm:
                ltext, lstarts = join_block(raw, start)
                tm = TERMINAL_RE.search(blank_strikes(ltext))
                if tm and disposition(ltext) == 'terminal' and not ltext.lstrip('- ').startswith('~~'):
                    # The insight is the text before the marker; the paths
                    # read are the disposition's, from the marker on.
                    phrases = target_phrases(blank_strikes(ltext[:tm.start()]))
                    lsibs = sorted(set(sibling_re.findall(ltext))) if sibling_re else []
                    for off, tok in path_tokens(ltext):
                        if off < tm.start() or not anchored(tok) or in_strike(ltext, off):
                            continue
                        where = path_resolves(root, tok, kit)
                        skill_file = None
                        if where is None and not tok.startswith(('/', '~', '../')):
                            where, skill_file = skill_resolves(root, kit, tok)
                        if where is None and tok.split('/', 1)[0] in siblings \
                                and os.path.exists(os.path.join(parent, tok)):
                            where = 'sibling:' + tok.split('/', 1)[0]
                        if where is None and not tok.startswith(('/', '~', '../')):
                            for sib in lsibs:
                                if os.path.exists(os.path.join(parent, sib, tok)):
                                    where = 'sibling:' + sib
                                    break
                        found = None
                        if where and phrases:
                            if skill_file:
                                base = skill_file
                            elif tok.startswith(('/', '~')):
                                base = os.path.expanduser(tok)
                            elif where == 'kit':
                                base = os.path.join(kit, tok)
                            elif where.startswith('sibling:') and tok.split('/', 1)[0] == where[8:]:
                                base = os.path.join(parent, tok)
                            elif where.startswith('sibling:'):
                                base = os.path.join(parent, where[8:], tok)
                            else:
                                base = os.path.join(root, tok)
                            base = re.sub(r':[0-9]+(?:-[0-9]+)?$', '', base)
                            # A phrase the target's own path holds names the
                            # destination -- `ashcan-production`'s house style
                            # -- and its file never repeats it.
                            tested = [ph for ph in phrases if ph.lower() not in base.lower()]
                            found = phrase_in(base, tested) if tested and os.path.isfile(base) else None
                        targets.append({"file": rel, "line": line_at(lstarts, off), "id": 'L' + lm.group(1),
                                        "path": tok, "exists": where is not None, "resolved_in": where,
                                        "phrases": phrases, "phrase_found": found,
                                        "shape": (unverifiable_shape(root, kit, tok, False)
                                                  if where is None else None)})
            live = (sec == '## Decisions') or (sec == '## Backlog' and kind == 'item'
                                                and TOTAL_OPEN_RE.match(raw[0]))
            if not live:
                continue
            text, starts = join_block(raw, start)
            owner = None
            m = CHECKBOX_ID_RE.match(raw[0])
            if m:
                owner = m.group(2)
            toks = path_tokens(text)
            named_siblings = sorted(set(sibling_re.findall(text))) if sibling_re else []
            names_other = (any(repo_shaped(root, kit, t) for _o, t in toks)
                           or bool(named_siblings))
            for off, tok in toks:
                where = path_resolves(root, tok, kit)
                # A path in a block that names a sibling checkout is read
                # there too, so it is verified rather than guessed: two of
                # two `missing` rows were files that exist in the sibling,
                # their first directory also existing here.
                if where is None and anchored(tok) and not tok.startswith(('/', '~', '../')):
                    for sib in named_siblings:
                        if os.path.exists(os.path.join(parent, sib, re.sub(r':[0-9]+(?:-[0-9]+)?$', '', tok))):
                            where = 'sibling:' + sib
                            break
                is_anchored = anchored(tok)
                # A bare name resolves nowhere by construction; `false`
                # on its row read as rot beside anchored rows that
                # resolved (14 of 39 rows on one review), so it is null.
                exists = (where is not None) if (is_anchored or where is not None) else None
                entries.append({
                    "file": rel, "line": line_at(starts, off), "section": sec,
                    "owning_id": owner, "path": tok, "anchored": is_anchored,
                    "exists": exists, "resolved_in": where,
                    "struck": in_strike(text, off),
                    "shape": (unverifiable_shape(root, kit, tok, names_other)
                              if is_anchored and where is None else None),
                })
    return {"paths": entries,
            "missing": [e for e in entries if e["anchored"] and not e["exists"] and not e["struck"]
                        and not e["shape"]],
            "unverifiable": [e for e in entries if e["shape"] and not e["struck"]],
            "kit": [e for e in entries if e["resolved_in"] == 'kit'],
            "bare": [e for e in entries if not e["anchored"]],
            "learning_targets": targets,
            "targets_missing": [t for t in targets if not t["exists"] and not t["shape"]],
            "targets_phrase_absent": [t for t in targets if t["phrase_found"] is False]}


def cmd_paths(args):
    if len(args) != 1:
        usage("paths takes exactly one project root")
    root = require_root(args[0], PROG)
    print(json.dumps(paths(root), indent=2))
    return 0


# --- decay: is the critical path older than the tasks it should order -------

def blame_newest(root, rel, start, count):
    """The newest committer timestamp among lines start..start+count-1
    of rel at HEAD, by git blame in porcelain form; None when the file
    is not tracked."""
    rc, out = git(['blame', '-p', '-L', '%d,%d' % (start, start + count - 1), 'HEAD', '--', rel], root)
    if rc != 0:
        return None
    newest = None
    for line in out.splitlines():
        if line.startswith('committer-time '):
            t = int(line.split()[1])
            newest = t if newest is None or t > newest else newest
    return newest


def mint_time(root, rel, task_id):
    """The first commit whose diff adds `#XX-N:`; rewording the line
    later does not move it, since -S counts occurrences."""
    rc, out = git(['log', '--reverse', '--format=%ct', '-S', task_id + ':', '--', rel], root)
    if rc != 0:
        return None
    first = out.split()
    return int(first[0]) if first else None


# Status inside a critical path, which the rule keeps ORDER ONLY: a
# checkbox mark, a DONE, a date, a commit hash. Capture wrote a DONE with
# a date and a hash into a path opening `Order only:` twice in three
# days, and the next review stripped it by hand. A date inside a tag
# name (`ws/<name>-2026-10-04`) is a pointer, not status.
STATUS_IN_PATH_RE = re.compile(
    r'\[[xX]\]|\bDONE\b|(?<![\w-])20[0-9]{2}-[0-9]{2}-[0-9]{2}\b|'
    r'(?<![\w/.#-])(?=[0-9a-f]*[a-f])(?=[0-9a-f]*[0-9])[0-9a-f]{7,40}(?![\w/.-])')


def decay(root):
    result = []
    for path, rel in find_workstreams(root):
        lines = read_lines(path)
        blocks = fold_blocks(lines)
        cp_text, cp_line, cp_raw = critical_path_field(blocks)
        # minted_since and minted_after stay null until the compare has
        # actually run: a 0 beside an `unmeasurable` flag is a legal
        # answer to the question asked, and was read as one -- a dirty
        # tree's `minted_since: 0` stood as proof a fix had worked.
        entry = {"path": rel, "critical_path": None, "unmeasurable": None,
                 "shape": None, "minted_since": None, "minted_after": None,
                 "unnamed_before": None, "phases_named": None, "covered_by_phase": None, "open_tasks": 0, "unparsable_ids": [],
                 "status_in_path": []}
        # The open count is a fact about the file, reported whether or
        # not a paragraph exists to compare against: a file with seven
        # open tasks and no paragraph once read as open_tasks 0. It counts
        # every open task LINE, the way the hook does; a line whose ID the
        # grammar cannot parse is counted and named in unparsable_ids,
        # never dropped, since it cannot be dated by its ID.
        open_ids = []
        sections = section_of(lines)
        for i, line in enumerate(lines):
            if not TOTAL_OPEN_RE.match(line) or GATE_LINE_RE.match(line):
                continue
            if sections[i] == '## Deletion Criteria':
                continue
            entry["open_tasks"] += 1
            m = CHECKBOX_ID_RE.match(line)
            if m:
                open_ids.append(m.group(2))
            else:
                hm = CHECKBOX_HASH_RE.match(line)
                entry["unparsable_ids"].append({"line": i + 1, "token": hm.group(1) if hm else None})
        if cp_line is None:
            entry["critical_path"] = "not found"
            result.append(entry)
            continue
        entry["status_in_path"] = [m.group(0) for m in STATUS_IN_PATH_RE.finditer(cp_text)]
        rc, status = git(['status', '--porcelain', '--', rel], root)
        if rc != 0:
            entry["unmeasurable"] = "not a git repository"
            result.append(entry)
            continue
        if status.strip():
            entry["unmeasurable"] = "uncommitted changes in %s" % rel
            result.append(entry)
            continue
        newest = blame_newest(root, rel, cp_line, len(cp_raw))
        if newest is None:
            entry["unmeasurable"] = "%s is not tracked" % rel
            result.append(entry)
            continue
        entry["critical_path"] = {"line": cp_line, "lines": len(cp_raw), "newest_commit_time": newest}
        # A paragraph naming no task (gates aside) states ORDER, not a
        # plan -- "queue -> gate -> build -> release" -- and a task minted
        # after it is what it predicts, not drift. Such a path is
        # reported queue-shaped with the count minted since and no
        # task list, so the reader has nothing to route to a review.
        named = [m.group(0) for m in TASK_ID_RE.finditer(blank_strikes(cp_text))
                 if not m.group(0).startswith('#G-')]
        entry["shape"] = "named" if named else "queue"
        entry["minted_since"] = 0
        entry["minted_after"] = [] if named else None
        # The paragraph's newest blame time re-baselines on ANY edit to it:
        # a word fixed, or one task named, and every earlier-minted task it
        # still does not name stops counting, as does each task minted in
        # the commit that touched it. A named path therefore also reports
        # the open tasks minted at or before that edit which it does not
        # name -- the re-baseline -- so a review that edited the path does
        # not read the next zero as a path followed.
        entry["unnamed_before"] = {"paragraph_edited": newest, "count": 0, "ids": []} if named else None
        named_set = set(named)
        # A path that names a PHASE -- its heading code, `(XX)`, or `the XX
        # tasks` -- names that phase's open tasks: a review read 21
        # unnamed where one was, the rest reached by a phase the path
        # ordered. Only a code some open task carries counts, so a `(D12)`
        # or an acronym in parentheses names nothing. Those tasks are
        # reported apart, `covered_by_phase`, and leave `unnamed_before`.
        open_codes = {oid[1:].rsplit('-', 1)[0] for oid in open_ids}
        cp_plain = blank_strikes(cp_text)
        phases = sorted({a or b for a, b in PATH_PHASE_RE.findall(cp_plain)} & open_codes)
        entry["phases_named"] = phases if named else None
        entry["covered_by_phase"] = [] if named else None
        for oid in open_ids:
            minted = mint_time(root, rel, oid)
            if minted is not None and minted > newest:
                entry["minted_since"] += 1
                if named:
                    entry["minted_after"].append({"id": oid, "mint_time": minted,
                                                  "after_by_seconds": minted - newest})
            elif minted is not None and named and oid not in named_set \
                    and oid[1:].rsplit('-', 1)[0] in phases:
                entry["covered_by_phase"].append(oid)
            elif minted is not None and named and oid not in named_set:
                entry["unnamed_before"]["count"] += 1
                entry["unnamed_before"]["ids"].append(oid)
        result.append(entry)
    return {"workstreams": result}


PATH_PHASE_RE = re.compile(r'\(([A-Z][A-Z0-9]{0,3})\)|\bthe ([A-Z][A-Z0-9]{0,3}) tasks\b')


def cmd_decay(args):
    if len(args) != 1:
        usage("decay takes exactly one project root")
    root = require_root(args[0], PROG)
    print(json.dumps(decay(root), indent=2))
    return 0


# --- git: the status and closure reads ---------------------------------------

REVIEW_HOME_RE = re.compile(r'(?<![\w./-])' + WS_TYPES + r'/[a-z0-9-]+(?:\.[a-z0-9-]+)*')


def review_dates(log, name):
    """(last_review, unattributed_reviews) of the workstream `name` from the
    `<date>\\t<title>` lines, newest first, of the commits touching its
    file. A title counts for the workstreams it names before its colon, or
    with no colon for the one it opens on, so a second one named in what
    the review changed is not credited; with no colon that second one may
    have been reviewed too, so its file is given the title. One giving no type/name is
    reported with its title rather than credited or dropped, while it is
    newer than the review that is credited: every such title, since the
    newest may be another workstream's by its bare name and hide this
    one's own."""
    loose = []
    for line in log.splitlines():
        date, _tab, title = line.partition('\t')
        if not title.startswith('Review '):
            continue
        what, colon, _changed = title[len('Review '):].partition(': ')
        homes = [m for m in REVIEW_HOME_RE.finditer(what) if is_home(m.group(0))]
        named = [m.group(0) for m in homes if colon or not what[:m.start()].strip('`')]
        if name in named:
            return date, loose
        if not named or name in [m.group(0) for m in homes]:
            loose.append({"date": date, "title": title})
    return None, loose


def git_reads(root, remote=None, tags=False):
    rc, top = git(['rev-parse', '--show-toplevel'], root)
    if rc != 0:
        return {"error": "not a git repository", "files": None, "ahead": None,
                "uncommitted": None, "tags": None}
    files = []
    for path, rel in find_workstreams(root):
        rc, out = git(['log', '-1', '--format=%ci', '--', rel], root)
        # The review skill's Move 6 commit is titled `Review <type/name>:`,
        # so a workstream's last review is the newest commit touching it
        # with that title AND its own name; the bare review needs it and
        # nothing else records it. Unread, the name let one review date
        # every workstream it left a note in.
        # The TITLE is read, not the message: `--grep` matches a body line.
        rc, log = git(['log', '--format=%ci%x09%s', '--', rel], root)
        last, loose = review_dates(log, '/'.join(rel.split(os.sep)[-3:-1]))
        files.append({"path": rel, "last_commit": out.strip() or None,
                      "last_review": last, "unattributed_reviews": loose})
    active = os.path.join(root, '.state', 'ACTIVE.md')
    if os.path.isfile(active):
        rel = os.path.relpath(active, root)
        rc, out = git(['log', '-1', '--format=%ci', '--', rel], root)
        files.append({"path": rel, "last_commit": out.strip() or None})

    rc, branch = git(['rev-parse', '--abbrev-ref', 'HEAD'], root)
    branch = branch.strip() or None
    # The comparison ref: the upstream, else the named remote branch.
    rc, up = git(['rev-parse', '--abbrev-ref', '@{upstream}'], root)
    upstream = up.strip() if rc == 0 else None
    compare = upstream
    remote_name = None
    if remote:
        remote_name = remote.split('/', 1)[0]
        compare = remote if '/' in remote else (remote + '/' + branch if branch else None)
    elif upstream:
        remote_name = upstream.split('/', 1)[0]
    ahead = None
    if compare:
        rc, out = git(['rev-list', '--count', compare + '..HEAD'], root)
        ahead = int(out.strip()) if rc == 0 and out.strip() else None
    rc, out = git(['status', '--short', '--', '.state/'], root)
    uncommitted = [l for l in out.splitlines() if l.strip()]

    result = {"branch": branch, "upstream": upstream, "compare": compare,
              "ahead": ahead, "files": files, "uncommitted": uncommitted, "tags": None}
    if not tags:
        return result

    rc, remotes = git(['remote'], root)
    remotes = remotes.split()
    if remote_name is None and remotes:
        remote_name = remotes[0]
    rc, local_tags = git(['tag', '-l', 'ws/*'], root)
    local_tags = local_tags.split()
    if not remotes or remote_name not in remotes:
        result["tags"] = {"remote": None, "note": "no remote configured",
                          "entries": [{"tag": t} for t in local_tags]}
        return result
    # One network call. An annotated tag lists twice, once dereferenced
    # as `^{}`, so the filter is load-bearing: unfiltered, the remote
    # reads roughly double and looks complete when closure tags have
    # never left this machine.
    rc, out = git(['ls-remote', '--tags', remote_name, 'refs/tags/ws/*'], root)
    on_remote = set()
    if rc == 0:
        for line in out.splitlines():
            parts = line.split()
            if len(parts) == 2 and not parts[1].endswith('^{}'):
                on_remote.add(parts[1][len('refs/tags/'):])
    entries = []
    for t in local_tags:
        rc, commit = git(['rev-list', '-n1', t], root)
        commit = commit.strip()
        rc, contained = git(['branch', '-r', '--contains', commit], root)
        contained_in = [b.strip().lstrip('* ') for b in contained.splitlines() if b.strip()]
        unpushed = None
        if compare:
            rc, out = git(['rev-list', '--count', compare + '..' + t], root)
            unpushed = int(out.strip()) if rc == 0 and out.strip() else None
        rc, kind = git(['cat-file', '-t', t], root)
        entries.append({"tag": t, "commit": commit, "annotated": kind.strip() == 'tag',
                        "commit_on_remote": bool(contained_in), "contained_in": contained_in,
                        "unpushed_commits": unpushed, "tag_on_remote": t in on_remote})
    result["tags"] = {"remote": remote_name, "entries": entries,
                      "ref_only": [e["tag"] for e in entries if e["commit_on_remote"] and not e["tag_on_remote"]],
                      "carrying_unpushed": [e["tag"] for e in entries if not e["commit_on_remote"]]}
    return result


def cmd_git(args):
    remote = None
    tags = False
    rest = []
    i = 0
    while i < len(args):
        a = args[i]
        if a == '--tags':
            tags = True
        elif a == '--remote':
            if i + 1 >= len(args):
                usage("--remote needs a value")
            remote = args[i + 1]
            i += 1
        elif a.startswith('--'):
            usage("unknown option %s" % a)
        else:
            rest.append(a)
        i += 1
    if len(rest) != 1:
        usage("git takes exactly one project root")
    root = require_root(rest[0], PROG)
    print(json.dumps(git_reads(root, remote=remote, tags=tags), indent=2))
    return 0


# --- fires: the drain's symptoms, one verdict per workstream ------------------

KNOWN_FILES = ('workstream.md', 'notes.md')


# The previous line ends a sentence: a stop, then any closing markup --
# `.)`, `.**`, `."`, `)*` -- since appends accrete emphasis and the most
# appended line in a workstream is its gate. The continuation opens
# lowercase after any opening emphasis or square bracket (`**now**`,
# `[see]`). Not looked through, each measured as a false positive on
# real state: a leading code span (a sentence can begin with a lowercase
# command), a parenthesis (`(done 2026-08-08, ...)` notes), a struck
# span (retired text), and an enumeration however it is wrapped
# (`**(d), added at D20:**`).
SEVERED_END_RE = re.compile(r'[.!?][\'")*_\]~]*$')
SEVERED_OPEN_RE = re.compile(r'^(?:\*\*|\*|_|\[)*')
SEVERED_LOWER_RE = re.compile(r'^[a-z]')
SEVERED_ENUM_RE = re.compile(r'^\(?[a-z]+\)')


def severed_sentences(lines):
    """Lines where a wrapped block's sentence was cut by an insertion:
    a continuation (two-space indent) opening with a lowercase word,
    after any opening emphasis or bracket, under a line that ends a
    sentence, after any closing markup. Ordinary wrapping never
    ends a line at a period mid-paragraph, so the shape is almost
    always a severed sentence; a lowercase proper noun is the false
    positive to expect. Code fences are skipped. From a consumer whose
    gate line ended mid-clause for five days while every count passed."""
    out = []
    fenced = False
    for i in range(1, len(lines)):
        cur = lines[i]
        if cur.lstrip().startswith('```'):
            fenced = not fenced
            continue
        if fenced or not cur.startswith('  '):
            continue
        body = cur.strip()
        prev = lines[i - 1].rstrip()
        if not body or not SEVERED_END_RE.search(prev):
            continue
        opened = body[SEVERED_OPEN_RE.match(body).end():]
        if SEVERED_ENUM_RE.match(opened):
            continue
        if SEVERED_LOWER_RE.match(opened):
            out.append(i + 1)
    return out


class HostIndex:
    """Every task and gate ID under a project root, by workstream, with
    its checkbox state, and each workstream's frontmatter status -- read
    once per run, so a deferral or an Open Question can be checked
    against the task it waits on."""

    def __init__(self, root):
        self.tasks = {}
        self.status = {}
        self.current = None
        for path, _rel in find_workstreams(root):
            wid = workstream_id(path)
            lines = read_lines(path)
            self.status[wid] = next((l.split(':', 1)[1].strip() for l in lines[:12]
                                     if l.startswith('status:')), None)
            for l in lines:
                m = CHECKBOX_ID_RE.match(l)
                if m:
                    self.tasks[(wid, m.group(2))] = (m.group(1) != ' ')


def host_findings(index, wid, sentence):
    """(ids_named, findings) for the task IDs a sentence names: each
    ID's home is the workstream written after it and before the next ID
    (`#X-2 in feature/y`), else this workstream; an ID whose home is
    another project's (`proj's feature/y`) or a tag is out of reach and
    skipped. findings: (id, home, 'checked' | 'paused' | 'done' |
    'live' | 'unknown'), 'unknown' for an ID out of reach or not held by
    its home -- it may be another project's with no home written."""
    ids = list(TASK_ID_RE.finditer(sentence))
    out = []
    for k, m in enumerate(ids):
        tail = sentence[m.end():ids[k + 1].start() if k + 1 < len(ids) else len(sentence)]
        hm = _WS_RE.search(tail)
        home = wid
        if hm:
            if "'s " in tail[:hm.start()] or CROSS_REF_TAG_RE.search(tail[:hm.start()]):
                out.append((m.group(0), None, 'unknown'))
                continue
            home = hm.group(0)
        elif CROSS_REF_TAG_RE.search(tail[:40]):
            out.append((m.group(0), None, 'unknown'))
            continue
        key = (home, m.group(0))
        if key not in index.tasks:
            out.append((m.group(0), home, 'unknown'))
        elif index.tasks[key]:
            out.append((m.group(0), home, 'checked'))
        elif index.status.get(home) in ('paused', 'done'):
            out.append((m.group(0), home, index.status[home]))
        else:
            out.append((m.group(0), home, 'live'))
    return len(ids), out


def dead_hosts(index, wid, text):
    """(named, dead): whether `text` names any task, and the non-live
    findings when EVERY task it names resolves and none is live -- one
    live or unresolvable host keeps the entry quiet, since it may be
    what the entry waits on."""
    n, found = host_findings(index, wid, text)
    if n == 0:
        return False, []
    # An ID named twice is one host: list it once.
    found = list(dict.fromkeys(found))
    if any(why in ('live', 'unknown') for _i, _h, why in found):
        return True, []
    return True, found


def deferred_sentence(text):
    """The sentence of the LAST deferred marker in a Learning block's
    text -- the one that decides a deferred disposition -- or None."""
    body = text[2:] if text.startswith('- ') else text
    body = blank_strikes(body.strip())
    pos = sorted({m.start() for m in marker_counts(body, DEFERRED_RE)}
                 | {m.start() for m in DEFERRED_DATED_RE.finditer(body)})
    if not pos:
        return None
    s, e = sentence_span(body, pos[-1])
    return body[s:e]


def deferral_flags(index, wid, deferred):
    """[(learning_id, reason)] for the deferred Learnings whose deferral
    no longer waits on anything live: the host task is ticked, or its
    workstream is paused or done, or the deferral names no task at all.
    Ten deferred Learnings read clean in one file, eight of them queued
    for three months on a task ticked the day they were written."""
    out = []
    for text in deferred:
        lm = LEARNING_RE.match(text[2:] if text.startswith('- ') else text) or LEARNING_RE.match(text)
        lid = 'L' + lm.group(1) if lm else '?'
        sent = deferred_sentence(text)
        if sent is None:
            continue
        # The marker's own sentence first; a deferral written as a short
        # sentence of its own (`QUEUED 2026-11-19.`) names its host
        # earlier in the entry, so the whole entry is read then.
        named, found = dead_hosts(index, wid, sent)
        if named:
            if found:
                out.append((lid, '; '.join(
                    '%s%s %s' % (tid, '' if home == wid else ' in ' + home,
                                 'is ticked' if why == 'checked' else 'sits in a %s workstream' % why)
                    for tid, home, why in found)))
            continue
        named, found = dead_hosts(index, wid, text)
        if not named:
            out.append((lid, 'names no task'))
        elif found:
            out.append((lid, 'its deferral names no task, and every task the entry names is closed: %s'
                        % ', '.join(tid for tid, _h, _w in found)))
    return out


def question_flags(index, lines):
    """[(oq_id, reason)] for the UNRESOLVED Open Questions that no live
    task will resolve: the question names no task at all, or every task
    it names is ticked or sits in a paused or done workstream. The rule
    writes the resolving task beside the question (`resolve at #XX-N`);
    one sat three months in a workstream it did not belong to, naming
    nothing that would ever decide it."""
    out = []
    bounds = section_bounds(lines, 'Open Questions')
    if not bounds:
        return out
    body = lines[bounds[0] + 1:bounds[1]]
    for _s, kind, text, raw in fold_blocks(body):
        if kind != 'item' or not open_question(raw):
            continue
        qid = re.match(r'^- (OQ-[0-9]+)', raw[0]).group(1)
        named, found = dead_hosts(index, index.current, blank_strikes(text))
        if not named:
            out.append((qid, 'names no resolving task'))
        elif found:
            out.append((qid, 'every task it names is closed: %s' % ', '.join(
                '%s%s' % (tid, '' if home == index.current else ' in ' + home) for tid, home, _w in found)))
    return out


SIZE_ACK_DAYS = 30
SIZE_ACK_RE = re.compile(r'^size_ack: *([0-9]{4}-[0-9]{2}-[0-9]{2})')


def size_acked(root, path, rel, size, today):
    """True while `size_ack: <date>` in the frontmatter holds: within 30
    days of the date, and the file no more than a quarter larger than at
    the last commit on or before it (its current size when there is
    none). The session-start hook reads it the same way."""
    import datetime
    lines = read_lines(path)
    if not lines or lines[0] != '---':
        return False
    date = None
    for l in lines[1:]:
        if l == '---':
            break
        m = SIZE_ACK_RE.match(l)
        if m:
            date = m.group(1)
            break
    if not date:
        return False
    try:
        age = (today - datetime.date.fromisoformat(date)).days
    except ValueError:
        return False
    if not 0 <= age <= SIZE_ACK_DAYS:
        return False
    at = size
    rc, c = git(['log', '-1', '--format=%H', '--before=%s 23:59:59' % date, '--', rel], root)
    if rc == 0 and c.strip():
        rc, n = git(['cat-file', '-s', '%s:%s' % (c.strip(), rel)], root)
        if rc == 0 and n.strip().isdigit():
            at = int(n.strip())
    return size <= at + at // 4


DATED_OPEN_RE = re.compile(r'^ *- \[ \] (#[A-Za-z][A-Za-z0-9]*-[A-Za-z0-9]+)(?![\w-])')
DATE_AFTER_RE = re.compile(r'\b(?:before|by)\b[^.;\n]{0,40}?\b([0-9]{4}-[0-9]{2}-[0-9]{2})\b', re.I)


def dated_open_tasks(lines, today):
    """[(date, id)] for every open task or gate in ## Backlog whose block
    -- the line and its indented note lines -- names a date after today
    following `before` or `by`, its nearest such date, nearest first."""
    import datetime
    out = []
    bounds = section_bounds(lines, 'Backlog')
    if not bounds:
        return out
    lo, hi = bounds
    i = lo
    while i < hi:
        m = DATED_OPEN_RE.match(lines[i])
        if not m:
            i += 1
            continue
        j = i + 1
        while j < hi and lines[j].startswith('  ') and not lines[j].lstrip().startswith('- ['):
            j += 1
        text = ' '.join(l.strip() for l in lines[i:j])
        dates = []
        for d in DATE_AFTER_RE.finditer(blank_strikes(text)):
            try:
                dt = datetime.date.fromisoformat(d.group(1))
            except ValueError:
                continue
            if dt > today:
                dates.append(dt)
        if dates:
            out.append((min(dates), m.group(1)))
        i = j
    return sorted(out)


def fires(root, only=None, interval_days=30):
    import datetime
    today = datetime.date.today()
    out = []
    index = None
    for path, rel in find_workstreams(root):
        wid = workstream_id(path)
        if only and wid != only:
            continue
        rec = build_workstream_record(path, rel)
        symptoms = []
        n = len(rec["learnings"]["undispositioned"])
        if n:
            symptoms.append({"symptom": "undispositioned Learnings", "detail": str(n)})
        if index is None:
            index = HostIndex(root)
        index.current = wid
        qflags = question_flags(index, read_lines(path))
        if qflags:
            symptoms.append({"symptom": "Open Questions no live task resolves",
                             "detail": ", ".join("%s (%s)" % f for f in qflags)})
        if rec["learnings"]["deferred"]:
            flags = deferral_flags(index, wid, rec["learnings"]["deferred"])
            if flags:
                symptoms.append({"symptom": "deferred Learnings waiting on nothing live",
                                 "detail": ", ".join("%s (%s)" % f for f in flags)})
            if rec["closing"]:
                ids = []
                for text in rec["learnings"]["deferred"]:
                    lm = LEARNING_RE.match(text)
                    ids.append('L' + lm.group(1) if lm else '?')
                symptoms.append({"symptom": "deferred Learnings in a closing workstream",
                                 "detail": "%d (%s): route each before the file is archived" % (len(ids), ", ".join(ids))})
        mis = rec["learnings"]["misplaced_markers"]
        if mis:
            # A dated marker word mid-sentence: the rule's letter met,
            # the position test failed, the Learning scored open.
            symptoms.append({"symptom": "probable misplaced disposition markers",
                             "detail": ", ".join("%s %s" % (x["id"], x["word"]) for x in mis)})
        for ph in rec["phases"]:
            if (ph["done_tasks"] + ph["done_gates"]) > 0 and ph["open_tasks"] + ph["open_gates"] == 0:
                symptoms.append({"symptom": "completed phase", "detail": "%s (%s)" % (ph["name"], ph["code"]) if ph["code"] else ph["name"]})
        severed = severed_sentences(read_lines(path))
        if severed:
            symptoms.append({"symptom": "severed sentence",
                             "detail": ", ".join("line %d" % n for n in severed)})
        if rec["open_outside_backlog"]:
            symptoms.append({"symptom": "open task outside Backlog",
                             "detail": ", ".join("line %d (%s)" % (e["line"], e["id"] or "no ID")
                                                 for e in rec["open_outside_backlog"])})
        if rec["misplaced_entries"]:
            symptoms.append({"symptom": "entry outside its section",
                             "detail": ", ".join("line %d (%s under %s)" % (e["line"], e["id"], e["section"] or "no heading")
                                                 for e in rec["misplaced_entries"])})
        if rec["unparsable_ids"]:
            symptoms.append({"symptom": "unparsable task ID",
                             "detail": ", ".join("line %d (%s)" % (e["line"], e["token"])
                                                 for e in rec["unparsable_ids"])})
        if rec["size_bytes"] > SIZE_BYTES and size_acked(root, path, rel, rec["size_bytes"], today):
            pass  # a size the user decided to leave, while the acknowledgement holds
        elif rec["size_bytes"] > SIZE_BYTES:
            detail = "%dKB past %dKB" % (rec["size_bytes"] // 1024, SIZE_BYTES // 1024)
            if rec["closing"]:
                # Closing: the tag keeps the full record, so the size is
                # carried to it rather than drained away first.
                detail += "; closing (%s): carry the size to the closure tag with /workstream-close, do not drain" % rec["closing"]
            symptoms.append({"symptom": "size", "detail": detail})
        d = os.path.dirname(path)
        names = sorted(os.listdir(d))
        if 'notes.md' in names:
            symptoms.append({"symptom": "notes.md beside the file", "detail": "notes.md"})
        for name in names:
            if name not in KNOWN_FILES and not name.startswith('.'):
                symptoms.append({"symptom": "unknown file in the directory", "detail": name})
        dc = rec["deletion_criteria"]
        if dc["standing_never_rechecked"]:
            symptoms.append({"symptom": "STANDING criteria never re-checked", "detail": str(dc["standing_never_rechecked"])})
        if dc["standing_breached"]:
            symptoms.append({"symptom": "STANDING criteria breached at the last re-check",
                             "detail": "%d, %s" % (dc["standing_breached"],
                                                   ", ".join("FAILS %s" % b["date"] for b in dc["standing_breaches"]))})
        if dc["failing"]:
            symptoms.append({"symptom": "criteria failing at their newest stamp",
                             "detail": "%d, %s" % (len(dc["failing"]), ", ".join(
                                 "FAILS %s (%s)" % (b["date"], "ticked" if b["checked"] else "open")
                                 for b in dc["failing"]))})
        if dc["standing_oldest_holds"]:
            try:
                oldest = datetime.date.fromisoformat(dc["standing_oldest_holds"])
                age = (today - oldest).days
                if age > interval_days:
                    symptoms.append({"symptom": "STANDING re-check older than the interval",
                                     "detail": "oldest re-check %s, %d days" % (dc["standing_oldest_holds"], age)})
            except ValueError:
                pass
        dated = dated_open_tasks(read_lines(path), today)
        if dated:
            symptoms.append({"symptom": "open tasks dated ahead",
                             "detail": ", ".join("%s by %s (%dd)" % (ident, dt.isoformat(), (dt - today).days)
                                                 for dt, ident in dated)})
        out.append({"workstream": wid, "path": rel, "symptoms": symptoms})
    return {"threshold_bytes": SIZE_BYTES, "interval_days": interval_days, "workstreams": out}


def fires_text(result):
    lines = []
    for w in result["workstreams"]:
        if not w["symptoms"]:
            lines.append("%s: quiet" % w["workstream"])
        else:
            parts = ["%s %s" % (s["symptom"], s["detail"]) for s in w["symptoms"]]
            lines.append("%s: fires -- %s" % (w["workstream"], "; ".join(parts)))
    return "\n".join(lines)


def cmd_fires(args):
    as_json = False
    interval = 30
    rest = []
    i = 0
    while i < len(args):
        a = args[i]
        if a == '--json':
            as_json = True
        elif a == '--interval-days':
            if i + 1 >= len(args) or not args[i + 1].isdigit():
                usage("--interval-days needs a number")
            interval = int(args[i + 1])
            i += 1
        elif a.startswith('--'):
            usage("unknown option %s" % a)
        else:
            rest.append(a)
        i += 1
    if len(rest) not in (1, 2):
        usage("fires takes a project root and an optional type/name")
    root = require_root(rest[0], PROG)
    only = rest[1] if len(rest) == 2 else None
    if only and not os.path.isfile(os.path.join(root, '.state', 'workstreams', only, 'workstream.md')):
        usage("no workstream %s under %s" % (only, root))
    result = fires(root, only=only, interval_days=interval)
    if as_json:
        print(json.dumps(result, indent=2))
    else:
        text = fires_text(result)
        if text:
            print(text)
    return 0


# --- bare-ids: the gloss convention as a check ------------------------------

def bare_ids_paragraphs(lines):
    """The live paragraphs of a workstream.md for the gloss check: the
    Purpose section's paragraphs and every live block (open tasks, the
    critical path, unresolved Open Questions, open and STANDING
    criteria), as (start_line_no, raw_lines)."""
    out = []
    for no, text in purpose_paragraphs_for_gloss(lines):
        out.append((no, text))
    have = {no for no, _r in out}
    for start, raw in live_blocks(lines):
        if start not in have:
            out.append((start, raw))
    out.sort(key=lambda b: b[0])
    return out


def bare_ids_for_file(path, rel, whole_body=False):
    lines = blank_fences(read_lines(path))
    if whole_body:
        body = strip_frontmatter(lines)
        body_lines = [t for _n, t in body]
        offset = body[0][0] - 1 if body else 0
        paras = [(start + offset, raw) for start, _k, _t, raw in fold_blocks(body_lines)]
    else:
        paras = bare_ids_paragraphs(lines)
    hits = bare_ids(paras)
    return {"path": rel, "bare": hits, "count": len(hits)}


def bare_ids_project(root):
    files = []
    active = os.path.join(root, '.state', 'ACTIVE.md')
    if os.path.isfile(active):
        files.append(bare_ids_for_file(active, os.path.relpath(active, root), whole_body=True))
    for path, rel in find_workstreams(root):
        files.append(bare_ids_for_file(path, rel))
    return {"files": files, "total": sum(f["count"] for f in files)}


FLAT_KEY_RE = re.compile(r'^[A-Za-z_][A-Za-z0-9_-]*:(\s|$)')


def bare_ids_stdin(text):
    """Bare ids in a draft read from stdin. A leading frontmatter block
    is skipped as the project-root mode skips ACTIVE.md's, so the two
    modes agree on one file -- but only a block of flat `key: value`
    lines, so a draft message that merely opens with a `---` rule is
    still read whole."""
    lines = blank_fences(text.splitlines())
    end = None
    if lines and lines[0].strip() == '---':
        end = next((i for i in range(1, len(lines)) if lines[i].strip() == '---'), None)
    if end is not None and all(not l.strip() or FLAT_KEY_RE.match(l) for l in lines[1:end]):
        paras = [(start + end + 1, raw) for start, _k, _t, raw in fold_blocks(lines[end + 1:])]
    else:
        paras = [(start, raw) for start, _k, _t, raw in fold_blocks(lines)]
    hits = bare_ids(paras)
    return {"files": [{"path": "<stdin>", "bare": hits, "count": len(hits)}], "total": len(hits)}


def bare_ids_text(result):
    lines = []
    for f in result["files"]:
        if f["count"]:
            ids = []
            for h in f["bare"]:
                if h["id"] not in ids:
                    ids.append(h["id"])
            lines.append("%s: %d bare id mention(s): %s" % (f["path"], f["count"], ", ".join(ids)))
    return "\n".join(lines)


def cmd_bare_ids(args):
    as_text = False
    from_stdin = False
    rest = []
    for a in args:
        if a == '--text':
            as_text = True
        elif a == '--stdin':
            from_stdin = True
        elif a.startswith('--'):
            usage("unknown option %s" % a)
        else:
            rest.append(a)
    if from_stdin:
        if rest:
            usage("bare-ids --stdin takes no project root")
        text = sys.stdin.read()
        # An empty draft is not a clean one: a pipeline that fed nothing
        # printed `total: 0` and exited 0, exactly a glossed draft's result.
        if not text.strip():
            sys.stderr.write("%s: bare-ids --stdin read no text (empty or whitespace-only input); "
                             "nothing was checked\n" % PROG)
            return 2
        result = bare_ids_stdin(text)
    else:
        if len(rest) != 1:
            usage("bare-ids takes exactly one project root, or --stdin")
        root = require_root(rest[0], PROG)
        result = bare_ids_project(root)
    if as_text:
        text = bare_ids_text(result)
        if text:
            print(text)
    else:
        print(json.dumps(result, indent=2))
    return 0


# --- self-check: the instrument fired at what it must catch and must let through

def _holds(text):
    return bool(hold_matches(1, [text]))


def _refs(text):
    return [r["target"] for r in cross_ref_matches(1, [text])]


SELF_CHECKS = [
    # (name, predicate, positives, negatives): the predicate must be true
    # of every positive and false of every negative.
    ("HOLD_RE", _holds,
     ["blocked on feature/beta for the schema", "waits for the upstream fix", "held by #PX-1 until the split",
      "sequenced after the extract"],
     ["evaluate the Held-out validation set", "the two retired checkpoints held, so conditions that hold here",
      "raise the alert threshold before shipping"]),
    ("HOLD_RE imperative and temporal forms", _holds,
     ["Do not start before #PX-1 closes", "Do not upgrade npm until OQ-3 resolves",
      "the two stay deprioritized until P3 ships", "this task reads it after that lands",
      "signing opens only after #PX-2 lands"],
     ["orphans exist only after the text is set", "after the review the user approves the plan",
      "do not repeat the sweep", "it ships after a while"]),
    ("HOLD_RE negated-subject and negated-object forms", _holds,
     ["Nothing runs on this machine until #QA-1 (the first) and #QB-1 (the second) are done",
      "add no remote before #QA-1 (the remote decision) is decided"],
     ["the queue is not held until #QA-1 closes", "add no remote before the review",
      "it sat there with no task until #QA-1 (the read) was filed",
      "there is nothing to disclose until the agent exists, so it ships with the usher",
      "must be decided before any remote is added"]),
    ("HOLD_RE conditional once form", _holds,
     ["monthly once #PX-8 (store the token) is done", "monthly once #PX-8 (store the token) closes"],
     ["run once a month", "once #PX-8 closed, the read began", "once the campaign closes the page goes up"]),
    ("HOLD_RE deciding-verb form", _holds,
     ["parked until #PX-3 decides patches 2 and 3", "once #PX-3 (the shape, in two parts) settles it",
      "after #PX-3 in feature/beta (the print form) rules, and before the return", "the text waits until the user at #G-PX approves it",
      "Nothing ships until #PX-3 (the review) rules on it", "parked until `#PX-3` decides",
      "parked until #PX-3 (the review (its second half)) decides"],
     ["read after #PX-3 (the rules review) and the notes", "after #PX-3 (the review) the rules changed",
      "until the rules settle nobody edits them", "after the fit settles, plot it",
      "the queue is not parked until #PX-3 decides it", "once the user approves the draft it is sent"]),
    ("negated hold", _holds,
     ["the order is blocked on #PX-2"],
     ["Nothing in this file is held by another workstream; the order runs PX-1"]),
    ("SATISFIED_MARK_RE", lambda t: bool(SATISFIED_MARK_RE.search(t)),
     ["the exit criterion is SATISFIED 2026-03-03 with evidence", "READY 2026-02-02, decided", "criterion is met 2026-01-01"],
     ["the build note reads the SATISFIED sentence quoted", "READY when the user says so"]),
    ("disposition", lambda t: disposition(t) == 'terminal',
     ["- L1 (2026-01-01): An insight. HANDED OFF 2026-01-02 to feature/beta.",
      "- L5 (2026-01-01): DISPOSITION 2026-01-03: ROUTED to #PX-1.",
      "- L4 (2026-01-01): An insight that is spent. SPENT 2026-01-02 -- routed to docs/design.md.",
      "- ~~L9 (2026-01-01): struck through whole.~~",
      "- L5 (2026-01-01): An insight. **APPLIED 2026-09-05** at abc123.",
      "- L5 (2026-01-01): An insight. *HANDED OFF* to feature/beta, 2026-09-05.",
      "- L5 (2026-01-01): An insight. *Integration target: written to `f.md`.*\n  **APPLIED 2026-01-02** at abc123.",
      "- L5 (2026-01-01): An insight. EXTENDED 2026-01-02: a further case. APPLIED 2026-01-03 to docs/x.md, both cases.",
      "- L5 (2026-01-01): An insight. APPLIED 2026-01-02 to docs/x.md. ~~QUEUED 2026-01-03 on #PX-2~~, retracted."],
     ["- L7 (2026-09-04): The record quotes the two-word `HANDED OFF` marker mid-sentence, a mention.",
      "- L6 (2026-01-01): the thing was **DONE** by then, on 2026-01-01, bold mid-sentence.",
      "- L8 (2026-01-01): An insight. APPLIED to docs/design.md, the author forgetting the date.",
      "- L3 (2026-01-01): An insight with no disposition at all.",
      "- L3 (2026-01-01): An open insight. EXTENDED 2026-01-02: a further case, nothing applied.",
      "- L3 (2026-01-01): An insight. APPLIED 2026-01-02: to one task. EXTENDED 2026-01-03: still owed to a file.",
      "- L3 (2026-01-01): An insight. APPLIED 2026-01-02 to #PX-1 and #PX-2. QUEUED 2026-01-03 on #PX-2, reopened."]),
    ("deferred disposition", lambda t: disposition(t) == 'deferred',
     ["- L2 (2026-01-01): Tracked work. QUEUED 2026-01-02 for #PX-2.",
      "- L2 (2026-01-01): Tracked work. **QUEUED** on #GV-1 -- verified 2026-09-05.",
      "- L2 (2026-01-01): An insight. APPLIED 2026-01-02 to #PX-1 and #PX-2. QUEUED 2026-01-03 on #PX-2, reopened.",
      "- L2 (2026-01-01): Tracked work. QUEUED 2026-01-02 for #PX-2. EXTENDED 2026-01-03: a further case for it."],
     ["- L2 (2026-01-01): Tracked work, queued informally.",
      "- L2 (2026-01-01): Tracked work. QUEUED on #GV-1 with no date anywhere in the sentence."]),
    ("CROSS_REF_WS_RE", lambda t: bool(_refs(t)),
     ["blocked on feature/beta", "then finalize in project/omlx-0.4.x-finalize"],
     ["waits for the upstream fix in ml-explore/mlx#3856 to land", "a plain sentence"]),
    ("dotted name captured whole", lambda t: 'project/omlx-0.4.x-finalize' in _refs(t),
     ["then finalize in project/omlx-0.4.x-finalize"], ["then finalize in project/omlx"]),
    ("PHASE_HEADING_RE", lambda t: bool(PHASE_HEADING_RE.match(t)),
     ["### Build (BD) -- the heading carries a suffix", "### Split (QK / HW)"],
     ["### D3 (2026-01-01): Third decision", "## Backlog"]),
    ("TOTAL_OPEN_RE", lambda t: bool(TOTAL_OPEN_RE.match(t)),
     ["- [ ] #BD-1: a task", "  - [ ] #BD-1a: an indented sub-task"],
     ["- [ ] Criterion one not yet met", "- [x] #BD-2: done"]),
    ("HOLDS_RE", lambda t: bool(HOLDS_RE.search(t)),
     ["-- HOLDS 2026-01-01, HOLDS 2026-02-02"],
     ["HOLDS today", "the criterion holds for now", "-- NO LONGER HOLDS 2026-01-01"]),
    ("BREACH_RE", lambda t: bool(BREACH_RE.search(t)),
     ["-- FAILS 2026-01-01", "-- DOES NOT HOLD 2026-01-01", "-- NO LONGER HOLDS 2026-01-01"],
     ["-- HOLDS 2026-01-01", "the intake criterion FAILS: two handoffs sit untriaged"]),
    ("standing_state newest stamp wins, either order", lambda t: standing_state(t) == ('2026-02-02', None),
     ["STANDING: x -- HOLDS 2026-02-02, HOLDS 2026-01-01", "STANDING: x -- HOLDS 2026-01-01, HOLDS 2026-02-02"],
     ["STANDING: x -- FAILS 2026-02-02, HOLDS 2026-01-01"]),
    ("standing_state breach when newest", lambda t: standing_state(t)[1] is not None,
     ["STANDING: x -- FAILS 2026-02-02, HOLDS 2026-01-01", "STANDING: x -- HOLDS 2026-01-01. DOES NOT HOLD 2026-02-02",
      "STANDING: x -- FAILS 2026-02-02, HOLDS 2026-02-02"],
     ["STANDING: x -- HOLDS 2026-03-03, FAILS 2026-02-02", "STANDING: x -- HOLDS 2026-01-01"]),
    ("standing_unestablished when newest", lambda t: standing_unestablished(t) is not None,
     ["STANDING: x -- UNESTABLISHED 2026-02-02", "STANDING: x -- UNESTABLISHED 2026-02-02, FAILS 2026-01-01",
      "STANDING: x -- FAILS 2026-02-02, UNESTABLISHED 2026-02-02"],
     ["STANDING: x -- HOLDS 2026-03-03, UNESTABLISHED 2026-02-02", "STANDING: x -- HOLDS 2026-01-01",
      "STANDING: x -- the drift check is UNESTABLISHED until built"]),
    ("CHECKBOX_ID_RE", lambda t: bool(CHECKBOX_ID_RE.match(t)),
     ["- [x] #OL-3 (DONE 2026-01-01, the no-colon form)", "- [ ] #G-BD: USER CHECKPOINT",
      "- [ ] #W3-1: a digit-bearing phase code", "- [ ] #P2-6d: a deferred one"],
     ["- [x] a plain criterion", "- L1 (2026-01-01): a Learning"]),
    ("needle_regex word boundaries", lambda t: bool(needle_regex('#BD-1').search(t)),
     ["cites #BD-1 and", "(#BD-1)"], ["cites #BD-10 and", "cites #BD-1a and"]),
    ("TASK_ID_RE", lambda t: bool(TASK_ID_RE.search(t)),
     ["routed to #QG-188 there", "decided at #G-QG", "routed to #W3-1", "decided at #G-W3a"],
     ["a plain sentence", "the #hashtag", "the #P8-V line"]),
    ("bare_ids glossed", lambda t: not bare_ids([(1, [t])]),
     ["#QX-37 (the phase split question) is open", '#G-QG "the kit change approval gate" stands',
      "#QX-30 in project/tier (the neutrality sort) waits", "D96 (the release decision) and D96 again",
      "#QX-30 in `project/tier` (the neutrality sort) waits", "D12 at `ws/tier-2026-01-01` (the old call) holds",
      "#QX-30 in other-proj (the neutrality sort) waits", "#QX-30 in other-proj's feature/tier (the move) waits",
      "D12 in other-proj's ws/tier-2026-01-01 (the old call) holds",
      "D12 there (the authorization-rule call) holds", "routed (D11 in project/tier, the authoring-rule split) today",
      "#QX-15 (the fixes the faces D16 (the decided calls) list) wait",
      "an OQ (resolve at #QX-3, the format task) stays",
      "- [ ] #QX-37: a backlog line naming #QX-3 (the heuristic)", "run `rg '#QX-3'` here",
      "#XX-N and #G-XX are metavariables"],
     ["#QX-37 is open", "#G-QG stands", "D96 and D96 again", "the (#QX-3) form glosses nothing",
      "#QX-37's split question", "- [ ] #QX-37: a backlog line naming #QX-3 bare",
      "#QX-15 (fixes (and more (deep)) listed) wait",
      "#QX-30 in `project/tier` waits", "D12 in `notes/tier` (a path, not a home)",
      "#QX-30 in progress (the split) waits", "#QX-30 in other-proj waits",
      "D12 there is the call", "(D11, #QX-3) both", "(resolve at #QX-3) stays", "D11, the split, outside parentheses"]),
]


def cmd_self_check(args):
    if args:
        usage("self-check takes no arguments")
    misses = 0
    for name, pred, positives, negatives in SELF_CHECKS:
        bad = []
        for t in positives:
            if not pred(t):
                bad.append(("must match", t))
        for t in negatives:
            if pred(t):
                bad.append(("must not match", t))
        if bad:
            misses += len(bad)
            for why, t in bad:
                print("MISS %s: %s: %r" % (name, why, t))
        else:
            print("ok %s: matches %s; lets through %s" % (
                name, " | ".join(positives), " | ".join(negatives)))
    if misses:
        print("SELF-CHECK FAILED: %d miss(es)" % misses)
        return 1
    print("SELF-CHECK OK: %d patterns" % len(SELF_CHECKS))
    return 0


# --- dispatch --------------------------------------------------------------

COMMANDS = {
    'record': cmd_record,
    'cites': cmd_cites,
    'refs': cmd_refs,
    'paths': cmd_paths,
    'decay': cmd_decay,
    'git': cmd_git,
    'fires': cmd_fires,
    'bare-ids': cmd_bare_ids,
    'self-check': cmd_self_check,
}


def main():
    argv = sys.argv[1:]
    if not argv:
        usage()
    if argv[0] in ('-h', '--help'):
        sys.stdout.write(__doc__)
        sys.exit(0)
    if argv[0] in COMMANDS:
        sys.exit(COMMANDS[argv[0]](argv[1:]))
    if argv[0].startswith('-'):
        usage("unknown option %s" % argv[0])
    if len(argv) == 1:
        sys.exit(cmd_record(argv))
    usage("unknown sub-command %s" % argv[0])


if __name__ == '__main__':
    main()
