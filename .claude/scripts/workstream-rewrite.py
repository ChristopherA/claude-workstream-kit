#!/usr/bin/env python3
"""workstream-rewrite.py -- the kit's rewrites, one sub-command each.

Every sub-command changes one workstream.md to a form the rule already
prescribes. All dry-run by default and write only under --write; each
carries a dated marker or a fixed point so a second run is a no-op;
each asserts the structure fingerprint (heading multiset, checkbox ID
and state sequence) identical before writing and exits 1 otherwise;
each leaves the full text in git at the commit before the run. The
fingerprint cannot see prose lost INSIDE a block, and it passed a run
that cut nineteen records' descriptions; `records` and `learnings`
therefore check each condensed entry for what it must keep and refuse
otherwise, and `workstream-record.py fires` run AFTER a rewrite is what
surfaces a severed sentence either check missed. None
infers a judgment the caller names: which Decisions shipped is
--decisions, which blocks a rotation keeps is --keep. The measures
live in workstream-record.py. Standard library only.

Usage:
  workstream-rewrite.py records   <workstream.md> [--write] [--date YYYY-MM-DD] [--keep <#ID>]...
  workstream-rewrite.py decisions <workstream.md> --decisions D1,D4-D9 --release <tag> [--release-repo <path>]
                                  [--write] [--date YYYY-MM-DD] [--keep D<n>]...
  workstream-rewrite.py learnings <workstream.md> [--write] [--date YYYY-MM-DD] [--keep L<n>]...
  workstream-rewrite.py elide     <workstream.md> [--write] [--date YYYY-MM-DD] [--keep <#ID>]...
  workstream-rewrite.py rotate    <workstream.md> --tag ws/<name>-<date> [--write]
                                  [--date YYYY-MM-DD] [--keep <phrase>]... [--not-cited <phrase>]...
                                  [--allow-stale-claims]
  workstream-rewrite.py archive   <workstream.md> [--phases CODE[,CODE...]]
                                  [--headings <heading>]... [--write]
  workstream-rewrite.py reflow    <state-file.md> (--line <n> | --at <phrase>) [--write]

`records`: every `- [x]` record in the live Backlog, and under
## Archive when that section exists, whose BLOCK -- the task line, its
continuations, and its own indented note paragraphs after a blank
line -- runs past 400 bytes has its completion NOTE condensed to the
rule's form, read from the note alone: the last dated status word,
in any case where it opens a clause, with the date in its own
sentence (with no status word, the date opening its LAST dated
sentence) and the pointer a closing verb carries (`SUPERSEDED
2026-01-12 by #X (...)`, `MOVED ... to <home> as #Y`); its Decision
citations; the commits that lead its evidence; the clauses it must
keep verbatim; a dated marker. The description is never cut: a note
below the task line, or a leading `*(<note>)*`, is replaced in place
with the description lines byte-identical; a one-line record with no
delimiter keeps its description's first sentence whole; a note below
the description, in parts or in `*( )*`, condenses whole or not at all.
A Decision is cited only as its own token (not `pre-D26`, not
`D4/D8/D9`), only when this file defines it, and never when a run of
IDs carries another workstream's home -- a path, a tag, or another
workstream's name, after the run (`D2 and D4 in feature/x`) or before
it (`beta's D4`); the ones it does not cite are named on the entry's
report line. A record that LIVE content cites -- an open task, gate
line, the critical path, an open criterion or an unresolved Open
Question in this file, or another workstream file's live content
homed here -- is left whole whatever the citation's wording, and
reported `SKIPPED <ID>: cited by live content at <file>:<line>`. This
file's closed content (ticked criteria, Decisions, records), an Open
Question resolved in place (`RESOLVED <date> via #ID`) and ACTIVE.md
hold a record only when they cite it FOR ITS NOTE (`see #ID
completion note`, a note word near the ID), reported `cited as its
note by`; a hold that only a record this run condenses gave is
released, the record condensed in the same run and reported
`RELEASED <ID>`, so a second run is a no-op. `--keep <#ID>` leaves any record whole
(`KEPT`). A note already at the completion-note form -- one sentence,
opening with its status word or date, naming its commit and a
backticked command or a count -- is left whole and reported SKIPPED,
as is one whose kept clause opens an item of an enumerated list
(`(1)`, `(a)`, `2.`), whose lead-in and siblings would drop,
and with no commit leading a note, every lead clause carrying a
command or a count is kept, as an issue's is. A kept clause ending at
`: ` whose sentence goes on to a count or a backticked command runs to
the sentence's end, the colon leading in to what a measurement found;
a record that leaves no shorter is left whole and reported SKIPPED.
A record dated before
its colon (`- [x] #ID (2026-01-02): ...`, any parenthetical) keeps the
parenthetical verbatim, its date dating a note that names none; any
other line the record script reads as done is reported `SKIPPED <ID>:
unrecognised record form`. A multi-line record in no recognised shape is left as it is
and reported `SKIPPED <ID>: <reason>`, never guessed at. Note
paragraphs an earlier run left under a condensed record are counted
as orphaned_note_lines and left in place.

`decisions`: each named Decision condenses to its heading, its first
paragraph and a line naming the release; the section is restored to
numeric order in its OWN direction -- newest-first where most adjacent
headings already run that way, ascending otherwise -- and a run that
condenses nothing reorders nothing. A Decision already one paragraph
long is byte-identical after, and reported `SKIPPED D<n>: one paragraph
...`, as one already condensed is, so the report accounts for every
Decision named. --release must be a tag or a commit the repository holding the
file resolves, refused otherwise; the line reads `Shipped in` for a
tag and `Landed at` for a commit, since a project workstream's
Decisions land in commits rather than releases. A workstream that
stewards ANOTHER repository -- its Decisions ship in that repository's
releases -- passes `--release-repo <path>`: the tag or commit is
resolved there instead, and the line names the repository, `Shipped
in <tag> in <name>`, the name read from its origin URL or else its
top-level directory, since a bare tag is ambiguous once two
repositories are in play. A named Decision that
live content cites -- the same reading `records` gives a record -- is
left whole and reported `SKIPPED D<n>: cited by live content at
<file>:<line>`; `--keep D<n>` leaves any named Decision whole.

`learnings`: every Learning the record scores terminal (a disposition
marker at sentence start with a date in its sentence, or struck
through whole) condenses to its statement -- the first sentence, with
a leading provenance sentence kept beside it -- every sentence naming
its integration target, and the sentence of EVERY disposition marker
it carries, terminal or deferred, each in its place, re-wrapped; a sentence never ends inside a code span or
before a lower-case word; a deferred or undispositioned
entry is byte-identical after, and so is a terminal one already that
short or one with an EXTENDED written after its last terminal marker.
An entry is read whole, its indented follow-on paragraphs included;
one whose dropped follow-on paragraph names another Learning's number
(`L18 is skipped in this file`) may be a note about the section and is
left whole and reported SKIPPED, and every follow-on paragraph a
condensation drops has its opening quoted on the entry's report line.
A terminal entry is also left whole, and reported `SKIPPED L<n>`, when
a kept sentence after a dropped one opens on neither a disposition
marker nor an integration target, or points back (`that task`,
`that sentence`, `there`, `it` as its subject, a count such as `all three`) at one the
condensation drops, when no kept sentence names a file or commit and
a dropped one does (the only record of where the finding lives), or
when some text cites it for its note; `--keep L<n>` leaves any entry
whole.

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
`SUPERSEDED`, `MOVED`, `the premise did not hold` and their kin), which
would otherwise read as plainly done; or an earlier condenser wrote the
note, so HEAD holds only a summary of it. `KEPT`, `--keep <#ID>` names
it. `SKIPPED`, where the note starts or ends is in doubt: no line opens
one, a flush-left line sits in it, an open checkbox directly follows
it, the description would end mid-sentence, or the cut would divide a
code or emphasis span. A record held only by a note this run elides is
`RELEASED` and elided in the same run, so a second run is a no-op. The
holds are read afresh each run: what one run holds, a later one elides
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
in another file a bare-ID match is a hit only when its home is this
workstream, and the home-less ones are listed without refusing; a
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
the one line, then reflow its paragraph. The paragraph is the run of
lines holding --line <n> (1-based), or the one run whose text holds
--at <phrase> with whitespace ignored (a phrase that straddles a
break; refused unless exactly one run holds it), bounded by blank
lines and headings. Each list item in it wraps alone with a hanging
indent, an indented paragraph keeps its indent, and a break that
would open a continuation on `-`, `*`, `+` or `1.` moves back a word.
Refused, nothing written: a run holding a checkbox line, a fence or a
table row; a run inside a fence or the frontmatter; and an indented
note under ## Backlog or ## Deletion Criteria, which stay one line
each. Asserted before writing: every line outside the run
byte-identical; the task, Learning, heading, section and list-item
counts identical; the run's text identical with whitespace collapsed;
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
or NO CHANGE (a dry run with changes prints the report alone). The
report is one shape for records, decisions and learnings: a summary
line, then one line per condensed entry -- `<ID> <bytes before>-><bytes
after>: <the condensed line's first 160 characters>`, with what the
note named and did not keep in brackets after it -- so a dry run
shows what a write would leave. A condensed record lists as `commits`
only the hex words its note names (7 to 40 characters, at least one a
letter) that resolve as commits in the repository holding the file,
each once, as first written: those in its lead clause, and one named
later only when a verb of making stands directly before it (landed,
built, shipped, fixed, committed, merged, released or pushed, an `at`,
`in` or `as` allowed between; the noun `commit` is not one). Any other
commit, and any hex word that does not resolve -- a gist ID, a
digest, a commit in another repository -- keeps the clause it sits in
and is named in the report, and with no commit leading, an issue, PR
or URL in the lead keeps its clause too. The script never
derives a hash; outside a repository the words are listed unchecked
and the report says so.
"""

import datetime
import os
import re
import subprocess
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from workstream_state import (  # noqa: E402
    ANY_HEADING_RE, CHECKBOX_ID_RE, CHECKBOX_HASH_RE, CHECKBOX_RE, LIST_ITEM_RE, ADDENDUM_RE, DECISION_HEADING_RE, DELETION_OPEN_RE, DONE_LINE_RE,
    DEFERRED_RE, TERMINAL_MARKERS, DEFERRED_MARKERS, ADDENDUM_MARKERS,
    GATE_LINE_RE, LEARNING_RE, PHASE_HEADING_RE, TERMINAL_RE, TOTAL_OPEN_RE, STRIKE_RE,
    blank_strikes, disposition, extract_section, find_workstreams, fingerprint, fold_blocks,
    git, join_block, line_at, marker_counts, read_lines, section_bounds, sentence_span,
    split_sentences, strip_frontmatter, wrap, TASK_ID_FORM, GATE_ID_FORM,
    CROSS_REF_WS_RE, workstream_id, open_question, RESOLVED_MARK_RE,
    learning_tail, with_learning_tails, open_item_wraps, attach_item_notes,
    WS_TYPES, HomeRE, is_home, load_docs_homes, HTML_COMMENT_RE,
)

PROG = 'workstream-rewrite.py'
# An earlier run's marker, whatever its date -- a DATE, and outside a code
# span: a record whose description quoted the marker form with a
# placeholder (`Condensed <date> at extract`) was read as condensed and
# passed over with no report line.
GUARD_RE = re.compile(r"Condensed 20[0-9]{2}-[0-9]{2}-[0-9]{2} at extract")


def already_condensed(text):
    """Whether text carries an earlier run's marker outside code spans."""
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


# --- records and decisions: the two shipped moves ------------------------

# A completed record: the ID, then an optional parenthetical before the
# colon -- `#XX-3 (2026-01-02):`, `#G-XX (CLEARED 2026-01-02):` -- which
# is carried verbatim as part of the separator and never condensed. Any
# other line the record script reads as done (DONE_LINE_RE) is reported
# SKIPPED as an unrecognised form rather than passed over in silence.
DONE_RE = re.compile(r"^( *- \[x\] )(#" + TASK_ID_FORM + "|#" + GATE_ID_FORM + r")((?: \([^()]*\))?: ?)(.*)$")
DATE_RE = re.compile(r"\b(20[0-9]{2}-[0-9]{2}-[0-9]{2})\b")
SHA_RE = re.compile(r"\b(?=[0-9]*[a-f])[0-9a-f]{7,40}\b")  # a hash the note names verbatim, any repo; never a bare number
STATUS_WORDS = ('DONE', 'DECIDED', 'RETIRED', 'SUPERSEDED', 'CLOSED', 'SHIPPED', 'ABSORBED',
                'RESOLVED', 'APPROVED', 'UNBLOCKED', 'MERGED', 'MOVED')
