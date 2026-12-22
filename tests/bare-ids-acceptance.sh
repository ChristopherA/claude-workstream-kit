#!/bin/sh
# Offline acceptance test for the gloss check: `workstream-record.py
# bare-ids` over a project and over stdin, the Stop hook
# bare-id-guard.py over a transcript, the session-start hook's Gloss
# section, install.sh's Stop, PreToolUse and UserPromptSubmit
# registrations (idempotent), and the gloss reminder's one line. Cases:
# the canonical parenthetical and quoted forms pass; a home between
# the id and its gloss passes; a bare id, a possessive, and an id
# glossing an id fail; a second mention in the same paragraph
# inherits; the defining line, a code span, a fenced block and a
# struck span are exempt; completed notes and Decisions are not read;
# a gate id (#G-XX with letters only) is checked; the hook blocks once
# and lets the stop through when stop_hook_active is set or the turn
# is glossed; the hook ignores tool-result records when finding the
# turn's text.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SCRIPT="$KIT_DIR/.claude/scripts/workstream-record.py"
GUARD="$KIT_DIR/.claude/hooks/bare-id-guard.py"
HOOK="$KIT_DIR/.claude/hooks/session-start.sh"
REMIND="$KIT_DIR/.claude/hooks/gloss-reminder.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/ws-bare-ids-test.XXXXXX")
RESULT=0
trap 'rm -rf "$T"' EXIT
check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

mkdir -p "$T/p/.state/workstreams/feature/alpha"
cat > "$T/p/.state/ACTIVE.md" <<'FIX'
---
workstream: feature/alpha
task: "#AL-1 - the first build"
---
## Now

#AL-1 (the first build) is in flight; #G-AL waits behind it. D3
settles the shape, and `#AL-9` is only quoted here.

## Next

#AL-2's test, then #AL-2 (the smoke test) again.

## Blockers

None
FIX
cat > "$T/p/.state/workstreams/feature/alpha/workstream.md" <<'FIX'
---
name: alpha
type: feature
status: active
---
## Purpose

Build the thing D3 decided. #XX-N and #G-XX are the rule's own
placeholders.

**Critical path.** #AL-1 (the first build) -> #AL-2 -> #G-AL (the
build gate) -> CL.

## Backlog

### Build (AL)
- [ ] #AL-1: the first build, which reads L1 for its lesson
- [ ] #AL-2: the smoke test, after #AL-1 in feature/alpha (the first build)
- [x] #AL-0: done, its note names #AL-7 bare and that is frozen
  DONE 2026-01-01: #AL-7 and D9 both bare here, correctly unread.
- [ ] #G-AL: USER CHECKPOINT -- ~~#AL-8 struck~~ the build works

## Decisions
### D3 (2026-01-01): The shape
Decisions are frozen: #AL-6 bare here is not read.

## Learnings
- L1 (2026-01-01): a lesson citing #AL-5 "the fifth" -- integration target: docs/x.md

## Open Questions
- OQ-1: does #AL-3 need #AL-4 (the fourth)? Resolve at #AL-3.

## Deletion Criteria
- [ ] #AL-1 (the first build) shipped and #G-AL passed
- [x] a done criterion naming #AL-9 bare
FIX

python3 "$SCRIPT" bare-ids "$T/p" > "$T/out.json"
a() { jq -r ".files[] | select(.path == \"$1\") | $2" "$T/out.json"; }
A=.state/ACTIVE.md
W=.state/workstreams/feature/alpha/workstream.md

