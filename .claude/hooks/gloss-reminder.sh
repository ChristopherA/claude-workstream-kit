#!/bin/sh
# Workstream kit UserPromptSubmit hook: one short reminder of the gloss
# rule per user prompt. Claude Code adds this hook's stdout to the context
# the model reads with the prompt. The Stop hook (bare-id-guard.py) judges
# only a turn's FINAL message, so an id written bare in a message earlier in
# the turn is shown and never checked; this line is the reminder for those.
# Its text is paid on every prompt, so it stays one line. Registered by
# install.sh under UserPromptSubmit with no matcher; prints nothing in a
# project with no .state/ and always exits 0, so it can never hold a prompt.
PROJECT_DIR=${CLAUDE_PROJECT_DIR:-$(pwd)}
[ -d "$PROJECT_DIR/.state" ] || exit 0
printf '%s\n' 'Gloss rule (workstream kit): every task, gate, Decision, Learning or Open Question ID in any message you write, mid-turn ones included, carries a few words right after it at its first mention in each paragraph, as in #QX-37 (the phase split question).'
exit 0
