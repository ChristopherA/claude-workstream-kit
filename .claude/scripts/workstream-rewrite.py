#!/usr/bin/env python3
"""workstream-rewrite.py -- the kit's rewrites, one sub-command each.

Every sub-command changes one workstream.md to a form the rule already
prescribes. All dry-run by default and write only under --write; each
leaves a pointer, a paragraph or a layout that makes a second run a
no-op; each checks before writing that the headings, the checkbox IDs
and their states came through -- in sequence, or for a move as the same
multiset -- and exits 1 otherwise; and none writes a sentence it chose
from prose: text stays where it is, moves whole, or leaves whole to a
commit or tag that already holds it. None infers a judgment the caller
names: what a run keeps is --keep. The measures live in
workstream-record.py. Standard library only.

Usage:
  workstream-rewrite.py elide     <workstream.md> [--write] [--date YYYY-MM-DD] [--keep <#ID>]...
  workstream-rewrite.py rotate    <workstream.md> --tag ws/<name>-<date> [--write]
                                  [--date YYYY-MM-DD] [--keep <phrase>]... [--not-cited <phrase>]...
                                  [--allow-stale-claims]
  workstream-rewrite.py archive   <workstream.md> [--phases CODE[,CODE...]]
                                  [--headings <heading>]... [--write]
  workstream-rewrite.py reflow    <state-file.md> (--line <n> | --at <phrase>) [--write]

`records`, `decisions` and `learnings` are retired: each exits 2 and
names the sub-command to use instead.

`elide`: the in-place shrink for a file that does not rotate. A `- [x]`
record under ## Backlog or ## Archive whose completion note runs past
400 bytes has the note replaced by one line, `Note elided <date>; full
text at <commit>:<path> lines <a>-<b>.`, which `git show
<commit>:<path>` resolves even after the workstream is renamed. The
task line, any wrapped continuation of it, and every other line stay
byte for byte, so every ID stays defined here. No word read from the
note is written, so the rewrite cannot misstate a record; what it costs
is a hop, since the outcome, date and evidence leave with the note.
The note begins at the first line under the task line that opens on a
status word or a date; one past the first line counts only after a
sentence end or a blank line, or as a bullet. The commit is HEAD, so
the run is refused unless the file is tracked and byte for byte what
HEAD holds: commit, then elide. Before writing, every pointer is read
back from the output and its lines fetched from git, and the output
with each pointer expanded must be the file as it was.
A record is left whole, one report line each, when: `HELD`, live
content cites it (an open task, gate line, the critical path, an open
criterion or an unresolved Open Question, here or in another workstream
file homed here), or any text cites it for its note, ACTIVE.md
included; its note qualifies its own task line (`DROPPED`,
`SUPERSEDED`, `MOVED`, `the premise did not hold` and their kin) or
names it (`the task line`, `this task line`, `the task's`), which would
otherwise read as plainly done; or an earlier condenser wrote the
note, so HEAD holds only a summary of it. `KEPT`, `--keep <#ID>` names
it. `SKIPPED`, where the note starts or ends is in doubt: no line opens
one, a flush-left line sits in it, an open checkbox directly follows
it, the description would end mid-sentence, or the cut would divide a
code or emphasis span. A record held only by a note this run elides is
`RELEASED` and elided in the same run, so a second run is a no-op.
`HOMELESS` lists a mention of an elided record's ID in another state
file's live content with no home beside it, where that file does not
define the ID itself: it held nothing, since IDs are per-workstream, and
giving it its home holds the record. The holds are read afresh each run: what one run holds, a later one elides
once nothing live cites it. It does not bring a large file under the
size line by itself; `rotate` does.

`rotate`: the extract skill's Move 3b -- keep only what is live (the
frontmatter and Purpose; open Backlog lines under their headings with
the critical-path paragraph; the Decisions a surviving task, gate,
criterion or critical path cites; deferred and undispositioned
Learnings; unresolved Open Questions; the Deletion Criteria; every
section the kit does not know, verbatim) and write ONE rotation
paragraph first under Purpose -- `Rotated <date>; the record before
it is at <tag>`, every earlier rotation's tag listed after it newest
first, rewritten in place at each rotation -- and, when Learnings
leave, the numbering note at the head of Learnings saying which runs
of L numbers are at which tag, a run never spanning a number another
tag holds, and what the next Learning is. Three checks
the hand rotation of 2026-09-04 passed while losing content: before
writing, every leaving block's ID and lead phrase is searched for in
the surviving text and in the live content of every other state file,
and any hit refuses the run unless the hit's sentence names the tag
(the report's line numbers index the files on disk, never the rotated
output, and each names the block's first line beside the citing line);
an ID with another workstream or another tag written right after it is
read there and is not a hit; in another file a bare-ID match is a hit
only when its home is this workstream, and the home-less ones are
listed without refusing; a
lead-phrase match exactly where a task line's own description begins
is a sibling task opening with the same words and is not a hit, and
`--not-cited <phrase>`, repeatable, dismisses the phrase matches of a
leaving block's lead phrase that the operator has read as a mention
rather than a citation -- each reported `DISMISSED`, the block still
leaving, an ID match never dismissed, and a phrase that is no leaving
block's lead refused;
after the rewrite, every count a surviving criterion, gate line or
critical-path sentence states about a section that was true before
and is false after is reported with both figures and refuses the run
unless --allow-stale-claims; and the open count, gate count, STANDING
count and open IDs are asserted identical. --write needs the tag to
exist; a dry run does not, and says `TAG ABSENT` when it is missing. A file
with wrapped open lines is refused as non-conforming, each wrap listed
by line while the rest of the run still reports, so a dry run prices
the rotation; an indented note under a task -- a paragraph opening
with a date or a status word, or indented bullets -- is not a wrap,
and every indented paragraph or bullet below a task, past blank lines
until the next line that is not indented, stays or leaves with it. A
Learning is
read whole, its indented follow-on paragraphs included, so it leaves
or stays as one.

`reflow`: rewrap ONE paragraph of hard-wrapped state prose at 70
columns, so an edit of wrapped text is never re-wrapped by hand: edit
the one line, then reflow its paragraph. A run of lines is bounded by
blank lines and headings; the paragraph is the list item in it, with
its continuations, or the lines before its first item, that holds
--line <n> (1-based) or --at <phrase> with whitespace ignored (a
phrase that straddles a break; refused unless exactly one holds it, a
phrase running across two items included). The run's other items are
not touched. An item takes a hanging indent, an indented paragraph
keeps its indent, and a backticked span is one word, never split and
its own spaces kept, unless some backtick in the paragraph pairs with
nothing; one longer than the line has a line to itself. A break that
would open a continuation on `-`, `*`, `+`, `1.` or `1)` moves back a word.
Refused, nothing written: a run holding a checkbox line, a fence or a
table row; a run inside a fence or the frontmatter; and an indented
note under ## Backlog or ## Deletion Criteria, which stay one line
each. Asserted before writing: every line outside the paragraph
byte-identical; the task, Learning, heading, section and list-item
counts identical; its text identical with whitespace collapsed;
and a second reflow of the result changing nothing. A dry run prints
the rewrapped paragraph.

`archive`: the extract skill's Move 3 relocation. Every `### ...
(<CODE>)` block whose heading declares a --phases code (a code
declared by several headings moves them all; a heading declaring
several codes moves when any is named), read between `## Backlog` and
the next `## ` heading, so a `### D3 (...)` heading past it is never a
phase, and running from its heading to the next `### ` or higher,
moves to the end of `## Archive` in file order, the section created at
the end of the file when absent. `--headings <heading>`, repeatable,
selects a block by its heading instead, for a code declared by several
headings of which only some are complete: the text after `### `
(given with or without the `### `), matched exactly against every
`### ` heading under `## Backlog`, coded or not. A text matching none
refuses the run and names it, unless an `## Archive` heading reads
the same, which reports `ALREADY ARCHIVED heading line <n>:
<heading>`; a text matching more than one refuses and names each
line. The two options combine, a block named by both moving once. A block holding any open checkbox
line, indented or not, refuses the run and names each line (its first
160 characters); a code no Backlog heading declares refuses the run
and names the code, unless an `## Archive` heading already declares
it, which reports `ALREADY ARCHIVED <code>`, so a second run prints NO
CHANGE. Before writing, the heading-line multiset (the new `##
Archive` heading excluded), the checkbox ID-and-state multiset and the
non-blank-line multiset are asserted identical; the sequence the
fingerprint reads is not, since a move reorders it. A moved checkbox
whose ID the task-ID grammar cannot parse (`#P8-V`) is reported
`UNPARSABLE <ID> line <n>` and still moves: the ID leaves the Backlog
and stops being flagged there, by `workstream-record.py`'s
unparsable_ids or anything else that reads only the Backlog, so the
report is where it stays visible. Each moved block is reported `MOVE
line <a>-<b> (<n> checkbox line(s)): <heading>`.

Exit 0 on success (a dry run included), 1 on a refusal or a failed
check, 2 on usage or an unreadable file. Prints a report, then WRITTEN
or NO CHANGE (a dry run with changes prints the report alone).
"""

import datetime
import os
import re
import subprocess
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from workstream_state import (  # noqa: E402
    ANY_HEADING_RE, CHECKBOX_ID_RE, CHECKBOX_HASH_RE, CHECKBOX_RE, LIST_ITEM_RE, DECISION_HEADING_RE, DELETION_OPEN_RE, DONE_LINE_RE,
    GATE_LINE_RE, LEARNING_RE, PHASE_HEADING_RE, TOTAL_OPEN_RE,
    blank_strikes, disposition, extract_section, find_workstreams, fingerprint, fold_blocks,
    git, join_block, line_at, marker_counts, read_lines, section_bounds, sentence_span,
    split_sentences, strip_frontmatter, wrap, wrap_words, SPAN_RE, TASK_ID_FORM, GATE_ID_FORM,
    CROSS_REF_WS_RE, workstream_id, open_question, RESOLVED_MARK_RE,
    with_learning_tails, open_item_wraps, attach_item_notes,
    WS_TYPES, HomeRE, load_docs_homes, HTML_COMMENT_RE,
)

PROG = 'workstream-rewrite.py'
# The marker the retired condensers left on every entry they rewrote,
# whatever its date -- a DATE, and outside a code span: a record whose
# description quoted the marker form with a placeholder (`Condensed
# <date> at extract`) was read as condensed and passed over with no
# report line.
GUARD_RE = re.compile(r"Condensed 20[0-9]{2}-[0-9]{2}-[0-9]{2} at extract")


def already_condensed(text):
    """Whether text carries a retired condenser's marker outside code spans."""
    return bool(GUARD_RE.search(re.sub(r"`[^`]*`", "", text)))