STATUS_RE = re.compile(r"\b(" + "|".join(STATUS_WORDS) + r")\b")
# Closing words counted only where they OPEN a clause, never as an
# upper-case word anywhere. A note opening with one missing from both
# lists was written back as DONE, dated from another sentence:
# `DECLINED 2026-01-12 by D<n>` became `DONE 2026-01-13`, a record closed
# unbuilt read as built. These four are the ones the consumers' notes
# were found to open with; read anywhere, they also matched prose
# (`every row would have read DROPPED`) and displaced a dated status.
CLAUSE_WORDS = STATUS_WORDS + ('DECLINED', 'DROPPED', 'FORWARDED', 'ROUTED')
# The same words in any case where they OPEN a clause -- `closed
# 2026-01-12, superseded by #BD-12` -- which an upper-case-only match
# missed, writing DONE over a record closed unbuilt. Counted only when
# the word is used as a status: directly before a date, a pointer's
# preposition or another status word -- `closed issue 10` is an act,
# not a closing -- and, like any mark, only when its sentence carries a
# date, so a description's passing `done` never displaces a dated one.
CLAUSE_STATUS_RE = re.compile(
    r"(?:^|(?<=\*\()|(?<=\()|(?<=[.;:,]\s)|(?<=\s--\s))(" + "|".join(CLAUSE_WORDS) + r")\b", re.I)
CLAUSE_STATUS_FOLLOW_RE = re.compile(
    r"(?::?\s+(?:on\s+)?20[0-9]{2}-[0-9]{2}-[0-9]{2}\b|\s+(?:by|to|into|as)\s|,\s+(?:"
    + "|".join(CLAUSE_WORDS) + r")\b)", re.I)
# The pointer a closing verb carries -- `superseded by #BD-12 (the
# replacement)`, `moved 2026-01-13 to feature/x as #XY-1`, `forwarded
# 2026-01-14 by D<n> as evidence to #XX-2` -- which is the whole content
# of a record closed that way and was dropped.
POINTER_RE = re.compile(
    r"\b(superseded|absorbed|merged|moved|forwarded|routed)(?:\s+(?:on\s+)?20[0-9]{2}-[0-9]{2}-[0-9]{2}\b)?"
    r"\s+(?:by|to|into|as|in)\s+", re.I)
POINTER_MAX = 240  # characters; a pointer clause with no end in that span is not guessed at
# A parenthesis directly after an ID is that ID's gloss -- `#XY-13 (moved
# to maintain/x as #XZ-6)` -- and a status word opening it describes the
# other ID, never this record: a DONE note took a sibling task's move as
# its own and condensed to `MOVED`.
GLOSS_BEFORE_RE = re.compile(r"(?:#[A-Z][A-Z0-9]*-[0-9]+[a-z]?|\b(?:D|L|OQ-)[0-9]+)`?\s*\($")
# An upper-case run around a status word -- `FULLY DECIDED AND SPENT
# 2026-08-28`, `**DONE IN FACT, verified 2026-08-05**` -- read as one
# shouted status: back to its first word, on to its last.
RUN_BACK_RE = re.compile(r"(?:\b(?:AND|[A-Z]{2,})(?:\s+|-))*$")
RUN_FWD_RE = re.compile(r"(?:(?:\s+|-)(?:AND|[A-Z]{2,})\b)*")
RUN_OPENS_RE = re.compile(r"(?:^|\*\(|\(|\*\*|[.;:,]\s|\s--\s|\s\u2014\s)$")
RUN_DATE_RE = re.compile(r"[,:]?\s+(?:\(?[a-z]+\s+)?20[0-9]{2}-[0-9]{2}-[0-9]{2}\b")


def follows_status(body, end, depth=0):
    """Whether what follows a status word at end is a status form: a
    date, a pointer's preposition, or another status word that is itself
    so followed. A run that never reaches one is a list naming the words
    -- `DECLINED, DROPPED, FORWARDED and ROUTED, the four` -- and every
    member of it once read as the record's status."""
    m = CLAUSE_STATUS_FOLLOW_RE.match(body, end)
    if not m:
        return False
    if m.group(0).startswith(',') and depth < 6:
        return follows_status(body, m.end(), depth + 1)
    return True


def shouted_status(body, start, end):
    """Whether the upper-case run holding the word at start..end opens a
    clause and ends in a date or a closing `**`."""
    back = RUN_BACK_RE.search(body[:start]).group(0)
    if not RUN_OPENS_RE.search(body[:start - len(back)]):
        return False
    stop = RUN_FWD_RE.match(body, end).end()
    return bool(RUN_DATE_RE.match(body, stop) or re.match(r"[.:]?[*][*]", body[stop:]))


# A code span in a note quotes text -- output a run printed, a path, a
# command -- and states nothing: a status word or a date inside one is
# never the record's. A DONE note quoting what two builds printed,
# `MOVED 2026-12-01` and `DONE 2026-12-01`, was dated from the quote,
# and with the quotes in the other order condensed to MOVED. A commit
# hash in a span is still read, since notes backtick their own commits
# (`commit \`c4be377\``), as is a Decision span holding the ID alone.
NOTE_SPAN_RE = re.compile(r"`[^`]*`")


def code_spans(text):
    """[(start, end)] of the code spans in text, backticks included."""
    return [m.span() for m in NOTE_SPAN_RE.finditer(text)]


def in_span(spans, at):
    """Whether offset at falls inside one of spans."""
    return any(s <= at < e for s, e in spans)


def unquoted_dates(text, start=0, end=None):
    """The DATE_RE matches in text[start:end] outside every code span."""
    spans = code_spans(text)
    end = len(text) if end is None else end
    return [m for m in DATE_RE.finditer(text, start, end) if not in_span(spans, m.start())]


def status_marks(body):
    """(start, end, WORD, upper) for every status word in body USED as a
    status: one that opens a clause, upper case or followed by a status
    form; one anywhere followed by a status form; or an upper-case run
    that opens a clause and ends in a date or `**`. Never a word in
    prose, which an upper-case match anywhere once read -- `carry their
    destination as SUPERSEDED and MOVED do` condensed a DONE note to
    `MOVED`, `GitHub shows PR #21 MERGED` one to `MERGED` -- nor a word
    opening an ID's gloss, nor one inside a code span (NOTE_SPAN_RE),
    skipped by its offset so the text around it reads as written."""
    seen = {}
    spans = code_spans(body)
    for m in CLAUSE_STATUS_RE.finditer(body):
        word = m.group(1)
        upper = word in STATUS_WORDS
        if in_span(spans, m.start(1)) or GLOSS_BEFORE_RE.search(body[:m.start(1)]):
            continue
        if upper or follows_status(body, m.end(1)):
            seen[m.start(1)] = (m.start(1), m.end(1), word.upper(), upper)
    for m in STATUS_RE.finditer(body):
        if m.start(1) in seen or in_span(spans, m.start(1)) or GLOSS_BEFORE_RE.search(body[:m.start(1)]):
            continue
        if follows_status(body, m.end(1)) or shouted_status(body, m.start(1), m.end(1)):
            seen[m.start(1)] = (m.start(1), m.end(1), m.group(1), True)
    return [seen[k] for k in sorted(seen)]


def clause_end(text, start, limit=POINTER_MAX):
    """The offset where the clause running from start ends: a `;` or
    `,`, a full stop before whitespace, or a note's closing `)*`, at
    parenthesis depth 0 and outside a code span; None when no end
    falls within limit characters."""
    depth = 0
    code = False
    i = start
    while i < len(text) and i - start <= limit:
        c = text[i]
        if c == '`':
            code = not code
        elif not code:
            if c == '(':
                depth += 1
            elif c == ')':
                if depth == 0:
                    return i
                depth -= 1
            elif depth == 0 and c in ';,':
                return i
            elif depth == 0 and c in '.!?' and (i + 1 == len(text) or text[i + 1].isspace()):
                return i
        i += 1
    return len(text) if i == len(text) else None


def pointer_of(note):
    """(verb, phrase_after_verb_and_date, whole_phrase) for the LAST
    closing pointer in note, or None. Its verb must itself be a status
    mark -- a word used as a status, by status_marks -- so prose
    that says `the rounds moved to another skill` is not read as where
    the record went."""
    found = None
    starts = {m[0] for m in status_marks(note)}
    for m in POINTER_RE.finditer(note):
        if m.start(1) not in starts:
            continue
        end = clause_end(note, m.end())
        if end is not None and end > m.end():
            found = (m.group(1).upper(), note[m.end(1):end].strip(), note[m.start():end].strip())
    return found


def entry_line(ident, before, after, line):
    """The per-entry report line every rewrite prints."""
    return "%s %d->%d: %s" % (ident, before, after, line.strip()[:160])


def status_and_date(body, dates, fallback=None):
    """The record's LAST DATED status word and the date in that word's
    own sentence (the record script's marker rule): after the word
    first, else anywhere in the sentence. Never the block's last date,
    which can belong to another sentence -- a record that ran VERIFIED,
    DONE, CORRECTED condensed to the date of another project's commit
    mentioned last. A later status word whose sentence carries no date
    (`DONE 2026-09-22 at e0c1afb ... SUPERSEDED the same day by D12`)
    does not displace the dated one; with no dated status word at all
    the last upper-case one stands as n.d. With no status word, the
    note is dated by the LAST of its sentences that opens with a date
    (`2026-01-02 at abc1234: ...`) -- a note kept as several dated
    paragraphs was dated by its first, which is the work's start rather
    than its close -- and otherwise the record's own dated separator
    (fallback) stands, then the block's last date, since nothing else
    ties a date to the status: a note whose only status word was prose
    was dated by `a 2026-07-13 snapshot` it mentioned over the
    `(verified 2026-07-20)` its record carries. A date inside a code
    span is never the status's (NOTE_SPAN_RE): a quoted file name's
    `2026-08-04-post.md` had dated a note posted the next day."""
    marks = status_marks(body)
    for start, end, word, _upper in reversed(marks):
        s, e = sentence_span(body, start)
        after = unquoted_dates(body, end, e)
        if after:
            return word, after[0].group(1)
        within = unquoted_dates(body, s, e)
        if within:
            return word, within[0].group(1)
    upper = [m for m in marks if m[3]]
    if upper:
        return upper[-1][2], "n.d."
    opened = [m.group(1) for m in (re.match(r"[\s*(]*(?:[Dd]one\s+)?(20[0-9]{2}-[0-9]{2}-[0-9]{2})\b", s)
                                   for s in split_sentences(body)) if m]
    if opened:
        return "DONE", opened[-1]
    return "DONE", (fallback or (dates[-1] if dates else "n.d."))


# A Decision a record cites: the ID standing as its own token, never
# part of a longer one (`pre-D26`, `D4/D8/D9`), and never one whose home
# is another workstream. IDs written as a RUN -- `D2 and D4 in
# feature/alpha`, `beta's D4, D8`, a gloss allowed after each -- share
# the home written after the run's last ID or before its first: a
# lookahead on each ID alone read `D2` in `D2 and D4 in feature/alpha`
# as this file's, and a condensed record cited three local Decisions it
# never named. A home is a workstream path, a tag, or the name of
# another workstream in the project; this workstream's own is local.
DEC_TOKEN_RE = re.compile(r"(?<![\w/-])D([0-9]+)(?![\w/-])")
DEC_GLUE_RE = re.compile(r"^\s*(?:\([^()]*\))?\s*(?:,\s*(?:and\s+|or\s+)?|and\s+|or\s+|&\s*)$")
HOME_PATH = r"(?:" + WS_TYPES + r"/[a-z0-9.-]*[a-z0-9]|ws/[\w.-]*\w)"


class Context(object):
    """What reading a note needs from outside it: the Decisions this
    file defines, this workstream's own home and name, the project's
    other workstream names, and the commit resolver."""

    def __init__(self, present=frozenset(), own=None, others=(), resolve=None):
        self.present = set(present)
        self.own = own
        self.own_name = own.split('/', 1)[1] if own and '/' in own else own
        self.others = sorted(set(others) - {self.own_name}, key=len, reverse=True)
        self.resolve = resolve
        names = "|".join(re.escape(n) for n in self.others)
        home = HOME_PATH + (("|(?:the\\s+)?(?:%s)(?:\\s+workstream)?" % names) if names else "")
        # No `^`: the pattern is matched at an offset, where `^` never holds.
        self.after_re = re.compile(r"\s*(?:\([^()]*\))?`?(?:'s)?\s+(?:in|at|of|from)\s+`?(" + home + r")(?![\w/-])")
        self.before_re = re.compile(r"(?<![\w/-])(" + home + r")`?(?:'s)?\s*(?:\(\s*)?$")