echo "== ACTIVE.md"
check "the glossed #AL-1 is not listed" '[ "$(a $A "[.bare[] | select(.id == \"#AL-1\")] | length")" = "0" ]'
check "the bare gate #G-AL is listed (a gate has no digit and is still an id)" '[ "$(a $A "[.bare[] | select(.id == \"#G-AL\")] | length")" = "1" ]'
check "the bare D3 is listed" '[ "$(a $A "[.bare[] | select(.id == \"D3\")] | length")" = "1" ]'
check "a code-span mention (#AL-9) is exempt" '[ "$(a $A "[.bare[] | select(.id == \"#AL-9\")] | length")" = "0" ]'
check "a possessive (#AL-2\x27s test) is bare, and the glossed second mention in the same paragraph does not rescue it" \
  '[ "$(a $A "[.bare[] | select(.id == \"#AL-2\")] | length")" = "1" ] && [ "$(a $A "[.bare[] | select(.id == \"#AL-2\")][0].line")" = "12" ]'
check "ACTIVE.md count is 3" '[ "$(a $A .count)" = "3" ]'

echo "== workstream.md: live prose only"
check "Purpose: D3 bare is listed; the placeholders #XX-N and #G-XX are not" \
  '[ "$(a $W "[.bare[] | select(.id == \"D3\")] | length")" = "1" ] && [ "$(a $W "[.bare[] | select(.id == \"#XX-N\" or .id == \"#G-XX\")] | length")" = "0" ]'
check "critical path: #AL-2 bare is listed once from the paragraph (line 11), and the gate whose gloss wraps onto the next line is not" \
  '[ "$(a $W "[.bare[] | select(.id == \"#AL-2\" and .line == 11)] | length")" = "1" ] && [ "$(a $W "[.bare[] | select(.id == \"#G-AL\" and .line == 11)] | length")" = "0" ]'
check "an open task line: its own id is exempt, the L1 it cites is bare" \
  '[ "$(a $W "[.bare[] | select(.id == \"L1\")] | length")" = "1" ] && [ "$(a $W "[.bare[] | select(.id == \"#AL-1\" and .line == 17)] | length")" = "0" ]'
check "a home between id and gloss passes (#AL-1 in feature/alpha (the first build))" '[ "$(a $W "[.bare[] | select(.line == 18)] | length")" = "0" ]'
check "a completed task and its note are not read (#AL-7, D9 absent)" '[ "$(a $W "[.bare[] | select(.id == \"#AL-7\" or .id == \"D9\")] | length")" = "0" ]'
check "a struck span on the gate line is exempt (#AL-8 absent)" '[ "$(a $W "[.bare[] | select(.id == \"#AL-8\")] | length")" = "0" ]'
check "Decisions are not read (#AL-6 absent)" '[ "$(a $W "[.bare[] | select(.id == \"#AL-6\")] | length")" = "0" ]'
check "Learnings are not read (#AL-5 absent, quoted or not)" '[ "$(a $W "[.bare[] | select(.id == \"#AL-5\")] | length")" = "0" ]'
check "an unresolved OQ: #AL-3 bare once (second mention inherits), #AL-4 glossed" \
  '[ "$(a $W "[.bare[] | select(.id == \"#AL-3\")] | length")" = "1" ] && [ "$(a $W "[.bare[] | select(.id == \"#AL-4\")] | length")" = "0" ]'
check "an open criterion: #G-AL bare; a done criterion is not read (#AL-9 absent)" \
  '[ "$(a $W "[.bare[] | select(.id == \"#G-AL\" and .line == 34)] | length")" = "1" ] && [ "$(a $W "[.bare[] | select(.id == \"#AL-9\")] | length")" = "0" ]'
check "total is the sum of the files" '[ "$(jq -r .total "$T/out.json")" = "$(jq -r "[.files[].count] | add" "$T/out.json")" ]'

echo "== --text and --stdin"
python3 "$SCRIPT" bare-ids "$T/p" --text > "$T/out.txt"
check "--text prints one line per file with the distinct ids" 'grep -q "^\.state/ACTIVE\.md: 3 bare id mention(s): #G-AL, D3, #AL-2$" "$T/out.txt"'
check "--stdin reads a draft: the quoted form passes, the bare id is listed" \
  '[ "$(printf "#G-QG \"the kit gate\" stands; #QG-1 too.\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "1" ]'
