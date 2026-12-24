#!/bin/sh
# Offline acceptance test for how /workstream-work hands a /goal condition
# to the user. The clipboard and the fenced block carry the CONDITION
# ALONE, and the user types `/goal` and a space before pasting. With the
# `/goal` prefix on the clipboard, neither way of pasting arms the goal as
# meant: pasted as a prompt, the CLI collapses a long paste into a paste
# block that reaches the model as text, so no hook is armed; typed after
# `/goal`, the stored condition begins with a second `/goal`.
#
# It also checks the drafting reference: the referent shapes, the
# templates and the two bounds, which the skill names and does not carry.
#
# This guards the skill's instruction text, not the model's behaviour.
# Every negative check first asserts that the text it reads was found, so
# a moved or renamed bullet fails loudly instead of passing as clean.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SKILL="$KIT_DIR/.claude/skills/workstream-work/SKILL.md"
GOAL="$KIT_DIR/.claude/skills/workstream-work/references/goal-condition.md"
FAIL="$KIT_DIR/.claude/skills/workstream-work/references/failures.md"
RESULT=0

check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

echo "== The drafting detail is in its reference, and the skill sends the drafter there"
check "the reference exists" '[ -s "$GOAL" ]'
check "the skill says to read it before drafting any condition" \
  'grep -qF "Read \`references/goal-condition.md\` before drafting any condition" "$SKILL"'
check "the skill keeps the principle in short" \
  'grep -F "references/goal-condition.md" "$SKILL" | grep -q "states outcomes and never referents"'
check "the skill carries no second copy of the shapes, templates or bounds" \
  '! grep -qE "^- A gated action asserted undone|^- Cluster or phase:|^\*\*Always include\*\*" "$SKILL"'

BULLET=$(grep -F -- '- **Copy to clipboard**' "$SKILL" || true)
NOTE=$(grep -F 'On selection, the clipboard and the fenced block' "$FAIL" || true)

echo "== The skill's Copy to clipboard option"
check "exactly one Copy to clipboard bullet is found" '[ "$(printf "%s\n" "$BULLET" | grep -c .)" = 1 ]'
check "it puts the condition alone on the clipboard" 'printf "%s" "$BULLET" | grep -q "CONDITION ALONE"'
check "it tells the user to type /goal, a space, and paste" \
  'printf "%s" "$BULLET" | grep -qF "tell the user to type \`/goal\`, a space, and paste"'
check "it no longer places the prefixed /goal <condition> on the clipboard" \
  '! printf "%s" "$BULLET" | grep -qF "place the full \`/goal <condition>\`"'
check "the clipboard and the fenced block still carry the same text" \
  'grep -q "the clipboard and the fenced block carry the exact same text" "$SKILL"'

echo "== The failure reference agrees"
check "the reference's clipboard sentence is found" '[ -n "$NOTE" ]'
check "it says the text carries no /goal prefix" 'printf "%s" "$NOTE" | grep -qF "without a \`/goal\` prefix"'
check "it names both ways a prefixed paste fails" \
  'printf "%s" "$NOTE" | grep -q "arms no hook" && printf "%s" "$NOTE" | grep -q "second \`/goal\`"'

echo "== The referent shapes a correct in-session act falsifies"
# Three shapes looped a hook until /goal clear: a gated action asserted
# undone, a mid-task unit read as a ceiling once the user said proceed,
# and conduct quantified over a class that a harmless read falsified.
for f in "$GOAL" "$FAIL"; do
  n=$(basename "$f")
  check "$n lists a gated action asserted undone, fixed by 'auto-passes no user gate' alone" \
    'grep -i "gated action asserted undone" "$f" | grep -qF "auto-passes no user gate"'
  check "$n lists a mid-task unit stated as a ceiling, fixed as a floor or by /goal clear" \
    'grep -i "mid-task unit stated as a ceiling" "$f" | grep -q "floor" && grep -i "mid-task unit stated as a ceiling" "$f" | grep -qF "/goal clear"'
  check "$n lists conduct quantified over a class, scoped to changes with read-only queries outside it" \
    'grep -i "conduct quantified over a class" "$f" | grep -q "scope it to changes" && grep -i "conduct quantified over a class" "$f" | grep -q "read-only queries"'
done

