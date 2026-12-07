#!/bin/sh
# Acceptance test for the status line (registered by default, set-if-absent).
# Mechanical -- no Claude Code session required. Run from anywhere:
#   sh tests/statusline-acceptance.sh
set -eu
# The status line's own settings come from the environment, and a user who
# sets the documented zone (or context directory) made the default-zone
# checks below fail with no code changed. Each check that wants a value
# passes it on its own command line.
unset WORKSTREAM_KIT_SMART_ZONE_K WORKSTREAM_KIT_CONTEXT_DIR

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
PROJ="${TMPDIR:-/tmp}/kit-statusline-proj.$$"
RESULT=0
check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

command -v jq >/dev/null 2>&1 || { echo "SKIP: jq required for this test"; exit 0; }

echo "== Setup: fresh project at $PROJ"
rm -rf "$PROJ"
mkdir -p "$PROJ" && cd "$PROJ"
git init -q -b main

echo "== Default install: script present, statusLine registered, hooks intact"
"$KIT_DIR/install.sh" "$PROJ" >/dev/null
check "script copied" "[ -x .claude/scripts/status-line.sh ]"
check "statusLine registered by default" "jq -e '.statusLine.command | test(\"status-line.sh\")' .claude/settings.json >/dev/null"
check "statusLine type is command" "[ \"\$(jq -r .statusLine.type .claude/settings.json)\" = command ]"
check "hooks present after install" "jq -e .hooks.SessionStart .claude/settings.json >/dev/null"

# Mock statusLine stdin payload; project_dir is what the registered command resolves against.
printf 'workstream: feature/demo\n' > .state/ACTIVE.md
INPUT=$(printf '{"model":{"display_name":"Opus"},"workspace":{"project_dir":"%s"},"context_window":{"used_percentage":30},"cost":{"total_cost_usd":0}}' "$PROJ")

echo "== Registered command resolves the project script and renders (end-to-end)"
CMD=$(jq -r .statusLine.command .claude/settings.json)
OUT=$(printf '%s' "$INPUT" | sh -c "$CMD")
if printf '%s' "$OUT" | grep -q 'feature/demo'; then echo "PASS: registered command resolves script + renders workstream"; else echo "FAIL: registered command resolves script + renders workstream"; RESULT=1; fi
if printf '%s' "$OUT" | grep -q "$(basename "$PROJ")"; then echo "PASS: registered command renders project basename"; else echo "FAIL: registered command renders project basename"; RESULT=1; fi
if printf '%s' "$OUT" | grep -q '50%'; then echo "PASS: registered command renders remaining-to-compact %"; else echo "FAIL: registered command renders remaining-to-compact %"; RESULT=1; fi

echo "== Script renders correctly when invoked directly too"
OUT2=$(printf '%s' "$INPUT" | sh .claude/scripts/status-line.sh)
if printf '%s' "$OUT2" | grep -q 'feature/demo'; then echo "PASS: direct invocation renders workstream"; else echo "FAIL: direct invocation renders workstream"; RESULT=1; fi

echo "== --context reads the newest record for THIS project and stays silent otherwise"
CTX="$PROJ/ctx"; mkdir -p "$CTX" "$PROJ/other"
check "no record: no output, exit 0" "[ -z \"\$(WORKSTREAM_KIT_CONTEXT_DIR=\"\$CTX\" sh .claude/scripts/status-line.sh --context \"\$PROJ\")\" ]"
# The writer, pointed at the same directory, produces the record the reader selects.
INPUT2=$(printf '{"model":{"display_name":"Opus"},"workspace":{"project_dir":"%s"},"context_window":{"used_percentage":45,"remaining_percentage":55,"context_window_size":200000},"cost":{"total_cost_usd":0},"session_id":"sess-a"}' "$PROJ")
printf '%s' "$INPUT2" | WORKSTREAM_KIT_CONTEXT_DIR="$CTX" sh .claude/scripts/status-line.sh >/dev/null
check "the writer wrote its record into the overridden directory" "[ -f \"\$CTX/claude-sess-a-context.json\" ]"
# A newer record for ANOTHER project, and an older one for this project: the newest for THIS project wins.
jq -n --arg p "$PROJ/other" '{session_id:"sess-b",project_dir:$p,remaining_pct:10,usable_consumed_pct:99,updated:"2099-01-01T00:00:00Z"}' > "$CTX/claude-sess-b-context.json"
jq -n --arg p "$PROJ" '{session_id:"sess-c",project_dir:$p,remaining_pct:90,usable_consumed_pct:5,updated:"2000-01-01T00:00:00Z"}' > "$CTX/claude-sess-c-context.json"
OUT3=$(WORKSTREAM_KIT_CONTEXT_DIR="$CTX" sh .claude/scripts/status-line.sh --context "$PROJ")
check "--context prints the two numbers from this project's newest record (sess-a), not the other project's newer one" \
  "[ \"\$OUT3\" = 'context: 0% of usable consumed, 55% of window remaining' ]"
