"""workstream_state.py -- what the kit's two state scripts share.

The folder that turns a hard-wrapped state file into blocks, the patterns
the record derives its fields from, the disposition-marker rule, the
structure fingerprint a rewrite asserts before writing, and the small
git and path helpers. Imported by workstream-record.py (measures) and
workstream-rewrite.py (rewrites); standard library only.

The state-file format is two-shaped and everything here reads both
shapes: backlog lines and deletion criteria are one line each, so their
COUNTS anchor at line start; every prose section is hard-wrapped at
roughly 70 columns, so anything reading prose -- a hold, a marker, a
citation -- reads a folded BLOCK, a line plus its continuation lines,
never a single line. Reading a wrapped construct one line at a time
returns a false empty, which is what six consumers reported at once.
"""

import glob
import os
import re
import subprocess
import sys

# --- patterns -----------------------------------------------------------

TOTAL_OPEN_RE = re.compile(r'^ *- \[ \] #')
GATE_LINE_RE = re.compile(r'^ *- \[ \] #G-')
DONE_LINE_RE = re.compile(r'^ *- \[[xX]\] #')
DONE_GATE_RE = re.compile(r'^ *- \[[xX]\] #G-')
CHECKBOX_RE = re.compile(r'^ *- \[[ xX]\] ')
# The task-ID grammar, in one place. A phase code starts with a letter
# and may carry digits (`#W3-1`, `#P2-6d`, the gate `#G-W3a`), matching
# what PHASE_HEADING_RE accepts for the heading `### Name (W3)`: a code
# the heading parser accepts and the task parser refuses is a task that
# every ID-reading tool silently drops while the hook still counts it.
TASK_ID_FORM = r'[A-Z][A-Z0-9]*-[0-9]+[a-z]?'
GATE_ID_FORM = r'G-[A-Z][A-Z0-9]*[a-z]?'
CHECKBOX_ID_RE = re.compile(r'^ *- \[([ xX])\] (#[A-Za-z][A-Za-z0-9]*-[0-9]+[a-z]?|#G-[A-Za-z0-9]+)')
# A checkbox line that OPENS with an ID-shaped token CHECKBOX_ID_RE still
# cannot parse (`#P8-V`): reported by `record` rather than dropped.
CHECKBOX_HASH_RE = re.compile(r'^ *- \[[ xX]\] (#[A-Za-z][A-Za-z0-9]*-[\w-]*)')
DELETION_OPEN_RE = re.compile(r'^ *- \[ \]')
DELETION_DONE_RE = re.compile(r'^ *- \[[xX]\]')
LEARNING_RE = re.compile(r'^- (?:~~)?L([0-9]+)')
OQ_RE = re.compile(r'^- (?:~~)?OQ-([0-9]+)')
DECISION_HEADING_RE = re.compile(r'^### D([0-9]+)\b')
# An ENTRY -- a Learning, an Open Question, a Decision -- as it is
# written where it lives: the ID, struck or not, then ` (` or `: `.
# Narrower than the patterns above on purpose: a list item inside a
# Decision reading `- L4's bug ...` mentions L4 and is not one. Over 104
# real workstream files this form matched 2,272 entries and nothing
# else (measured 2026-11-11). ENTRY_HOMES names the section each belongs under.
ENTRY_FORMS = (
    ('Learning', re.compile(r'^- (?:~~)?(L[0-9]+)(?:~~)?(?: \(|: )'), '## Learnings'),
    ('Open Question', re.compile(r'^- (?:~~)?(OQ-[0-9]+)(?:~~)?(?: \(|: )'), '## Open Questions'),
    ('Decision', re.compile(r'^### (?:~~)?(D[0-9]+)(?:~~)?(?: \(|: )'), '## Decisions'),
)
# A phase heading is `### <Name> (<XX>)` or `### <Name> (<XX> / <YY>)`;
# text after the code ("-- retired", "-- rollout residue") is tolerated,
# since real files carry it, and so is a multi-code heading.
PHASE_HEADING_RE = re.compile(
    r'^###\s+(.+?)\s*\(([A-Za-z0-9]+(?:\s*/\s*[A-Za-z0-9]+)*)\)'
)
TOP_HEADING_RE = re.compile(r'^##\s')
ANY_HEADING_RE = re.compile(r'^#{1,6}\s')
LIST_ITEM_RE = re.compile(r'^ *(?:[-*+]|[0-9]+\.) ')
TASK_CODE_RE = re.compile(r'#(?:G-)?([A-Z][A-Z0-9]*)-?')

DATE = r'[0-9]{4}-[0-9]{2}-[0-9]{2}'
DATE_RE = re.compile(r'\b' + DATE + r'\b')
# Gate markers are the DATED forms the rule names. A bare word is a
# mention -- a build note quoting "the SATISFIED sentence" -- and a date is
# what turns a mention into a marking.
SATISFIED_MARK_RE = re.compile(
    r'\b(?:SATISFIED|READY|criterion is met) ' + DATE
)
# A STANDING criterion's re-check stamps. HOLDS is a clean re-check; a
# BREACH is one that found the condition false, and is written `FAILS
# <date>` -- the negations `DOES NOT HOLD <date>` and `NO LONGER HOLDS
# <date>` are read the same way, since an author who reaches for one is
# recording a breach, and HOLDS_RE must not read the second as a hold.
# Before the breach forms existed a breached criterion scored as never
# re-checked or as holding, depending only on which negation was written.
HOLDS_RE = re.compile(r'(?<!NO LONGER )(?<!NOT )\bHOLDS (' + DATE + ')')
BREACH_RE = re.compile(r'\b(?:FAILS|DOES NOT HOLD|NO LONGER HOLDS) (' + DATE + ')')
# A criterion that has NEVER held is stamped `UNESTABLISHED <date>`: its
# instrument is not written yet, or it was checked and the work that makes
# it true is still in the backlog. Neither is overdue nor breached, and
# reading either way sent sessions to a drain that could not help, so the
# stamp is counted apart. Once the condition first holds, a newer HOLDS
# outranks it like any stamp.
UNESTABLISHED_RE = re.compile(r'\bUNESTABLISHED (' + DATE + ')')


def standing_state(text):
    """(latest, breach) for a STANDING criterion block's text: `latest`
    is the NEWEST stamp date of either kind, or None when the block
    carries none; `breach` is the newest breach date when it is at least
    as new as the newest HOLDS, else None. The newest date wins whatever
    the order the stamps were written in -- ISO dates compare as strings
    -- since authors stamp newest-first and oldest-first alike and the
    textually last stamp scored a criterion re-checked today by its
    oldest date. A breach and a hold on the same day read as a breach:
    the order within a day is not recoverable, and the false alarm is
    the cheaper mistake."""
    holds = HOLDS_RE.findall(text)
    breaches = BREACH_RE.findall(text)
    newest_hold = max(holds) if holds else None
    newest_breach = max(breaches) if breaches else None
    stamps = [d for d in (newest_hold, newest_breach) if d]
    latest = max(stamps) if stamps else None
    breach = newest_breach if newest_breach and (newest_hold is None or newest_breach >= newest_hold) else None
    return latest, breach