class Refusal(Exception):
    pass


def usage(msg=None):
    if msg:
        sys.stderr.write("%s: %s\n" % (PROG, msg))
    sys.stderr.write(__doc__)
    sys.exit(2)


def parse_options(args, flags=(), values=(), multi=()):
    """Split args into positionals and options; unknown options are usage."""
    opts = {f: False for f in flags}
    opts.update({v: None for v in values})
    opts.update({m: [] for m in multi})
    rest = []
    i = 0
    while i < len(args):
        a = args[i]
        if a in flags:
            opts[a] = True
        elif a in values or a in multi:
            if i + 1 >= len(args):
                usage("%s needs a value" % a)
            if a in multi:
                opts[a].append(args[i + 1])
            else:
                opts[a] = args[i + 1]
            i += 1
        elif a.startswith('--'):
            usage("unknown option %s" % a)
        else:
            rest.append(a)
        i += 1
    return rest, opts


def load(path):
    try:
        with open(path, encoding='utf-8') as f:
            return f.read()
    except OSError as e:
        usage(str(e))


def finish(path, text, new, dry, report, extra_lines=()):
    """The shared tail: fingerprint, report, write or not."""
    old_lines = text.split('\n')
    new_lines = new.split('\n')
    if fingerprint(new_lines) != fingerprint(old_lines):
        sys.stderr.write("%s: structure changed (headings or checkbox IDs/states); refusing to write\n" % PROG)
        return 1
    print(" ".join(report))
    for l in extra_lines:
        print(l)
    if new == text:
        print("NO CHANGE")
    elif not dry:
        with open(path, 'w', encoding='utf-8') as f:
            f.write(new)
        print("WRITTEN")
    return 0


# --- the words a completion note opens with, and a home's form --------------

DATE_RE = re.compile(r"\b(20[0-9]{2}-[0-9]{2}-[0-9]{2})\b")
STATUS_WORDS = ('DONE', 'DECIDED', 'RETIRED', 'SUPERSEDED', 'CLOSED', 'SHIPPED', 'ABSORBED',
                'RESOLVED', 'APPROVED', 'UNBLOCKED', 'MERGED', 'MOVED')
STATUS_RE = re.compile(r"\b(" + "|".join(STATUS_WORDS) + r")\b")
# Closing words counted only where a date follows directly, never as an
# upper-case word anywhere. These four are the ones the consumers' notes
# were found to open with; read anywhere, they also matched prose
# (`every row would have read DROPPED`).
CLAUSE_WORDS = STATUS_WORDS + ('DECLINED', 'DROPPED', 'FORWARDED', 'ROUTED')
# A home written after an ID: a workstream path or a rotation tag.
HOME_PATH = r"(?:" + WS_TYPES + r"/[a-z0-9.-]*[a-z0-9]|ws/[\w.-]*\w)"


# --- inbound citations: what live content cites a record's NOTE for ---------

# A citation reads a record's note when a note word stands near the ID --
# `see #X completion note for the measurement`, `#Y in
# maintain/x (...); its completion note has the number` -- or `see`
# directly before it. A citation of the task itself (a Decision routing
# work to it) survives elision, since the ID and the task line stay.
NOTE_WORD_RE = re.compile(r"\b(?:completion\s+)?notes?\b|\bevidence\b|\bmeasurements?\b", re.I)
SEE_BEFORE_RE = re.compile(r"\bsee\s+(?:the\s+)?$", re.I)
NOTE_WINDOW = (40, 80)  # characters before and after the ID


def live_blocks(lines, whole):
    """(start, raw) for the blocks of a state file that are LIVE: the
    whole text when whole, else open Backlog lines and the critical
    path, unresolved Open Questions and open Deletion Criteria."""
    blocks = fold_blocks(lines)
    if whole:
        return [(s, r) for s, k, t, r in blocks if k != 'heading']
    out = []
    cur = None
    for s, k, t, r in blocks:
        if k == 'heading':
            if t.startswith('## '):
                cur = t
            continue
        if cur == '## Backlog' and (TOTAL_OPEN_RE.match(r[0]) or t.startswith('**Critical path')):
            out.append((s, r))
        elif cur == '## Open Questions' and open_question(r):
            out.append((s, r))
        elif cur == '## Deletion Criteria' and DELETION_OPEN_RE.match(r[0]):
            out.append((s, r))
    return out


def block_owner(raw):
    """The ID a block defines: a checkbox's task ID or a Learning's L<n>."""
    m = CHECKBOX_ID_RE.match(raw[0])
    if m:
        return m.group(2)
    m = LEARNING_RE.match(raw[0])
    return ("L" + m.group(1)) if m else None


def resolved_question(raw):
    """True for an Open Question resolved in place -- `- OQ-1:
    ~~question~~ RESOLVED <date> via #X: answer`, or the struck-ID
    form carrying RESOLVED. live_blocks drops both through
    open_question; this filter stays as a guard."""
    if not re.match(r"^- (?:~~)?OQ-[0-9]+", raw[0]):
        return False
    return bool(marker_counts(blank_strikes(join_block(raw, 0)[0]), RESOLVED_MARK_RE))


def defined_ids(lines):
    """Every ID the blocks of a state file define, live or finished."""
    return {o for o in (block_owner(r) for _s, k, _t, r in fold_blocks(lines) if k != 'heading') if o}


def note_citations(root, path, lines, ids, homeless=None):
    """{id: (where, sentence, kind)} for each of ids that some text
    cites. FOR ITS NOTE, kind 'note', by the note words: anywhere in this file but the record's own
    block, ticked criteria and closed Decisions included, since a ticked
    criterion's `see #X completion note` lost its measurements to a run
    that never looked; and the live content of every other state file,
    where a bare ID counts only when its home is this workstream, IDs
    being per-workstream (ACTIVE.md is read whole, and its home-less
    mentions belong to the workstream it points at).

    A citation from LIVE content -- this file's open tasks,
    gate lines, critical path, open criteria and unresolved Open
    Questions, or another workstream file's live content homed here --
    is found whatever its wording, kind 'live': an open task reading
    `the readings are in the #X record` named no note word, and the
    record's note left with readings that existed nowhere else. Note words still decide for closed content, for an
    Open Question resolved in place (`~~question~~ RESOLVED <date> via
    #X`), which names where it was settled rather than pointing at a
    note, and for ACTIVE.md, whose session narrative (`Done: #X (...)`)
    is rewritten every session.

    A mention in another file's live content with no home, of an ID that
    file does not define, holds nothing, since it may be any
    workstream's; homeless, a list, collects each as (id, where,
    sentence). An ID the citing file defines is its own and is not one;
    ACTIVE.md's own are those of the workstream it points at."""
    if not ids:
        return {}
    alt = "|".join(re.escape(i) for i in sorted(ids, key=len, reverse=True))
    rx = re.compile(r"(?<![\w/-])(" + alt + r")(?![\w-])")
    wid = workstream_id(path)
    found = {}
    targets = [(os.path.basename(path) if root is None else os.path.relpath(path, root), lines, True, False)]
    active_ws = None
    defined = {}
    if root is not None:
        for p, rel in find_workstreams(root):
            if os.path.abspath(p) != os.path.abspath(path):
                targets.append((rel, read_lines(p), False, False))
                if homeless is not None:
                    defined[workstream_id(p)] = defined[rel] = defined_ids(targets[-1][1])
        active = os.path.join(root, '.state', 'ACTIVE.md')
        if os.path.isfile(active):
            alines = read_lines(active)
            for l in alines[:10]:
                if l.startswith('workstream:'):
                    active_ws = l.split(':', 1)[1].strip().strip('"')
                    break
            kept = {n for n, _t in strip_frontmatter(alines)}
            targets.append(('.state/ACTIVE.md', [t if n in kept else '' for n, t in enumerate(alines, start=1)],
                            False, True))
    for rel, flines, own, is_active in targets:
        if own:
            kept = {n for n, _t in strip_frontmatter(flines)}
            flines = [t if n in kept else '' for n, t in enumerate(flines, start=1)]
            heads = {}
            cur = None
            for n, l in enumerate(flines, start=1):
                if l.startswith('## '):
                    cur = l[3:].strip()
                heads[n] = cur
            blocks = live_blocks(flines, True)
            live_starts = {s for s, r in live_blocks(flines, False) if not resolved_question(r)}
        else:
            blocks = live_blocks(flines, is_active)
            live_starts = set() if is_active else {s for s, r in blocks if not resolved_question(r)}
        for start, raw in blocks:
            owner = block_owner(raw)
            text, starts = join_block(raw, start)
            blanked = blank_strikes(text)
            for m in rx.finditer(blanked):
                ident = m.group(1)
                if ident in found or (own and ident == owner):
                    continue
                if not own:
                    home = ID_HOME_RE.match(blanked, m.end())
                    s, e = sentence_span(blanked, m.start())
                    homes = [home.group(1)] if home else sorted(set(CROSS_REF_WS_RE.findall(blanked[s:e])))
                    if homes:
                        if homes != [wid]:
                            continue
                    elif not (is_active and active_ws == wid):
                        if homeless is not None and ident not in defined.get(active_ws if is_active else rel, ()):
                            homeless.append((ident, "%s:%s" % (rel, line_at(starts, m.start())),
                                             blanked[s:e].strip()[:120]))
                        continue
                lo = max(0, m.start() - NOTE_WINDOW[0])
                hi = min(len(blanked), m.end() + NOTE_WINDOW[1])
                s, e = sentence_span(blanked, m.start())
                window = blanked[max(lo, s):min(hi, e)]
                if start in live_starts:
                    kind = 'live'
                elif NOTE_WORD_RE.search(window) or SEE_BEFORE_RE.search(blanked[s:m.start()]):
                    kind = 'note'
                else:
                    continue
                line = line_at(starts, m.start())
                where = "%s:%s" % (rel, line)
                if own and heads.get(line):
                    where += " (%s)" % heads[line]
                found[ident] = (where, blanked[s:e].strip()[:120], kind)
    return found


DATE_PAT = r"20[0-9]{2}-[0-9]{2}-[0-9]{2}\b"
# Where a completion note begins: a status word or a date, after an
# opening `*(`, `**` or `*` -- `DONE 2026-01-02 at abc1234: ...`,
# `*Done 2026-08-07 (D4): ...*` -- or any upper-case word, or a status
# word in any case, written directly before a date: a note kept in
# parts (`*(STARTED 2026-01-02: ...`, `PROGRESS 2026-01-03: ...`,
# `DONE ...)*`) opened at its first DONE, so its earlier parts were read
# as description and its `*(` was left with no `)*`.
NOTE_START_RE = re.compile(
    r"^(?:\*\(|\*\*|\*)?(?:" + STATUS_RE.pattern + r"|Done\b|" + DATE_PAT
    + r"|[A-Z]{4,}:?\s+(?:on\s+)?" + DATE_PAT
    + r"|(?i:" + "|".join(CLAUSE_WORDS) + r"):?\s+(?:on\s+)?" + DATE_PAT + ")")