check "--context for the other project selects its own record" \
  "[ \"\$(WORKSTREAM_KIT_CONTEXT_DIR=\"\$CTX\" sh .claude/scripts/status-line.sh --context \"\$PROJ/other\")\" = 'context: 99% of usable consumed, 10% of window remaining' ]"
check "--context for a project with no record prints nothing" "[ -z \"\$(WORKSTREAM_KIT_CONTEXT_DIR=\"\$CTX\" sh .claude/scripts/status-line.sh --context \"\$PROJ/nowhere\")\" ]"
rc=0; sh .claude/scripts/status-line.sh --context >/dev/null 2>&1 || rc=$?
check "--context without a directory: exit 2" '[ "$rc" -eq 2 ]'
echo "== --context with a session id reads that session's record only"
SL='sh .claude/scripts/status-line.sh'
check "an id reads its own record (sess-c), not the project's newest (sess-a)" \
  "[ \"\$(WORKSTREAM_KIT_CONTEXT_DIR=\"\$CTX\" $SL --context \"\$PROJ\" sess-c)\" = 'context: 5% of usable consumed, 90% of window remaining' ]"
check "an id with no record prints nothing, never another session's" \
  "[ -z \"\$(WORKSTREAM_KIT_CONTEXT_DIR=\"\$CTX\" $SL --context \"\$PROJ\" sess-none)\" ]"
check "an empty id, an unsubstituted variable's expansion, falls back to the newest" \
  "[ \"\$(WORKSTREAM_KIT_CONTEXT_DIR=\"\$CTX\" $SL --context \"\$PROJ\" '')\" = 'context: 0% of usable consumed, 55% of window remaining' ]"
mkdir -p "$CTX/sub"; cp "$CTX/claude-sess-c-context.json" "$CTX/sub/claude-x-context.json"
check "an id carrying a path prints nothing, though the file it names exists" \
  "[ -z \"\$(WORKSTREAM_KIT_CONTEXT_DIR=\"\$CTX\" $SL --context \"\$PROJ\" 'sub/claude-x')\" ] && [ -f \"\$CTX/sub/claude-x-context.json\" ]"
rm -rf "$CTX/sub"
check "the default directory is /tmp (the writer's), read with a trailing slash" "grep -q 'CONTEXT_DIR%/}/' .claude/scripts/status-line.sh && grep -q 'CONTEXT_DIR:-/tmp' .claude/scripts/status-line.sh"

echo "== Idempotent: re-run does not change settings.json"
jq -S . .claude/settings.json > before.json
"$KIT_DIR/install.sh" "$PROJ" >/dev/null
jq -S . .claude/settings.json > after.json
check "statusLine merge is idempotent" "diff -q before.json after.json >/dev/null"

echo "== Never clobber a pre-existing statusLine (set-if-absent)"
jq '.statusLine={type:"command",command:"custom-sl"}' .claude/settings.json > ss.tmp && mv ss.tmp .claude/settings.json
"$KIT_DIR/install.sh" "$PROJ" >/dev/null
check "existing statusLine preserved" "[ \"\$(jq -r .statusLine.command .claude/settings.json)\" = custom-sl ]"

cd /
echo "== The smart-zone figure beside the usable-window one"
SL="sh $PROJ/.claude/scripts/status-line.sh"  # absolute: the section above left the project
zin() { printf '{"model":{"display_name":"Opus"},"workspace":{"project_dir":"%s"},"context_window":{"used_percentage":30,"remaining_percentage":70,"context_window_size":1000000%s},"session_id":"%s"}' "$PROJ" "$1" "$2"; }
ZCTX="$PROJ/zctx"; mkdir -p "$ZCTX"
L2=$(zin ',"total_input_tokens":100000' z1 | WORKSTREAM_KIT_CONTEXT_DIR="$ZCTX" $SL | tail -1)
check "100k tokens against the 150k default reads 66% of zone, green, after the usable-window figure" \
  "printf '%s' \"\$L2\" | grep -q '50%.* | .\\[0;32m66% of zone'"