def home_is_foreign(home, ctx):
    h = re.sub(r"^the\s+|\s+workstream$", "", home.strip())
    return h not in (ctx.own, ctx.own_name)


# A space-separated run of IDs is a sequence, not a citation -- a
# fixture's order, `(D4 D3 D1 D2)`, credited a real D3 as a note's
# reasoning -- and a code span quoting a label or a command (`D1 T4 H3`,
# `--decisions D1,D4-D9`) names the ID as text. A span that is the
# ID alone, `D4`, is a citation and is kept.
DEC_SPACE_RUN_RE = re.compile(r"[ \t]+D[0-9]+(?![\w/-])")


def named_not_cited(note, m):
    """Whether the Decision token m is a mention that cites nothing."""
    for span in re.finditer(r"`[^`]*`", note):
        if span.start() < m.start() < span.end():
            return span.group(0) != "`%s`" % m.group(0)
    before = note[:m.start()]
    return bool(re.search(r"(?<![\w/-])D[0-9]+[ \t]+$", before) or DEC_SPACE_RUN_RE.match(note, m.end()))


def decisions_cited(note, ctx):
    """(local, absent, foreign): the Decision IDs a note cites that this
    file defines, numeric order; those it names that this file does not,
    reported rather than cited, since a citation to nothing is the
    pointer the rule calls a defect; and those whose home is another
    workstream, reported and never credited here. Two kinds of mention
    name no Decision and are skipped (named_not_cited): IDs in a run
    separated only by spaces, and IDs inside a code span that holds more
    than the ID alone."""
    toks = [m for m in DEC_TOKEN_RE.finditer(note) if not named_not_cited(note, m)]
    runs = []
    for m in toks:
        if runs and DEC_GLUE_RE.match(note[runs[-1][-1].end():m.start()]):
            runs[-1].append(m)
        else:
            runs.append([m])
    local, foreign = set(), set()
    for run in runs:
        nums = [int(m.group(1)) for m in run]
        after = ctx.after_re.match(note, run[-1].end())
        before = ctx.before_re.search(note[:run[0].start()])
        home = (after.group(1) if after else None) or (before.group(1) if before else None)
        if home and not is_home(home):
            home = None  # a docs/ path, not a docs workstream
        if home and home_is_foreign(home, ctx):
            foreign.update(nums)
        else:
            local.update(nums)
    local -= foreign
    return (["D%d" % n for n in sorted(local) if n in ctx.present],
            ["D%d" % n for n in sorted(local) if n not in ctx.present],
            ["D%d" % n for n in sorted(foreign)])


# Where a clause of a note ends, for keeping one verbatim: a `;`, a
# `: `, ` -- ` or a sentence end, at parenthesis depth 0 and outside a
# code span.
def segments(text):
    """[(start, end)] of the note's clauses."""
    out = []
    depth = 0
    code = False
    start = 0
    i = 0
    n = len(text)
    while i < n:
        c = text[i]
        cut = 0
        if c == '`':
            code = not code
        elif not code:
            if c == '(':
                depth += 1
            elif c == ')' and depth:
                depth -= 1
            elif depth == 0:
                if c == ';' or (c == ':' and i + 1 < n and text[i + 1] == ' '):
                    cut = 1
                elif c in '.!?' and (i + 1 == n or text[i + 1].isspace()):
                    cut = 1
                elif text.startswith(' -- ', i):
                    cut = 4
        if cut:
            out.append((start, i))
            start = i + cut
            i += cut
            continue
        i += 1
    if start < n:
        out.append((start, n))
    return [(s, e) for s, e in out if text[s:e].strip()]


def carried_span(note, segs, k):
    """(start, end) of clause k as kept: a clause ending at `: ` whose
    sentence goes on to state a result -- a backticked command or a
    count, `carries_evidence` -- is a lead-in to what it found, so it
    runs on to the end of its sentence, the `;` items the colon
    introduces included. Cut at the colon, a measurement kept where it
    ran and dropped what it found (`On a scratchpad clone of X at
    f27ff33, maintain/x.`). A colon followed by no result -- a listing,
    the record's accreted detail -- still ends the clause."""
    s, e = segs[k]
    if not note.startswith(': ', e):
        return s, e
    end, j = e, k
    while j + 1 < len(segs) and not (end >= len(note) or note[end] in '.!?'):
        j += 1
        end = segs[j][1]
    return (s, end) if carries_evidence(note[e:end]) else (s, e)


# A kept clause's opener the condensed note already carries: a status
# word in any case with its date, a date alone, or an upper-case status
# word alone -- never a lower-case verb that is the clause's own (`closed
# issue 10 on the site`).
SEGMENT_OPENER_RE = re.compile(
    r"^[\s*(]*(?:(?:(?i:" + "|".join(CLAUSE_WORDS) + r")\s+)?(?:on\s+)?20[0-9]{2}-[0-9]{2}-[0-9]{2}\b[\s:]*"
    r"|(?:" + "|".join(STATUS_WORDS) + r"|Done)\b[\s:]*)")
# What a trimmed opener leaves at the head of its clause: the separator
# after its date -- a comma, semicolon, colon, closing parenthesis, a
# dash standing alone, or a full stop before a space, a `*` or the end,
# so a path's `.claude/` stays -- none of which opens a clause.
SEGMENT_LEFTOVER_RE = re.compile(
    r"^(?:\s|[,;:)]|\.(?=[\s*]|$)|[\u2013\u2014]|-+(?=\s))+")
# An identifier a note can rest on when no commit leads it.
IDENT_RE = re.compile(
    r"\b(?:issue|issues|PR|pull request)\s+#?[0-9]+\b|https?://\S+|\b[\w.-]+/[\w.-]+#[0-9]+\b|\b[\w.-]+#[0-9]+\b")
# A count a note's evidence states -- `reports 14 patterns`, `0 for this
# file` -- and never a date, a time, a version, an ID or a hash part:
# the digits stand alone, not after `-`, `.`, `:`, `/`, `#` or a letter.
COUNT_RE = re.compile(r"(?<![\w#.:/-])[0-9]+(?![\w:/-]|\.[0-9])")


def carries_evidence(text):
    """True when a clause states a result the note rests on: a
    backticked command or a count (hex words blanked first, so an
    all-digit hash is not read as one)."""
    return '`' in text or bool(COUNT_RE.search(SHA_RE.sub(' ', text)))


AT_THE_FORM = "a note already at the completion-note form (one sentence: its date, its commit, its command or count)"


def at_the_form(note):
    """True for a note already in the rule's completion-note form: ONE
    sentence, opening with its status word or date, that names its
    commit and the command or count whose result is the evidence. The
    condenser could only drop that result, for fewer bytes than its own
    marker: `DONE 2026-10-03 at 9b6933f in <kit>: \\`self-check\\` reports
    14 patterns OK` would have become `DONE 2026-10-03; at 9b6933f in
    <kit>` to save 15."""
    n = note.strip()
    return (len(prose_sentences(n)) == 1 and bool(NOTE_START_RE.match(n)) and bool(SHA_RE.search(n))
            and carries_evidence(n))


def segment_text(note, s, e):
    """A clause kept verbatim, its leading status word and date dropped
    since the condensed note opens with them, together with what the
    opener leaves behind: the separator after its date and the close of
    the emphasis it opened. `DONE 2026-08-28, commit ...` was kept as
    `DONE 2026-08-28; , commit ...`, and `**DONE 2026-10-02**, read ...`
    as `; **, read ...`. A clause that opens on its own text -- `(`, a
    backtick, a path's `.`, its own emphasis -- is kept as written."""
    seg = note[s:e].strip()
    m = SEGMENT_OPENER_RE.match(seg)
    if not m:
        return seg
    lead = seg[:m.end()]
    stars = lead.count("*")
    rest = SEGMENT_LEFTOVER_RE.sub("", seg[m.end():], count=1)
    if stars and rest.startswith("*" * stars):
        rest = SEGMENT_LEFTOVER_RE.sub("", rest[stars:], count=1)
    return rest.strip() or seg


def batch_resolver(cwd):
    """A function token -> full commit hash or None, answering from one
    `git cat-file --batch-check` per run; None when cwd is not in a git
    repository, so the caller can say the hashes went unchecked."""
    rc, _ = git(['rev-parse', '--git-dir'], cwd)
    if rc != 0:
        return None
    cache = {}

    def resolve_all(tokens):
        todo = [t for t in dict.fromkeys(tokens) if t not in cache]
        if not todo:
            return
        try:
            p = subprocess.run(['git', 'cat-file', '--batch-check'], cwd=cwd, capture_output=True, text=True,
                               input=''.join(t + '^{commit}\n' for t in todo))
            answers = p.stdout.splitlines()
        except OSError:
            answers = []
        for t, a in zip(todo, answers + [''] * len(todo)):
            parts = a.split()
            cache[t] = parts[0] if len(parts) >= 2 and parts[1] == 'commit' else None

    def resolve(token):
        if token not in cache:
            resolve_all([token])
        return cache.get(token)

    resolve.prime = resolve_all
    return resolve


# A verb of making directly before a hash, an `at`, `in` or `as`
# allowed between: what says a commit IS the work rather than a point
# the note measures from. The bare noun `commit` is not one -- `after the
# capture commit 9910d4c` was listed as a record's evidence.
MAKING_BEFORE_RE = re.compile(
    r"\b(?:landed|built|shipped|fixed|committed|merged|released|pushed)(?:\s+(?:at|in|as))?\s+`?$", re.I)


def note_evidence(note, ctx):
    """(listed_commits, kept_clauses, unresolved, unmade): what a
    condensed note keeps as its evidence.

    Commits are hex words (`SHA_RE`) that resolve as commits in the
    repository holding the file; one commit named short and full is
    listed once, as first written. A hex word that does not resolve --
    a gist ID, a data digest, a commit in another repository -- is
    never listed as a commit: the clause it sits in is kept verbatim
    instead, since a resolve-and-drop filter would lose the cross-
    repository commits notes cite and the sentence saying what a digest
    was. With no repository the words are listed as written, the
    report saying so.

    Commits that LEAD the note -- named in its first clause run, up to
    the first `;` -- are listed. A commit named later is listed only
    when a verb of making stands directly before it (`landed at`,
    `committed as`, `fixed in`); any other keeps its clause verbatim
    and is reported as unmade, since a provenance commit (`where a
    deleted notes.md lived`) or a time reference (`started after the
    capture commit X`) is not the work's own commit. With no commit
    leading, an issue, PR or URL in that lead is the record's handle
    and its clause is kept, and so is every lead clause carrying a
    backticked command or a count: a note whose evidence was
    `\\`bare-ids\\` reports 0 for this file` fell back to `evidence in the
    record at the commit preceding` and lost the result."""
    toks = list(dict.fromkeys(SHA_RE.findall(note)))
    if ctx.resolve is None:
        return toks, [], [], []
    ctx.resolve.prime(toks)
    first = split_sentences(note)[:1]
    lead = (first[0].split(';', 1)[0] if first else '')
    seen_commit = {}
    lead_commits, other_commits, unresolved = [], [], []
    for t in toks:
        full = ctx.resolve(t)
        if full is None:
            unresolved.append(t)
            continue
        if full in seen_commit:
            continue
        seen_commit[full] = t
        (lead_commits if re.search(r"(?<![0-9a-f])" + t + r"(?![0-9a-f])", lead) else other_commits).append(t)
    kept = []
    segs = segments(note)

    def keep_clause(at):
        for k, (s, e) in enumerate(segs):
            if s <= at < e:
                txt = segment_text(note, *carried_span(note, segs, k))
                if any(txt in x for x in kept):
                    return
                kept[:] = [x for x in kept if x not in txt]
                kept.append(txt)
                return

    for t in unresolved:
        at = re.search(r"(?<![0-9a-f])" + t + r"(?![0-9a-f])", note)
        if at:
            keep_clause(at.start())
    made, unmade = [], []
    for t in other_commits:
        hits = list(re.finditer(r"(?<![0-9a-f])" + t + r"(?![0-9a-f])", note))
        if any(MAKING_BEFORE_RE.search(note[:h.start()]) for h in hits):
            made.append(t)
        else:
            unmade.append(t)
            if hits:
                keep_clause(hits[0].start())
    if lead_commits:
        return lead_commits + made, kept, unresolved, unmade
    handles = []
    ident = IDENT_RE.search(lead)
    if ident:
        for k, (s, e) in enumerate(segs):
            if s <= ident.start() < e:
                handles.append(segment_text(note, *carried_span(note, segs, k)))
                break
    # A command or count is the evidence only when the lead IS the note
    # -- opening with its status word or date -- and not a one-line
    # record's description quoting a command.
    off = note.find(lead) if lead.strip() else -1
    if off >= 0 and NOTE_START_RE.match(lead.strip()):
        for k, (s, e) in enumerate(segs):
            if off <= s < off + len(lead) and carries_evidence(note[s:e]):
                txt = segment_text(note, *carried_span(note, segs, k))
                if not any(txt in x for x in handles):
                    handles[:] = [x for x in handles if x not in txt]
                    handles.append(txt)
    # A clause carried past its colon can contain another kept clause;
    # each is kept once, inside the longer.
    both = handles + kept
    out = [x for i, x in enumerate(both)
           if x not in both[:i] and not any(x != y and x in y for y in both)]
    return made, out, unresolved, unmade