def note_starts(prev, line, first=False):
    """Whether a continuation line opens the completion note. A dated
    opener does wherever it falls; an undated one only after a line
    that ends a sentence, since a wrap can put a status word at the head
    of a line mid-sentence -- `(18 marked APPLIED or` then `MOVED, one
    marked RESOLVED).` -- and the description's tail was taken for the
    note. The line after the task line is a boundary
    (first): the task line is one line and ends without a full stop."""
    text = line.strip()
    if not NOTE_START_RE.match(text):
        return False
    if first or DATE_RE.search(text[:60]):
        return True
    return bool(re.search(r"[.:;!?)*`]$", prev.rstrip()))


# A last word that a sentence never ends on: the description was cut.
DANGLING_RE = re.compile(
    r"(?:^|\s)(?:[A-Z]{3,}|on|of|at|by|in|to|from|since|until|before|after|as|the|its|their|his|her|a|an|"
    r"and|or|but|with|for|than|that|which|was|were|is|are)[*_`]*$")


def decision_blocks(lines):
    """(start, end, preamble, [(number, block_lines)]) for ## Decisions."""
    bounds = section_bounds(lines, "Decisions")
    if bounds is None:
        raise Refusal("no ## Decisions section")
    start, end = bounds
    body = lines[start + 1:end]
    preamble = []
    blocks = []
    current = None
    for ln in body:
        m = DECISION_HEADING_RE.match(ln)
        if m:
            current = (int(m.group(1)), [ln])
            blocks.append(current)
        elif current is None:
            preamble.append(ln)
        else:
            current[1].append(ln)
    return start, end, preamble, blocks


def strip_blank(ls):
    while ls and ls[-1].strip() == "":
        ls = ls[:-1]
    return ls


# --- elide: a completion note leaves; a pointer to the commit stays ---------

# The one rule: no word read from prose is ever written. Kept lines are
# byte-identical, removed lines survive verbatim at a commit that is
# already history, and the only new text is a pointer built from four
# values -- the date, the commit, the path, the line range. The
# summarizer this replaced wrote a new note from clauses it selected, and
# every settle found another way for a selected clause to misstate the
# record. The holds below do read prose, only ever to decide to KEEP.
ELIDE_MIN = 400  # bytes of the NOTE, its line ends included; a shorter note stays
NOTE_POINTER = "  Note elided %s; full text at %s:%s lines %d-%d."
NOTE_POINTER_RE = re.compile(
    r"^  Note elided 20[0-9]{2}-[0-9]{2}-[0-9]{2}; full text at ([0-9a-f]{12,40}):(.+) lines ([0-9]+)-([0-9]+)\.$")
# A line a sentence or a clause ends on: past the first line of a block, an
# opener counts only after one of these or a blank line, since a wrap can
# put a date at the head of a line (`The next sitting after` then
# `2026-09-14 is 2026-10-12.`).
LINE_END_RE = re.compile(r"[.:;!?)*`]$")
# ... and directly under a task line that ends open, a date running on into
# a lowercase word is that wrap too (`cutoff, which falls` then
# `2026-09-14 for the print run`).
DATE_WRAP_RE = re.compile(r"^" + DATE_PAT + r" [a-z]")
# A note that says its own task line is not what happened: a status other
# than done, or a correction. Eliding it leaves the line reading as plainly
# done or as correctly premised, one hop from the text that says otherwise.
# A note naming its own task line (`the task's rule list was widened`)
# corrects it in words no list of statuses holds: over 142 real files
# (2026-12-24) 6 of the 349 notes that would have left did, 4 of them to
# correct it, and a wrong hold costs one note left long.
QUALIFIER_RE = re.compile(
    r"\b(?:REHOMED|RE-HOMED|RESCOPED|SKIPPED|MOVED|SUPERSEDED|DROPPED|WITHDRAWN|ABANDONED|DEFERRED|NOT DONE|"
    r"CLOSED AS|WONTFIX|MOOT|ABSORBED|CANCELL?ED|PARTIAL)\b|\bCorrections?\b|"
    r"(?i:\bpremise\b|\bwas wrong\b|\bis wrong\b|\bdid not hold\b|\b(?:the|this) task(?:'s| line)\b)")


def note_of(raw, after):
    """(k, None) when raw[k:] is the completion note of the record raw and
    may leave, raw[:k] being its description; else (None, reason). after is
    the line following the block. Every line before the first opener -- the
    task line and any wrapped continuation -- is description, so a doubt
    about where the note starts leaves the record whole."""
    body = raw[1:]
    if any(l.strip() and not l[:1].isspace() for l in body):
        return None, "a flush-left line sits inside its note"
    if after is not None and after[:1].isspace() and CHECKBOX_RE.match(after):
        return None, "an indented checkbox line directly follows its note"
    prev, k, after_blank = raw[0], None, False
    for i, l in enumerate(body, start=1):
        text = l.strip()
        if not text:
            after_blank = True
            continue
        bullet = LIST_ITEM_RE.match(l) and not CHECKBOX_RE.match(l)
        if ((note_starts(prev, l, i == 1) and (i == 1 or after_blank or LINE_END_RE.search(prev.rstrip())))
                or (bullet and note_starts(prev, re.sub(r"^\S+\s+", "", text), True))):
            k = i
            break
        prev, after_blank = l, False
    if k is None:
        return None, "no line under the task line opens a note"
    opener = raw[k].strip()
    if k == 1 and not LINE_END_RE.search(raw[0].rstrip()):
        if DATE_WRAP_RE.match(opener):
            return None, "the task line ends open and the date under it reads as its wrap"
        if not DATE_RE.search(opener[:60]):
            return None, "the task line ends open and an undated line follows it"
    if DANGLING_RE.search([l for l in raw[:k] if l.strip()][-1].rstrip()):
        return None, "the description would end mid-sentence"
    joined = "\n".join(raw[k:])
    spanless = re.sub(r"`[^`]*`", "``", joined)
    if joined.count("`") % 2 or spanless.count("**") % 2 or spanless.count("*(") != spanless.count(")*"):
        return None, "the cut would divide a code or emphasis span"
    return k, None


def state_root(path):
    """The project root above a .state/workstreams/<type>/<name>/ file, or
    None for a file kept anywhere else."""
    up = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(path))))
    state = os.path.dirname(up)
    return os.path.dirname(state) if os.path.basename(up) == 'workstreams' and os.path.basename(state) == '.state' else None


def completed_records(lines):
    """(index of the task line, block lines, the line after) for each
    completed record under ## Backlog and ## Archive, by the block reader
    `rotate` moves a record with."""
    section = None
    for start, kind, _text, raw in attach_item_notes(fold_blocks(lines), lines):
        if kind == 'heading' and raw[0].startswith('## '):
            section = raw[0][3:].split()[:1]
        elif kind == 'item' and section in (['Backlog'], ['Archive']) and re.match(r"^ *- \[[xX]\] ", raw[0]):
            end = start - 1 + len(raw)
            yield start - 1, raw, lines[end] if end < len(lines) else None


def blob_bytes(top, commit, rel):
    """The file's bytes at a commit, or None. Never git(), whose text mode
    folds line ends and would call a CRLF file equal to what is read."""
    p = subprocess.run(['git', 'cat-file', 'blob', '%s:%s' % (commit, rel)], cwd=top, capture_output=True)
    return p.stdout if p.returncode == 0 else None


def anchor(path, text):
    """(top, commit, path in the repository) of the commit whose copy of the
    file is byte for byte the text being rewritten; Refusal otherwise, since
    a pointer would name text git does not hold."""
    real = os.path.realpath(path)
    cwd = os.path.dirname(real)
    rc, top = git(['rev-parse', '--show-toplevel'], cwd)
    if rc:
        raise Refusal("not in a git repository, so no commit holds a note that leaves")
    rc, commit = git(['rev-parse', '--short=12', '--verify', '--quiet', 'HEAD'], cwd)
    if rc:
        raise Refusal("the repository has no commit to point at")
    rc, rel = git(['--literal-pathspecs', 'ls-files', '-z', '--full-name', '--', os.path.basename(real)], cwd)
    rel = rel.rstrip('\0')
    if rc or not rel:
        raise Refusal("the file is not tracked; commit it first")
    top, commit = top.rstrip('\n'), commit.strip()
    if blob_bytes(top, commit, rel) != text.encode('utf-8'):
        raise Refusal("the file differs from HEAD; commit it first, so the pointer names text git holds")
    return top, commit, rel


def expansion_breach(old, new, cuts, top):
    """What stops the rewrite being a verbatim move, or None. Each pointer
    is read back from the NEW text and its range fetched from the commit it
    names: the lines must be the ones that left, and the new text with every
    pointer expanded must be the old text. Reads no prose."""
    blobs = {}
    rebuilt, at, shift = [], 0, 0
    for tid, a, n in cuts:
        i = a - shift
        m = NOTE_POINTER_RE.match(new[i]) if i < len(new) else None
        if not m:
            return "%s: no pointer where its note was" % tid
        key = m.group(1), m.group(2)
        if key not in blobs:
            held = blob_bytes(top, *key)
            blobs[key] = held.decode('utf-8').split('\n') if held is not None else []
        fetched = blobs[key][int(m.group(3)) - 1:int(m.group(4))]
        if fetched != old[a:a + n]:
            return "%s: its pointer does not resolve to the lines that left" % tid
        rebuilt += new[at:i] + fetched
        at = i + 1
        shift += n - 1
    if rebuilt + new[at:] != old:
        return "a line outside the notes changed"
    return None