def standing_unestablished(text):
    """The date of a STANDING criterion's UNESTABLISHED stamp when that
    stamp is at least as new as every HOLDS and breach on the block,
    else None: a criterion that has never held reads as such until a
    newer re-check says otherwise."""
    marks = UNESTABLISHED_RE.findall(text)
    if not marks:
        return None
    newest = max(marks)
    latest, _breach = standing_state(text)
    return newest if latest is None or newest >= latest else None

# Holds: a hold VERB WITH ITS OBJECT, since the bare verb is ordinary
# prose -- "the two retired checkpoints held", "conditions that hold" --
# and 29 of 34 hits on one project were that. Word boundaries also
# exclude a hyphen, since `-` is a word boundary to the engine and
# `Held-out validation` is not a hold. A match whose clause is negated
# (`Nothing in this file is held by ...`) is dropped: a critical-path
# paragraph is exactly where a workstream says it is NOT held. A
# struck-through span (`~~...~~`) is blanked before matching, so a hold
# already retired in place does not count. Holds are also written as
# IMPERATIVE or TEMPORAL prose -- `Do not start before #X closes`, `Do
# not upgrade npm until OQ-3 resolves`, `stays deprioritized until P3
# ships`, `only after #X lands` -- and those are the holds most likely to
# rot, since no hold verb marks them; a human found two such by reading
# cross-references. `only after` counts only with a task or gate ID ahead
# in its clause: `orphans exist only after the text is set` is not a
# hold. Over the live blocks of 104 real workstream files (2026-11-11)
# these forms added 8 matches beside the 182 already found. Two forms
# carry their own negation, so the match starts AT it and the clause
# test, which reads only what precedes a match, keeps them: a negated
# subject, `Nothing runs ... until #QA-1 (...) and #QB-1 (...) are
# done`, and a negated object, `add no remote before #QA-1 (...) is
# decided`, the second only with a task or gate ID ahead and as an
# imperative opening its clause (`sat there with no task until #X` is
# narrative), the first never across a comma. `is not held
# until X closes` stays dropped: its negation precedes the match. A
# precondition stated from the gate's side (`must be decided before any
# remote is added`) is out of scope: no wording marks it. A conditional
# written with `once` -- `monthly once #PX-8 (...) is done` -- counts
# with a task or gate ID ahead and an event word, as `only after` does:
# `once` is a common word, and over 187 real state files (2026-12-18)
# the ID-less form added 40 matches, the ID form 12. `run once a month`
# names no event, and `once #PX-8 closed, the read began` is past tense.
# A DECIDING verb -- `until #PX-3 (the review) decides the form` -- is an
# event only with a task or gate ID as its subject, directly before it
# but for the ID's gloss and home: `rules` is also a noun (`after #PX-3
# (the rules review)`), and over 186 real state files (2026-12-24) the
# four verbs with no ID were mostly prose, while 25 of the 27 clauses
# with one had it as the subject, each read as a hold.
_HOLD_EVENT = r'(?:lands|closes|resolves|ships|(?:is|are) (?:done|decided|closed|resolved|merged|shipped))'
_HOLD_ID_AHEAD = r'(?=[^.;:]{0,80}#(?:[A-Z][A-Z0-9]*-[0-9]|G-[A-Z]))'
_HOLD_GLOSS = r'(?: \((?:[^()]|\([^()]*\)){0,200}\))?'
_HOLD_DECIDES = (r'(?:[^\s.;:,]+ ){0,6}?`?#(?:[A-Z][A-Z0-9]*-[0-9]+[a-z]?|G-[A-Z0-9]+)`?' + _HOLD_GLOSS +
                 r'(?: (?:in|at) [^\s,;()]+(?: [^\s,;()]+)?' + _HOLD_GLOSS + r')?'
                 r' (?:decides|rules|settles|approves)')
HOLD_RE = re.compile(
    r'(?<![\w-])(?:held (?:by|behind|until|pending|for|on|back)|'
    r'holds? (?:for|until|behind|pending|back))\b|blocked (?:by|on)|unblocks when|'
    r'\bwait(?:s|ing)? (?:for|on)\b|not before|sequenced after|'
    r'\bdo not (?:[\w-]+ ){1,3}?(?:before|until)\b|'
    r'\b(?:nothing|no [\w-]+) (?:[\w-]+ ){0,4}?until (?:' + _HOLD_DECIDES + r'|(?:[^\s.;:,]+ ){1,12}?' + _HOLD_EVENT + r')\b|'
    r'(?:^|(?<=[.;:(]\s)|(?<=--\s)|(?<=^-\s))[\w-]+ no (?:[\w-]+ ){0,3}?(?:before|until) ' + _HOLD_ID_AHEAD + r'|'
    r'\b(?:until|after|once) ' + _HOLD_DECIDES + r'\b|'
    r'\b(?:until|after) (?:[^\s.;:]+ ){1,8}?' + _HOLD_EVENT + r'\b|'
    r'\bonce ' + _HOLD_ID_AHEAD + r'(?:[^\s.;:]+ ){1,8}?' + _HOLD_EVENT + r'\b|'
    r'\bonly after (?=[^.;:]{0,60}#(?:[A-Z][A-Z0-9]*-[0-9]|G-[A-Z]))',
    re.IGNORECASE,
)
STRIKE_RE = re.compile(r'~~.*?~~', re.S)
NEGATION_RE = re.compile(r'\b(?:no|not|nothing|never|nor|neither|without)\b', re.IGNORECASE)
CLAUSE_SPLIT_RE = re.compile(r'[.;:]')

# The workstream types the rule names, in the one alternation every
# script builds its home pattern from. `docs` is a type and also an
# ordinary directory (`docs/sources.md`), so a `docs/<name>` match is a
# home only where the project has that workstream, live under
# .state/workstreams/docs/ or named in the archive ledger: is_home()
# decides, from the set load_docs_homes() fills at a script's entry.
# Left out of the alternation, a docs workstream had no reference form
# any script resolved, and an ID homed there scored as unhomed, or as
# the reading file's own ID where that file defined the same code.
WS_TYPES = r'(?:explore|feature|fix|project|maintain|docs)'
DOCS_HOMES = set()
ARCHIVE_DOCS_RE = re.compile(r'^- [0-9]{4}-[0-9]{2}-[0-9]{2} (docs/[a-z0-9-]+(?:\.[a-z0-9-]+)*)\b')