# A kept clause that is one item of an enumerated list -- `(1) ...`,
# `(a) ...`, `2. ...`: kept alone, it reads as a list of one with its
# lead-in and siblings gone (`FLAGGED for the as-built check: (1) ...;
# (2) ...` condensed to `...; (1) ...`), so the record is left whole.
ENUM_ITEM_RE = re.compile(r"^(?:\((?:[0-9]+|[a-z])\)|[0-9]+\.)\s")


class SplitList(Exception):
    """A record whose condensation would keep one item of a list."""


def condensed_note(note, ctx, mark, fallback_date=None):
    """(text, notes) -- the completion-note form for one note's text:
    the status word and date of its own sentence, with the pointer its
    closing verb carries; its Decision citations; the commits that lead
    its evidence and the clauses kept verbatim; the dated marker; and
    the report annotations for what it named and did not list.
    Everything is read from the NOTE alone -- never from the
    description beside it, whose asides and dates are not the record's
    evidence. A dated record's `(<date>)` before the colon is its
    fallback_date, used only when the note itself carries none."""
    dates = [m.group(1) for m in unquoted_dates(note)]
    decs, absent, foreign = decisions_cited(note, ctx)
    shas, kept, unresolved, unmade = note_evidence(note, ctx)
    for k in kept:
        m = ENUM_ITEM_RE.match(k)
        if m:
            raise SplitList("a kept clause is one item of an enumerated list (`%s`), whose lead-in and "
                            "siblings the condensation would drop -- condense by hand or leave it" % m.group(0).strip())
    mark_word, date = status_and_date(note, dates, fallback_date)
    if date == "n.d." and fallback_date:
        date = fallback_date
    head = "%s %s" % (mark_word, date)
    ptr = pointer_of(note)
    if ptr:
        verb, after_verb, whole = ptr
        if verb == mark_word:
            # The record's own verb carries the pointer: `SUPERSEDED
            # 2026-01-12 by #BD-12 (...)`, the date not repeated.
            head += " " + re.sub(r"^(?:on\s+)?20[0-9]{2}-[0-9]{2}-[0-9]{2}\b\s*", "", after_verb)
        else:
            head += ", " + whole
    ev = []
    if decs:
        ev.append("reasoning in " + ", ".join(decs))
    if shas:
        ev.append("commits " + ", ".join(shas[:8]) + (" ..." if len(shas) > 8 else ""))
    ev.extend(kept)
    if ev:
        text = "%s; %s. %s; full record in git before that commit." % (head, "; ".join(ev), mark)
    elif ptr:
        text = "%s. %s; full record in git before that commit." % (head, mark)
    else:
        text = "%s; evidence in the record at the commit preceding this condensation. %s; full record in git before that commit." % (head, mark)
    notes = []
    if absent:
        notes.append("not cited, no such Decision here: %s" % ", ".join(absent))
    if foreign:
        notes.append("not cited, another workstream's: %s" % ", ".join(foreign))
    if unresolved:
        notes.append("not listed, no such commit here, kept in its clause: %s" % ", ".join(unresolved))
    if unmade:
        notes.append("not listed, no verb of making before it, kept in its clause: %s" % ", ".join(unmade))
    if ctx.resolve is None and shas:
        notes.append("hashes listed unchecked: not a git repository")
    return text, notes


# --- inbound citations: what live content cites a record's NOTE for ---------

# A citation reads a record's note when a note word stands near the ID --
# `see #X completion note for the measurement`, `#Y in
# maintain/x (...); its completion note has the number` -- or `see`
# directly before it. A citation of the task itself (a Decision routing
# work to it) survives condensation, since the ID and description stay.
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
    form carrying RESOLVED. live_blocks now drops both through
    open_question; the condenser's own filter stays as a guard."""
    if not re.match(r"^- (?:~~)?OQ-[0-9]+", raw[0]):
        return False
    return bool(marker_counts(blank_strikes(join_block(raw, 0)[0]), RESOLVED_MARK_RE))


def note_citations(root, path, lines, ids, live=False, active_any=False):
    """{id: (where, sentence, kind)} for each of ids that some text
    cites FOR ITS NOTE: anywhere in this file but the record's own
    block, ticked criteria and closed Decisions included, since a ticked
    criterion's `see #X completion note` lost its measurements to a run
    that never looked; and the live content of every other state file,
    where a bare ID counts only when its home is this workstream, IDs
    being per-workstream (ACTIVE.md is read whole, and its home-less
    mentions belong to the workstream it points at). kind is 'note'
    for a citation the note words found.

    With live, a citation from LIVE content -- this file's open tasks,
    gate lines, critical path, open criteria and unresolved Open
    Questions, or another workstream file's live content homed here --
    is found whatever its wording, kind 'live': an open task reading
    `the readings are in the #X record` named no note word, and the
    record condensed to its fallback and lost readings that existed
    nowhere else. Note words still decide for closed content, for an
    Open Question resolved in place (`~~question~~ RESOLVED <date> via
    #X`), which names where it was settled rather than pointing at a
    note, and for ACTIVE.md, whose session narrative (`Done: #X (...)`)
    is rewritten every session.

    With active_any, any homed mention in ACTIVE.md counts too, kind
    'active': a Decision has no note words to match, and ACTIVE.md's
    Next citing the list a Decision's dropped paragraph held was missed."""
    if not ids:
        return {}
    alt = "|".join(re.escape(i) for i in sorted(ids, key=len, reverse=True))
    rx = re.compile(r"(?<![\w/-])(" + alt + r")(?![\w-])")
    wid = workstream_id(path)
    found = {}
    targets = [(os.path.basename(path) if root is None else os.path.relpath(path, root), lines, True, False)]
    active_ws = None
    if root is not None:
        for p, rel in find_workstreams(root):
            if os.path.abspath(p) != os.path.abspath(path):
                targets.append((rel, read_lines(p), False, False))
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
            live_starts = {s for s, r in live_blocks(flines, False) if not resolved_question(r)} if live else set()
        else:
            blocks = live_blocks(flines, is_active)
            live_starts = ({s for s, r in blocks if not resolved_question(r)}
                           if live and not is_active else set())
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
                        continue
                lo = max(0, m.start() - NOTE_WINDOW[0])
                hi = min(len(blanked), m.end() + NOTE_WINDOW[1])
                s, e = sentence_span(blanked, m.start())
                window = blanked[max(lo, s):min(hi, e)]
                if start in live_starts:
                    kind = 'live'
                elif is_active and active_any:
                    kind = 'active'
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


def condense_context(path, lines, keep=()):
    """The Context a records or learnings run reads notes with."""
    p = os.path.abspath(path)
    wsdir = os.path.dirname(p)
    up = os.path.dirname(os.path.dirname(wsdir))
    root = os.path.dirname(os.path.dirname(up)) if (os.path.basename(up) == 'workstreams'
                                                     and os.path.basename(os.path.dirname(up)) == '.state') else None
    present = set()
    if section_bounds(lines, "Decisions"):
        present = {n for n, _ in decision_blocks(lines)[3]}
    own = workstream_id(p) if root else None
    others = [os.path.basename(os.path.dirname(a)) for a, _r in find_workstreams(root)] if root else []
    load_docs_homes(root)
    ctx = Context(present, own, others, batch_resolver(wsdir))
    ctx.root = root
    ctx.path = p
    ctx.keep = set(keep)
    ctx.held = {}
    return ctx


def condense_records(lines, mark, ctx=None):
    """Records under ## Backlog and, when the section exists, under
    ## Archive: the extract skill's Move 3 condenses a record whether
    or not its phase has moved, and four records moved before this
    script existed sat verbatim under Archive at 14,000 bytes."""
    bounds = section_bounds(lines, "Backlog")
    if bounds is None:
        raise Refusal("no ## Backlog section")
    if ctx is None:
        _s, _e, _pre, dblocks = decision_blocks(lines) if section_bounds(lines, "Decisions") else (0, 0, [], [])
        ctx = Context({n for n, _ in dblocks})
        ctx.keep, ctx.held = set(), {}
    condensed = 0
    saved = 0
    entries = []
    report = []
    skipped = 0
    kept = 0
    orphaned = 0
    already = 0
    archive = section_bounds(lines, "Archive")
    ranges = [("backlog", bounds)] + ([("archive", archive)] if archive else [])
    # Rebuild from the end so earlier offsets stay valid.
    for name, (start, end) in sorted(ranges, key=lambda r: -r[1][0]):
        out, c, s, ents, k, o, kp, al = condense_range(lines, start, end, mark, ctx)
        already += al
        condensed += c
        saved += s
        skipped += k
        orphaned += o
        kept += kp
        entries = ents + entries
        report.insert(0, "%s_lines %d->%d" % (name, end - start, len(out)))
        lines = lines[:start] + out + lines[end:]
    report.insert(0, "condensed=%d bytes_saved=%d" % (condensed, saved))
    report.append("skipped=%d" % skipped)
    report.append("kept=%d" % kept)
    report.append("orphaned_note_lines=%d" % orphaned)
    report.append("already_condensed=%d" % already)
    return lines, " ".join(report), entries


RECORD_MIN = 400  # bytes of the whole BLOCK, never of its first line
NOTE_BULLET_RE = re.compile(r"^(\s+)[-*] ")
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
    marked RESOLVED).` -- and the description's tail was condensed as the
    note, under that word. The line after the task line is a boundary
    (first): the task line is one line and ends without a full stop."""
    text = line.strip()
    if not NOTE_START_RE.match(text):
        return False
    if first or DATE_RE.search(text[:60]):
        return True
    return bool(re.search(r"[.:;!?)*`]$", prev.rstrip()))


def first_sentence(body):
    """The description's first sentence, found on a copy with code spans
    blanked inside their backticks: a description quoting a sentence
    (`Done. Commit the new files ...`) was cut at the quoted full stop,
    leaving a head that ended `-- \\`Done.`. Never cut mid-sentence: a
    head cut at a byte budget with `...` lost the description it was
    meant to keep."""
    spans = re.sub(r"`[^`]*`", lambda mm: "`" + " " * (len(mm.group(0)) - 2) + "`", body)
    split = re.search(r"(?<=[.!?])\s+(?=[A-Z`(#])", spans)
    return body[:split.start()] if split else body


# --- fail closed: structural invariants on every condensed entry -------------
#
# A condensation is checked against its input before it is written, and an
# entry that breaks any invariant is skipped and reported rather than
# written. The checks guard a CLASS rather than a case: every earlier fix
# answered one prose shape a census had read, and a shape no census had read
# corrupted a record silently -- a description cut mid-sentence where its
# wrap put a date at the head of a line, its note re-opened on a later
# clause's verb, and the run reported only its byte figure.
#
# INVARIANTS is 'enforce' in every run; a census sets 'record' to tally
# what would fire without changing any output (INVARIANT_LOG).
INVARIANTS = 'enforce'
INVARIANT_LOG = []
SENTENCE_END_RE = re.compile(r"[.?!][)\]*_`\"'~]*$")
# A note opener no wrapped description runs on into: a shouted word
# (`DONE`, `POSTED 2026-03-02`, `**DONE**:`, `PROGRESS <date>`) or a
# closing word in title case (`Done --`, `Retired <date> by`).
BOUNDARY_OPENER_RE = re.compile(
    r"^[\s*(_]*(?:[A-Z]{3,}\b|(?:" + "|".join(w.title() for w in CLAUSE_WORDS) + r")\b)")
# A last word that a sentence never ends on: the description was cut.
DANGLING_RE = re.compile(
    r"(?:^|\s)(?:[A-Z]{3,}|on|of|at|by|in|to|from|since|until|before|after|as|the|its|their|his|her|a|an|"
    r"and|or|but|with|for|than|that|which|was|were|is|are)[*_`]*$")
LEAD_STATUS_RE = re.compile(r"^[\s*(]*((?i:" + "|".join(CLAUSE_WORDS) + r"))\b(?=[\s:,*]*(?:on\s+)?20[0-9]{2}-)")
WORD_END_RE = re.compile(r"[\w`*\"'/]$")
FIXED_TAIL_RE = re.compile(r"\s*Condensed \S+ at extract; full (?:record|text) in git before that commit\.\s*$")
FALLBACK_PHRASE = "evidence in the record at the commit preceding this condensation"