def cmd_elide(args):
    rest, o = parse_options(args, flags=('--write',), values=('--date',), multi=('--keep',))
    if len(rest) != 1:
        usage("elide takes exactly one workstream.md")
    for k in o['--keep']:
        if not re.fullmatch(r"#(?:" + TASK_ID_FORM + "|" + GATE_ID_FORM + ")", k):
            usage("--keep %r is not a task ID (#XX-N)" % k)
    date = o['--date'] or datetime.date.today().isoformat()
    if not re.fullmatch(DATE_PAT, date):
        usage("--date %r is not YYYY-MM-DD" % date)
    path = rest[0]
    text = load(path)
    lines = text.split('\n')
    keep = set(o['--keep'])
    try:
        top, commit, rel = anchor(path, text)
    except Refusal as e:
        sys.stderr.write("%s: %s: %s\n" % (PROG, e, path))
        return 1

    found, entries, bare, small, pointed, refused, kept, held_n = [], [], [], [], [], 0, set(), 0
    for at, raw, after in completed_records(lines):
        m = CHECKBOX_ID_RE.match(raw[0])
        tid = m.group(2) if m else "line %d" % (at + 1)
        if m and tid in keep:
            kept.add(tid)
            entries.append("KEPT %s: named by --keep" % tid)
            continue
        if len(raw) == 1:
            bare.append(tid)
            continue
        if not m or raw[0][:1].isspace():
            k, why = None, "an indented task line" if m else "no task ID the kit parses"
        else:
            k, why = note_of(raw, after)
        if k is None and any(NOTE_POINTER_RE.match(l) for l in raw[1:]):
            pointed.append(tid)
            continue
        if k is None:
            refused += 1
            entries.append("SKIPPED %s: %s" % (tid, why))
            continue
        note = raw[k:]
        size = sum(len(l.encode('utf-8')) + 1 for l in note)
        q = QUALIFIER_RE.search(" ".join(" ".join(note).split()))
        if size <= ELIDE_MIN:
            small.append(tid)
        elif q:
            held_n += 1
            entries.append("HELD %s: its note qualifies its own task line (%s)" % (tid, q.group(0)))
        elif already_condensed("\n".join(raw)):
            held_n += 1
            entries.append("HELD %s: an earlier condenser wrote its note, so the full text is not at HEAD" % tid)
        else:
            found.append((tid, at + k, len(note), size, note[0].strip()[:80]))
    for k in sorted(keep - kept):
        entries.append("KEPT %s: no completed record with this ID, nothing to keep" % k)

    def elided(held):
        out, prev, cuts = [], 0, []
        for tid, a, n, _size, _head in found:
            if tid in held:
                continue
            out += lines[prev:a] + [NOTE_POINTER % (date, commit, rel, a + 1, a + n)]
            prev = a + n
            cuts.append((tid, a, n))
        return out + lines[prev:], cuts

    # A record cited only by a note this run elides loses its hold with that
    # note, so narrow to what the OUTPUT still cites until nothing changes:
    # the first run writes what a second would, and the dry run shows it.
    p = os.path.abspath(path)
    root = state_root(p)
    load_docs_homes(root)
    first = note_citations(root, p, lines, {f[0] for f in found})
    held = dict(first)
    while True:
        new, cuts = elided(held)
        still = note_citations(root, p, new, set(held))
        if len(still) == len(held):
            break
        held = {k: v for k, v in held.items() if k in still}
    for tid, a, n, size, head in found:
        if tid in held:
            where, sentence, kind = held[tid]
            held_n += 1
            entries.append("HELD %s: cited %s at %s: %s" % (
                tid, "by live content" if kind == 'live' else "for its note", where, sentence))
            continue
        if tid in first:
            entries.append("RELEASED %s: cited only at %s, in a note this run elides" % (tid, first[tid][0]))
        entries.append("ELIDED %s: %d bytes, lines %d-%d: %s" % (tid, size, a + 1, a + n, head))
    homeless = []
    note_citations(root, p, new, {tid for tid, _a, _n in cuts}, homeless)
    for tid, where, sentence in homeless:
        entries.append("HOMELESS %s: cited at %s with no home, so it held nothing: %s" % (tid, where, sentence))
    for label, ids in (("no note under the task line", bare), ("note of %d bytes or less" % ELIDE_MIN, small),
                       ("already elided", pointed)):
        if ids:
            entries.append("LEFT (%s): %s" % (label, ", ".join(ids)))

    breach = expansion_breach(lines, new, cuts, top)
    if breach:
        sys.stderr.write("%s: %s; refusing to write\n" % (PROG, breach))
        return 1
    out = "\n".join(new)
    report = ["elided=%d" % len(cuts), "bytes_saved=%d" % (len(text.encode('utf-8')) - len(out.encode('utf-8'))),
              "held=%d" % held_n, "kept=%d" % len(kept), "skipped=%d" % refused, "small=%d" % len(small),
              "no_note=%d" % len(bare), "already_elided=%d" % len(pointed), "homeless=%d" % len(homeless)]
    return finish(path, text, out, not o['--write'], report, entries)


# --- rotate: Move 3b with the removed-side checks -----------------------------

# A tag name may carry dots (ws/omlx-0.4.x) but never ends in one: a
# pattern admitting a trailing dot read the sentence's full stop as part
# of the tag and saw every rotation as a new one.
TAG = r'ws/[\w-]+(?:\.[\w-]+)*'
ROTATED_RE = re.compile(r'^Rotated [0-9]{4}-[0-9]{2}-[0-9]{2}; the record before it is at (' + TAG + ')')
TAG_RE = re.compile(TAG)
NUMBERING_RE = re.compile(r'^Numbering continues from the rotation tag')
# A tag's Learnings are a LIST of runs -- `L2 to L4, L6 and L7 at
# <tag>` -- since a number in the middle can sit at another tag; the
# oldest notes name the tag first (`<tag>, whose file holds L1 to L<n>`).
# A pattern reading only `L<n> to L<m> at <tag>` took the list's last
# run alone, and the next rotation would have dropped the rest.
RANGE_ITEM = r'L[0-9]+(?: to L[0-9]+)?'
RANGE_LIST = RANGE_ITEM + r'(?:(?:,\s*(?:and\s+)?|\s+and\s+)' + RANGE_ITEM + r')*'
RANGE_RE = re.compile(r'\b(' + RANGE_LIST + r')\b(?: are| is)? at (' + TAG + ')')
RANGE_HOLDS_RE = re.compile(r'(' + TAG + r'),? whose file holds (' + RANGE_LIST + ')')


def numbering_ranges(text):
    """[(lo, hi, tag)] for every run a numbering note names."""
    out = []
    for runs, tag in RANGE_RE.findall(text) + [(r, t) for t, r in RANGE_HOLDS_RE.findall(text)]:
        for lo, hi in re.findall(r'L([0-9]+)(?: to L([0-9]+))?', runs):
            out.append((int(lo), int(hi or lo), tag))
    return out


def consecutive_runs(nos):
    """[(lo, hi)] for the runs of consecutive numbers in nos."""
    runs = []
    for n in sorted(set(nos)):
        if runs and n == runs[-1][1] + 1:
            runs[-1][1] = n
        else:
            runs.append([n, n])
    return [tuple(r) for r in runs]


def rotation_paragraph(date, tags):
    """ONE paragraph naming every rotation tag newest first, rewritten
    in place at each rotation: a second rotation once prepended its own
    line above the first, and the reader merged the two by hand."""
    text = 'Rotated %s; the record before it is at %s' % (date, tags[0])
    if len(tags) > 1:
        earlier = tags[1:]
        listed = earlier[0] if len(earlier) == 1 else ', '.join(earlier[:-1]) + ' and ' + earlier[-1]
        text += ', and the records before that at %s, newest first' % listed
    return wrap(text + '.', 70, indent='')


def numbering_note(ranges, next_no):
    """The Learnings numbering note: which L range sits at which tag,
    and the next number to mint, one sentence so that the citation
    sweep sees the current tag beside every leaving ID it names."""
    nos = {}
    for lo, hi, tag in ranges:
        nos.setdefault(tag, set()).update(range(lo, hi + 1))
    parts = []
    for tag in sorted(nos, key=lambda g: min(nos[g])):
        runs = [('L%d' % lo) if lo == hi else ('L%d to L%d' % (lo, hi)) for lo, hi in consecutive_runs(nos[tag])]
        listed = runs[0] if len(runs) == 1 else ', '.join(runs[:-1]) + ' and ' + runs[-1]
        parts.append('%s at %s' % (listed, tag))
    listed = parts[0] if len(parts) == 1 else ', '.join(parts[:-1]) + ' and ' + parts[-1]
    text = ('Numbering continues from the rotation tags: %s; the next Learning is L%d, '
            'and a citation to any L resolves to exactly one entry across the tags.' % (listed, next_no))
    return wrap(text, 70, indent='')
COUNT_NOUNS = {
    'learnings': re.compile(r'\bLearnings?\b'),
    'learnings_terminal': re.compile(r'\bLearnings?\b'),
    'decisions': re.compile(r'\bDecisions?\b'),
    'open_questions': re.compile(r'\bOpen Questions?\b'),
    'open_tasks': re.compile(r'\bopen (?:tasks?|items?)\b', re.I),
    'open_gates': re.compile(r'\bopen gates?\b|\bgates?\b', re.I),
}


def lead_phrase(text):
    """A distinctive phrase of a block's first sentence: its bold lead
    when it has one, else its first five words after any ID prefix."""
    m = re.match(r'^\*\*(.+?)\.?\*\*', text.strip())
    if m:
        return m.group(1).strip()
    body = re.sub(r'^(?:- )?(?:\[[ xX]\] )?#?[A-Z][A-Z0-9]*-?[0-9]*[a-z]?\s*(?:\([^)]*\))?:?\s*', '', text.strip())
    body = re.sub(r'^\*\*|^~~', '', body)
    words = body.split()
    return ' '.join(words[:5])


def section_counts(lines):
    """The counts a claim can be about, derived from lines."""
    learn_lines = {no for no, _t in extract_section(lines, r'^##\s+Learnings\s*$')}
    learn = 0
    terminal = 0
    for s, k, t, r in with_learning_tails(lines, fold_blocks(lines)):
        if k == 'item' and LEARNING_RE.match(r[0]) and s in learn_lines:
            learn += 1
            if disposition(t) == 'terminal':
                terminal += 1
    decs = sum(1 for _n, t in extract_section(lines, r'^##\s+Decisions\s*$') if DECISION_HEADING_RE.match(t))
    oqs = sum(1 for _n, t in extract_section(lines, r'^##\s+Open Questions\s*$') if re.match(r'^- (?:~~)?OQ-', t))
    open_tasks = sum(1 for t in lines if TOTAL_OPEN_RE.match(t) and not GATE_LINE_RE.match(t))
    gates = sum(1 for t in lines if GATE_LINE_RE.match(t))
    return {'learnings': learn, 'learnings_terminal': terminal, 'decisions': decs,
            'open_questions': oqs, 'open_tasks': open_tasks, 'open_gates': gates}