def load_docs_homes(root):
    """Fill DOCS_HOMES with the project's docs workstreams: each
    directory under .state/workstreams/docs/ and each docs/ name the
    archive ledger records. Idempotent; a root of None empties it."""
    DOCS_HOMES.clear()
    if not root:
        return
    base = os.path.join(root, '.state', 'workstreams')
    d = os.path.join(base, 'docs')
    if os.path.isdir(d):
        DOCS_HOMES.update('docs/' + n for n in os.listdir(d) if os.path.isdir(os.path.join(d, n)))
    ledger = os.path.join(base, 'ARCHIVE.md')
    if os.path.isfile(ledger):
        for line in read_lines(ledger):
            m = ARCHIVE_DOCS_RE.match(line)
            if m:
                DOCS_HOMES.add(m.group(1))


def is_home(name):
    """A `type/name` match names a workstream, except a `docs/` one the
    project does not have, which is a path."""
    return not name.startswith('docs/') or name.rstrip('`') in DOCS_HOMES


class HomeRE(object):
    """A compiled pattern whose matches are dropped when the home they
    capture fails is_home(); `groups` names where the home sits (the
    whole match by default; the first group that matched is read).
    Offers the methods the callers use, with re's signatures."""

    def __init__(self, pattern, groups=(0,)):
        self.rx = re.compile(pattern)
        self.pattern = self.rx.pattern
        self.groups = groups

    def _ok(self, m):
        for g in self.groups:
            v = m.group(g)
            if v is not None:
                return is_home(v)
        return True

    def finditer(self, text, pos=0, endpos=None):
        it = self.rx.finditer(text, pos) if endpos is None else self.rx.finditer(text, pos, endpos)
        return (m for m in it if self._ok(m))

    def search(self, text, pos=0, endpos=None):
        return next(iter(self.finditer(text, pos, endpos)), None)

    def _one(self, fn, text, pos, endpos):
        m = fn(text, pos) if endpos is None else fn(text, pos, endpos)
        return m if m and self._ok(m) else None

    def match(self, text, pos=0, endpos=None):
        return self._one(self.rx.match, text, pos, endpos)

    def fullmatch(self, text, pos=0, endpos=None):
        return self._one(self.rx.fullmatch, text, pos, endpos)

    def findall(self, text, pos=0, endpos=None):
        out = []
        for m in self.finditer(text, pos, endpos):
            if self.rx.groups == 0:
                out.append(m.group(0))
            elif self.rx.groups == 1:
                out.append(m.group(1))
            else:
                out.append(m.groups())
        return out


# Cross references: the type must not be the tail of a longer path or
# name (`ml-explore/mlx` is a repository, not `explore/mlx`), and a name
# may carry dots (`project/omlx-0.4.x-finalize`).
CROSS_REF_WS_RE = HomeRE(
    r'(?<![\w./-])' + WS_TYPES + r'/[a-z0-9-]+(?:\.[a-z0-9-]+)*'
)
CROSS_REF_TAG_RE = re.compile(r'(?<![\w./-])ws/[a-z0-9-]+(?:\.[a-z0-9-]+)*')

# Every ID form the rule mints. A task ID must carry a digit: `#XX-N`
# and `#G-XX` are the rule's own metavariables, not references.
ID_RE = re.compile(
    r'#' + TASK_ID_FORM + r'|\bD[0-9]+\b|\bL[0-9]+\b|\bOQ-[0-9]+\b'
)
TASK_ID_RE = re.compile(r'#(?:' + TASK_ID_FORM + '|' + GATE_ID_FORM + r')(?![\w-])')

# Every ID a gloss is owed for: tasks and gates (a gate has no digit, so
# ID_RE alone misses #G-QG), Decisions, Learnings, Open Questions. The
# rule's metavariables (#XX-N, #G-XX) carry no digit and no real phase
# code and are excluded by the pattern, not by a list.
GLOSSABLE_ID_RE = re.compile(
    r'#(?:[A-Z][A-Z0-9]{0,3}-[0-9]+[a-z]?|G-(?!XX\b)[A-Z]{1,4}[0-9]*[a-z]?)(?![\w-])'
    r'|\bD[0-9]+\b|\bL[0-9]+\b|\bOQ-[0-9]+\b'
)
# What may sit between an ID and its gloss: a closing code span, a
# possessive, a home (`in type/name`, `in ws/tag`, `at ws/tag`, `at tag
# ws/tag` -- the rule's own "name its archive tag" read literally, which
# `refs` already reads as homed -- or a project: `in other-proj`, `in
# other-proj's type/name`, or a closed workstream there by its archive
# tag: `in other-proj's ws/tag`), the home plain or backticked, and a
# back-reference to a home named earlier (`D12 there (the call)`, `#QX-3
# here (the split)`). It is matched against the text BEFORE code spans
# are blanked, since a backticked home is a code span and would read as
# spaces.
# A project home is told from an ordinary word by a separator in its
# name (`-`, `_` or `.`): after `in`, `the`, `this` or `progress` is
# prose and stays bare, while a project named with no separator takes
# the gloss-first form, `#QX-3 (the split) in proj`, which passes.
PROJECT_HOME = r"[a-z0-9]+(?:[-_.][a-z0-9]+)+"
GLOSS_BRIDGE_RE = re.compile(
    r"`?(?:'s)?(?: at tag `?ws/[a-z0-9.-]+`?| (?:in|at) `?(?:" + WS_TYPES + r"/[a-z0-9.-]+|ws/[a-z0-9.-]+|"
    + PROJECT_HOME + r"`?(?:'s `?(?:" + WS_TYPES + r"/[a-z0-9.-]+|ws/[a-z0-9.-]+))?)`?(?:'s)?"
    r"(?: at (?:tag )?`?ws/[a-z0-9.-]+`?)?)?(?: (?:there|here))?\s*"
)
# An ID already inside parentheses cannot take a parenthetical gloss, so
# a comma phrase before the closing parenthesis glosses it: `(D11 in
# project/x, the split)`, `(resolve at #QX-3, the format task)`.
COMMA_GLOSS_RE = re.compile(r',\s*([^()\n]*)\)')
# The gloss itself: a parenthetical or a double-quoted phrase that
# carries at least one letter, so `(#QX-3)` -- an ID glossing an ID --
# does not count. The parenthetical may hold ONE nested parenthetical,
# as when the gloss itself names a glossed ID (`#QX-15 (the fixes the
# faces D16 (the decided calls) list)`); deeper nesting stays bare.
PAREN_BODY = r'(?:[^()\n]|\([^()\n]*\))'
GLOSS_RE = re.compile(r'(?:\(' + PAREN_BODY + r'*[A-Za-z]' + PAREN_BODY + r'*\)|["“][^"”\n]*[A-Za-z][^"”\n]*["”])')
# Two forms a reader follows as readily as the canonical one, accepted
# though the rule asks for the canonical form: a colon, or a dash with a
# space after it, after the id and followed by a phrase of two words or
# more that does not open with another id (`#QX-3: the split`, a list
# item's label; `D10\u2013D16 with` is a range, not a gloss), and the description FIRST with the id alone in
# parentheses after it (`the phase split (#QX-3)`), where the clause
# before the parenthesis carries two words or more -- `see (#QX-3)`
# describes nothing and stays bare.
COLON_GLOSS_RE = re.compile(r'\**(?::|\s*(?:--|\u2014|\u2013)\s)\s*\**\s*(?![#(]|[DL][0-9]|OQ-[0-9])\S*[A-Za-z]\S*\s+\S*[A-Za-z]')
CLAUSE_START_RE = re.compile(r'.*(?:[.;:!?()\u2014\u2013]|--|,)', re.S)
WORD_RE = re.compile(r"[A-Za-z][A-Za-z0-9'\u2019-]*")
# What may sit beside ids inside a parenthesis that is still nothing but
# ids: separators, joining words and homes.
ID_ONLY_RE = re.compile(r"\b(?:in|at) `?(?:" + PROJECT_HOME + r")`?(?:'s)?|"
                        r"(?<![\w./-])(?:" + WS_TYPES + r"/[a-z0-9.-]+|ws/[a-z0-9.-]+)|"
                        r"\b(?:and|or|to|in|at|there|here)\b|'s")
