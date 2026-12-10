#!/usr/bin/env python3
"""Stop and PreToolUse hook: hand back a turn whose final message, or
refuse a question dialog whose text, mentions a task, gate, Decision,
Learning or Open Question ID with no gloss.

The workstreams rule says an ID is a pointer, not a name, and that
every mention outside its own backlog line carries a few words saying
what it is, in the canonical form `#QX-37 (the phase split question)`.
Prose asked for that for months and kept slipping; this hook is the
check that fails. It reads the turn's final message, runs the same
detector the record script's `bare-ids` sub-command runs over state
files, and when bare mentions remain returns a block decision naming
them, so the turn ends only once they are glossed. The message is the
hook input's `last_assistant_message`, which Claude Code passes to a
Stop hook; the transcript is read only when that field is absent, and
then its bookkeeping records are skipped, since at Stop the transcript
ends in them (`api-request`, `attachment` and others) rather than in
the message: a guard that stopped at the first of them read nothing
and passed every turn. Only the FINAL message is judged: earlier
messages in the turn have been shown and cannot be re-sent. It fires
once per turn: when Claude Code reports the hook already blocked this
turn (`stop_hook_active`), it lets the stop through, so a message that
cannot be fixed cannot loop.

A question dialog is shown before any Stop hook runs, so the same
script also answers PreToolUse for AskUserQuestion: it denies a
question whose text carries a bare id, naming them, and lets the same
question through the second time it is asked, so a misread cannot
refuse it forever.

Registered by install.sh under Stop with no matcher, and under
PreToolUse with the matcher AskUserQuestion. Reads stdin JSON
(last_assistant_message, transcript_path, stop_hook_active); writes JSON to stdout
only when blocking. Exits 0 always: a hook error must never hold a
session. Standard library only; the detector is imported from the
scripts directory beside this hook.
"""

import json
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'scripts'))

try:
    from workstream_state import bare_ids, blank_fences, fold_blocks  # noqa: E402
except Exception:  # the payload is incomplete: never hold the session for it
    sys.exit(0)


# Content blocks that carry no text the person sees and end nothing: a
# thinking block sits between the text records of one message.
SILENT_BLOCKS = ('thinking', 'redacted_thinking')


def final_message_text(transcript_path):
    """The text of the FINAL assistant message only, read from the end
    of the transcript: the assistant records after the turn's last tool
    use or human message. Records of any other type -- the bookkeeping
    Claude Code appends after the message (`api-request-blob`,
    `api-request`, `data-flow-records`, `attachment`, `system`) -- are
    skipped rather than read as the turn's end. Earlier messages in the
    same turn have already been shown and cannot be re-sent, so judging
    them only hands back a turn whose closing message was clean -- the
    first live run did exactly that, naming ids from a recap several
    tool calls earlier."""
    try:
        with open(transcript_path, 'r', encoding='utf-8', errors='replace') as f:
            records = [json.loads(l) for l in f if l.strip()]
    except Exception:
        return ''
    texts = []
    for rec in reversed(records):
        kind = rec.get('type')
        if kind == 'user':
            break
        if kind != 'assistant':
            continue
        content = (rec.get('message') or {}).get('content')
        if not isinstance(content, list):
            break
        blocks = [b for b in content if isinstance(b, dict)]
        if any(b.get('type') not in ('text',) + SILENT_BLOCKS for b in blocks):
            break
        for b in reversed(blocks):
            if b.get('type') == 'text' and b.get('text'):
                texts.append(b['text'])
    texts.reverse()
    return '\n\n'.join(texts)


def stop_text(payload):
    """The message a Stop hook judges: `last_assistant_message` when
    Claude Code passes it, else the transcript's final message."""
    lam = payload.get('last_assistant_message')
    if isinstance(lam, str):
        return lam
    path = payload.get('transcript_path')
    if not path or not os.path.isfile(path):
        return ''
    return final_message_text(path)


def bare_list(text):
    """The distinct bare ids in text, first mention order."""
    lines = blank_fences(text.splitlines())
    ids = []
    for h in bare_ids([(start, raw) for start, _k, _t, raw in fold_blocks(lines)]):
        if h['id'] not in ids:
            ids.append(h['id'])
    return ids


def question_text(tool_input):
    """The text an AskUserQuestion dialog shows, one paragraph per
    question: its header, question, and every option's label and
    description, so an id glossed in the question is not owed again in
    its options."""
    paras = []
    for q in (tool_input or {}).get('questions') or []:
        if not isinstance(q, dict):
            continue
        parts = [q.get('header'), q.get('question')]
        for o in q.get('options') or []:
            if isinstance(o, dict):
                parts += [o.get('label'), o.get('description')]
        paras.append('\n'.join(p for p in parts if isinstance(p, str) and p.strip()))
    return '\n\n'.join(paras)


def seen_before(payload, key):
    """True when this exact question was refused once already this
    session. The refusal is then let through, as a Stop hook lets
    stop_hook_active through, so a question the detector misreads
    cannot be refused forever. Recorded in a per-session file under the
    temporary directory; any failure to read or write it lets the
    question through."""
    try:
        import hashlib
        import tempfile
        sid = ''.join(c for c in str(payload.get('session_id') or 'none') if c.isalnum() or c in '-_')
        d = os.path.join(tempfile.gettempdir(), 'workstream-bare-id-guard')
        os.makedirs(d, exist_ok=True)
        f = os.path.join(d, sid)
        digest = hashlib.sha256(key.encode('utf-8')).hexdigest()
        known = set()
        if os.path.isfile(f):
            with open(f) as fh:
                known = set(fh.read().split())
        if digest in known:
            return True
        with open(f, 'a') as fh:
            fh.write(digest + '\n')
        return False
    except Exception:
        return True


def pre_tool_use(payload):
    """A question dialog is shown before any Stop hook runs, so it is
    judged here, before the user sees it: the call is denied with the
    bare ids named, and the session asks again with each glossed."""
    if payload.get('tool_name') != 'AskUserQuestion':
        return 0
    text = question_text(payload.get('tool_input'))
    if not text.strip():
        return 0
    ids = bare_list(text)
    if not ids or seen_before(payload, text):
        return 0
    reason = (
        "This question mentions %d id(s) with no gloss: %s. The person answering sees "
        "only the dialog, so every id in a question, header or option carries a few words "
        "saying what it is, in the form `#QX-37 (the phase split question)`. Ask again "
        "with each of these glossed; nothing else needs to change." % (len(ids), ", ".join(ids))
    )
    print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse",
                                             "permissionDecision": "deny",
                                             "permissionDecisionReason": reason}}))
    return 0


def main():
    try:
        payload = json.loads(sys.stdin.read() or '{}')
    except Exception:
        return 0
    if payload.get('hook_event_name') == 'PreToolUse':
        return pre_tool_use(payload)
    if payload.get('stop_hook_active'):
        return 0
    text = stop_text(payload)
    if not text.strip():
        return 0
    ids = bare_list(text)
    if not ids:
        return 0
    reason = (
        "Your last message mentions %d id(s) with no gloss: %s. The workstreams rule "
        "makes every id outside its own backlog line carry a few words saying what it is, "
        "in the form `#QX-37 (the phase split question)`, at its first mention in each "
        "paragraph. Send the message again with each of these glossed; nothing else "
        "needs to change." % (len(ids), ", ".join(ids))
    )
    out = {"decision": "block", "reason": reason,
           "hookSpecificOutput": {"hookEventName": "Stop", "decision": "block", "reason": reason}}
    print(json.dumps(out))
    return 0


if __name__ == '__main__':
    sys.exit(main())