def structure(lines):
    crit = extract_section(lines, r'^##\s+Deletion Criteria\s*$')
    standing = sum(1 for _n, t in crit if DELETION_OPEN_RE.match(t) and 'STANDING' in t)
    ids = sorted(m.group(2) for t in lines for m in [CHECKBOX_ID_RE.match(t)] if m and m.group(1) == ' ')
    return {'open': sum(1 for t in lines if TOTAL_OPEN_RE.match(t)),
            'gates': sum(1 for t in lines if GATE_LINE_RE.match(t)),
            'standing': standing, 'open_ids': ids}


def rotate(path, lines, tag, date, keeps):
    """(new_lines, leaving, report) -- leaving is [(kind, id_or_None,
    phrase, first_line)] for every block that does not survive."""
    leaving = []
    kept_counts = {}
    out = []
    i = 0
    n = len(lines)

    def keep_by_phrase(text):
        return any(k in text for k in keeps)

    # Frontmatter and anything before the first ## heading.
    while i < n and not lines[i].startswith('## '):
        out.append(lines[i])
        i += 1
    # Sections.
    sections = []
    while i < n:
        start = i
        i += 1
        while i < n and not lines[i].startswith('## '):
            i += 1
        sections.append((lines[start], lines[start + 1:i]))

    # First pass: what survives in the Backlog, to know which Decisions
    # are cited by live text.
    live_text = []
    rebuilt = {}
    for heading, body in sections:
        if heading == '## Purpose':
            # Every rotation paragraph already there (one per earlier
            # rotation when they were stacked) is folded into one.
            tags = []
            drop = set()
            for bstart, kind, text, raw in fold_blocks(body):
                if kind == 'para' and ROTATED_RE.match(text):
                    for t in TAG_RE.findall(text):
                        if t not in tags:
                            tags.append(t)
                    drop.update(range(bstart - 1, bstart - 1 + len(raw)))
            already = bool(tags) and tags[0] == tag
            new = list(body)
            if not already:
                j = 0
                while j < len(new) and new[j].strip() == '':
                    j += 1
                rest = [l for i, l in enumerate(new) if i >= j and i not in drop]
                while rest and rest[0].strip() == '':
                    rest.pop(0)
                new = new[:j] + rotation_paragraph(date, [tag] + tags) + [''] + rest
            rebuilt[heading] = new
            live_text.extend(new)
        elif heading == '## Backlog':
            new = []
            blocks = attach_item_notes(fold_blocks(body), body)
            consumed = 0
            pending_heading = None
            for bstart, kind, text, raw in blocks:
                idx = bstart - 1
                gap = body[consumed:idx]
                consumed = idx + len(raw)
                if kind == 'heading':
                    pending_heading = (raw, gap)
                    continue
                keep = False
                if kind == 'item' and TOTAL_OPEN_RE.match(raw[0]):
                    keep = True
                elif kind == 'item' and DONE_LINE_RE.match(raw[0]):
                    keep = keep_by_phrase(text)
                    if not keep:
                        m = CHECKBOX_ID_RE.match(raw[0])
                        leaving.append(('task', m.group(2) if m else None, lead_phrase(text), raw[0]))
                else:
                    keep = text.startswith('**Critical path') or keep_by_phrase(text)
                    if not keep:
                        leaving.append(('paragraph', None, lead_phrase(text), raw[0]))
                if keep:
                    if pending_heading is not None:
                        new.extend(pending_heading[1])
                        new.extend(pending_heading[0])
                        pending_heading = None
                    new.extend(gap)
                    new.extend(raw)
            if pending_heading is not None and keeps and any(k in pending_heading[0][0] for k in keeps):
                new.extend(pending_heading[1])
                new.extend(pending_heading[0])
            new = strip_blank(new) + ['']
            rebuilt[heading] = new
            live_text.extend(new)
        elif heading == '## Deletion Criteria':
            rebuilt[heading] = list(body)
            live_text.extend(body)
        elif heading == '## Open Questions':
            new = []
            blocks = fold_blocks(body)
            consumed = 0
            for bstart, kind, text, raw in blocks:
                idx = bstart - 1
                gap = body[consumed:idx]
                consumed = idx + len(raw)
                if kind == 'item' and open_question(raw) or keep_by_phrase(text) or kind == 'heading':
                    new.extend(gap)
                    new.extend(raw)
                else:
                    m = re.match(r'^- (?:~~)?(OQ-[0-9]+)', raw[0])
                    leaving.append(('open question', m.group(1) if m else None, lead_phrase(text), raw[0]))
            rebuilt[heading] = strip_blank(new) + ['']
            live_text.extend(rebuilt[heading])
        elif heading == '## Learnings':
            new = []
            blocks = with_learning_tails(body, fold_blocks(body))
            consumed = 0
            leaving_nos = []
            all_nos = []
            ranges = []
            note = None
            for bstart, kind, text, raw in blocks:
                idx = bstart - 1
                gap = body[consumed:idx]
                consumed = idx + len(raw)
                if kind == 'item' and LEARNING_RE.match(raw[0]):
                    all_nos.append(int(LEARNING_RE.match(raw[0]).group(1)))
                if kind == 'para' and NUMBERING_RE.match(text):
                    note = (gap, raw)
                    ranges.extend(numbering_ranges(text))
                    continue
                if kind == 'item' and LEARNING_RE.match(raw[0]) and disposition(text) == 'terminal' and not keep_by_phrase(text):
                    m = LEARNING_RE.match(raw[0])
                    leaving.append(('learning', 'L' + m.group(1), lead_phrase(text), raw[0]))
                    leaving_nos.append(int(m.group(1)))
                else:
                    new.extend(gap)
                    new.extend(raw)
            if leaving_nos:
                # The numbering note is carried forward with this tag's
                # range, at the head of the section; a note that was
                # there is rewritten rather than left naming one tag.
                ranges = [r for r in ranges if r[2] != tag]
                # One range per run of consecutive numbers: a single
                # min-to-max range spanned L5, held at an earlier tag,
                # and claimed it at this one too.
                ranges.extend((lo, hi, tag) for lo, hi in consecutive_runs(leaving_nos))
                head = numbering_note(ranges, max(all_nos) + 1)
                while new and new[0].strip() == '':
                    new.pop(0)
                new = head + [''] + new
            elif note is not None:
                new = note[0] + note[1] + new
            rebuilt[heading] = strip_blank(new) + ['']
        elif heading == '## Archive':
            for bstart, kind, text, raw in fold_blocks(body):
                if kind == 'item':
                    m = CHECKBOX_ID_RE.match(raw[0])
                    leaving.append(('archived task', m.group(2) if m else None, lead_phrase(text), raw[0]))
            rebuilt[heading] = None
        elif heading == '## Decisions':
            pass  # decided after the live text is known
        else:
            rebuilt[heading] = list(body)  # a section the kit does not know is carried verbatim
            live_text.extend(body)

    live_joined = blank_strikes('\n'.join(live_text))
    cited = set(int(x) for x in re.findall(r'(?<![\w/-])D([0-9]+)\b', live_joined))
    for heading, body in sections:
        if heading != '## Decisions':
            continue
        _s, _e, preamble, blocks = decision_blocks(['## Decisions'] + body)
        new = strip_blank(list(preamble))
        for num, bl in blocks:
            text = ' '.join(l.strip() for l in bl if l.strip())
            if num in cited or keep_by_phrase(text):
                if new:
                    new.append('')
                new.extend(strip_blank(bl))
            else:
                leaving.append(('decision', 'D%d' % num, lead_phrase(bl[0][4:]), bl[0]))
        rebuilt[heading] = new + ['']

    for heading, body in sections:
        new = rebuilt.get(heading)
        if new is None:
            continue
        out.append(heading)
        out.extend(new)
    # Normalise the tail: one trailing newline.
    out = strip_blank(out) + ['']
    kinds = {}
    for k, _i, _p, _l in leaving:
        kinds[k] = kinds.get(k, 0) + 1
    report = "rotate: dropped " + (", ".join("%s=%d" % (k, v) for k, v in sorted(kinds.items())) or "nothing")
    return out, leaving, report


# The home written directly after an ID: `D2 in maintain/kit`,
# `#MG-2 at ws/kit-2026-01-01`, a closing code span allowed between.
ID_HOME_RE = HomeRE(
    r"`?(?:'s)?\s+(?:in|at|of)\s+`?(" + HOME_PATH + r")", groups=(1,))

# Where a home beside an ID is whole. In the rotated file a cut or longer
# name would clear a citation of the file itself: `D2 in maintain/store-`
# wrapped before `plan` reads as maintain/store, and `D2 in project/q's
# README` says where to act rather than whose D2 it is.
HOME_END_RE = re.compile(r"(?![\w/-]|\.\w|`?['\u2019]s\b)")


# A task line up to its description: `- [ ] #XX-1: ` (a gate's ID too).
OWN_DESCRIPTION_RE = re.compile(r'^ *- \[[ xX]\] #[A-Za-z][A-Za-z0-9]*-[A-Za-z0-9]+:\s*')