def flat(text):
    return ' '.join(text.split())


def invariant_breach(desc_in, desc_out, note_in, note_out, extra=""):
    """The first invariant a condensed record breaks, as a reason, or
    None. desc_* are the description text before and after (the task
    line's body and any description continuations), note_* the note
    before (with its blank-separated tail) and the condensed note, and
    extra the rest of what the record carries (its dated separator).

    A description that does not end a sentence passes only where the
    boundary is unambiguous: it closes a parenthetical, or the note
    opens on a dated status word (`DONE 2026-01-02`). A note opening on
    a bare date after it is the shape that cut real descriptions --
    `... Opened` / `<date> from a question`, `(queued` /
    `<date>, ...)` -- in 129 of 2,023 condensations measured
    over the census corpus, and the same shape also writes a complete
    task line above a `<date>: approved.` note, which the check
    cannot tell apart; the reason says how to make it unambiguous."""
    d_in, d_out = flat(desc_in), flat(desc_out)
    if not d_in.startswith(d_out):
        return "the kept description is not the original's opening"
    lead = LEAD_STATUS_RE.match(note_in)
    if (d_out and not SENTENCE_END_RE.search(d_out) and not d_out.endswith(')')
            and (DANGLING_RE.search(d_out) or not WORD_END_RE.search(d_out)
                 or not BOUNDARY_OPENER_RE.match(note_in))):
        return ("the kept description does not end a sentence (...%s) and the note opens on no status "
                "word, so the split may cut a sentence -- end the description with a full stop, or open "
                "the note `DONE <date>`, and re-run" % d_out[-40:])
    word = note_out.split(None, 1)[0] if note_out.strip() else ''
    # An `Unblocked <date>` lead is an interim state, and the later
    # status the condenser picks is the record's close; a word from the
    # lead's own sentence (`Closed 2026-01-12, superseded by #X`) is that
    # sentence's verb. Any other lead the condensed note does not open on
    # was displaced by a later sentence's word -- `DONE 2026-08-31 ...
    # MERGED 2026-08-31 in <hash>` read as MERGED -- which changes what
    # the record says it is.
    if (lead and lead.group(1).upper() != 'UNBLOCKED' and word.upper() != lead.group(1).upper()
            and word.upper() not in re.findall(r"[A-Z]+", note_in[slice(*sentence_span(note_in, lead.start(1)))].upper())):
        return ("the condensed note would open on %s, a later clause's word, not on the note's own lead %s "
                "-- condense it by hand" % (word, lead.group(1)))
    novel = novel_fragment(" ".join((note_in, desc_in, extra)), note_out)
    if novel:
        return "the condensed note holds words the record does not (%s)" % novel[:60]
    return None


def novel_fragment(source, note_out):
    """A fragment of the condensed note that is not in the source, or
    None: every fragment between the condenser's own fixed phrases --
    its status-and-date head, `reasoning in`, `commits`, the marker and
    the fallback -- must be text the record carried."""
    src = flat(source)
    low = src.lower()
    text = FIXED_TAIL_RE.sub('', flat(note_out))
    for frag in re.split(r";\s+|\.\s+(?=[A-Z(`#*])", text):
        frag = frag.strip().rstrip('.;,').strip()
        if not frag or frag == FALLBACK_PHRASE or frag == '...':
            continue
        if frag.startswith('reasoning in '):
            have = {int(n) for n in re.findall(r"(?<![\w/-])D([0-9]+)", src)}
            if any(int(n) not in have for n in re.findall(r"D([0-9]+)", frag)):
                return frag
            continue
        if frag.startswith('commits '):
            if any(h not in src for h in re.findall(r"[0-9a-f]{7,40}", frag)):
                return frag
            continue
        m = re.match(r"(\w+) (20[0-9]{2}-[0-9]{2}-[0-9]{2}|n\.d\.?)(?:,? (.*))?$", frag)
        if m and m.group(1).upper() in CLAUSE_WORDS + ('DONE',):
            if not m.group(2).startswith('n.d') and m.group(2) not in src:
                return frag
            rest = (m.group(3) or '').strip().rstrip('.;,').strip()
            if rest and rest.lower() not in low:
                return frag
            continue
        if frag.lower() not in low:
            return frag
    return None


def checked(tid, new, changed, absent, desc_in, desc_out, note_in, note_out, extra=""):
    """condense_record's success return, through the invariants."""
    why = invariant_breach(desc_in, desc_out, note_in, note_out, extra)
    if why and INVARIANTS == 'record':
        INVARIANT_LOG.append((tid, why, flat(desc_in)[-80:], flat(note_in)[:100], flat(note_out)[:100]))
        why = None
    if why:
        return None, None, "fails a structural check, left whole: " + why
    return new, changed, absent


def condense_record(raw, mark, ctx, tail=""):
    """(new_raw, changed_line, absent_decisions) for one completed
    record's block, or (None, None, reason) when the block is left as it
    is. A record is a BLOCK -- the task line plus its continuations --
    and only its NOTE is condensed; the description is never touched.
    Three shapes:

      leading note   `- [x] #ID: *(<note>)* <description>`, the note
                     free to wrap until its `)*` and the description to
                     run on after it: the note condenses onto the task
                     line, its `)*` re-emitted, and whatever followed
                     the `)*` stays as it was.
      note below     the description (one line, as the rule keeps it,
                     or wrapped) with the completion note on the
                     indented lines beneath it, its first line opening
                     with a status word or a date (`  DONE 2026-01-02
                     at abc1234: ...`, `*Done 2026-08-07 (D4): ...*`):
                     the description lines stay byte-identical and the
                     note lines become one, keeping an enclosing `*`.
      one line       note and description on one line with no
                     delimiter between them: the description's first
                     sentence is kept whole and the rest condenses.

    A multi-line block in none of these shapes cannot be split into a
    description and a note without guessing, and is skipped with a
    reason the report prints. A one-line record carrying neither a
    status word nor a date has no note to condense and is skipped the
    same way.

    tail is the text of the record's own note paragraphs that follow it
    after a blank line; it is read as part of the note and leaves with
    it, since a run that condensed the first paragraph alone left the
    rest verbatim under the condensed line, attributed to nothing."""
    m = DONE_RE.match(raw[0])
    prefix, tid, sep, body = m.groups()
    sep_date = (DATE_RE.findall(sep) or [None])[-1]
    cont = raw[1:]
    more = (" " + tail) if tail else ""
    if body.startswith("*("):
        segs = [body[2:]] + cont
        close = next(((k, sg.find(")*")) for k, sg in enumerate(segs) if ")*" in sg), None)
        if close is None:
            return None, None, "a leading note that never closes"
        k, at = close
        note = " ".join([sg.strip() for sg in segs[:k]] + [segs[k][:at].strip()]).strip()
        rest = segs[k][at + 2:]
        if k > 0:
            rest = rest.lstrip()
            rest = (" " + rest) if rest else ""
        if not more and at_the_form(note):
            return None, None, AT_THE_FORM
        note_text, absent = condensed_note(note + more, ctx, mark, sep_date)
        first = "%s%s%s*(%s)*%s" % (prefix, tid, sep, note_text, rest)
        new = [first] + cont[k:]
        if rest.strip() not in first or cont[k:] != new[1:]:
            return None, None, "the description would not survive the condensation"
        desc = " ".join([rest] + cont[k:])
        return checked(tid, new, first, absent, desc, desc, note + more, note_text, sep)
    if cont:
        k = next((k for k, c in enumerate(cont)
                  if c[:1].isspace() and note_starts(raw[k], c, k == 0)), None)
        if k is None:
            return None, None, "continuation lines that are neither a note nor recognisably the description"
        desc, note_lines = raw[:k + 1], cont[k:]
        if any("*(" in d for d in desc[1:]):
            return None, None, "a note that opens in what reads as the description"
        note = " ".join(c.strip() for c in note_lines)
        wrap_open, wrap_close = "", ""
        if note.startswith("*("):
            # A whole note in `*( ... )*` below the description: condensed
            # inside its delimiters, or not at all.
            close = note.rfind(")*")
            if close < 0 or note[close + 2:].strip():
                return None, None, "a note below the description whose `*(` does not close at its end"
            note = note[2:close]
            wrap_open, wrap_close = "*(", ")*"
        elif note.startswith("*") and not note.startswith("**") and note.endswith("*"):
            note = note[1:-1]
            wrap_open, wrap_close = "*", "*"
        indent = note_lines[0][:len(note_lines[0]) - len(note_lines[0].lstrip())]
        if not more and at_the_form(note):
            return None, None, AT_THE_FORM
        note_text, absent = condensed_note(note + more, ctx, mark, sep_date)
        line = indent + wrap_open + note_text + wrap_close
        dtext = " ".join([body] + desc[1:])
        return checked(tid, desc + [line], line, absent, dtext, dtext, note + more, note_text, sep)
    if not (STATUS_RE.search(body) or DATE_RE.search(body)):
        # Read in the body alone: a dated record's parenthetical can be
        # its whole note (`(done <date>, site <hash>)`), and a date there
        # would license cutting a body that is all description.
        return None, None, "a one-line record with no status word or date to condense"
    head = first_sentence(body)
    note_text, absent = condensed_note(body + more, ctx, mark, sep_date)
    # The separator is carried verbatim: a dated record's `(<date>)` is
    # part of it, and a rebuilt `: ` dropped the date.
    line = "%s%s%s %s %s" % (prefix, tid, sep.rstrip(), head, note_text)
    if head not in line:
        return None, None, "the description's first sentence would not survive the condensation"
    return checked(tid, [line], line, absent, body, head, body[len(head):] + more, note_text, sep)