# Where a colon or dash gloss is a label rather than punctuation: the id
# opens its line or list item (after a list marker, a heading mark, bold,
# or a short capitalised label such as `Decision` or `New Learning,`), or
# opens a parenthesis. Mid-sentence, `gated on #QX-3 -- there is no
# point` and `from D3 and D4: take it` describe nothing about the id.
LABEL_LEAD_RE = re.compile(r"^[\s>|]*(?:[-*+]|[0-9]+[.)])?\s*(?:#{1,6}\s+)?[*_]*\s*"
                           r"(?:[A-Z][a-z]+(?:\s+[A-Z]?[a-z]+)?,?\s+)?[*_]*$|\($")
# A run of bare numbers after a task id, `#QX-3, 4, 7 and 9`, `#QX-3,
# 12\u201315`: each number is an id the reader cannot resolve, written
# without its phase code. A number is part of the run only when a
# separator or the end of the clause follows it, or when the run already
# holds one, so `#QX-3, 4 more` and a date are left alone.
NUMBER_RUN_RE = re.compile(r'(\s*,\s*(?:and\s+|or\s+)?|\s+(?:and|or|to)\s+|\s*\u2013\s*)([0-9]{1,4}[a-z]?)(?![\w-])')
RUN_NEXT_RE = re.compile(r'\s*(?:,|and\b|or\b|to\b|\u2013|[.;:)\]]|$)')


def description_first(clean, start, end):
    """True when the id at start..end sits alone in a parenthesis, or as
    one end of a range there, with at most a home beside it, after a
    clause of two words or more: the description came first."""
    open_at = clean.rfind('(', 0, start)
    close_at = clean.find(')', end)
    if open_at < 0 or close_at < 0:
        return False
    raw_inner = clean[open_at + 1:close_at]
    n_ids = len(GLOSSABLE_ID_RE.findall(raw_inner))
    # One id, or a range of two (`D188 to D197`): a list after a group
    # label (`three tasks (#QX-1, #QX-2, #QX-3)`) names no member.
    if n_ids > 2 or (n_ids == 2 and not re.search(r'\bto\b|\u2013', raw_inner)):
        return False
    inner = GLOSSABLE_ID_RE.sub(' ', raw_inner)
    if re.search(r'[A-Za-z]', ID_ONLY_RE.sub(' ', inner)):
        return False
    before = clean[:open_at]
    m = CLAUSE_START_RE.match(before)
    clause = before[m.end():] if m else before
    return len(WORD_RE.findall(GLOSSABLE_ID_RE.sub(' ', clause))) >= 2


def number_run(clean, pos):
    """The numbers of a bare-number run starting at pos, or []."""
    nums = []
    while True:
        m = NUMBER_RUN_RE.match(clean, pos)
        if not m:
            break
        follows = RUN_NEXT_RE.match(clean, m.end())
        if not follows and not nums:
            break
        nums.append(m.group(2))
        pos = m.end()
        if not follows:
            break
    return nums


CODE_SPAN_RE = re.compile(r'`[^`\n]*`')
FENCE_RE = re.compile(r'^\s*(?:```|~~~)')


def blank_code(text):
    """Code spans replaced by spaces of the same length, so offsets hold
    and an ID quoted as code (`#QX-3:` in a command, a backlog line
    quoted whole) is not read as a mention."""
    return CODE_SPAN_RE.sub(lambda m: ' ' * (m.end() - m.start()), text)


def blank_fences(lines):
    """The same lines with every fenced block (``` or ~~~) replaced by
    empty strings, fence lines included, so line numbers hold and a
    backlog line quoted inside a fence is not read as a mention. Fence
    state has to be tracked across paragraphs, since fold_blocks joins
    a fence line to the paragraph before it."""
    out = []
    fenced = False
    for raw in lines:
        if FENCE_RE.match(raw):
            fenced = not fenced
            out.append('')
            continue
        out.append('' if fenced else raw)
    return out


def purpose_paragraphs_for_gloss(lines):
    """(start_line_no, raw_lines) for each paragraph of the Purpose
    section, the one prose section the rule's adoption pass names beside
    the live blocks."""
    section = extract_section(lines, r'^## Purpose\b')
    if not section:
        return []
    start_no = section[0][0]
    raw = [t for _n, t in section]
    return [(s + start_no - 1, r) for s, kind, _t, r in fold_blocks(raw) if kind != 'heading']


def inside_parens(text, pos):
    """True when pos sits inside an open parenthesis: the nearest
    parenthesis before it is an opening one."""
    before = text[:pos]
    return before.rfind('(') > before.rfind(')')