def sweep_removed(root, path, new_lines, leaving, tag, old_lines=None, not_cited=()):
    """Hits in the surviving text and in the live content of every other
    state file for each leaving block's ID and lead phrase. A hit whose
    sentence names the tag is a re-pointed reference and is not a hit,
    and text inside an HTML comment is never one.
    Line numbers index the file ON DISK: a surviving block is looked up
    in old_lines, since the rotated output's numbering (the Rotated
    paragraph alone shifts everything after it) sent an operator's
    `sed -n` to the wrong line for every hit of the first rotation.
    A block the rotation wrote has no source line and is cited as
    written.

    IDs are per-workstream, so in every file an ID with another
    workstream or another tag written right after it (`D2 in
    project/migration`, `D2 at ws/old`) is read there and is not a hit.
    In the rotated file that name must be whole (HOME_END_RE), and a
    home elsewhere in the sentence does not clear a match: it may belong
    to another ID, and skipping on it would hide a real citation. A home
    in another project (`D2 in proj-b's feature/x`) is not read, so in
    the rotated file it is a hit. In ANOTHER file a
    bare-ID match is a reference to this workstream only when its home
    says so: the home right after the ID, else the one home its sentence
    names. ACTIVE.md's home-less mentions belong to the workstream it
    points at. Every other home-less match is returned in
    `bare`, reported and never refusing: the first rotation of a
    workstream with low-numbered IDs was refused on some forty of other
    workstreams' own D1s and L2s, four of them real. A lead-phrase match
    that is exactly where a task line's own description begins is a
    sibling task opening with the same words, and is not a hit. A
    phrase match whose needle is in not_cited -- the operator has read
    the sentence as repeating the words without citing the block -- is
    returned in `dismissed` rather than as a hit; an ID match never is."""
    hits = []
    bare = []
    dismissed = []
    not_cited = {p.lower() for p in not_cited}
    wid = workstream_id(path)
    active_ws = None
    targets = [(os.path.relpath(path, root), new_lines, 'surviving text')]
    source_start = {}
    if old_lines is not None:
        for s, _k, _t, r in fold_blocks(old_lines):
            source_start.setdefault(tuple(r), s)
    for p, rel in find_workstreams(root):
        if os.path.abspath(p) == os.path.abspath(path):
            continue
        targets.append((rel, read_lines(p), 'live content'))
    active = os.path.join(root, '.state', 'ACTIVE.md')
    if os.path.isfile(active):
        alines = read_lines(active)
        for l in alines[:10]:
            if l.startswith('workstream:'):
                active_ws = l.split(':', 1)[1].strip().strip('"')
                break
        # The frontmatter is blanked, not dropped, so a hit's line number
        # is ACTIVE.md's own on disk.
        kept = {n for n, _t in strip_frontmatter(alines)}
        targets.append((os.path.relpath(active, root),
                        [t if n in kept else '' for n, t in enumerate(alines, start=1)], 'live content'))

    # The record's live blocks for the other files; the whole text for
    # the surviving file, which is live by construction.
    live_blocks_of = live_blocks

    needles = []
    for kind, ident, phrase, first in leaving:
        if ident:
            needles.append((kind, ident, re.compile(r'(?<![\w/-])' + re.escape(ident) + r'(?![\w-])'), first, True))
        if phrase and len(phrase.split()) >= 2:
            needles.append((kind, phrase, re.compile(re.escape(phrase).replace(r'\ ', r'\s+'), re.I), first, False))
    for rel, lines, scope in targets:
        whole = scope == 'surviving text'
        is_active = rel == os.path.relpath(active, root)
        # ACTIVE.md is live as a whole: its body opens with `## Now`, so
        # the per-section filter kept none of it and it was never read.
        for start, raw in live_blocks_of(lines, whole or is_active):
            if whole and source_start:
                start = source_start.get(tuple(raw), start)
            text, starts = join_block(raw, start)
            # An HTML comment is guidance, not a citation: the Learnings
            # template comment `<!-- - L1 (YYYY-MM-DD): ... -->` was read
            # as citing a leaving L1, re-pointed, and frozen mangled in
            # the tag. Blanked to the same length, so offsets hold.
            blanked = HTML_COMMENT_RE.sub(lambda c: ' ' * (c.end() - c.start()), blank_strikes(text))
            # Where a task line's own description begins: a lead phrase
            # matched exactly there is a sibling task opening with the same
            # words, not a citation of the leaving block.
            own = OWN_DESCRIPTION_RE.match(blanked)
            for kind, needle, rx, first, is_id in needles:
                for m in rx.finditer(blanked):
                    if whole and raw[0] == first:
                        continue  # the block's own definition is not a reference
                    if not is_id and own and m.start() == own.end():
                        continue  # another task whose description opens the same way
                    s, e = sentence_span(blanked, m.start())
                    sentence = blanked[s:e]
                    if tag in sentence or re.search(r'\b(?:rotation|archive) tag\b|\bat (?:its|the) tag\b', sentence):
                        continue
                    home = ID_HOME_RE.match(blanked, m.end()) if is_id else None
                    if home and home.group(1) != wid and (not whole or HOME_END_RE.match(blanked, home.end(1))):
                        continue  # another workstream's own ID, or one at another tag
                    if is_id and not whole and not home:
                        homes = sorted(set(CROSS_REF_WS_RE.findall(sentence)))
                        if homes:
                            if homes != [wid]:
                                continue
                        elif not (is_active and active_ws == wid):
                            bare.append({"file": rel, "line": line_at(starts, m.start()),
                                         "needle": needle, "sentence": sentence[:160]})
                            continue
                    hit = {"file": rel, "line": line_at(starts, m.start()), "block": start,
                           "scope": scope, "leaving": kind, "needle": needle,
                           "sentence": sentence[:160]}
                    (dismissed if (not is_id and needle.lower() in not_cited) else hits).append(hit)
    return hits, bare, dismissed


NOT_A_COUNT_RE = re.compile(
    r'\b[0-9]{4}-[0-9]{2}-[0-9]{2}\b'          # a date: 2026-09-04 read as a claim of 4
    r'|ws/[\w.-]+'                             # a rotation or archive tag, dated
    r'|\b(?:L|D|OQ-)[0-9]+\b'                  # an ID: (L67 to L70) is a span, not a count
    r'|#' + TASK_ID_FORM +                     # a task ID, `#W3-1` included
    r'|#' + GATE_ID_FORM                       # a gate, `#G-W3a` included
)
NOUN_WINDOW = 45  # characters either side of the number, a few words
# What may be READ as a count is a bare integer in the same CLAUSE as the
# counted noun, not merely near it: `Criterion 2 HOLDS: no Learning is
# orphaned.` was read as a Learnings count of 2 and refused the rotation,
# with nothing to amend. A number that LABELS something (`Criterion 2`,
# `Phase 3`) is an ordinal and is blanked before any count is read, and a
# clause ends at a semicolon, an em dash or ` -- `. A colon is not a
# break: `Learnings: 2 remain` is a count in the house style.
CLAUSE_BREAK_RE = re.compile(r'[;\u2014]| -- ')
ORDINAL_LABEL_RE = re.compile(
    r'\b(?:criteri(?:on|a)|item|step|phase|section|move|class|part|round|pass|'
    r'line|field|question|option|stage|tier|level|version|rule|case|gate|note|point)'
    r'\s+[0-9]+\b', re.I)


def stale_claims(old_lines, new_lines):
    """Numbers in surviving criteria, gate lines and critical-path
    sentences that equal a section's OLD count and not its NEW one, in a
    sentence naming that section WITHIN A FEW WORDS of the number.
    Dates, tags and IDs are blanked first: the first live rotation read
    `learnings 4 claimed, now 0` twice, once from the `-04` of a tag's
    date in a sentence counting criteria and once from the span `(L67
    to L70)`, and refused until --allow-stale-claims after both had
    been checked by hand. The noun must share the number's CLAUSE, and
    an ordinal label is never a count (CLAUSE_BREAK_RE, ORDINAL_LABEL_RE)."""
    old = section_counts(old_lines)
    new = section_counts(new_lines)
    claims = []
    seen = set()
    blocks = fold_blocks(new_lines)
    cur = None
    for s, k, t, r in blocks:
        if k == 'heading':
            if t.startswith('## '):
                cur = t
            continue
        live = ((cur == '## Deletion Criteria') or
                (cur == '## Backlog' and (GATE_LINE_RE.match(r[0]) or t.startswith('**Critical path'))))
        if not live:
            continue
        text, starts = join_block(r, s)
        for sent in split_sentences(text):
            scan = NOT_A_COUNT_RE.sub(lambda m: ' ' * len(m.group(0)), sent)
            scan = ORDINAL_LABEL_RE.sub(lambda m: ' ' * len(m.group(0)), scan)
            breaks = [m.start() for m in CLAUSE_BREAK_RE.finditer(scan)]
            for key, rx in COUNT_NOUNS.items():
                if not rx.search(scan):
                    continue
                for nm in re.finditer(r'\b([0-9]+)\b', scan):
                    v = int(nm.group(1))
                    lo = max([b + 1 for b in breaks if b < nm.start()] + [0])
                    hi = min([b for b in breaks if b >= nm.end()] + [len(scan)])
                    near = scan[max(lo, nm.start() - NOUN_WINDOW):min(hi, nm.end() + NOUN_WINDOW)]
                    if not rx.search(near):
                        continue
                    if v == old[key] and v != new[key] and v > 0 and (s, key, v) not in seen:
                        seen.add((s, key, v))  # "2 of 2" is one claim, not two
                        claims.append({"section": key, "claimed": v, "now": new[key],
                                       "line": s, "sentence": sent[:160]})
    return claims


def cmd_rotate(args):
    rest, o = parse_options(args, flags=('--write', '--allow-stale-claims'),
                            values=('--date', '--tag'), multi=('--keep', '--not-cited'))
    if len(rest) != 1:
        usage("rotate takes exactly one workstream.md")
    if not o['--tag']:
        usage("rotate needs --tag ws/<name>-<date>")
    path = os.path.abspath(rest[0])
    tag = o['--tag']
    date = o['--date'] or datetime.date.today().isoformat()
    text = load(path)
    old_lines = text.split('\n')
    wsdir = os.path.dirname(path)
    root = os.path.abspath(os.path.join(wsdir, '..', '..', '..', '..'))
    load_docs_homes(root)
    # Only a write needs the tag: a dry run computes the rotation from its
    # name alone, so a rotation can be weighed before the ref is made, and
    # the tag can then go on the commit the re-points land on.
    rc, out = git(['tag', '-l', tag], wsdir)
    tag_absent = rc != 0 or out.strip() != tag
    if tag_absent and o['--write']:
        sys.stderr.write("%s: tag %s does not exist; tag the current commit first\n" % (PROG, tag))
        return 1
    if tag_absent:
        print("TAG ABSENT %s: a dry run only; --write needs it, made on the commit the re-points land on" % tag)
    # A wrapped open line is non-conforming and refuses the write, but the
    # run still computes and reports the rotation, so a dry run prices it:
    # a refusal that printed only a count left the user to decide blind.
    wraps = open_item_wraps(old_lines, TOTAL_OPEN_RE)
    try:
        new_lines, leaving, report = rotate(path, old_lines, tag, date, o['--keep'])
    except Refusal as e:
        sys.stderr.write("%s: %s in %s\n" % (PROG, e, path))
        return 1
    leads = {p.lower() for _k, _i, p, _f in leaving if p}
    unknown = [p for p in o['--not-cited'] if p.lower() not in leads]
    if unknown:
        usage("--not-cited %s is no leaving block's lead phrase (the refusal lines quote each one)"
              % ", ".join(repr(p) for p in unknown))
    hits, bare, dismissed = sweep_removed(root, path, new_lines, leaving, tag, old_lines, o['--not-cited'])
    for d in dismissed:
        print("DISMISSED %s:%s (block %s, %s) phrase %r of a leaving %s, by --not-cited: %s" % (
            d["file"], d["line"], d["block"], d["scope"], d["needle"], d["leaving"], d["sentence"]))
    if bare:
        sys.stderr.write("%s: %d home-less mention(s) of a leaving ID in other files, not counted "
                         "(IDs are per-workstream; give a citation its home if it means this one)\n"
                         % (PROG, len(bare)))
        for b in bare:
            sys.stderr.write("  %s:%s bare %r: %s\n" % (b["file"], b["line"], b["needle"], b["sentence"]))
    claims = stale_claims(old_lines, new_lines)
    before, after = structure(old_lines), structure(new_lines)
    if before != after:
        sys.stderr.write("%s: structure not carried: %s -> %s; refusing\n" % (PROG, before, after))
        return 1
    new = '\n'.join(new_lines)
    report += " open=%d gates=%d standing=%d bytes %d->%d" % (
        after['open'], after['gates'], after['standing'], len(text.encode('utf-8')), len(new.encode('utf-8')))
    # The fingerprint is not identical by design here (headings and done
    # boxes leave), so the shared tail is not used. The report prints
    # whether or not a refusal below stops the write: it is the would-be
    # result, which a dry run exists to show.
    print(report)
    for c in claims:
        print("STALE CLAIM line %d: %s %d claimed, now %d: %s" % (
            c["line"], c["section"], c["claimed"], c["now"], c["sentence"]))
    refused = False
    if hits:
        sys.stderr.write("%s: %d reference(s) to a leaving block; refusing to write "
                         "(line numbers index the files on disk; block = the block's first line; "
                         "re-point a citing sentence as `#ID at %s (the gloss)`; where the ID is "
                         "another workstream's own, write that home right after it, `#ID in type/name (the gloss)`, "
                         "or name the record in words when it is in another project)\n"
                         % (PROG, len(hits), tag))
        for h in hits:
            sys.stderr.write("  %s:%s (block %s, %s) cites leaving %s %r: %s\n" % (
                h["file"], h["line"], h["block"], h["scope"], h["leaving"], h["needle"], h["sentence"]))
        refused = True
    if claims and not o['--allow-stale-claims']:
        sys.stderr.write("%s: %d claim(s) the rotation makes false; refusing without --allow-stale-claims\n" % (PROG, len(claims)))
        refused = True
    if wraps:
        sys.stderr.write("%s: %d continuation line(s) wrap an open item's line; the file is non-conforming, "
                         "refusing to write (join each onto its task line: reflow refuses a run holding a "
                         "checkbox line; an indented note opening with a date or a status word is not a wrap)\n"
                         % (PROG, len(wraps)))
        for no, l in wraps:
            sys.stderr.write("  line %d: %s\n" % (no, l.strip()[:160]))
        refused = True
    if refused:
        return 1
    if new == text:
        print("NO CHANGE")
    elif o['--write']:
        with open(path, 'w', encoding='utf-8') as f:
            f.write(new)
        print("WRITTEN")
    return 0