check "--stdin --text prints nothing on a glossed draft" '[ -z "$(printf "#QG-1 (the first) stands.\n" | python3 "$SCRIPT" bare-ids --stdin --text)" ]'
# Empty input is a sweep error, not a clean draft: it used to print
# total 0 and exit 0, the same as a draft with no bare id.
rc=0; printf '' | python3 "$SCRIPT" bare-ids --stdin >"$T/empty.out" 2>"$T/empty.err" || rc=$?
check "--stdin on empty input exits 2, naming the empty input on stderr, printing no result" \
  '[ "$rc" -eq 2 ] && grep -q "read no text" "$T/empty.err" && [ ! -s "$T/empty.out" ]'
rc=0; printf ' \n\t\n' | python3 "$SCRIPT" bare-ids --stdin --text >/dev/null 2>"$T/empty.err" || rc=$?
check "--stdin on whitespace-only input exits 2 too" '[ "$rc" -eq 2 ] && grep -q "read no text" "$T/empty.err"'
rc=0; printf "#QG-1 (the first) stands.\n" | python3 "$SCRIPT" bare-ids --stdin >/dev/null 2>&1 || rc=$?
check "control: a glossed draft still exits 0" '[ "$rc" -eq 0 ]'
check "a fenced block is exempt" '[ "$(printf "text\n\`\`\`\n- [ ] #QG-1: quoted line naming #QG-2\n\`\`\`\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "0" ]'
check "an id glossing an id does not count" '[ "$(printf "see (#QG-2) here\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "1" ]'
check "a backticked home between id and gloss passes, a task id and a Decision id alike" '[ "$(printf "#QX-3 in \`project/tier\` (the split) and D12 at \`ws/tier-2026-01-01\` (the call)\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "0" ]'
check "an id inside parentheses is glossed by a comma phrase there, with or without a home" '[ "$(printf "routed (D11 in project/tier, the split) and (resolve at #QX-3, the format task)\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "0" ]'
check "inside parentheses, no comma gloss or a comma before only an id is still bare" '[ "$(printf "(resolve at #QX-3) and (D11, #QX-4) here\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r "[.files[].bare[].id] | join(\",\")")" = "#QX-3,D11,#QX-4" ]'
check "a comma phrase OUTSIDE parentheses does not gloss" '[ "$(printf "D11, the split, is decided\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "1" ]'
check "a back-reference (there, here) between id and gloss passes, and without a gloss is bare" '[ "$(printf "D12 there (the call) and #QX-3 here (the split)\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "0" ] && [ "$(printf "D12 there is the call\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "1" ]'
check "a home followed by its rotation tag, then a gloss, passes, in either gloss form" '[ "$(printf "#QX-3 in feature/x-y at ws/x-y-2026-01-01 (the probe run) and (D12 in feature/x-y at ws/x-y-2026-01-01, the call)\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "0" ]'
check "and the same home and tag with no gloss is still bare" '[ "$(printf "#QX-3 in feature/x-y at ws/x-y-2026-01-01 waits, and (D12 in feature/x-y at ws/x-y-2026-01-01) too\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "2" ]'
check "a backticked home with no gloss after it is still bare" '[ "$(printf "#QX-3 in \`project/tier\` waits\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "1" ]'
check "a project home between id and gloss passes, plain, backticked and with its workstream" '[ "$(printf "#QX-3 in other-proj (the split), D12 in \`other_proj\` (the call) and #QX-4 in other-proj'"'"'s feature/tier (the move)\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "0" ]'
check "a closed workstream in another project, by its archive tag, passes, plain and backticked" '[ "$(printf "#QX-3 in other-proj'"'"'s ws/tier-split (the move) and D12 in \`other-proj\`'"'"'s \`ws/tier-split\` (the call)\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "0" ]'
check "an archive-tag home in another project with no gloss after it is still bare" '[ "$(printf "#QX-3 in other-proj'"'"'s ws/tier-split waits\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "1" ]'
check "a project home with no gloss after it is still bare" '[ "$(printf "#QX-3 in other-proj waits\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "1" ]'
check "an ordinary word after in is no home, so the id stays bare" '[ "$(printf "#QX-3 in progress (the split) and D12 in the (call)\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "2" ]'
check "an archive tag named as one (at tag ws/...) between id and gloss passes, plain and backticked" '[ "$(printf "D4 at tag \`ws/old-ws\` (the call) and #QX-3 at tag ws/old-ws (the split)\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "0" ]'
check "at tag with no gloss after it, or with no tag, is still bare" '[ "$(printf "D4 at tag \`ws/old-ws\` waits and #QX-3 at tag (the split)\n" | python3 "$SCRIPT" bare-ids --stdin | jq -r .total)" = "2" ]'