def bare_ids(paragraphs):
    """Bare ID mentions in prose. `paragraphs` is an iterable of
    (start_line_no, lines): each paragraph is folded to one text and
    checked on its own, so a gloss wrapped across two lines still
    counts, and within it an ID owes a gloss at its FIRST mention only
    -- a later mention in the same paragraph inherits. A mention is
    glossed when the canonical form follows it directly: `#QX-37 (the
    phase split question)` or `#QX-37 "the phase split question"`, with
    a home allowed in between, plain or backticked (`#QX-30 in
    project/tier (the neutrality sort)`), or a back-reference, `there` or
    `here`. An ID already inside parentheses is glossed by a comma phrase
    before the closing parenthesis that carries a word beyond IDs (`(D11
    in project/x, the split)`). Two further forms pass (COLON_GLOSS_RE,
    description_first): a colon or dash and a phrase after the ID, and
    the description first with the ID alone in parentheses after it. A
    run of bare numbers after a task ID (`#QX-3, 4 and 7`) is reported
    as one mention per number, under the ID the prefix makes. Exempt: the ID a paragraph's first line DEFINES (a checkbox
    line opening with it, a `### D<n>` heading, a `- L<n>` or `- OQ-<n>`
    item), text inside a code span, and struck spans; fenced blocks are
    blanked by the caller (blank_fences), since fence state crosses
    paragraphs. Returns a list of {"line", "id", "context"} with
    1-indexed line numbers."""
    out = []
    for start_no, lines in paragraphs:
        if not lines:
            continue
        head = lines[0]
        defined = None
        m = CHECKBOX_ID_RE.match(head)
        if m:
            defined = m.group(2)
        else:
            m = DECISION_HEADING_RE.match(head)
            if m:
                defined = 'D' + m.group(1)
            m = LEARNING_RE.match(head)
            if m:
                defined = 'L' + m.group(1)
            m = OQ_RE.match(head)
            if m:
                defined = 'OQ-' + m.group(1)
        # Fold to one text, keeping a table of where each line starts.
        starts = []
        parts = []
        pos = 0
        for raw in lines:
            piece = raw.strip()
            starts.append(pos)
            parts.append(piece)
            pos += len(piece) + 1
        text = ' '.join(parts)
        clean = blank_code(text)
        clean = STRIKE_RE.sub(lambda mm: ' ' * (mm.end() - mm.start()), clean)
        seen = set()
        para_start = len(out)
        for m in GLOSSABLE_ID_RE.finditer(clean):
            ident = m.group(0)
            if ident in seen:
                continue
            seen.add(ident)
            line_idx = max(k for k, st in enumerate(starts) if st <= m.start())
            a = max(0, m.start() - 40)
            b = min(len(text), m.end() + 60)
            if ident.startswith('#') and not ident.startswith('#G-'):
                prefix = ident.rsplit('-', 1)[0] + '-'
                for num in number_run(clean, m.end()):
                    run_id = prefix + num
                    if run_id not in seen:
                        seen.add(run_id)
                        out.append({"line": start_no + line_idx, "id": run_id,
                                    "context": text[a:b].strip(), "_at": (m.start(), 1)})
            if ident == defined:
                continue
            bridge = GLOSS_BRIDGE_RE.match(text, m.end())
            after = bridge.end() if bridge else m.end()
            if GLOSS_RE.match(clean, after):
                continue
            if COLON_GLOSS_RE.match(clean, after) and LABEL_LEAD_RE.search(clean[starts[line_idx]:m.start()]):
                continue
            if inside_parens(clean, m.start()) and description_first(clean, m.start(), m.end()):
                continue
            if inside_parens(clean, m.start()):
                cm = COMMA_GLOSS_RE.match(clean, after)
                if cm and re.search(r'[A-Za-z]', GLOSSABLE_ID_RE.sub(' ', cm.group(1))):
                    continue
            out.append({"line": start_no + line_idx, "id": ident, "context": text[a:b].strip(),
                        "_at": (m.start(), 0)})
        # Text order within the paragraph: a run's numbers follow the id
        # that carries their prefix.
        out[para_start:] = sorted(out[para_start:], key=lambda h: h["_at"])
        for h in out[para_start:]:
            del h["_at"]
    return out


# Disposition markers, as the rule publishes them (Learnings convention).
# TERMINAL: the insight has left the file. DEFERRED: it is tracked work
# that has not landed. Anything else is undispositioned. EXTENDED is not
# a disposition: every use found across the consumers' files appends to
# a Learning that is still open (`EXTENDED <date>: a further case`), and
# scoring it terminal lets a rotation take an open entry out of the file.
# It is matched as an ADDENDUM instead, so a rewrite can see an extension
# written after the last disposition.
TERMINAL_MARKERS = (
    'APPLIED', 'ROUTED', 'DROPPED', 'EXTRACTED', 'SENT', 'HANDED OFF',
    'RESOLVED', 'FULFILLED', 'VERIFIED', 'SUPERSEDED',
    'DISPOSITIONED', 'DISPOSITION', 'DONE', 'SPENT',
)
DEFERRED_MARKERS = ('QUEUED', 'DEFERRED', 'PENDING')
ADDENDUM_MARKERS = ('EXTENDED',)
TERMINAL_RE = re.compile(r'\b(?:' + '|'.join(re.escape(m) for m in TERMINAL_MARKERS) + r')\b')
DEFERRED_RE = re.compile(r'\b(?:' + '|'.join(re.escape(m) for m in DEFERRED_MARKERS) + r')\b')
ADDENDUM_RE = re.compile(r'\b(?:' + '|'.join(re.escape(m) for m in ADDENDUM_MARKERS) + r')\b')
SENTENCE_END_RE = re.compile(r'(?<=[.!?])\s+')

# The size line the session-start hook prints, and the threshold `fires`
# reads. The hook is sh with no python dependency, so the constant lives
# in both files; the fires suite asserts the two agree.
SIZE_BYTES = 65536



# --- blocks: the paragraph-aware read ------------------------------------

# An HTML comment: authoring guidance in a template, never state. A
# whole-line comment directly under a list item folds into that item's
# block, so a reader that scores markers drops comments first.
HTML_COMMENT_RE = re.compile(r'<!--.*?-->', re.S)


def without_comments(text, raw):
    """(text, raw) for a folded block with its HTML comments removed:
    the joined text loses every comment span, and raw loses each line
    that lies wholly inside a comment, so a continuation count does not
    count guidance as wrapped prose."""
    kept = []
    inside = False
    for line in raw:
        s = line.strip()
        if inside:
            if '-->' in s:
                inside = False
            continue
        if s.startswith('<!--'):
            if '-->' not in s:
                inside = True
            elif s.endswith('-->') and s.count('<!--') == 1:
                continue
            else:
                kept.append(line)
            continue
        kept.append(line)
    return ' '.join(HTML_COMMENT_RE.sub(' ', text).split()), kept


RESOLVED_MARK_RE = re.compile(r"\bRESOLVED\b")


def open_question(raw):
    """True for an UNRESOLVED Open Question block. The rule's resolved
    form -- `- OQ-1: ~~question~~ RESOLVED <date> via #X: answer` --
    opens `- OQ-` like an open one, so a selector testing the opening
    alone reads a settled question as live; the struck-ID form
    (`- ~~OQ-1 ...~~`) never opened that way. A RESOLVED inside a
    strike does not count."""
    if not re.match(r"^- OQ-[0-9]+", raw[0]):
        return False
    return not marker_counts(blank_strikes(join_block(raw, 0)[0]), RESOLVED_MARK_RE)