L2=$(zin ',"total_input_tokens":160000' z2 | WORKSTREAM_KIT_CONTEXT_DIR="$ZCTX" $SL | tail -1)
check "160k reads 106% of zone, yellow" "printf '%s' \"\$L2\" | grep -q '0;33m106% of zone'"
L2=$(zin ',"total_input_tokens":310000' z3 | WORKSTREAM_KIT_CONTEXT_DIR="$ZCTX" $SL | tail -1)
check "310k reads 206% of zone, red" "printf '%s' \"\$L2\" | grep -q '0;31m206% of zone'"
L2=$(zin '' z4 | WORKSTREAM_KIT_CONTEXT_DIR="$ZCTX" $SL | tail -1)
check "with no token count, used_percentage times the window stands in (300k, 200%)" "printf '%s' \"\$L2\" | grep -q '200% of zone'"
L2=$(zin ',"total_input_tokens":100000' z5 | WORKSTREAM_KIT_SMART_ZONE_K=50 WORKSTREAM_KIT_CONTEXT_DIR="$ZCTX" $SL | tail -1)
check "WORKSTREAM_KIT_SMART_ZONE_K sets the zone (100k of 50k is 200%)" "printf '%s' \"\$L2\" | grep -q '200% of zone'"
L2=$(zin ',"total_input_tokens":100000' z6 | WORKSTREAM_KIT_SMART_ZONE_K=0 WORKSTREAM_KIT_CONTEXT_DIR="$ZCTX" $SL | tail -1)
check "a zone of 0 hides the figure and keeps the usable-window one (control)" "! printf '%s' \"\$L2\" | grep -q 'of zone' && printf '%s' \"\$L2\" | grep -q '50%'"
check "the record carries the token count and the zone" \
  "[ \"\$(jq -c '[.tokens, .smart_zone_k]' \"\$ZCTX/claude-z1-context.json\")\" = '[100000,150]' ]"
check "--context is unchanged by the zone (the capture skill quotes it)" \
  "[ \"\$(WORKSTREAM_KIT_CONTEXT_DIR=\"\$ZCTX\" \$SL --context \"\$PROJ\" z1)\" = 'context: 0% of usable consumed, 70% of window remaining' ]"

echo "== --glance prints what the render showed, from the same record"
# The session id the glance falls back to is the harness's; a suite run
# inside a session must not read that session's record.
unset CLAUDE_CODE_SESSION_ID
GCTX="$PROJ/gctx"; mkdir -p "$GCTX"
gl() { WORKSTREAM_KIT_CONTEXT_DIR="$GCTX" $SL --glance "$PROJ" "$@" </dev/null; }
REND=$(zin ',"total_input_tokens":100000' g1 | WORKSTREAM_KIT_CONTEXT_DIR="$GCTX" $SL)
GL=$(gl g1)
check "line 1 is the render's line 1" "[ \"\$(printf '%s\n' \"\$GL\" | head -1)\" = \"\$(printf '%s\n' \"\$REND\" | head -1)\" ] && printf '%s' \"\$GL\" | head -1 | grep -q 'feature/demo'"
check "the window figure is the render's 50%, green as a word" \
  "printf '%s' \"\$REND\" | tail -1 | grep -q '0;32m50%' && printf '%s\n' \"\$GL\" | grep -qx 'context:  50% of the window left before auto-compact (green: room to work)'"
check "the zone figure is the render's 66%, with the zone and the token count" \
  "printf '%s' \"\$REND\" | tail -1 | grep -q '66% of zone' && printf '%s\n' \"\$GL\" | grep -qx 'zone:     66% of a 150k smart zone, 100k tokens (green: inside the zone)'"
check "the model, the installed kit version and the reading's age print" \
  "printf '%s\n' \"\$GL\" | grep -qx 'model:    Opus' && printf '%s\n' \"\$GL\" | grep -qx \"kit:      \$(head -1 \"\$KIT_DIR/VERSION\")\" && printf '%s\n' \"\$GL\" | grep -q '^reading:  the status line.s, [0-9]*s ago\$'"
zin ',"total_input_tokens":100000' g2 | WORKSTREAM_KIT_SMART_ZONE_K=50 WORKSTREAM_KIT_CONTEXT_DIR="$GCTX" $SL >/dev/null
check "the zone the render used is the glance's, not the glance's environment (200% of 50k, red)" \
  "gl g2 | grep -qx 'zone:     200% of a 50k smart zone, 100k tokens (red: twice the zone or more)'"