echo "== Two more forms a reader follows, and runs of bare numbers"
ids() { printf "%s\n" "$1" | python3 "$SCRIPT" bare-ids --stdin | jq -r "[.files[].bare[].id] | join(\",\")"; }
check "the description first, the id alone in parentheses after it, passes" '[ -z "$(ids "the nested-gloss fix (#QX-6) is queued and the VPS question (OQ-5) waits")" ]'
check "a range after a description passes (D18 to D19)" '[ -z "$(ids "the campaign Decisions (D18 to D19) stand")" ]'
check "one word before the parenthesis describes nothing (see (#QX-6) stays bare)" '[ "$(ids "see (#QX-6) here")" = "#QX-6" ]'
check "a list of ids after a group label names no member" '[ "$(ids "three open tasks (#QX-1, #QX-2, #QX-3) wait")" = "#QX-1,#QX-2,#QX-3" ]'
check "a hyphenated word beside an id is not a home: (user-approved, D1 here) stays bare" '[ "$(ids "its review (user-approved, D1 here). Then more")" = "D1" ]'
check "a colon or dash label at the start of a line or bold label passes" '[ -z "$(ids "- #QX-7: a fix task should close on its result")" ] && [ -z "$(ids "**#QX-8 -- an earlier claim kept**")" ] && [ -z "$(ids "**Decision D5:** the host is reached through the browser")" ]'
check "a colon inside an opening parenthesis passes (D41: the frame)" '[ -z "$(ids "the widget (D41: the frame and its label) ships")" ]'
check "a colon or dash mid-sentence is punctuation, so the id stays bare" '[ "$(ids "gated on #G-QG -- there is no point yet")" = "#G-QG" ] && [ "$(ids "decide the path from D3 and D4: take the game")" = "D3,D4" ]'
check "a range written with a dash is no gloss (D10 and D16 bare)" '[ "$(ids "decisions D10–D16 with adoption decided")" = "D10,D16" ]'
check "a run of bare numbers after a task id reports each, in text order" '[ "$(ids "#QX-8, 9, 15 and 21–27 are evaluations, then D3")" = "#QX-8,#QX-9,#QX-15,#QX-21,#QX-27,D3" ]'
check "a count or a date after an id is not a run" '[ "$(ids "#QX-3, 4 more tasks")" = "#QX-3" ] && [ "$(ids "on #QX-3, 2026-12-01 it ran")" = "#QX-3" ]'
check "a gloss holding one nested parenthetical passes, the outer id and the inner Decision alike" '[ -z "$(ids "#QX-15 there (three fixes, now also the faces D16 there (the decided calls, read together) lists) today")" ]'
check "two levels of nesting are no gloss" '[ "$(ids "see #QX-15 (three fixes (and more (deep)) lists) today")" = "#QX-15" ]'
check "an id beside a nested aside that is not its gloss stays bare" '[ "$(ids "#QX-15 is done (see (the note)) today")" = "#QX-15" ]'
fm() { python3 "$SCRIPT" bare-ids --stdin <"$1" | jq -r "[.files[].bare[] | \"\\(.line):\\(.id)\"] | join(\",\")"; }
printf -- '---\nworkstream: feature/a\ntask: "#QX-2 - formats"\n---\n## Now\nWorking #QX-9 today.\n' > "$T/fm1.md"
printf -- '---\nworkstream: feature/a\ntask: "#QX-2 - formats"\n---\n' > "$T/fm2.md"
printf -- '---\nA note on #QX-2 first.\n---\nThen #QX-9.\n' > "$T/fm3.md"
check "--stdin skips flat frontmatter as the root mode does, keeping line numbers" '[ "$(fm "$T/fm1.md")" = "6:#QX-9" ]'
check "--stdin skips frontmatter with nothing after it" '[ -z "$(fm "$T/fm2.md")" ] && [ -s "$T/fm2.md" ]'
check "--stdin reads a draft opening with a --- rule whole" '[ "$(fm "$T/fm3.md")" = "2:#QX-2,4:#QX-9" ]'