def condense_range(lines, start, end, mark, ctx):
    """Fold the range into blocks and condense each completed record
    whose BLOCK runs past RECORD_MIN bytes. A per-line loop once fired
    only on first lines over 400 characters: a record whose note and
    description shared that line lost its description's opening clause
    with its continuations left orphaned mid-sentence, and a long
    record with a short first line was passed over entirely.

    A record is also every INDENTED paragraph after it that only blank
    lines separate from it, up to the next checkbox, heading or
    flush-left line: `fold_blocks` ends a block at a blank line, and a
    run that condensed the first paragraph alone left 159 note lines
    verbatim under 19 condensed records with nothing in the report.
    Such paragraphs under a record an EARLIER run condensed are counted
    as orphaned_note_lines and left for the operator, since a second
    run must stay a no-op."""
    region = lines[start:end]
    out = []
    condensed = 0
    saved = 0
    skipped = 0
    kept = 0
    orphaned = 0
    entries = []
    consumed = 0
    already = 0
    blocks = fold_blocks(region)
    i = 0
    while i < len(blocks):
        bstart, kind, text, raw = blocks[i]
        i += 1
        idx = bstart - 1
        if idx < consumed:
            continue  # absorbed into the record before it
        out.extend(region[consumed:idx])
        consumed = idx + len(raw)
        bullet = None
        if (kind == 'item' and DONE_RE.match(raw[0]) and len(raw) == 1 and i < len(blocks)
                and blocks[i][0] - 1 == consumed and blocks[i][1] == 'item'
                and NOTE_BULLET_RE.match(blocks[i][3][0]) and not CHECKBOX_RE.match(blocks[i][3][0])):
            nb = blocks[i]
            after = blocks[i + 1] if i + 1 < len(blocks) else None
            several = (after is not None and after[0] - 1 == consumed + len(nb[3]) and after[1] == 'item'
                       and after[3][0][:1].isspace() and not CHECKBOX_RE.match(after[3][0]))
            if not several:
                # One indented bullet is the note: the rule's "indented
                # block below the task line" read as allowing it, and 22
                # of one consumer's 53 skipped records were in this form.
                bullet = NOTE_BULLET_RE.match(nb[3][0])
            else:
                # Several: carried with the record, so its size counts
                # them and the skip names it; measured on the task line
                # alone, it was passed over as short and never reported.
                bullet = False
            while True:
                raw = raw + nb[3]
                text = text + ' ' + nb[2]
                consumed += len(nb[3])
                i += 1
                if bullet is not False or i >= len(blocks):
                    break
                nb = blocks[i]
                if not (nb[0] - 1 == consumed and nb[1] == 'item' and nb[3][0][:1].isspace()
                        and not CHECKBOX_RE.match(nb[3][0])):
                    break
        if kind != 'item' or not DONE_RE.match(raw[0]):
            if kind == 'item' and DONE_LINE_RE.match(raw[0]):
                # Done to the record script, unreadable here: a report
                # that skipped it in silence read clean.
                m = re.match(r"^ *- \[[xX]\] (#[^\s:(]+)", raw[0])
                entries.append("SKIPPED %s: unrecognised record form" % (m.group(1) if m else raw[0].strip()[:40]))
                skipped += 1
            out.extend(raw)
            continue
        # The record's blank-separated tail.
        tail_blocks = []
        stop = consumed
        j = i
        while j < len(blocks):
            nb = blocks[j]
            gap = region[stop:nb[0] - 1]
            if (not gap or any(g.strip() for g in gap) or nb[1] == 'heading'
                    or not nb[3][0][:1].isspace() or CHECKBOX_RE.match(nb[3][0])):
                break
            tail_blocks.append(nb)
            stop = nb[0] - 1 + len(nb[3])
            j += 1
        whole = region[idx:stop]
        tid = DONE_RE.match(raw[0]).group(2)
        if already_condensed(text):
            already += 1
            orphaned += sum(1 for l in region[consumed:stop] if l.strip())
            out.extend(whole)
            consumed = stop
            i = j
            continue
        size = len('\n'.join(whole))
        if size <= RECORD_MIN:
            out.extend(whole)
            consumed = stop
            i = j
            continue
        nxt = region[consumed] if consumed < len(region) else ''
        if tid in ctx.keep:
            entries.append("KEPT %s: --keep" % tid)
            kept += 1
            out.extend(whole)
            consumed = stop
            i = j
            continue
        if tid in ctx.held:
            where, sentence, how = ctx.held[tid]
            new, changed, why = None, None, ("%s %s: %s -- re-point that citation, or condense by hand keeping "
                                             "what it cites" % ("cited by live content at" if how == 'live'
                                                                else "cited as its note by", where, sentence))
        elif bullet is False or (len(raw) == 1 and nxt[:1].isspace() and LIST_ITEM_RE.match(nxt)
                                 and not CHECKBOX_RE.match(nxt)):
            # A note written as an indented bullet folds as its own item,
            # which would leave the task line looking like a one-line
            # record and condense its description.
            new, changed, why = None, None, ("a completion note written as several indented list items, "
                                             "which condense to no one note -- condense it by hand")
        elif any(b[1] == 'item' for b in tail_blocks):
            new, changed, why = None, None, "a note with indented list items after a blank line"
        else:
            try:
                if bullet:
                    # Read as the note-below shape with the bullet marker
                    # taken off, then written back as one bullet.
                    ind = bullet.group(1)
                    plain = [raw[0], ind + "  " + raw[1][len(bullet.group(0)):]] + raw[2:]
                    new, changed, why = condense_record(plain, mark, ctx, " ".join(b[2] for b in tail_blocks))
                    if new is not None:
                        changed = ind + "- " + new[-1].lstrip()
                        new = new[:-1] + [changed]
                else:
                    new, changed, why = condense_record(raw, mark, ctx, " ".join(b[2] for b in tail_blocks))
            except SplitList as e:
                new, changed, why = None, None, str(e)
        consumed = stop
        i = j
        if new is None:
            entries.append("SKIPPED %s: %s" % (tid, why))
            skipped += 1
            out.extend(whole)
            continue
        after = len('\n'.join(new))
        if after >= size:
            # What it keeps -- a clause carried to its finding, most often
            # -- leaves it no shorter; said, since a record left whole in
            # silence reads as condensed.
            entries.append("SKIPPED %s: its condensed form is no shorter (%d->%d bytes); left whole" % (tid, size, after))
            skipped += 1
            out.extend(whole)
            continue
        out.extend(new)
        condensed += 1
        saved += size - after
        entry = entry_line(tid, size, after, changed)
        if tail_blocks:
            entry += " [with %d note line(s) after a blank line]" % sum(len(b[3]) for b in tail_blocks)
        for w in why or ():
            entry += " [%s]" % w
        entries.append(entry)
    out.extend(region[consumed:])
    return out, condensed, saved, entries, skipped, orphaned, kept, already


def parse_decisions(spec):
    wanted = set()
    for part in spec.split(","):
        part = part.strip()
        m = re.fullmatch(r"D?([0-9]+)(?:-D?([0-9]+))?", part)
        if not m:
            usage("--decisions entry %r is not D<n> or D<n>-D<m>" % part)
        lo = int(m.group(1))
        hi = int(m.group(2)) if m.group(2) else lo
        wanted.update(range(lo, hi + 1))
    return wanted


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


def repository_name(cwd):
    """The name a condensed line gives a repository: its origin URL's
    last part without `.git`, else its top-level directory's name -- a
    worktree checkout's directory is often a branch name, so the URL
    comes first."""
    rc, out = git(['config', '--get', 'remote.origin.url'], cwd)
    url = out.strip().rstrip('/') if rc == 0 else ''
    if url:
        name = re.split(r'[/:]', url)[-1]
        if name.endswith('.git'):
            name = name[:-4]
        if name:
            return name
    rc, out = git(['rev-parse', '--show-toplevel'], cwd)
    return os.path.basename(out.strip()) if rc == 0 and out.strip() else os.path.basename(cwd)


def resolve_release(path, value, repo=None):
    """('tag' | 'commit', value) for a --release the repository holding
    path resolves -- or, with repo, the repository at that path, the
    value then naming it (`v0.11.0 in claude-workstream-kit`); a Refusal
    otherwise. A tag that did not exist once passed unchecked into a
    line reading `Shipped in`, and a project workstream's Decisions land
    in commits rather than releases, so the line is worded by kind:
    `Shipped in <tag>`, `Landed at <sha>`. A workstream stewarding
    another repository ships its Decisions in THAT repository's tags,
    which the guard refused, so the only line it could write was a
    true and misleading `Landed at` an install commit."""
    cwd = os.path.abspath(repo) if repo else os.path.dirname(os.path.abspath(path))
    where = "%s at %s" % ("the --release-repo", repo) if repo else "this repository"
    if repo and not os.path.isdir(cwd):
        raise Refusal("--release-repo %s is not a directory" % repo)
    rc, out = git(['tag', '-l', '--', value], cwd)
    if rc != 0:
        raise Refusal("--release %s cannot be checked: %s is not a git repository" % (value, where))
    suffix = " in %s" % repository_name(cwd) if repo else ""
    if out.strip() == value:
        return 'tag', value + suffix
    rc, out = git(['rev-parse', '--verify', '--quiet', value + '^{commit}'], cwd)
    if rc == 0 and out.strip():
        return 'commit', value + suffix
    raise Refusal("--release %s is neither a tag nor a commit %s resolves" % (value, where))


# A later paragraph that corrects or qualifies the Decision: the kept
# first paragraph alone would read as current where this one says it is
# not: a dropped `OVERTAKEN <date>` paragraph left the kept one naming a
# commit range it had said was no longer the public one.
CORRECTION_RE = re.compile(
    r"^[*_(~\s]*(?:THIS\s+)?(?:OVERTAKEN|SUPERSEDED|SUPERSEDES|AMENDED|AMENDS|REVISED|CORRECTED|CORRECTION|"
    r"RESULT|REVERSED|WITHDRAWN|RETRACTED|OVERRIDDEN|REOPENED|RESOLVED|EXTENDED)\b")
SUB_HEADING_RE = re.compile(r"^#{1,6}\s")


def paragraphs(ls):
    """The non-blank runs of ls, in order."""
    out, cur = [], []
    for l in ls:
        if l.strip():
            cur.append(l)
        elif cur:
            out.append(cur)
            cur = []
    if cur:
        out.append(cur)
    return out


def decision_skip(bl):
    """Why a Decision block must be left whole, or None: it holds a
    sub-heading, which the condensed form would drop and the structure
    check then refused the WHOLE run over (`structure changed`); a later
    paragraph opens on a correction marker; or its first paragraph does
    not end a sentence."""
    subs = [l.strip() for l in bl[1:] if SUB_HEADING_RE.match(l)]
    if subs:
        return "holds sub-headings (%s); condense it by hand" % subs[0][:50]
    paras = paragraphs(bl[1:])
    for dp in paras[1:]:
        t = flat(' '.join(dp))
        if CORRECTION_RE.match(t):
            return ("a later paragraph corrects or qualifies the one the condensation keeps (%s); condense "
                    "it by hand or --keep it" % t[:60])
    if len(paras) > 1:
        first = flat(' '.join(paras[0]))
        if not (SENTENCE_END_RE.search(first) or first.endswith((':', ')', '~~'))):
            return "its first paragraph does not end a sentence (...%s)" % first[-40:]
    return None


def condense_decisions(lines, wanted, release, mark, kind='tag', held=None, keep=()):
    """Condense each wanted Decision. One that LIVE content cites -- an
    open task, gate line, the critical path, an open criterion or an
    unresolved Open Question in this file, or another workstream file's
    live content homed here -- is left whole and reported, as `records`
    leaves a record: a drain named 31 Decisions shipped by its build
    tag, and 12 of them were still cited by open work, some by open
    gates, whose reader would have had to fetch the tag for the detail.
    `--keep D<n>` leaves any Decision whole."""
    start, end, preamble, blocks = decision_blocks(lines)
    held = held or {}
    present = {n for n, _ in blocks}
    missing = sorted(wanted - present)
    condensed = 0
    saved = 0
    skipped = 0
    kept = 0
    entries = []
    # One absent number is that entry's problem, not the run's: a range
    # named one Decision that was not there and nothing else condensed.
    for n in missing:
        entries.append("SKIPPED D%d: no Decision heading with this number" % n)
        skipped += 1
    new_blocks = []
    for n, bl in blocks:
        bl = strip_blank(bl)
        did = "D%d" % n
        if n in wanted and did in keep:
            entries.append("KEPT %s: --keep" % did)
            kept += 1
        elif n in wanted and did in held and not already_condensed(" ".join(bl)):
            where, sentence, _how = held[did]
            entries.append("SKIPPED %s: cited by live content at %s: %s -- re-point that citation, or "
                           "--keep it" % (did, where, sentence))
            skipped += 1
        elif n in wanted and not already_condensed(" ".join(bl)) and decision_skip(bl):
            entries.append("SKIPPED %s: %s" % (did, decision_skip(bl)))
            skipped += 1
        elif n in wanted and not already_condensed(" ".join(bl)):
            head = bl[0]
            rest = bl[1:]
            while rest and rest[0].strip() == "":
                rest = rest[1:]
            para = []
            for l in rest:
                if l.strip() == "":
                    break
                para.append(l)
            if not any(l.strip() for l in rest[len(para):]):
                # One paragraph only: already at or under the condensed
                # form. Adding the release line would GROW it (four
                # such Decisions gained 114 bytes each on a dry run).
                # Reported, as `records` reports a note already at its
                # form: a run naming seven Decisions that reported five
                # did not account for the two it passed over.
                entries.append("SKIPPED %s: one paragraph, already at the condensed form; left whole" % did)
                skipped += 1
                new_blocks.append((n, bl))
                continue
            verb = "Shipped in" if kind == 'tag' else "Landed at"
            tail = "%s %s. %s; full text in git before that commit." % (verb, release, mark)
            cond = [head] + para + [tail]
            before_b = sum(len(l) + 1 for l in bl)
            after_b = sum(len(l) + 1 for l in cond)
            saved += before_b - after_b
            condensed += 1
            line = entry_line("D%d" % n, before_b, after_b, head)
            # Every paragraph the condensation drops is named, as
            # `learnings` names a dropped follow-on: a run that dropped
            # a correction printed only the byte figure.
            for dp in paragraphs(rest[len(para):]):
                line += " [drops paragraph: %s]" % flat(' '.join(dp))[:60]
            entries.append(line)
            bl = cond
        elif n in wanted:
            entries.append("SKIPPED %s: already condensed (its marker); left whole" % did)
            skipped += 1
        new_blocks.append((n, bl))
    # Restored to numeric order in the section's OWN direction, and only
    # by a run that condensed something: a run that condensed nothing
    # moved a newest-first section of 1,238 lines into ascending order,
    # reported only as `reordered=yes`. The direction is the majority of
    # adjacent pairs, ties ascending.
    order_before = [n for n, _ in new_blocks]
    pairs = list(zip(order_before, order_before[1:]))
    newest_first = sum(a > b for a, b in pairs) > sum(a < b for a, b in pairs)
    if condensed:
        new_blocks.sort(key=lambda t: t[0], reverse=newest_first)
    reordered = order_before != [n for n, _ in new_blocks]
    rebuilt = strip_blank(preamble)
    for _n, bl in new_blocks:
        if rebuilt:
            rebuilt.append("")
        rebuilt.extend(bl)
    rebuilt.append("")
    report = "decisions_condensed=%d bytes_saved=%d reordered=%s order=%s skipped=%d kept=%d" % (
        condensed, saved, "yes" if reordered else "no", "newest-first" if newest_first else "ascending",
        skipped, kept)
    return lines[:start + 1] + rebuilt + lines[end:], report, entries