zin ',"total_input_tokens":100000' g3 | WORKSTREAM_KIT_SMART_ZONE_K=0 WORKSTREAM_KIT_CONTEXT_DIR="$GCTX" $SL >/dev/null
check "a zone of 0 at the render reads as off" "gl g3 | grep -qx 'zone:     off (WORKSTREAM_KIT_SMART_ZONE_K=0)'"
# A second render later in the session: start 70% remaining, now 50%, so 40% of
# the usable range is consumed -- yellow on the render, "wrap up" on the glance.
zin ',"total_input_tokens":100000' g4 | WORKSTREAM_KIT_CONTEXT_DIR="$GCTX" $SL >/dev/null
REND=$(printf '{"model":{"display_name":"Opus"},"workspace":{"project_dir":"%s"},"context_window":{"used_percentage":50,"remaining_percentage":50,"context_window_size":1000000,"total_input_tokens":100000},"session_id":"g4"}' "$PROJ" | WORKSTREAM_KIT_CONTEXT_DIR="$GCTX" $SL | tail -1)
check "a yellow render reads yellow on the glance, at the same figure (30%)" \
  "printf '%s' \"\$REND\" | grep -q '0;33m30%' && gl g4 | grep -qx 'context:  30% of the window left before auto-compact (yellow: wrap up)'"
jq -n --arg p "$PROJ" '{session_id:"g5",project_dir:$p,remaining_pct:62,compact_remaining_pct:20,usable_consumed_pct:10,tokens:0,model:"Opus",updated:"2000-01-01T00:00:00Z"}' > "$GCTX/claude-g5-context.json"
check "a record from an older status line (no used_pct, no zone) still reads, from what it holds" \
  "gl g5 | grep -qx 'context:  42% of the window left before auto-compact (green: room to work)' && ! gl g5 | grep -q '^zone:' && gl g5 | grep -q '^reading:  the status line.s, [0-9]* days ago\$'"
rc=0; GL=$(gl g-none) || rc=$?
check "no record: says why, and line 1 and the kit version still print, exit 0" \
  "[ \"\$rc\" -eq 0 ] && printf '%s\n' \"\$GL\" | grep -q '^context:  no reading yet: ' && printf '%s\n' \"\$GL\" | grep -q '^kit:      [0-9]' && printf '%s\n' \"\$GL\" | head -1 | grep -q 'feature/demo' && ! printf '%s\n' \"\$GL\" | grep -q '^reading:'"
check "no id: says so, not 'no reading yet'" "gl '' | grep -qx \"context:  no reading: this session's id is not available\""
check "no id given: the exported CLAUDE_CODE_SESSION_ID stands in" \
  "CLAUDE_CODE_SESSION_ID=g1 WORKSTREAM_KIT_CONTEXT_DIR=\"\$GCTX\" \$SL --glance \"\$PROJ\" | grep -q '^zone:     66% '"
check "an id carrying a path is no id" "gl '../gctx/claude-g1' | grep -qx \"context:  no reading: this session's id is not available\""
NOJQ="$PROJ/nojq"; mkdir -p "$NOJQ"
for t in sh basename head grep sed tr cut git; do ln -s "$(command -v $t)" "$NOJQ/$t"; done
check "no jq: says so, and line 1 still prints" \
  "PATH=\"\$NOJQ\" gl g1 | grep -qx 'context:  no reading: jq is not installed, and the status line needs it' && PATH=\"\$NOJQ\" gl g1 | head -1 | grep -q 'feature/demo'"
rc=0; $SL --glance >/dev/null 2>&1 || rc=$?
check "--glance without a directory: exit 2" '[ "$rc" -eq 2 ]'
check "the skill runs --glance with this directory and the session id the harness fills in" \
  "grep -qF 'sh .claude/scripts/status-line.sh --glance \"\$PWD\" \"\${CLAUDE_SESSION_ID}\"' \"\$KIT_DIR/.claude/skills/workstream-glance/SKILL.md\""

rm -rf "$PROJ"
echo
if [ "$RESULT" -eq 0 ]; then
  echo "STATUSLINE ACCEPTANCE: ALL CHECKS PASS"
else
  echo "STATUSLINE ACCEPTANCE: FAILURES ABOVE"
fi
exit "$RESULT"