echo "== A question resolved in place is not live content"
mkdir -p "$T/oq/.state/workstreams/feature/alpha"
printf -- '## Open Questions\n- OQ-1: ~~which form?~~ RESOLVED 2026-01-01 via #ZZ-9: the plain one, see #ZZ-7.\n- OQ-2: still open, see #ZZ-8.\n- OQ-3: open, though it quotes ~~RESOLVED~~ in a strike, see #ZZ-6.\n' > "$T/oq/.state/workstreams/feature/alpha/workstream.md"
check "only the open questions' bare ids are listed (#ZZ-8, #ZZ-6), not the resolved one's (#ZZ-9, #ZZ-7)" \
  '[ "$(python3 "$SCRIPT" bare-ids "$T/oq" | jq -r "[.files[].bare[].id] | sort | join(\",\")")" = "#ZZ-6,#ZZ-8" ]'

echo "== Vary one input: glossing the gate in ACTIVE.md drops the count by one"
sed -i.bak 's/#G-AL waits behind it/#G-AL (the build gate) waits behind it/' "$T/p/$A" && rm -f "$T/p/$A.bak"
check "ACTIVE.md count is 2 after the gloss" '[ "$(python3 "$SCRIPT" bare-ids "$T/p" | jq -r ".files[] | select(.path == \"$A\") | .count")" = "2" ]'