def run_condense(path, do_tasks, decisions, release, date, dry, keep=(), release_repo=None):
    """The shipped script's whole run, kept for the forwarding shim:
    records unless --no-tasks, then the named Decisions, one report."""
    text = load(path)
    lines = text.split("\n")
    mark = "Condensed %s at extract" % date
    report = []
    entries = []
    try:
        if do_tasks:
            ctx = condense_context(path, lines, keep)
            done = {m.group(2) for m in (DONE_RE.match(l) for l in lines) if m}
            ctx.held = note_citations(ctx.root, ctx.path, lines, done - ctx.keep, live=True)
            for k in sorted(ctx.keep - done):
                entries.append("KEPT %s: no completed record with this ID, nothing to keep" % k)
            # A record held only by another record's note loses its hold
            # when this run condenses that note, so a second run used to
            # condense what the first held, and a reviewer of the first
            # dry run approved less than the drain wrote. Narrow the held
            # set to what the condensed output still cites, and condense
            # the input again, until it stops changing: the first run
            # writes what a second would.
            first = dict(ctx.held)
            for _round in range(10):
                out, r, ents = condense_records(lines, mark, ctx)
                still = note_citations(ctx.root, ctx.path, out, set(ctx.held), live=True)
                narrowed = {k: v for k, v in ctx.held.items() if k in still}
                if len(narrowed) == len(ctx.held):
                    break
                ctx.held = narrowed
            for k in sorted(set(first) - set(ctx.held)):
                where, sentence, _how = first[k]
                entries.append("RELEASED %s: held only by %s, a note this run condenses: %s" % (k, where, sentence[:120]))
            lines = out
            report.append(r)
            entries.extend(ents)
        if decisions is not None:
            kind, release = resolve_release(path, release, release_repo)
            wanted = parse_decisions(decisions)
            dkeep = {k for k in keep if re.fullmatch(r"D[0-9]+", k)}
            dctx = condense_context(path, lines)
            cited = note_citations(dctx.root, dctx.path, lines, {"D%d" % n for n in wanted} - dkeep, live=True,
                                   active_any=True)
            held = {k: v for k, v in cited.items() if v[2] in ('live', 'active')}
            for k in sorted(dkeep - {"D%d" % n for n in wanted}):
                entries.append("KEPT %s: not among --decisions, nothing to keep" % k)
            lines, r, ents = condense_decisions(lines, wanted, release, mark, kind, held, dkeep)
            report.append(r)
            entries.extend(ents)
    except Refusal as e:
        sys.stderr.write("%s: %s in %s\n" % (PROG, e, path))
        return 1
    return finish(path, text, "\n".join(lines), dry, report, entries)


def cmd_records(args):
    rest, o = parse_options(args, flags=('--write',), values=('--date',), multi=('--keep',))
    if len(rest) != 1:
        usage("records takes exactly one workstream.md")
    for k in o['--keep']:
        if not re.fullmatch(r"#(?:" + TASK_ID_FORM + "|" + GATE_ID_FORM + ")", k):
            usage("--keep %r is not a task ID (#XX-N)" % k)
    return run_condense(rest[0], True, None, None, o['--date'] or datetime.date.today().isoformat(),
                        not o['--write'], o['--keep'])


def cmd_decisions(args):
    rest, o = parse_options(args, flags=('--write',), values=('--date', '--decisions', '--release', '--release-repo'),
                            multi=('--keep',))
    if len(rest) != 1:
        usage("decisions takes exactly one workstream.md")
    if o['--decisions'] is None or o['--release'] is None:
        usage("decisions needs --decisions and --release")
    for k in o['--keep']:
        if not re.fullmatch(r"D[0-9]+", k):
            usage("--keep %r is not a Decision ID (D<n>)" % k)
    return run_condense(rest[0], False, o['--decisions'], o['--release'],
                        o['--date'] or datetime.date.today().isoformat(), not o['--write'], o['--keep'],
                        o['--release-repo'])


# --- learnings: terminal entries condense to statement plus disposition -----

LEARNING_PREFIX_RE = re.compile(r'^- (L[0-9]+ \([^)]*\):)\s*(.*)$', re.S)


# A leading sentence that says where the entry came from rather than
# what it found: `Carried from tag ws/<name>.` Taken as the statement,
# it condensed an entry to its provenance and dropped the insight.
# An integration target where an author writes one: the rule's form,
# `integration target: <where>` (plural and emphasised alike), a
# sentence opening on the phrase, or the phrase with its pointer straight
# after it (`integration target #QX-4`, `` integration target `docs/x` ``).
# A passing mention -- `(an integration target named and never acted
# on)`, `its integration target is writable` -- is no target: kept as
# one, it refused the entry over a sentence the author could not find.
TARGET_RE = re.compile(
    r"integration\s+targets?\b\**\s*:|^[-*_ (]*integration\s+targets?\b"
    r"|integration\s+targets?\s+(?:is\s+|was\s+)?(?:#[A-Z]|`|(?:" + WS_TYPES + r")/)", re.I)
PROVENANCE_RE = re.compile(
    r'^(?:Carried|Moved|Lifted|Copied|Received|Imported|Ported|Brought)\b.*\b(?:from|at|in)\b', re.I)


def prose_spans(text):
    """[(start, end)] of text's sentences. A sentence ends at `.`, `!`
    or `?` before whitespace -- never inside a code span, and never when
    the next word starts lower case: the shared splitter cut a kept
    sentence at an unquoted `%G? ` and at `e.g. `, and a condensed
    Learning ended mid-sentence."""
    spans = []
    code = False
    start = 0
    i = 0
    n = len(text)
    while i < n:
        c = text[i]
        if c == '`':
            code = not code
        elif not code and c in '.!?' and i + 1 < n and text[i + 1].isspace():
            j = i + 1
            while j < n and text[j].isspace():
                j += 1
            if j < n and not text[j].islower():
                spans.append((start, i + 1))
                start = j
                i = j
                continue
        i += 1
    if start < n:
        spans.append((start, n))
    return [(s, e) for s, e in spans if text[s:e].strip()]


def prose_sentences(text):
    text = text.strip()
    return [text[s:e].strip() for s, e in prose_spans(text)]


def prose_span(text, offset):
    for s, e in prose_spans(text):
        if s <= offset < e:
            return s, e
    return 0, len(text)


# A kept sentence that points BACK -- `Integration target: that task.`,
# `received there` -- names nothing once the sentence before it is
# dropped, and still reads as a routing. The nouns are a list and not
# `that` before any word: over every consumer's Learnings on 2026-11-29
# the list with the parts of a document added (`that sentence`, `that
# section`, `this check`) newly flagged 7 entries, each a real pointer,
# while `that` before any word flagged 57, nearly all a relative
# `that` (`a task that has`) or `this session`.
BACKREF_RE = re.compile(
    r"\b(?:that|this|the same|the above)\s+(?:task|item|file|commit|workstream|project|handoff|entry|"
    r"decision|gate|issue|rule|skill|one|place|destination|target|repository|repo|"
    r"sentence|paragraph|line|clause|note|section|passage|text|wording|change|fix|finding|check|test|"
    r"step|move|report|question|point|case|bullet|phrase|marker|learning|record)s?\b"
    r"|\bthere\b(?!\s+(?:is|are|was|were|will|would|has|have|had|being|be)\b)|\babove\b", re.I)
# `it` points back only as a kept sentence's SUBJECT -- opening it, or
# right after its marker and date (`VERIFIED 2026-01-04: it does;`) --
# whose antecedent sat in the sentence before; `it` as an object (`the
# task line now names it`) refers inside its own sentence.
IT_SUBJECT_RE = re.compile(
    r"^[*_]*(?:(?:" + "|".join(re.escape(m) for m in TERMINAL_MARKERS + DEFERRED_MARKERS + ADDENDUM_MARKERS)
    + r")[*_]*(?:\s+(?:on\s+)?20[0-9]{2}-[0-9]{2}-[0-9]{2}\b)?[*_]*[:,]?\s+)?(it(?:'s)?)\b", re.I)
# A kept sentence whose predecessor is dropped stands alone only when it
# opens on what it is kept FOR -- a disposition marker or an integration
# target. A word list of anaphors kept missing the next one: a count
# (`all three`), a connective (`And`), a distributive subject (`Each
# was caught`) each condensed with `skipped=0`, so the test is inverted.
KEPT_OPENER_RE = re.compile(
    r"^[-*_ (]*(?:(?:" + "|".join(re.escape(m) for m in TERMINAL_MARKERS + DEFERRED_MARKERS + ADDENDUM_MARKERS)
    + r")\b|(?:integration\s+)?targets?\b)", re.I)
# A count that refers back names its members only in the dropped text,
# even inside a sentence the opener test lets stand.
COUNT_BACKREF_RE = re.compile(
    r"\b(?:all (?:two|three|four|five|six|seven|eight|nine|ten)|both|the (?:two|three|four|five)"
    r"|each of (?:them|these|those)|either|neither|the former|the latter|the rest|the others?)\b", re.I)
# Where a finding lives: a file -- a name with an extension, or a
# backticked directory ending in `/` -- a commit-shaped hash (a digit
# and a letter), a URL. When the kept sentences name none and a dropped
# one does, that sentence was the only record of where the insight
# went: `... recorded as V8 in `reference/x.md`.` condensed away with
# skipped=0. A branch, a workstream name or a slash command is not one.
LOCATION_RE = re.compile(
    r"`[^`\s]+/`"
    r"|(?<![\w/.-])[\w./~-]*[\w-]\.(?:md|py|sh|json|txt|ya?ml|toml|html|js|ts|css|csv)\b"
    r"|\b(?=[0-9a-f]*[0-9])(?=[0-9a-f]*[a-f])[0-9a-f]{7,40}\b|https?://\S+")
# `this workstream` and `this project` name the file's own home, not a
# sentence before: an integration target reading `this workstream, at
# #G-XX` routes somewhere real.
SELF_REF_RE = re.compile(r"\bthis\s+(?:workstream|project|repository|repo)\b", re.I)


def condense_learning(text):
    """The condensed joined text of one Learning block, or None; the
    reading is condense_learning_why's."""
    return condense_learning_why(text)[0]


def sentence_index(spans, offset):
    """The index of the span holding offset, or None."""
    for i, (s, e) in enumerate(spans):
        if s <= offset < e:
            return i
    return None


def marker_sentences(body, spans):
    """The indices of the sentences carrying a disposition marker,
    terminal or deferred, in order."""
    blanked = blank_strikes(body)
    found = {sentence_index(spans, m.start())
             for m in marker_counts(blanked, TERMINAL_RE) + marker_counts(blanked, DEFERRED_RE)}
    return sorted(i for i in found if i is not None)


def condense_learning_why(text):
    """(condensed, None) for one Learning block; (None, reason) when it
    must stay whole and the report says why; (None, None) when the
    entry is not terminal, is struck, or is already that short. The
    statement is the first sentence, or the first two when the first is
    provenance; the disposition is the sentence of EVERY disposition
    marker the entry carries, terminal or deferred, in its place -- an
    entry that ran QUEUED, APPLIED, VERIFIED once condensed to its
    VERIFIED sentence alone, and kept a target sentence the dropped
    APPLIED sentence had corrected. An EXTENDED written after the last
    terminal marker is new matter the disposition does not carry, and
    the entry is left whole. Every sentence naming an integration
    target is kept too, in its place: a real entry's disposition read
    `APPLIED 2026-09-22.` alone, and the target sentence -- which in
    another entry was also the insight itself -- was the only record of
    where it went. A kept sentence after a dropped one must open on a
    disposition marker or an integration target, and one that points
    back (`that task`, `there`, `all three`) at a sentence the condensation would drop
    leaves the entry whole: a target reading `Integration target: that
    task.` routed to nothing."""
    if disposition(text) != 'terminal':
        return None, None
    m = LEARNING_PREFIX_RE.match(text)
    if not m:
        return None, None
    prefix, body = m.group(1), m.group(2).strip()
    spans = prose_spans(body)
    sentences = [body[s:e].strip() for s, e in spans]
    if len(sentences) <= 1:
        return None, None
    blanked = blank_strikes(body)
    marks = marker_counts(blanked, TERMINAL_RE)
    if not marks:
        return None, None
    last = marks[-1]
    if any(a.start() > last.start() for a in marker_counts(blanked, ADDENDUM_RE)):
        return None, None
    markers = set(marker_sentences(body, spans))
    lead = set(range(2 if PROVENANCE_RE.match(sentences[0]) else 1))
    keep = set(lead)
    keep.update(i for i, x in enumerate(sentences) if TARGET_RE.search(x) and not ADDENDUM_RE.match(x))
    keep |= markers
    for i in sorted(keep):
        if i in lead or i == 0 or (i - 1) in keep:
            continue
        x = sentences[i]
        ref = (BACKREF_RE.search(SELF_REF_RE.sub('', x)) or IT_SUBJECT_RE.match(x)
               or COUNT_BACKREF_RE.search(x))
        if ref:
            word = ref.group(ref.lastindex or 0)
            return None, ("a kept sentence points back (%r) at one the condensation drops: %s"
                          % (word, x[:80]))
        if not KEPT_OPENER_RE.match(x):
            why = ("it names the integration target (%s)" % TARGET_RE.search(x).group(0).strip()
                   if TARGET_RE.search(x) and i not in markers else "it carries a disposition marker")
            return None, ("a kept sentence after a dropped one opens on neither a disposition marker"
                          " nor an integration target (kept because %s): %s" % (why, x[:80]))
    condensed = ' '.join(sentences[i] for i in sorted(keep))
    if condensed == body or len(condensed) >= len(body):
        return None, None
    if not LOCATION_RE.search(condensed):
        for i, x in enumerate(sentences):
            loc = None if i in keep else LOCATION_RE.search(x)
            if loc:
                return None, ("a dropped sentence names where the finding lives (%s) and no kept one"
                              " names a file or commit: %s" % (loc.group(0)[:60], x[:80]))
    return '- ' + prefix + ' ' + condensed, None