def fold_blocks(lines):
    """Group lines into blocks: a heading is its own block; a list item or
    a paragraph absorbs the non-blank lines that follow it until a blank
    line, a heading, or a new list item. Returns (start_line_no, kind,
    joined_text, raw_lines) with 1-indexed line numbers. Continuations at
    column 0 and indented continuations join alike -- the reflow wraps
    prose flush left, and a completion note is an indented block."""
    blocks = []
    current = None
    for i, line in enumerate(lines):
        no = i + 1
        if line.strip() == '':
            if current:
                blocks.append(current)
                current = None
            continue
        if ANY_HEADING_RE.match(line):
            if current:
                blocks.append(current)
            blocks.append((no, 'heading', line.strip(), [line]))
            current = None
            continue
        if LIST_ITEM_RE.match(line):
            if current:
                blocks.append(current)
            current = (no, 'item', line.strip(), [line])
            continue
        if current:
            start, kind, text, raw = current
            current = (start, kind, text + ' ' + line.strip(), raw + [line])
        else:
            current = (no, 'para', line.strip(), [line])
    if current:
        blocks.append(current)
    return blocks


# How an indented NOTE under an open item opens: a date, an all-caps
# label (`BUILT 2026-12-12 at ...`, `NOTE`, `PROGRESS`), a capitalised
# word and a date (`Added 2026-12-05: ...`), or the deferred task's
# `Blocked by` / `Unblocks when` line. A date closing a parenthesis
# (`2026-08-12): D5 ...`) is a wrapped description, not a note.
OPEN_NOTE_START_RE = re.compile(
    r'^(?:\*\(|\*\*|\*)?(?:' + DATE + r'(?![0-9)])'
    r'|[A-Z]{4,}\b(?!-)'
    r'|[A-Z][a-z]+(?:-[a-z]+)?:?\s+(?:on\s+)?' + DATE
    + r'|Blocked by\b|Unblocks when\b)')


def open_item_wraps(lines, open_re=DELETION_OPEN_RE):
    """[(line_no, line)], 1-indexed: the continuation lines that WRAP an
    open checkbox line (one `open_re` matches) -- the violations of the
    one-line convention, which every line-anchored count reads past. A
    flush-left continuation is always a wrap. Not a wrap: an indented
    list item under the line, with that item's own continuations, and an
    indented note -- a paragraph whose line opens as OPEN_NOTE_START_RE
    reads, with every indented line after that opener -- since a note
    sits below a task the way a completion note does. An opener counts
    after a line that ends a sentence, and directly under the item's
    line when it carries a date or is the `Blocked by` line, since a
    wrap can put a capital at the head of a line mid-sentence (`offered
    on` then `Monday 2026-09-14, where ...`; `is a` then `NAMED
    MECHANIC, not dress`). Counted 2026-12-14 over 160 workstream
    files: 267 indented bullets and 109 dated note openers under open
    tasks, where the earlier detector called every indented line a
    wrap."""
    out = []
    state = None
    in_note = False
    prev = ''
    first = False
    for i, line in enumerate(lines):
        if line.strip() == '' or ANY_HEADING_RE.match(line) or LIST_ITEM_RE.match(line):
            state = 'open' if open_re.match(line) else None
            in_note = False
            first = True
            prev = line
            continue
        if state != 'open':
            continue
        if not line.startswith((' ', '\t')):
            out.append((i + 1, line))
        elif in_note or (OPEN_NOTE_START_RE.match(line.strip()) and (
                re.search(r'[.:;!?)*`]$', prev.rstrip())
                or first and (DATE_RE.search(line[:60]) or re.match(r'\s*\**(?:Blocked by|Unblocks when)\b', line)))):
            in_note = True
        else:
            out.append((i + 1, line))
        first = False
        prev = line
    return out


def attach_item_notes(blocks, lines=None):
    """`fold_blocks` output with every INDENTED block that follows a
    checkbox item's block folded into that block, so a note under a task
    stays or leaves with its task: a note bullet directly under it (`  -
    Added 2026-12-05: ...`), and, given the `lines` the blocks were read
    from, an indented paragraph or bullet below one or more blank lines,
    the blank lines carried byte for byte -- a note set off from its task
    by a blank, or a note's second paragraph. The run ends at the first
    line that is not indented, a heading, or an indented checkbox line.
    Read alone, each such block was a paragraph of its own, and a
    rotation kept the task and dropped its notes as unkept paragraphs,
    exit 0: a 66-line completion note under a cited task, on a consumer's
    file."""
    out = []
    for b in blocks:
        bstart, kind, text, raw = b
        if (out and kind in ('item', 'para') and raw[0][:1] in (' ', '\t')
                and not CHECKBOX_RE.match(raw[0])
                and not text.startswith('**Critical path')):
            p = out[-1]
            if p[1] == 'item' and CHECKBOX_RE.match(p[3][0]):
                end = p[0] + len(p[3])
                if end == bstart:
                    out[-1] = (p[0], p[1], p[2] + ' ' + text, p[3] + raw)
                    continue
                gap = lines[end - 1:bstart - 1] if lines is not None and bstart > end else None
                if gap and all(not g.strip() for g in gap):
                    out[-1] = (p[0], p[1], p[2] + ' ' + text, p[3] + gap + raw)
                    continue
        out.append(b)
    return out


def learning_tail(lines, blocks, i, consumed):
    """The follow-on paragraphs of the Learning whose block ends at
    `consumed` (a 0-based index into `lines`, the list `blocks` was
    folded from): every INDENTED paragraph after it that only blank
    lines separate from it, up to the next entry, heading or flush-left
    line. `fold_blocks` ends a block at a blank line, so a reader that
    stops there scores an entry by its first paragraph alone: a marker
    in a follow-on paragraph went unseen, and a rotation moved the
    entry and left its paragraphs behind. Returns (tail_blocks, stop,
    next_index)."""
    tail = []
    stop = consumed
    j = i
    while j < len(blocks):
        nb = blocks[j]
        gap = lines[stop:nb[0] - 1]
        if (not gap or any(g.strip() for g in gap) or nb[1] == 'heading'
                or not nb[3][0][:1].isspace() or LEARNING_RE.match(nb[3][0].lstrip())):
            break
        tail.append(nb)
        stop = nb[0] - 1 + len(nb[3])
        j += 1
    return tail, stop, j


def with_learning_tails(lines, blocks):
    """`blocks` (folded from `lines`) with each Learning's follow-on
    paragraphs absorbed into its block: the text joined, the raw lines
    the whole span, blank separators included. Every reader that scores
    or moves a Learning reads it whole through this."""
    out = []
    i = 0
    while i < len(blocks):
        b = blocks[i]
        i += 1
        if b[1] == 'item' and LEARNING_RE.match(b[3][0]):
            tail, stop, i = learning_tail(lines, blocks, i, b[0] - 1 + len(b[3]))
            if tail:
                b = (b[0], 'item', ' '.join([b[2]] + [t[2] for t in tail]), lines[b[0] - 1:stop])
        out.append(b)
    return out