echo "== The Stop hook"
cat > "$T/t.jsonl" <<'FIX'
{"type":"user","message":{"role":"user","content":"report please"}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Earlier turn text with #OLD-1 bare, which belongs to a previous turn."}]}}
{"type":"user","message":{"role":"user","content":"and again"}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","id":"x","name":"Bash","input":{}}]}}
{"type":"user","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"x","content":"ok"}]}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Done: #AL-1 (the first build) landed; #G-AL waits. Run `rg '#AL-9'`."}]}}
FIX
printf '{"transcript_path":"%s","stop_hook_active":false}' "$T/t.jsonl" > "$T/in-false.json"
printf '{"transcript_path":"%s","stop_hook_active":true}' "$T/t.jsonl" > "$T/in-true.json"
printf '{"transcript_path":"%s"}' "$T/t.jsonl" > "$T/in-plain.json"
printf '{"transcript_path":"%s"}' "$T/nowhere.jsonl" > "$T/in-missing.json"
OUT=$(python3 "$GUARD" < "$T/in-false.json")
check "a bare gate in the turn's final text blocks the stop" 'printf "%s" "$OUT" | jq -e ".decision == \"block\"" >/dev/null'
check "the reason names the bare id and the canonical form" 'printf "%s" "$OUT" | jq -r .reason | grep -q "#G-AL" && printf "%s" "$OUT" | jq -r .reason | grep -q "(the phase split question)"'
check "the previous turn's bare id (#OLD-1) is not reported: the walk stops at the last human message" '! printf "%s" "$OUT" | jq -r .reason | grep -q "OLD-1"'
check "the glossed #AL-1 and the code-span #AL-9 are not reported" '! printf "%s" "$OUT" | jq -r .reason | grep -qE "AL-1|AL-9"'
check "stop_hook_active true: no output, exit 0" '[ -z "$(python3 "$GUARD" < "$T/in-true.json")" ]'
sed -i.bak 's/#G-AL waits/#G-AL (the build gate) waits/' "$T/t.jsonl" && rm -f "$T/t.jsonl.bak"
check "a glossed turn: no output, exit 0" '[ -z "$(python3 "$GUARD" < "$T/in-plain.json")" ]'
cat > "$T/t2.jsonl" <<'FIX'
{"type":"user","message":{"role":"user","content":"go"}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"A recap early in the turn with #ZZ-1 bare, already shown."}]}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","id":"y","name":"Bash","input":{}}]}}
{"type":"user","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"y","content":"ok"}]}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Closing message, clean: #ZZ-2 (the second) landed."}]}}
FIX
printf '{"transcript_path":"%s"}' "$T/t2.jsonl" > "$T/in-t2.json"
check "only the FINAL message is judged: a bare id in an earlier message of the same turn does not block a clean closing message" '[ -z "$(python3 "$GUARD" < "$T/in-t2.json")" ]'
cat > "$T/t3.jsonl" <<'FIX'
{"type":"user","message":{"role":"user","content":"go"}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"First paragraph of the final message, #ZZ-3 bare."}]}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Second text record of the same final message, clean."}]}}
FIX
printf '{"transcript_path":"%s"}' "$T/t3.jsonl" > "$T/in-t3.json"
check "a final message split across two text records is judged whole (the first record's bare id blocks)" 'python3 "$GUARD" < "$T/in-t3.json" | jq -r .reason | grep -q "#ZZ-3"'
cat > "$T/t4.jsonl" <<'FIX'
{"type":"user","message":{"role":"user","content":"go"}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Opening of the final message, #ZZ-4 bare."}]}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"thinking","thinking":"a pause between two text records"}]}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Close of the final message, #ZZ-5 bare."}]}}
{"type":"api-request-blob","message":{"content":[{"type":"thinking"},{"type":"text","text":"request copy"},{"type":"tool_use","name":"Bash"}]}}
{"type":"api-request"}
{"type":"data-flow-records"}
{"type":"attachment","attachment":{"type":"hook_success","hookEvent":"PostToolUse"}}
{"type":"system","subtype":"turn_duration"}
FIX
printf '{"transcript_path":"%s"}' "$T/t4.jsonl" > "$T/in-t4.json"
check "a transcript ending in bookkeeping records after the message (as Claude Code writes it at Stop) is still judged" 'python3 "$GUARD" < "$T/in-t4.json" | jq -r .reason | grep -q "#ZZ-5"'
check "a thinking record between two text records of the final message does not end it (#ZZ-4 is judged too)" 'python3 "$GUARD" < "$T/in-t4.json" | jq -r .reason | grep -q "#ZZ-4"'
jq -n --arg p "$T/t2.jsonl" '{transcript_path:$p, last_assistant_message:"Closing message as passed: #ZZ-6 bare."}' > "$T/in-lam.json"
check "last_assistant_message is judged when Claude Code passes it" 'python3 "$GUARD" < "$T/in-lam.json" | jq -r .reason | grep -q "#ZZ-6"'
jq -n --arg p "$T/t3.jsonl" '{transcript_path:$p, last_assistant_message:"Clean as passed: #ZZ-7 (the seventh) landed."}' > "$T/in-lam-clean.json"
check "last_assistant_message wins over the transcript: a clean message passes though the transcript ends bare" '[ -z "$(python3 "$GUARD" < "$T/in-lam-clean.json")" ]'
check "a missing transcript: no output, exit 0" '[ -z "$(python3 "$GUARD" < "$T/in-missing.json")" ] && printf "{}" | python3 "$GUARD" >/dev/null'

echo "== The question-dialog check (PreToolUse on AskUserQuestion)"
Q='{"hook_event_name":"PreToolUse","session_id":"sess-a","tool_name":"AskUserQuestion","tool_input":{"questions":[{"header":"Next","question":"Build #QG-4 (the guard fix) now?","multiSelect":false,"options":[{"label":"Build now","description":"Then present #QG-4 at #G-QG."},{"label":"Wait","description":"Hold for the sitting."}]}]}}'
OUT=$(printf '%s' "$Q" | TMPDIR="$T" python3 "$GUARD")
check "a bare gate in an option description denies the question" 'printf "%s" "$OUT" | jq -e ".hookSpecificOutput.permissionDecision == \"deny\"" >/dev/null'
check "the reason names the bare gate and not the id glossed in the question (#QG-4 inherits across its options)" 'printf "%s" "$OUT" | jq -r .hookSpecificOutput.permissionDecisionReason | grep -q "#G-QG" && ! printf "%s" "$OUT" | jq -r .hookSpecificOutput.permissionDecisionReason | grep -q "QG-4"'
check "the same question asked again in the same session goes through" '[ -z "$(printf "%s" "$Q" | TMPDIR="$T" python3 "$GUARD")" ]'
check "the same question in another session is refused again" 'printf "%s" "$Q" | sed "s/sess-a/sess-b/" | TMPDIR="$T" python3 "$GUARD" | jq -e ".hookSpecificOutput.permissionDecision == \"deny\"" >/dev/null'
check "a glossed question goes through" '[ -z "$(printf "%s" "$Q" | sed "s/at #G-QG/at #G-QG (the kit gate)/; s/sess-a/sess-c/" | TMPDIR="$T" python3 "$GUARD")" ]'
check "another tool is not judged" '[ -z "$(printf "%s" "$Q" | sed "s/AskUserQuestion/Bash/; s/sess-a/sess-d/" | TMPDIR="$T" python3 "$GUARD")" ]'

echo "== The session-start hook's Gloss section"
OUT=$(CLAUDE_PROJECT_DIR="$T/p" sh "$HOOK" 2>/dev/null)
check "the hook prints a Gloss section naming ACTIVE.md's bare ids" 'printf "%s\n" "$OUT" | grep -q "^Gloss (workstream-record.py bare-ids" && printf "%s\n" "$OUT" | grep -q "^  \.state/ACTIVE\.md: 2 bare id mention(s)"'
check "the workstream file has its own line" 'printf "%s\n" "$OUT" | grep -q "^  \.state/workstreams/feature/alpha/workstream.md: "'
check "bare ids are not a drain symptom" '! printf "%s\n" "$OUT" | grep -q "fires -- .*bare"'

echo "== The gloss reminder (UserPromptSubmit)"
rc=0; OUT=$(CLAUDE_PROJECT_DIR="$T/p" sh "$REMIND" </dev/null 2>&1) || rc=$?
check "the reminder prints exactly one line in a project with .state/" '[ "$rc" -eq 0 ] && [ "$(printf "%s\n" "$OUT" | wc -l | tr -d " ")" = "1" ] && printf "%s\n" "$OUT" | grep -q "^Gloss rule (workstream kit): "'
check "the reminder's own example id passes the detector" '[ "$(printf "%s\n" "$OUT" | python3 "$SCRIPT" bare-ids --stdin 2>/dev/null | jq -r .total)" = "0" ]'
check "the reminder names the first mention in each paragraph, where re-mentions were missed" 'printf "%s\n" "$OUT" | grep -q "at its first mention in each paragraph"'
check "and the detector reads that line (control: the example made bare is caught)" '[ "$(printf "%s\n" "$OUT" | sed "s/ (the phase split question)//" | python3 "$SCRIPT" bare-ids --stdin 2>/dev/null | jq -r .total)" = "1" ]'
mkdir -p "$T/nostate"
rc=0; OUT=$(CLAUDE_PROJECT_DIR="$T/nostate" sh "$REMIND" </dev/null 2>&1) || rc=$?
check "the reminder prints nothing and exits 0 in a project with no .state/" '[ "$rc" -eq 0 ] && [ -z "$OUT" ]'

echo "== install.sh registers the Stop, PreToolUse and UserPromptSubmit hooks, idempotently"
if command -v jq >/dev/null 2>&1; then
  mkdir -p "$T/q"
  git -C "$T/q" init -q -b main; git -C "$T/q" config commit.gpgsign false; git -C "$T/q" config user.email f@example.invalid; git -C "$T/q" config user.name F; git -C "$T/q" commit -q --allow-empty -m init
  sh "$KIT_DIR/install.sh" "$T/q" >/dev/null 2>&1 || true
  check "a fresh install registers Stop -> bare-id-guard.py" 'jq -e ".hooks.Stop | any(.[] | .hooks[]?; .command | test(\"bare-id-guard.py\"))" "$T/q/.claude/settings.json" >/dev/null'
  check "and SessionStart is still registered" 'jq -e ".hooks.SessionStart | any(.[] | .hooks[]?; .command | test(\"session-start.sh\"))" "$T/q/.claude/settings.json" >/dev/null'
  check "a fresh install registers PreToolUse, matcher AskUserQuestion -> bare-id-guard.py" 'jq -e ".hooks.PreToolUse | any(.[]; .matcher == \"AskUserQuestion\" and any(.hooks[]?; .command | test(\"bare-id-guard.py\")))" "$T/q/.claude/settings.json" >/dev/null'
  check "a fresh install registers UserPromptSubmit -> gloss-reminder.sh" 'jq -e ".hooks.UserPromptSubmit | any(.[] | .hooks[]?; .command | test(\"gloss-reminder.sh\"))" "$T/q/.claude/settings.json" >/dev/null'
  sh "$KIT_DIR/install.sh" "$T/q" >/dev/null 2>&1 || true
  check "a second install adds no second UserPromptSubmit entry" '[ "$(jq -r "[.hooks.UserPromptSubmit[] | .hooks[] | select(.command | test(\"gloss-reminder.sh\"))] | length" "$T/q/.claude/settings.json")" = "1" ]'
  check "a second install adds no second Stop entry" '[ "$(jq -r "[.hooks.Stop[] | .hooks[] | select(.command | test(\"bare-id-guard.py\"))] | length" "$T/q/.claude/settings.json")" = "1" ]'
  check "a second install adds no second PreToolUse entry" '[ "$(jq -r "[.hooks.PreToolUse[] | select(.matcher == \"AskUserQuestion\") | .hooks[] | select(.command | test(\"bare-id-guard.py\"))] | length" "$T/q/.claude/settings.json")" = "1" ]'
  check "the hook file was installed and is executable" '[ -x "$T/q/.claude/hooks/bare-id-guard.py" ]'
  check "the reminder hook was installed" '[ -f "$T/q/.claude/hooks/gloss-reminder.sh" ]'
else
  echo "SKIP: jq absent, install registration not checked"
fi

echo "== Exit codes and no writes"
rc=0; python3 "$SCRIPT" bare-ids >/dev/null 2>&1 || rc=$?
check "bare-ids with no root: exit 2" '[ "$rc" -eq 2 ]'
rc=0; python3 "$SCRIPT" bare-ids "$T/nowhere" >/dev/null 2>&1 || rc=$?
check "bare-ids on a root with no .state: exit 2" '[ "$rc" -eq 2 ]'
check "self-check still passes" 'python3 "$SCRIPT" self-check >/dev/null'

echo
if [ "$RESULT" -eq 0 ]; then echo "BARE-IDS ACCEPTANCE: ALL CHECKS PASS"; else echo "BARE-IDS ACCEPTANCE: FAILURES ABOVE"; fi
exit "$RESULT"