def learning_loss(before, after):
    """What a condensed Learning lost that it must keep, or None: its
    statement (the first sentence that is not provenance, whole), every
    sentence naming its integration target, and the whole sentence of
    every disposition marker it carries. The structure fingerprint sees
    headings and checkboxes only, so a condensation that kept the wrong
    sentences passed it."""
    m = LEARNING_PREFIX_RE.match(before)
    body = m.group(2).strip() if m else before
    spans = prose_spans(body)
    sentences = [body[s:e].strip() for s, e in spans]
    stmt = next((x for x in sentences if not PROVENANCE_RE.match(x)), None)
    if stmt and not ADDENDUM_RE.match(stmt):
        if stmt not in after:
            return "its statement (%s ...)" % ' '.join(stmt.split()[:6])
    for x in sentences:
        if TARGET_RE.search(x) and not ADDENDUM_RE.match(x) and x not in after:
            return "its integration target (%s ...)" % ' '.join(x.split()[:6])
    for i in marker_sentences(body, spans):
        if sentences[i] not in after:
            return "its disposition (%s)" % sentences[i][:60]
    return None


FENCE_RE = re.compile(r'^\s*(?:```|~~~|\|)')
# Another Learning's number in an entry's follow-on paragraph: the
# paragraph may be a note about the SECTION -- `(L18 is skipped in this
# file: ...)` -- that the fold reads as the entry's, so condensing the
# entry dropped the only record of why the number is unused and the
# next author minted it.
OTHER_LEARNING_RE = re.compile(r'(?<![\w#./-])L([0-9]+)\b')


def dropped_follow_ons(lid, tail, new):
    """([(paragraph opening, other Learning numbers)]) for each follow-on
    paragraph of a condensed entry whose opening the condensed text no
    longer carries."""
    out = []
    flat = ' '.join(new.split())
    for t in tail:
        para = ' '.join(t[2].split())
        if para[:40] in flat:
            continue
        others = sorted({int(n) for n in OTHER_LEARNING_RE.findall(para)} - {int(lid[1:])})
        out.append((para, ["L%d" % n for n in others]))
    return out


def condense_learnings(lines, keep=(), held=None):
    bounds = section_bounds(lines, "Learnings")
    if bounds is None:
        raise Refusal("no ## Learnings section")
    held = held or {}
    start, end = bounds
    section = lines[start + 1:end]
    out = []
    condensed = 0
    saved = 0
    skipped = 0
    kept = 0
    follow_on = 0
    entries = []
    blocks = fold_blocks(section)
    consumed = 0
    i = 0
    while i < len(blocks):
        bstart, kind, text, raw = blocks[i]
        i += 1
        idx = bstart - 1
        out.extend(section[consumed:idx])
        consumed = idx + len(raw)
        if kind == 'item' and LEARNING_RE.match(raw[0]):
            lid = "L" + LEARNING_RE.match(raw[0]).group(1)
            tail, stop, i = learning_tail(section, blocks, i, consumed)
            if tail:
                raw = section[idx:stop]
                consumed = stop
                text = ' '.join([text] + [t[2] for t in tail])
            if tail and any(FENCE_RE.match(l) for t in tail for l in t[3]):
                new, why = None, None
                if disposition(text) == 'terminal':
                    why = "a follow-on paragraph holds a code block or table, which a re-wrap would break"
            else:
                new, why = condense_learning_why(text)
            drops = dropped_follow_ons(lid, tail, new) if (tail and new is not None) else []
            section_notes = [(p, o) for p, o in drops if o]
            if section_notes:
                p, o = section_notes[0]
                why = ("a follow-on paragraph names %s, another Learning's number, and may be a note about "
                       "the section that condensing would drop: %s" % (", ".join(o), p[:80]))
                new = None
            if new is not None and lid in keep:
                entries.append("KEPT %s: --keep" % lid)
                kept += 1
                new = None
            elif new is not None and lid in held:
                why = "cited as its note by %s: %s" % held[lid][:2]
                new = None
            if why:
                entries.append("SKIPPED %s: %s" % (lid, why))
                skipped += 1
            if new is not None:
                lost = learning_loss(text, new)
                if lost:
                    entries.append("SKIPPED %s: fails a structural check, left whole: the condensation would "
                                   "lose %s" % (lid, lost))
                    skipped += 1
                    out.extend(raw)
                    continue
                wrapped = wrap(new, 70, indent='  ')
                before_b = sum(len(l) + 1 for l in raw)
                after_b = sum(len(l) + 1 for l in wrapped)
                saved += before_b - after_b
                condensed += 1
                follow_on += len(tail)
                lm = LEARNING_RE.match(raw[0])
                line = entry_line("L" + lm.group(1), before_b, after_b, wrapped[0])
                for p, _o in drops:
                    line += " [drops follow-on paragraph: %s]" % p[:60]
                entries.append(line)
                out.extend(wrapped)
                continue
        out.extend(raw)
    out.extend(section[consumed:])
    before = sum(1 for l in section if LEARNING_RE.match(l))
    after = sum(1 for l in out if LEARNING_RE.match(l))
    if before != after:
        raise Refusal("Learnings count changed %d->%d" % (before, after))
    report = "learnings_condensed=%d bytes_saved=%d learnings=%d skipped=%d kept=%d follow_on_paragraphs=%d" % (
        condensed, saved, after, skipped, kept, follow_on)
    return lines[:start + 1] + out + lines[end:], report, entries


def cmd_learnings(args):
    rest, o = parse_options(args, flags=('--write',), values=('--date',), multi=('--keep',))
    if len(rest) != 1:
        usage("learnings takes exactly one workstream.md")
    for k in o['--keep']:
        if not re.fullmatch(r"L[0-9]+", k):
            usage("--keep %r is not a Learning ID (L<n>)" % k)
    path = rest[0]
    text = load(path)
    try:
        lines = text.split("\n")
        ctx = condense_context(path, lines, o['--keep'])
        lids = {"L" + m.group(1) for m in (LEARNING_RE.match(l) for l in lines) if m}
        held = note_citations(ctx.root, ctx.path, lines, lids - ctx.keep)
        lines, report, entries = condense_learnings(lines, ctx.keep, held)
    except Refusal as e:
        sys.stderr.write("%s: %s in %s\n" % (PROG, e, path))
        return 1
    return finish(path, text, "\n".join(lines), not o['--write'], [report], entries)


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
QUALIFIER_RE = re.compile(
    r"\b(?:REHOMED|RE-HOMED|RESCOPED|SKIPPED|MOVED|SUPERSEDED|DROPPED|WITHDRAWN|ABANDONED|DEFERRED|NOT DONE|"
    r"CLOSED AS|WONTFIX|MOOT|ABSORBED|CANCELL?ED|PARTIAL)\b|\bCorrections?\b|"
    r"(?i:\bpremise\b|\bwas wrong\b|\bis wrong\b|\bdid not hold\b)")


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
    first = note_citations(root, p, lines, {f[0] for f in found}, live=True)
    held = dict(first)
    while True:
        new, cuts = elided(held)
        still = note_citations(root, p, new, set(held), live=True)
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
              "no_note=%d" % len(bare), "already_elided=%d" % len(pointed)]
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
KNOWN_SECTIONS = ('## Purpose', '## Backlog', '## Decisions', '## Learnings',
                  '## Open Questions', '## Deletion Criteria', '## Archive')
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

    IDs are per-workstream, so in ANOTHER file a bare-ID match is a
    reference to this workstream only when its home says so: the home
    written right after the ID (`D2 in maintain/kit`), else the one home
    its sentence names. ACTIVE.md's home-less mentions belong to the
    workstream it points at. Every other home-less match is returned in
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
                    if is_id and not whole:
                        home = ID_HOME_RE.match(blanked, m.end())
                        if home:
                            homes = [home.group(1)]
                        else:
                            homes = sorted(set(CROSS_REF_WS_RE.findall(sentence)))
                        if homes:
                            if homes != [wid]:
                                continue  # another workstream's own ID, or a tag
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
                         "re-point a citing sentence as `#ID at %s (the gloss)`)\n"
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


def reflow_wrap(block):
    """The run rewrapped: each list item alone with a hanging indent,
    other lines joined under the indent of the first."""
    groups = []
    for l in block:
        if REFLOW_ITEM_RE.match(l) or not groups:
            groups.append([l])
        else:
            groups[-1].append(l)
    out = []
    for g in groups:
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
        # A continuation opening on a list marker reads as a new item:
        # move the break back a word.
        for i in range(1, len(wrapped)):
            for _ in range(40):
                head = wrapped[i][len(cont):].split(' ', 1)[0]
                if not REFLOW_ITEM_RE.match(head + ' '):
                    break
                prev = wrapped[i - 1].rstrip().split(' ')
                if len(prev) <= 1 or not ''.join(prev[:-1]).strip():
                    break
                wrapped[i - 1] = ' '.join(prev[:-1])
                wrapped[i] = cont + prev[-1] + ' ' + wrapped[i][len(cont):]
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
    runs = reflow_runs(lines)
    if o['--line'] is not None:
        if not re.fullmatch(r'[0-9]+', o['--line']):
            usage("--line %r is not a line number" % o['--line'])
        k = int(o['--line']) - 1
        hit = [r for r in runs if r[0] <= k < r[1]]
        if not hit:
            sys.stderr.write("%s: line %s is blank, a heading, the frontmatter or past the end; no paragraph to reflow\n"
                             % (PROG, o['--line']))
            return 1
    else:
        needle = ' '.join(o['--at'].split())
        hit = [r for r in runs if needle in ' '.join(' '.join(lines[r[0]:r[1]]).split())]
        if len(hit) != 1:
            sys.stderr.write("%s: --at %r is held by %d paragraph(s)%s; name one with --line\n" % (
                PROG, o['--at'], len(hit), (": lines " + ", ".join("%d-%d" % (s + 1, e) for s, e, _f in hit)) if hit else ""))
            return 1
    s, e, fenced = hit[0]
    block = lines[s:e]
    where = "lines %d-%d" % (s + 1, e)
    why = None
    if fenced:
        why = "it is or holds a fenced block"
    elif any(REFLOW_BOX_RE.match(l) for l in block):
        why = "it holds a checkbox line, which stays one line"
    elif any(l.lstrip().startswith('|') for l in block):
        why = "it holds a table row"
    elif section_of(lines, s) in ('Backlog', 'Deletion Criteria') and block[0][:1].isspace():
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
    'records': cmd_records,
    'decisions': cmd_decisions,
    'learnings': cmd_learnings,
    'elide': cmd_elide,
    'rotate': cmd_rotate,
    'archive': cmd_archive,
    'reflow': cmd_reflow,
}


def main():
    argv = sys.argv[1:]
    if argv and argv[0] in ('-h', '--help'):
        sys.stdout.write(__doc__)
        sys.exit(0)
    if not argv or argv[0] not in COMMANDS:
        usage("sub-command required: %s" % ", ".join(COMMANDS))
    sys.exit(COMMANDS[argv[0]](argv[1:]))


if __name__ == '__main__':
    main()