def extract_section(lines, header_regex):
    """Lines (1-indexed via enumerate) between a heading matching
    header_regex and the next top-level '## ' heading (exclusive of both),
    or to EOF. Returns a list of (line_no, text) tuples, blanks included."""
    header_re = re.compile(header_regex)
    start = None
    for i, line in enumerate(lines):
        if header_re.match(line):
            start = i
            break
    if start is None:
        return []
    section = []
    for i in range(start + 1, len(lines)):
        line = lines[i]
        if TOP_HEADING_RE.match(line):
            break
        section.append((i + 1, line))
    return section


def section_bounds(lines, name):
    """(start, end) indexes (0-based) of the `## <name>` line and of the
    next `## ` line or len(lines); None when the section is absent."""
    try:
        start = lines.index('## ' + name)
    except ValueError:
        return None
    end = next((i for i in range(start + 1, len(lines)) if lines[i].startswith('## ')), len(lines))
    return start, end


def section_of(lines):
    """For each line index, the `## ` heading text it sits under (or
    None before the first)."""
    out = []
    current = None
    for line in lines:
        if TOP_HEADING_RE.match(line):
            current = line.strip()
        out.append(current)
    return out


def strip_frontmatter(lines):
    """Drop a leading '---' ... '---' flat-frontmatter block if present.
    Returns the remaining lines as (line_no, text) tuples, numbered against
    the ORIGINAL file (so line numbers stay citable)."""
    if not lines or lines[0].strip() != '---':
        return list(enumerate(lines, start=1))
    end = None
    for i in range(1, len(lines)):
        if lines[i].strip() == '---':
            end = i
            break
    if end is None:
        return list(enumerate(lines, start=1))
    return [(i + 1, lines[i]) for i in range(end + 1, len(lines))]


def split_sentences(text):
    text = text.strip()
    if not text:
        return []
    return [s.strip() for s in SENTENCE_END_RE.split(text) if s.strip()]


def join_block(raw, start_no):
    """The block's lines joined by single spaces (the same text fold_blocks
    builds), with the offset at which each line starts, so a match can
    cite the LINE holding it rather than the block's first line -- a
    scout sent to verify 'line 30' found the phrase on line 41."""
    text = ''
    starts = []
    for i, line in enumerate(raw):
        if text:
            text += ' '
        starts.append((len(text), start_no + i))
        text += line.strip()
    return text, starts


def line_at(starts, offset):
    line_no = starts[0][1] if starts else None
    for off, no in starts:
        if off <= offset:
            line_no = no
        else:
            break
    return line_no


def blank_strikes(text):
    return STRIKE_RE.sub(lambda m: ' ' * len(m.group(0)), text)


def in_strike(text, offset):
    return any(m.start() <= offset < m.end() for m in STRIKE_RE.finditer(text))


def negated(text, start):
    """True when the clause the match sits in carries a negation word
    before it. The clause runs back to the previous `.`, `;` or `:`."""
    head = text[:start]
    parts = CLAUSE_SPLIT_RE.split(head)
    return bool(NEGATION_RE.search(parts[-1])) if parts else False


# --- the disposition-marker rule -----------------------------------------

def sentence_span(text, offset):
    """(start, end) of the sentence holding offset."""
    start = 0
    for m in SENTENCE_END_RE.finditer(text):
        if m.end() <= offset:
            start = m.end()
        else:
            return start, m.start()
    return start, len(text)


def marker_counts(text, marker_re):
    """Matches of marker_re that are MARKERS rather than mentions: the
    word stands at the start of a sentence or clause -- block start, or
    after `. `, `-- `, `: ` or `; ` -- AND a date lies in the same sentence,
    either side. Measured over one project's six live workstreams: 30
    occurrences, 29 real markers and one mention ("was this already
    DONE"), which sits mid-sentence in a sentence that carries a date,
    so the position half is what rejects it. Requiring the date AFTER
    the word, the gate-ready precedent, would have scored eleven real
    dispositions (`DISPOSITION 2026-01-01: ROUTED ...`) as mentions.
    Inline emphasis around the word (`**APPLIED 2026-01-01**`) is not
    position: a consumer that bolds its markers as a house habit scored
    142 undispositioned where 0.10.3 scored 89, one drained workstream
    re-scoring as 7 of 7. The emphasis characters are stripped from the
    head before the test, so a bold marker mid-sentence is still a
    mention. Whitespace and emphasis are stripped together, as one run:
    a sentence that ENDS in emphasis (`*Integration target: f.md.*`)
    followed by a wrapped bold marker puts two emphasis runs and a line
    break between the marker and the full stop, and stripping each in
    turn stopped short of it, scoring ten of thirty genuine
    dispositions in one consumer's file as mentions. Asterisk emphasis
    only: an underscore is a word character to the marker regex's
    boundary, so `__DONE__` never matches at all. `; ` opens a clause
    too: over 1,162 consumer Learnings (2026-12-14) it added two
    markers, both genuine (`; ROUTED 2026-08-08 to ...`), and none
    read as a mention."""
    out = []
    for m in marker_re.finditer(text):
        head = re.sub(r'[\s*_]+$', '', text[:m.start()])
        at_start = (head == '' or head.endswith(('.', '!', '?', '--', ':', ';')))
        if not at_start:
            continue
        s, e = sentence_span(text, m.start())
        if DATE_RE.search(text[s:e]):
            out.append(m)
    return out


DEFERRED_DATED_RE = re.compile(
    r'(?<![\w-])(?:' + '|'.join(DEFERRED_MARKERS) + r')\b[\s*_]*:?[\s*_]*(?=' + DATE + r'\b)')


def disposition(text):
    """'terminal', 'deferred' or None for a Learning block's joined text.
    The leading `- ` is tolerated. A block struck through whole is
    terminal: the entry has been retired in place.

    The LAST marker decides, read in the order written: a terminal
    marker followed by a deferred one (`APPLIED ... QUEUED <date> on the
    task that reopened it`) is deferred, and an EXTENDED written after
    the last terminal marker reopens the entry, as the rule says, so it
    scores undispositioned; an EXTENDED after a deferred marker leaves
    the deferral standing. Scoring any terminal marker first, wherever it
    sat, stops `fires` reporting a reopened entry and lets `rotate` take
    it out of the file as finished. Struck markers are blanked first, so a retracted
    marker decides nothing.

    A DEFERRED marker directly followed by its date counts wherever it
    stands (DEFERRED_DATED_RE): a two-target entry, `APPLIED <date> to
    the plan; pipeline QUEUED <date>.`, scored terminal and its open
    half was lost at archive. Over 1,162 consumer Learnings (2026-12-14)
    the reading changed no entry's score. Terminal words keep the
    position rule, since an adjacent date there is the misplaced
    marker `misplaced_markers` reports."""
    body = text[2:] if text.startswith('- ') else text
    body = body.strip()
    if body.startswith('~~') and body.endswith('~~') and body.count('~~') == 2:
        return 'terminal'
    body = blank_strikes(body)
    marks = sorted(
        [(m.start(), 'terminal') for m in marker_counts(body, TERMINAL_RE)]
        + [(p, 'deferred') for p in sorted(
            {m.start() for m in marker_counts(body, DEFERRED_RE)}
            | {m.start() for m in DEFERRED_DATED_RE.finditer(body)})]
        + [(m.start(), 'addendum') for m in marker_counts(body, ADDENDUM_RE)]
    )
    state = None
    for _pos, kind in marks:
        if kind == 'addendum':
            if state == 'terminal':
                state = None
        else:
            state = kind
    return state


