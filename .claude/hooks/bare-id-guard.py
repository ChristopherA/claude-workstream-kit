#!/usr/bin/env python3
"""Stop hook: hand back a turn whose final message mentions a task,
gate, Decision, Learning or Open Question ID with no gloss.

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

Registered by install.sh under Stop with no matcher. Reads stdin JSON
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


def main():
    try:
        payload = json.loads(sys.stdin.read() or '{}')
    except Exception:
        return 0
    if payload.get('stop_hook_active'):
        return 0
    text = stop_text(payload)
    if not text.strip():
        return 0
    lines = blank_fences(text.splitlines())
    hits = bare_ids([(start, raw) for start, _k, _t, raw in fold_blocks(lines)])
    if not hits:
        return 0
    ids = []
    for h in hits:
        if h['id'] not in ids:
            ids.append(h['id'])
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