for f in "$GOAL" "$FAIL"; do
  n=$(basename "$f")
  check "$n lists a gate's telling named as the pass state, fixed by ending the unit before the gate" \
    'grep -i "gate.s telling named as the pass state" "$f" | grep -qF "committed and ready to present"'
  check "$n's escape clause says what a checkpoint stop writes" \
    'grep -F "Always include" "$f" | grep -qF "noting on each unfinished task'"'"'s line where it stopped"'
  # Listed after "if blocked", the context bound was read as needing a
  # blocker, and nothing in the loop made a session look at its own size.
  check "$n's escape clause bounds turns alone" \
    'grep -F "Always include" "$f" | grep -qF "or, if blocked or not converging after ~N turns, checkpoint state"'
  check "$n's context stop is its own sentence, names its reading and needs no blocker" \
    'grep -F "Always include" "$f" | grep -qF "status-line.sh --glance \"\$PWD\"\`; once its zone line reads past <N>k tokens" && grep -F "Always include" "$f" | grep -qF "That stop needs no blocker and no further word from the user."'
done
for f in "$SKILL" "$GOAL" "$FAIL"; do
  n=$(basename "$f")
  check "$n does not phrase a gate as presented at #G-XX" '[ -s "$f" ] && ! grep -qF "presented at #G-XX" "$f"'
  check "$n does not list a context budget among the blocked exits" '[ -s "$f" ] && ! grep -qF "or the context budget nears its threshold" "$f"'
done

check "the context stop carries one number and is left out where there is no reading" \
  'grep -F "Always include" "$GOAL" | grep -qF "Give it ONE number" && grep -F "Always include" "$GOAL" | grep -qF "Leave the sentence out where the command prints no token count (\`no reading\`, or \`zone: off\`)"'
check "the command it names is one the status line has" \
  'grep -qF "if [ \"\${1:-}\" = \"--glance\" ]" "$KIT_DIR/.claude/scripts/status-line.sh" && grep -q "no reading" "$KIT_DIR/.claude/scripts/status-line.sh" && grep -q "echo \"zone:     off" "$KIT_DIR/.claude/scripts/status-line.sh"'
check "a refused context stop is ended by /goal clear, like the other two exits" \
  'grep -F "When an armed hook will not let go." "$SKILL" | grep -qF "Once the end state, the blocked exit or the context stop is recorded and the hook still refuses, tell the user \`/goal clear\`"'

echo "== The gate and user-close templates carry a floor"
# A gate condition with no floor looped the hook once the user decided in
# session and directed the work past the gate.
GATE_T=$(grep -F -- '- Cluster or phase:' "$GOAL" || true)
USER_T=$(grep -F -- '- Task whose close needs the user:' "$GOAL" || true)
check "the cluster template is found" '[ -n "$GATE_T" ]'
check "the user-close template is found" '[ -n "$USER_T" ]'
check "the cluster template carries the floor" 'printf "%s" "$GATE_T" | grep -qF "work past it on the user'"'"'s direction also satisfies this"'
check "the cluster template ends the unit before the gate, not at its telling" 'printf "%s" "$GATE_T" | grep -qF "summary is committed and ready to present" && ! printf "%s" "$GATE_T" | grep -qF "the session presents"'
check "the user-close template carries the floor" 'printf "%s" "$USER_T" | grep -qF "work past it on the user'"'"'s direction also satisfies this"'
check "the gate phrasing sentence carries the floor" 'grep -F "A gate is phrased the same way" "$GOAL" | grep -qF "also satisfies this"'
check "the reference gives the reason" 'grep -F "That template without a floor looped" "$FAIL" | grep -qF "/goal clear"'

echo "== Question dialogs name items in the dialog itself"
# A gloss written in the chat above a dialog does not reach the question
# check, which refused the dialog anyway.
QF=$(grep -F "inside the \`question\` field as well" "$SKILL" || true)
check "the question-field sentence is found" '[ -n "$QF" ]'
check "it says to name items in plain words or gloss them in the dialog" 'printf "%s" "$QF" | grep -qF "naming each item there in plain words or glossing it in the dialog itself"'
check "it says a chat gloss does not carry into the dialog" 'printf "%s" "$QF" | grep -qF "does not carry into the dialog"'
check "the gate paragraph says the same of gate dialogs" 'grep -F "Every question dialog at a gate names each item in plain words" "$SKILL" | grep -qF "DEPENDENT decision"'
check "the reference gives the reason" 'grep -F "inside the \`question\` field as well" "$FAIL" | grep -qF "glossed in that summary"'

echo
if [ "$RESULT" -eq 0 ]; then echo "GOAL-DELIVERY ACCEPTANCE: ALL CHECKS PASS"; else echo "GOAL-DELIVERY ACCEPTANCE: FAILURES ABOVE"; fi
exit "$RESULT"