# A marker word written mid-sentence and followed DIRECTLY by a date --
# `...; the fix is APPLIED 2026-01-01 in abc1234.` -- satisfies the rule's
# letter (capitalised, dated, on the Learning's own line) while the
# position test above reads it as a mention, so the entry scores as
# undispositioned with nothing saying why. The adjacent date is what
# separates it from a genuine mention, whose sentence carries a date
# elsewhere ("was this already DONE" beside a dated clause). A word
# inside a hyphenated one is not a marker: `RE-VERIFIED <date> ... STILL
# HELD` records a re-check of a deferral, not a disposition.
MISPLACED_MARKER_RE = re.compile(
    r'(?<![\w-])(' + '|'.join(re.escape(m) for m in TERMINAL_MARKERS + DEFERRED_MARKERS) + r')\b'
    r'[\s*_]*:?[\s*_]*(?=' + DATE + r'\b)')


def misplaced_markers(text):
    """Marker words in a Learning block's joined text that carry a date
    straight after them but stand mid-sentence, so disposition() does
    not count them: [(word, sentence)], read only for a block that
    scores undispositioned, where each is a probable misplaced marker."""
    body = blank_strikes(text[2:] if text.startswith('- ') else text)
    counted = {m.start() for m in marker_counts(body, TERMINAL_RE)}
    counted |= {m.start() for m in marker_counts(body, DEFERRED_RE)}
    out = []
    for m in MISPLACED_MARKER_RE.finditer(body):
        if m.start() in counted:
            continue
        s, e = sentence_span(body, m.start())
        out.append((m.group(1), ' '.join(body[s:e].split())[:160]))
    return out


# --- structure fingerprint (asserted by every rewrite) --------------------

def fingerprint(lines):
    """The heading multiset and the checkbox (state, ID) sequence -- what a
    rewrite must leave identical or refuse to write."""
    headings = sorted(l for l in lines if ANY_HEADING_RE.match(l))
    boxes = [(m.group(1).lower(), m.group(2)) for l in lines for m in [CHECKBOX_ID_RE.match(l)] if m]
    return headings, boxes


# --- wrapping ------------------------------------------------------------

# A backticked span, closed by a run of as many backticks as opened it; and
# a word, with any span in it whole: `git stash push -u` is one.
SPAN_RE = re.compile(r'(?<!`)(`+)(?!`).*?(?<!`)\1(?!`)')
SPAN_WORD_RE = re.compile(r'(?:' + SPAN_RE.pattern + r'|\S)+')


def wrap_words(text):
    """The words a wrap may break between. A code span is one word, its own
    spaces kept as written: a search for it misses a span split across two
    lines, and two spaces inside one may be what it means. Text with a
    backtick that pairs with nothing has no reliable spans and splits at
    every space."""
    if '`' in SPAN_RE.sub('', text):
        return text.split()
    return [m.group() for m in SPAN_WORD_RE.finditer(text)]


def wrap(text, width=70, indent='  ', first_indent=''):
    """Hard-wrap prose at roughly width columns, never splitting a token
    or a backticked span; one longer than the width has a line to itself.
    Continuations take indent; the first line takes first_indent."""
    words = wrap_words(text)
    lines = []
    current = first_indent
    for w in words:
        if current.strip() == '':
            current = current + w
        elif len(current) + 1 + len(w) > width:
            lines.append(current)
            current = indent + w
        else:
            current = current + ' ' + w
    if current.strip():
        lines.append(current)
    return lines


# --- files and git -------------------------------------------------------

def find_workstreams(root):
    """[(abs_path, rel_path)] for every workstream.md under .state/."""
    pattern = os.path.join(root, '.state', 'workstreams', '*', '*', 'workstream.md')
    out = []
    for path in sorted(glob.glob(pattern)):
        out.append((path, os.path.relpath(path, root)))
    return out


def workstream_id(path):
    """type/name for a workstream.md path."""
    d = os.path.dirname(os.path.abspath(path))
    return os.path.basename(os.path.dirname(d)) + '/' + os.path.basename(d)


def read_lines(path):
    with open(path, 'r', encoding='utf-8', errors='replace') as f:
        return f.read().splitlines()


def state_files(root, repo=False, skipped=None):
    """Every .md file under .state/ (or, with repo, under the whole tree
    minus .git), walked by python, which follows no ignore file and skips
    no dot-directory -- the default of rg did, and returned a falsely
    clean sweep against a kit payload under .claude/. A name that does
    not resolve to a regular file -- a symlink whose target is gone, a
    link to a directory -- is left out and, when skipped is a list,
    appended to it: one dangling link in a tracked tree crashed the
    whole --repo sweep on open(), leaving neither a count nor a control
    hit."""
    base = root if repo else os.path.join(root, '.state')
    out = []
    for dirpath, dirnames, filenames in os.walk(base):
        dirnames[:] = sorted(d for d in dirnames if d != '.git')
        for name in sorted(filenames):
            if name.endswith('.md'):
                path = os.path.join(dirpath, name)
                if os.path.isfile(path):
                    out.append(path)
                elif skipped is not None:
                    skipped.append(path)
    return out


def git(args, cwd, check=False):
    """(exit code, stdout) of a git command run in cwd; never raises on a
    non-zero exit unless check is set. stderr is discarded: the callers
    read the status and the output, since a helper's complaint on stderr
    beside a successful exit is a routine shape on macOS."""
    try:
        p = subprocess.run(['git'] + list(args), cwd=cwd, capture_output=True, text=True)
    except OSError as e:
        if check:
            raise
        return 127, str(e)
    if check and p.returncode != 0:
        raise RuntimeError('git %s failed: %s' % (' '.join(args), p.stderr.strip()))
    return p.returncode, p.stdout


def require_root(root, prog):
    """Resolve a project root and exit 2 when it has no .state/."""
    root = os.path.abspath(root)
    if not os.path.isdir(os.path.join(root, '.state')):
        sys.stderr.write("%s: no .state/ directory under %s\n" % (prog, root))
        sys.exit(2)
    load_docs_homes(root)
    return root