# --- archive: Move 3's relocation of completed phases ------------------------

PHASE_CODE_RE = re.compile(r'[A-Za-z0-9]+')
BLOCK_END_RE = re.compile(r'^#{1,3}\s')


def heading_blocks(lines, bounds):
    """[(start, end, heading, codes)] for every `### ` block inside
    bounds, the 0-based (start, end) of a `## ` section, coded or not
    (codes is [] for a heading declaring none). A block runs from its
    heading to the next heading of level 3 or above, or to the section's
    end, so a `### D3 (...)` past the next `## ` is never read."""
    start, end = bounds
    heads = [i for i in range(start + 1, end) if BLOCK_END_RE.match(lines[i])]
    out = []
    for n, h in enumerate(heads):
        if not lines[h].startswith('### '):
            continue
        m = PHASE_HEADING_RE.match(lines[h])
        stop = heads[n + 1] if n + 1 < len(heads) else end
        out.append((h, stop, lines[h], [c.strip() for c in m.group(2).split('/')] if m else []))
    return out


def phase_blocks(lines, bounds):
    """The heading_blocks whose heading declares a phase code."""
    return [b for b in heading_blocks(lines, bounds) if b[3]]


def heading_text(h):
    """A --headings value or a heading line, as the text after `### `."""
    return h[4:].strip() if h.startswith('### ') else h.strip()


def multiset(items):
    counts = {}
    for k in items:
        counts[k] = counts.get(k, 0) + 1
    return counts


def archive(lines, codes, headings=()):
    """(new_lines, report, entries, created): the blocks of the named
    phases and of the named headings moved from the Backlog to the end
    of ## Archive, in file order, each once."""
    backlog = section_bounds(lines, 'Backlog')
    if backlog is None:
        raise Refusal("no ## Backlog section")
    if sum(1 for l in lines if l == '## Archive') > 1:
        raise Refusal("more than one ## Archive section")
    arch = section_bounds(lines, 'Archive')
    live = phase_blocks(lines, backlog)
    done = phase_blocks(lines, arch) if arch else []
    moving = [b for b in live if any(c in codes for c in b[3])]
    unmoved = [c for c in codes if not any(c in b[3] for b in live)]
    archived = [c for c in unmoved if any(c in b[3] for b in done)]
    missing = [c for c in unmoved if c not in archived]
    if missing:
        raise Refusal("no phase heading under ## Backlog declares %s" % ", ".join(missing))
    live_all = heading_blocks(lines, backlog)
    done_all = heading_blocks(lines, arch) if arch else []
    archived_heads = []
    for want in headings:
        t = heading_text(want)
        hits = [b for b in live_all if heading_text(b[2]) == t]
        if len(hits) > 1:
            raise Refusal("\"%s\" matches %d headings under ## Backlog; name one heading exactly\n%s" % (
                t, len(hits), "\n".join("  line %d: %s" % (b[0] + 1, b[2][:160]) for b in hits)))
        if hits:
            if hits[0] not in moving:
                moving.append(hits[0])
            continue
        prior = [b for b in done_all if heading_text(b[2]) == t]
        if not prior:
            raise Refusal("no ### heading under ## Backlog reads \"%s\"" % t)
        archived_heads.append(prior[0])
    moving.sort(key=lambda b: b[0])
    open_lines = [(i, lines[i]) for s, e, _h, _c in moving for i in range(s, e)
                  if DELETION_OPEN_RE.match(lines[i])]
    if open_lines:
        raise Refusal("%d open line(s) in a phase to archive, and a partly-archived phase hides work\n%s" % (
            len(open_lines), "\n".join("  line %d: %s" % (i + 1, t[:160]) for i, t in open_lines)))
    entries = []
    unparsable = 0
    for s, e, h, _c in moving:
        boxes = sum(1 for i in range(s, e) if CHECKBOX_RE.match(lines[i]))
        last = e
        while last > s + 1 and not lines[last - 1].strip():
            last -= 1
        entries.append("MOVE line %d-%d (%d checkbox line(s)): %s" % (s + 1, last, boxes, h))
        for i in range(s, e):
            m = None if CHECKBOX_ID_RE.match(lines[i]) else CHECKBOX_HASH_RE.match(lines[i])
            if m:
                unparsable += 1
                entries.append("UNPARSABLE %s line %d: leaves the Backlog, where it stops being flagged" % (
                    m.group(1), i + 1))
    for c in archived:
        b = next(b for b in done if c in b[3])
        entries.append("ALREADY ARCHIVED %s line %d: %s" % (c, b[0] + 1, b[2]))
    for b in archived_heads:
        entries.append("ALREADY ARCHIVED heading line %d: %s" % (b[0] + 1, b[2]))
    archived = archived + archived_heads
    if not moving:
        return lines, "archive: 0 phase block(s) to move, %d already archived" % len(archived), entries, False
    taken = set()
    payload = []
    for s, e, _h, _c in moving:
        taken.update(range(s, e))
        chunk = lines[s:e]
        while chunk and chunk[-1].strip() == '':
            chunk.pop()
        payload += [''] + chunk
    rest = [l for i, l in enumerate(lines) if i not in taken]
    arch = section_bounds(rest, 'Archive')
    created = arch is None
    if created:
        k = len(rest)
        while k > 0 and rest[k - 1].strip() == '':
            k -= 1
        new = rest[:k] + ['', '## Archive'] + payload + rest[k:]
    else:
        k = arch[1]
        while k > arch[0] + 1 and rest[k - 1].strip() == '':
            k -= 1
        tail = rest[k:]
        new = rest[:k] + payload + ([''] if tail and tail[0].strip() else []) + tail
    report = "archive: %d phase block(s) to ## Archive (%s), %d already archived, %d unparsable ID(s)" % (
        len(moving), 'created' if created else 'appended', len(archived), unparsable)
    return new, report, entries, created


def cmd_archive(args):
    rest, o = parse_options(args, flags=('--write',), values=('--phases',), multi=('--headings',))
    if len(rest) != 1:
        usage("archive takes exactly one workstream.md")
    if not o['--phases'] and not o['--headings']:
        usage("archive needs --phases CODE[,CODE...] or --headings <heading>")
    headings = []
    for h in o['--headings']:
        if not heading_text(h):
            usage("--headings needs a heading's text")
        if heading_text(h) not in headings:
            headings.append(heading_text(h))
    codes = []
    for c in o['--phases'].split(',') if o['--phases'] else []:
        c = c.strip()
        if not PHASE_CODE_RE.fullmatch(c):
            usage("--phases %r is not a comma-separated list of phase codes" % o['--phases'])
        if c not in codes:
            codes.append(c)
    path = rest[0]
    text = load(path)
    old_lines = text.split('\n')
    try:
        new_lines, report, entries, created = archive(old_lines, codes, headings)
    except Refusal as e:
        head, _sep, lines = str(e).partition('\n')
        sys.stderr.write("%s: %s in %s\n" % (PROG, head, path))
        if lines:
            sys.stderr.write(lines + "\n")
        return 1
    # A move reorders the checkboxes, so the MULTISET form is asserted
    # rather than the sequence `fingerprint` reads. The new heading is the
    # one line a move adds and is taken out before comparing.
    after = list(new_lines)
    if created:
        after.remove('## Archive')
    for name, pick in (
            ('heading', lambda ls: [l for l in ls if ANY_HEADING_RE.match(l)]),
            ('checkbox ID-and-state', lambda ls: [(m.group(1).lower(), m.group(2))
                                                  for l in ls for m in [CHECKBOX_ID_RE.match(l)] if m]),
            ('non-blank line', lambda ls: [l for l in ls if l.strip()])):
        if multiset(pick(old_lines)) != multiset(pick(after)):
            sys.stderr.write("%s: %s multiset changed; refusing to write\n" % (PROG, name))
            return 1
    new = '\n'.join(new_lines)
    print("%s; bytes %d->%d" % (report, len(text.encode('utf-8')), len(new.encode('utf-8'))))
    for l in entries:
        print(l)
    if new == text:
        print("NO CHANGE")
    elif o['--write']:
        with open(path, 'w', encoding='utf-8') as f:
            f.write(new)
        print("WRITTEN")
    return 0


# --- reflow: one paragraph of wrapped state prose --------------------------

REFLOW_WIDTH = 70
REFLOW_ITEM_RE = re.compile(r'^(\s*)([-*+] |[0-9]+\. )')
# What a rewrap may not OPEN a continuation on. `1) ` is an item to a
# Markdown renderer and not to the kit's readers, so it is refused here and
# left out of the item pattern: all nine lines opening on one in 186 real
# state files (2026-12-24) were a wrapped `(step 1)`, none a list.
REFLOW_BREAK_RE = re.compile(r'^(?:[-*+]|[0-9]+[.)]) ')
REFLOW_BOX_RE = re.compile(r'^ *- \[[ xX]\]')
REFLOW_HEAD_RE = re.compile(r'^#{1,6} ')
REFLOW_FENCE_RE = re.compile(r'^\s*(?:```|~~~)')
REFLOW_COUNTS = (
    ('tasks', re.compile(r'^ *- \[[ xX]\] #')),
    ('learnings', re.compile(r'^ *- (?:~~)?L[0-9]+\b')),
    ('headings', REFLOW_HEAD_RE),
    ('sections', re.compile(r'^## ')),
    ('items', REFLOW_ITEM_RE),
)


def reflow_runs(lines):
    """[(start, end, fenced)] of every run of non-blank, non-heading
    lines after the frontmatter, end exclusive; fenced when the run
    opens inside a fence or holds a fence line."""
    out = []
    i = 0
    n = len(lines)
    if n and lines[0].strip() == '---':
        i = 1
        while i < n and lines[i].strip() != '---':
            i += 1
        i += 1
    fence = False
    start = None
    opened_in_fence = False
    holds_fence = False
    for k in range(i, n + 1):
        l = lines[k] if k < n else ''
        boundary = k == n or not l.strip() or REFLOW_HEAD_RE.match(l)
        if boundary and not (fence and k < n):
            if start is not None:
                out.append((start, k, opened_in_fence or holds_fence))
                start = None
            continue
        if start is None:
            start, opened_in_fence, holds_fence = k, fence, False
        if REFLOW_FENCE_RE.match(l):
            fence = not fence
            holds_fence = True
    return out


def reflow_groups(block):
    """The run's lines by the unit that wraps alone: each list item with
    its continuations, and any lines before the first item."""
    groups = []
    for l in block:
        if REFLOW_ITEM_RE.match(l) or not groups:
            groups.append([l])
        else:
            groups[-1].append(l)
    return groups


def reflow_spans(runs, lines):
    """[(start, end, run)] of every such unit in the runs, end exclusive."""
    out = []
    for r in runs:
        at = r[0]
        for g in reflow_groups(lines[r[0]:r[1]]):
            out.append((at, at + len(g), r))
            at += len(g)
    return out


def reflow_wrap(block):
    """The run rewrapped: each list item alone with a hanging indent,
    other lines joined under the indent of the first."""
    out = []
    for g in reflow_groups(block):
        m = REFLOW_ITEM_RE.match(g[0])
        if m:
            indent, marker = m.group(1), m.group(2)
            body = g[0][len(indent) + len(marker):]
            cont = indent + ' ' * len(marker)
            first = indent + marker
        else:
            cont = first = re.match(r'^(\s*)', g[0]).group(1)
            body = g[0][len(first):]
        text = ' '.join([body.strip()] + [x.strip() for x in g[1:]])
        # wrap() joins a non-blank first indent to the first word with a
        # space of its own, so the marker goes in without its trailing one.
        wrapped = wrap(text, REFLOW_WIDTH, indent=cont, first_indent=first.rstrip() if first.strip() else first) or [g[0]]
        # A first word longer than the line left the marker alone on its
        # own, which a second reflow reads as an empty item: they share it.
        if first.strip() and len(wrapped) > 1 and wrapped[0].strip() == first.strip():
            wrapped[:2] = [first + wrapped[1][len(cont):]]
        # A continuation opening on a list marker reads as a new item: move
        # the break back a word, or, where the line above is one word, let
        # it run past the width and take the marker.
        i = 0
        while i + 1 < len(wrapped):
            i += 1
            up = False  # once a marker goes up, so does the next: two in a row swapped places
            for _ in range(40):
                head = wrapped[i][len(cont):].split(' ', 1)[0]
                if not REFLOW_BREAK_RE.match(head + ' '):
                    break
                prev = wrapped[i - 1].rstrip()
                last = wrap_words(prev)[-1]
                kept = prev[:-len(last)].rstrip()
                if up or not prev.endswith(last) or kept.strip() in ('', first.strip()):
                    up = True
                    wrapped[i - 1] = prev + ' ' + head
                    rest = wrapped[i][len(cont) + len(head):].lstrip()
                    wrapped[i:i + 1] = [cont + rest] if rest else []
                    if not rest:
                        i -= 1
                        break
                    continue
                wrapped[i - 1] = kept
                wrapped[i] = cont + last + ' ' + wrapped[i][len(cont):]
        out.extend(wrapped)
    return out


def reflow_counts(lines):
    return {name: sum(1 for l in lines if rx.match(l)) for name, rx in REFLOW_COUNTS}


def section_of(lines, k):
    for i in range(k, -1, -1):
        if lines[i].startswith('## '):
            return lines[i][3:].strip()
    return None


def cmd_reflow(args):
    rest, o = parse_options(args, flags=('--write',), values=('--line', '--at'))
    if len(rest) != 1:
        usage("reflow takes exactly one state file")
    if (o['--line'] is None) == (o['--at'] is None):
        usage("reflow needs exactly one of --line <n> and --at <phrase>")
    path = os.path.abspath(rest[0])
    text = load(path)
    lines = text.split('\n')
    spans = reflow_spans(reflow_runs(lines), lines)
    if o['--line'] is not None:
        if not re.fullmatch(r'[0-9]+', o['--line']):
            usage("--line %r is not a line number" % o['--line'])
        k = int(o['--line']) - 1
        hit = [g for g in spans if g[0] <= k < g[1]]
        if not hit:
            sys.stderr.write("%s: line %s is blank, a heading, the frontmatter or past the end; no paragraph to reflow\n"
                             % (PROG, o['--line']))
            return 1
    else:
        needle = ' '.join(o['--at'].split())

        def holds(s, e):
            return needle in ' '.join(' '.join(lines[s:e]).split())
        hit = [g for g in spans if holds(g[0], g[1])]
        if len(hit) != 1:
            across = [] if hit else sorted({r[:2] for _s, _e, r in spans if holds(r[0], r[1])})
            sys.stderr.write("%s: --at %r is held by %d paragraph(s) or list item(s)%s%s; name one with --line\n" % (
                PROG, o['--at'], len(hit),
                (": lines " + ", ".join("%d-%d" % (s + 1, e) for s, e, _r in hit)) if hit else "",
                (", and runs across two list items in lines " + ", ".join("%d-%d" % (s + 1, e) for s, e in across)) if across else ""))
            return 1
    s, e, (run_start, run_end, fenced) = hit[0]
    block = lines[s:e]
    run = lines[run_start:run_end]
    where = "lines %d-%d" % (s + 1, e)
    why = None
    if fenced:
        why = "it is or holds a fenced block"
    elif any(REFLOW_BOX_RE.match(l) for l in run):
        why = "it holds a checkbox line, which stays one line"
    elif any(l.lstrip().startswith('|') for l in run):
        why = "it holds a table row"
    elif section_of(lines, s) in ('Backlog', 'Deletion Criteria') and run[0][:1].isspace():
        why = "an indented note under ## %s stays one line" % section_of(lines, s)
    if why:
        sys.stderr.write("%s: refusing to reflow %s: %s\n" % (PROG, where, why))
        return 1
    new_block = reflow_wrap(block)
    new_lines = lines[:s] + new_block + lines[e:]
    checks = []
    if reflow_counts(lines) != reflow_counts(new_lines):
        checks.append("counts changed: %s -> %s" % (reflow_counts(lines), reflow_counts(new_lines)))
    if ' '.join(' '.join(block).split()) != ' '.join(' '.join(new_block).split()):
        checks.append("the paragraph's text changed")
    joined = ' '.join(l.strip() for l in block)
    if [m.group() for m in SPAN_RE.finditer(joined)] != [m.group() for m in SPAN_RE.finditer(' '.join(l.strip() for l in new_block))] \
            and wrap_words(joined) != joined.split():
        checks.append("a code span's text changed")
    if reflow_wrap(new_block) != new_block:
        checks.append("a second reflow changes the result")
    if checks:
        sys.stderr.write("%s: refusing to reflow %s: %s\n" % (PROG, where, "; ".join(checks)))
        return 1
    c = reflow_counts(new_lines)
    print("reflow: %s, %d line(s) -> %d; %s held; a second run changes nothing" % (
        where, len(block), len(new_block), " ".join("%s=%d" % kv for kv in c.items())))
    new = '\n'.join(new_lines)
    if new == text:
        print("NO CHANGE")
        return 0
    if o['--write']:
        with open(path, 'w', encoding='utf-8') as f:
            f.write(new)
        print("WRITTEN")
    else:
        for l in new_block:
            print("| " + l)
    return 0


# --- dispatch ---------------------------------------------------------------

COMMANDS = {
    'elide': cmd_elide,
    'rotate': cmd_rotate,
    'archive': cmd_archive,
    'reflow': cmd_reflow,
}
# Sub-commands this script once had. Each wrote a new entry from sentences
# it selected, and every reading of the results found entries that said
# something the original did not. The old name stops, exit 2, and names
# the move to use, since a project's own notes may still call it.
RETIRED = {
    'records': "use `elide <workstream.md>`, which replaces a completion note with a pointer to "
               "the commit holding it, or `rotate`, which moves finished records whole to a tag",
    'decisions': "use `rotate <workstream.md> --tag ws/<name>-<date>`, which moves a Decision nothing "
                 "live cites whole to a tag",
    'learnings': "use `rotate <workstream.md> --tag ws/<name>-<date>`, which moves a finished Learning "
                 "whole to a tag",
}


def main():
    argv = sys.argv[1:]
    if argv and argv[0] in ('-h', '--help'):
        sys.stdout.write(__doc__)
        sys.exit(0)
    if argv and argv[0] in RETIRED:
        sys.stderr.write("%s: `%s` is retired, nothing written: %s\n" % (PROG, argv[0], RETIRED[argv[0]]))
        sys.exit(2)
    if not argv or argv[0] not in COMMANDS:
        usage("sub-command required: %s" % ", ".join(COMMANDS))
    sys.exit(COMMANDS[argv[0]](argv[1:]))


if __name__ == '__main__':
    main()
