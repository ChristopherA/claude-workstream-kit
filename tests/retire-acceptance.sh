#!/bin/sh
# Offline acceptance test for payload retirement: a file the kit once shipped
# and no longer does is removed by a real install, its hook registrations go
# with it while foreign registrations on the same events survive, a locally
# modified copy is refused without --force and removed with it, and a target
# that never carried the file sees no retired line at all. The condensers'
# forwarding script, retired later, is held to the same from its oldest and
# its newest shipped copy.
#
# Every negative check asserts the fixture state it assumes before it fires and
# matches the specific diagnostic it expects, not any failure.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
T=$(mktemp -d "${TMPDIR:-/tmp}/ws-retire-test.XXXXXX")
RESULT=0
trap 'rm -rf "$T"' EXIT

check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

RETIRED=.claude/hooks/capture-nudge.sh
# The content the kit shipped: HEAD's copy while the deletion is still
# uncommitted, else the parent of the commit that deleted the file.
if git -C "$KIT_DIR" cat-file -e "HEAD:${RETIRED}" 2>/dev/null; then
  git -C "$KIT_DIR" show "HEAD:${RETIRED}" > "$T/shipped-nudge.sh"
else
  DEL=$(git -C "$KIT_DIR" log -n1 --format=%H --diff-filter=D -- "$RETIRED")
  git -C "$KIT_DIR" show "${DEL}^:${RETIRED}" > "$T/shipped-nudge.sh"
fi

mk_target() { # <dir> -- a project carrying the retired hook and its registrations
  mkdir -p "$1/.claude/hooks"
  cp "$T/shipped-nudge.sh" "$1/$RETIRED"
  cat > "$1/.claude/settings.json" <<'JSON'
{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/session-start.sh"}]}],"PreCompact":[{"hooks":[{"type":"command","command":"\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/capture-nudge.sh"}]},{"hooks":[{"type":"command","command":"echo keep-me"}]}],"SessionEnd":[{"hooks":[{"type":"command","command":"\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/capture-nudge.sh"}]}]}}
JSON
  (cd "$1" && git init -q -b main && git config user.name t && git config user.email t@example.invalid \
     && git config commit.gpgsign false && git add -A && git commit -q -m fixture)
}

echo "== A: a target carrying the shipped hook"
A="$T/a"; mk_target "$A"
check "fixture: the retired file is present and matches what the kit shipped" \
  "cmp -s \"\$T/shipped-nudge.sh\" \"\$A/\$RETIRED\""
set +e; DRY=$(sh "$KIT_DIR/install.sh" --dry-run "$A" 2>&1); DRC=$?; set -e
check "dry-run exits 1 (the retired file counts as drift)" "[ \"\$DRC\" -eq 1 ]"
check "dry-run names the retired file as one a real run removes" \
  "printf '%s' \"\$DRY\" | grep -q -- '- $RETIRED  (retired -- would be removed; instance-behind'"
check "dry-run says the settings merge would change registrations" \
  "printf '%s' \"\$DRY\" | grep -q 'settings merge would change registrations'"
sh "$KIT_DIR/install.sh" "$A" > "$T/a-install.txt" 2>&1
check "install exits 0 and reports the removal" "grep -q 'removed retired $RETIRED' \"\$T/a-install.txt\""
check "the retired file is gone" "[ ! -f \"\$A/\$RETIRED\" ]"
check "no registration of the retired hook remains" \
  "! jq -e '[.. | .command? // empty] | any(test(\"capture-nudge\"))' \"\$A/.claude/settings.json\" >/dev/null"
check "the foreign PreCompact hook survives" \
  "jq -e '.hooks.PreCompact | any(.[] | .hooks[]?; .command == \"echo keep-me\")' \"\$A/.claude/settings.json\" >/dev/null"
check "SessionEnd, left with no groups, is dropped" \
  "! jq -e '.hooks.SessionEnd' \"\$A/.claude/settings.json\" >/dev/null"
check "the session-start registration stays" \
  "jq -e '.hooks.SessionStart | any(.[] | .hooks[]?; .command | test(\"session-start.sh\"))' \"\$A/.claude/settings.json\" >/dev/null"
SS_WANT='sh "$CLAUDE_PROJECT_DIR"/.claude/hooks/session-start.sh'
BI_WANT='python3 "$CLAUDE_PROJECT_DIR"/.claude/hooks/bare-id-guard.py'
check "the path-form SessionStart registration is rewritten in place to run through sh, once" \
  "jq -e --arg w \"\$SS_WANT\" '[.hooks.SessionStart[].hooks[] | select(.command | test(\"session-start.sh\")) | .command] == [\$w]' \"\$A/.claude/settings.json\" >/dev/null"
check "the Stop hook is registered through python3, once" \
  "jq -e --arg w \"\$BI_WANT\" '[.hooks.Stop[].hooks[] | select(.command | test(\"bare-id-guard\")) | .command] == [\$w]' \"\$A/.claude/settings.json\" >/dev/null"
# The mode bit is not load-bearing: with both hooks stripped of it, the
# registered commands still run (exit 0) where the path form fails 126.
chmod -x "$A/.claude/hooks/session-start.sh" "$A/.claude/hooks/bare-id-guard.py"
check "fixture: both installed hooks have lost their mode bit, and the path form fails with 126" \
  "[ ! -x \"\$A/.claude/hooks/session-start.sh\" ] && { CLAUDE_PROJECT_DIR=\"\$A\" \"\$A/.claude/hooks/session-start.sh\" >/dev/null 2>&1; [ \$? -eq 126 ]; }"
check "the registered SessionStart command still exits 0" \
  "CLAUDE_PROJECT_DIR=\"\$A\" sh -c \"\$(jq -r '.hooks.SessionStart[0].hooks[0].command' \"\$A/.claude/settings.json\")\" >/dev/null 2>&1"
check "the registered Stop command still exits 0" \
  "echo '{}' | CLAUDE_PROJECT_DIR=\"\$A\" sh -c \"\$(jq -r '.hooks.Stop[0].hooks[0].command' \"\$A/.claude/settings.json\")\" >/dev/null 2>&1"
chmod +x "$A/.claude/hooks/session-start.sh" "$A/.claude/hooks/bare-id-guard.py"
check "the install records the kit checkout's path as the WORKSTREAM_KIT_DIR env entry in settings.local.json" \
  "[ \"\$(jq -r '.env.WORKSTREAM_KIT_DIR' \"\$A/.claude/settings.local.json\")\" = \"\$KIT_DIR\" ]"
check "the tracked settings.json carries no kit path" \
  "! jq -e '.env.WORKSTREAM_KIT_DIR' \"\$A/.claude/settings.json\" >/dev/null"
set +e; DRY2=$(sh "$KIT_DIR/install.sh" --dry-run "$A" 2>&1); DRC2=$?; set -e
check "second dry-run reports nothing to remove" "! printf '%s' \"\$DRY2\" | grep -q 'retired -- would be removed'"
check "second dry-run finds the settings merge a no-op (the recorded path is stable)" \
  "printf '%s' \"\$DRY2\" | grep -q 'settings merge is a no-op'"

echo "== B: a target whose copy of the retired hook was edited locally"
B="$T/b"; mk_target "$B"
echo "# local edit" >> "$B/$RETIRED"
check "fixture: B's copy differs from what the kit shipped" "! cmp -s \"\$T/shipped-nudge.sh\" \"\$B/\$RETIRED\""
set +e; OUTB=$(sh "$KIT_DIR/install.sh" "$B" 2>&1); RCB=$?; set -e
check "install without --force refuses (exit 1)" "[ \"\$RCB\" -eq 1 ]"
check "the refusal names the retired file and says --force removes it" \
  "printf '%s' \"\$OUTB\" | grep -q -- '$RETIRED  (RETIRED in this kit and locally modified -- --force removes it)'"
check "the edited copy is still there after the refusal" "[ -f \"\$B/\$RETIRED\" ]"
sh "$KIT_DIR/install.sh" --force "$B" > "$T/b-force.txt" 2>&1
check "--force removes the edited copy" "[ ! -f \"\$B/\$RETIRED\" ] && grep -q 'removed retired' \"\$T/b-force.txt\""

echo "== C: a target that never carried the retired hook"
C="$T/c"; mkdir -p "$C"
check "fixture: C has no .claude directory" "[ ! -d \"\$C/.claude\" ]"
set +e; DRYC=$(sh "$KIT_DIR/install.sh" --dry-run "$C" 2>&1); set -e
check "dry-run prints no retired line" "! printf '%s' \"\$DRYC\" | grep -q 'retired -- would be removed'"
sh "$KIT_DIR/install.sh" "$C" > "$T/c-install.txt" 2>&1
check "install prints no removal line" "! grep -q 'removed retired' \"\$T/c-install.txt\""
check "a fresh install records the kit checkout's path in settings.local.json too" \
  "[ \"\$(jq -r '.env.WORKSTREAM_KIT_DIR' \"\$C/.claude/settings.local.json\")\" = \"\$KIT_DIR\" ]"
check "the kit's own settings carry no PreCompact or SessionEnd key" \
  "! jq -e '.hooks.PreCompact, .hooks.SessionEnd' \"\$C/.claude/settings.json\" 2>/dev/null | grep -q '\\['"

echo "== D: the kit path moves out of the tracked settings into settings.local.json"
D="$T/d"; mk_target "$D"
# The target's own excludes only: a machine whose global git ignore already
# covers settings.local.json would otherwise decide the .gitignore case.
git -C "$D" config core.excludesFile /dev/null
jq --arg kd "/elsewhere/old-machine/kit" '.env = {"WORKSTREAM_KIT_DIR": $kd, "KEEP_ME": "1"}' "$D/.claude/settings.json" > "$D/s.tmp" && mv "$D/s.tmp" "$D/.claude/settings.json"
(cd "$D" && git add -A && git commit -q -m 'an earlier install recorded the path in the tracked file')
check "fixture: D's tracked settings.json carries an earlier install's kit path" \
  "[ \"\$(jq -r '.env.WORKSTREAM_KIT_DIR' \"\$D/.claude/settings.json\")\" = /elsewhere/old-machine/kit ]"
set +e; DRYD=$(sh "$KIT_DIR/install.sh" --dry-run "$D" 2>&1); set -e
check "dry-run says the path moves out of settings.json" "printf '%s' \"\$DRYD\" | grep -q 'move the kit path out to settings.local.json'"
check "dry-run says settings.local.json would record this checkout" \
  "printf '%s' \"\$DRYD\" | grep -qF \"+ .claude/settings.local.json  (absent -- would record the kit path \$KIT_DIR)\""
check "dry-run says .claude/.gitignore would cover settings.local.json" "printf '%s' \"\$DRYD\" | grep -q 'would ignore settings.local.json'"
check "fixture: the dry run wrote nothing" "[ ! -f \"\$D/.claude/settings.local.json\" ]"
sh "$KIT_DIR/install.sh" "$D" > "$T/d-install.txt" 2>&1
check "the tracked settings.json loses the kit path and keeps its other env entry" \
  "! jq -e '.env.WORKSTREAM_KIT_DIR' \"\$D/.claude/settings.json\" >/dev/null && [ \"\$(jq -r '.env.KEEP_ME' \"\$D/.claude/settings.json\")\" = 1 ]"
check "settings.local.json records this checkout" "[ \"\$(jq -r '.env.WORKSTREAM_KIT_DIR' \"\$D/.claude/settings.local.json\")\" = \"\$KIT_DIR\" ]"
check "the target's git ignores settings.local.json, and git status does not list it" \
  "git -C \"\$D\" check-ignore -q .claude/settings.local.json && ! git -C \"\$D\" status --porcelain | grep -q settings.local.json"
check "the .gitignore line is added once across two installs" \
  "sh \"\$KIT_DIR/install.sh\" \"\$D\" >/dev/null 2>&1 && [ \"\$(grep -cx 'settings.local.json' \"\$D/.claude/.gitignore\")\" = 1 ]"
set +e; DRYD2=$(sh "$KIT_DIR/install.sh" --dry-run "$D" 2>&1); set -e
check "a second dry run finds both settings files a no-op" \
  "printf '%s' \"\$DRYD2\" | grep -q 'settings merge is a no-op' && printf '%s' \"\$DRYD2\" | grep -qF \"= .claude/settings.local.json  records the kit path \$KIT_DIR\""
check "an existing settings.local.json keeps its other keys" \
  "jq '.permissions = {\"allow\": [\"Bash(ls)\"]}' \"\$D/.claude/settings.local.json\" > \"\$D/l.tmp\" && mv \"\$D/l.tmp\" \"\$D/.claude/settings.local.json\" && sh \"\$KIT_DIR/install.sh\" \"\$D\" >/dev/null 2>&1 && [ \"\$(jq -r '.permissions.allow[0]' \"\$D/.claude/settings.local.json\")\" = 'Bash(ls)' ]"

DX="$T/dx"; mk_target "$DX"
printf '%s\n' '**/.claude/settings.local.json' > "$T/dx-excludes"
git -C "$DX" config core.excludesFile "$T/dx-excludes"
sh "$KIT_DIR/install.sh" "$DX" > "$T/dx-install.txt" 2>&1
check "control: a target whose excludes already cover settings.local.json gets no .gitignore line for it" \
  "git -C \"\$DX\" check-ignore -q .claude/settings.local.json && ! grep -qx 'settings.local.json' \"\$DX/.claude/.gitignore\" 2>/dev/null"

echo "== E: --record-kit-dir records a persistent checkout other than the one running"
E="$T/e"; mk_target "$E"
P="$T/persistent-kit"; mkdir -p "$P"; cp "$KIT_DIR/VERSION" "$KIT_DIR/install.sh" "$P/"
P=$(CDPATH= cd -- "$P" && pwd)  # the installer records the normalized path
sh "$KIT_DIR/install.sh" --record-kit-dir "$P" "$E" > "$T/e-install.txt" 2>&1
check "the flag's checkout is the one recorded" "[ \"\$(jq -r '.env.WORKSTREAM_KIT_DIR' \"\$E/.claude/settings.local.json\")\" = \"\$P\" ]"
sh "$KIT_DIR/install.sh" --record-kit-dir="$P" "$E" > "$T/e-install2.txt" 2>&1
check "the = form records the same" "[ \"\$(jq -r '.env.WORKSTREAM_KIT_DIR' \"\$E/.claude/settings.local.json\")\" = \"\$P\" ]"
set +e; sh "$KIT_DIR/install.sh" --record-kit-dir "$T/not-a-kit" "$E" > "$T/e-bad.txt" 2>&1; RCE=$?; set -e
check "a path that is no directory exits 2" "[ \"\$RCE\" -eq 2 ] && grep -q 'is not a directory' \"\$T/e-bad.txt\""
mkdir -p "$T/plain-dir"
set +e; sh "$KIT_DIR/install.sh" --record-kit-dir "$T/plain-dir" "$E" > "$T/e-bad2.txt" 2>&1; RCE2=$?; set -e
check "a directory that is no kit checkout exits 2" "[ \"\$RCE2\" -eq 2 ] && grep -q 'not a kit checkout' \"\$T/e-bad2.txt\""
check "control: a refused flag left the recorded path unchanged" "[ \"\$(jq -r '.env.WORKSTREAM_KIT_DIR' \"\$E/.claude/settings.local.json\")\" = \"\$P\" ]"

echo "== F: a checkout past its last release tag says so before installing"
KC="$T/kit-clone"
git clone -q "$KIT_DIR" "$KC"
git -C "$KC" config user.name t; git -C "$KC" config user.email t@example.invalid; git -C "$KC" config commit.gpgsign false
# The clone carries the committed installer; the one under test is this
# tree's, so it is overlaid and committed before the tag.
cp "$KIT_DIR/install.sh" "$KC/install.sh"
(cd "$KC" && git add install.sh && git commit -q --allow-empty -m 'the installer under test')
git -C "$KC" -c tag.gpgSign=false tag -a -m fixture v9.9.9-fixture
F="$T/f"; mk_target "$F"
set +e; DRYF=$(sh "$KC/install.sh" --dry-run "$F" 2>&1); set -e
check "control: a checkout AT its last tag prints no past-tag warning" "! printf '%s' \"\$DRYF\" | grep -q 'past its last release tag'"
(cd "$KC" && git commit -q --allow-empty -m 'an unreleased commit')
check "fixture: the clone is one commit past its tag" "[ \"\$(git -C \"\$KC\" rev-list --count v9.9.9-fixture..HEAD)\" = 1 ]"
set +e; DRYF2=$(sh "$KC/install.sh" --dry-run "$F" 2>&1); set -e
check "the dry run warns, naming the count and the tag" \
  "printf '%s' \"\$DRYF2\" | grep -q 'WARNING: this kit checkout is 1 commit(s) past its last release tag v9.9.9-fixture, so this installs an unreleased build'"
sh "$KC/install.sh" "$F" > "$T/f-install.txt" 2>&1
check "the real install warns too, and still installs" \
  "grep -q '1 commit(s) past its last release tag v9.9.9-fixture' \"\$T/f-install.txt\" && [ -f \"\$F/.claude/workstream-kit.version\" ]"

echo "== E: the condensers' forwarding script"
SHIM=.claude/scripts/condense-completed-records.py
# Every version the kit shipped, oldest and newest: a project upgrades
# from any release, and each copy is unmodified by its own release.
git -C "$KIT_DIR" log --format=%H --diff-filter=AM -- "$SHIM" > "$T/shim-commits"
NEWEST=$(head -n1 "$T/shim-commits"); OLDEST=$(tail -n1 "$T/shim-commits")
check "fixture: the forwarding script has shipped in two versions or more, and this kit ships none" \
  "[ \"\$NEWEST\" != \"\$OLDEST\" ] && [ ! -e \"\$KIT_DIR/\$SHIM\" ]"
mk_shim() { # <dir> <commit> -- a project holding that commit's copy
  mkdir -p "$1/.claude/scripts"
  git -C "$KIT_DIR" show "$2:$SHIM" > "$1/$SHIM"
  (cd "$1" && git init -q -b main && git config user.name t && git config user.email t@example.invalid \
     && git config commit.gpgsign false && git add -A && git commit -q -m fixture)
}
for v in "newest $NEWEST" "oldest $OLDEST"; do
  n=${v% *}; E="$T/e-$n"; mk_shim "$E" "${v#* }"
  set +e; DRYE=$(sh "$KIT_DIR/install.sh" --dry-run "$E" 2>&1); set -e
  check "$n copy: the dry run says a real run removes it, and leaves it" \
    "printf '%s' \"\$DRYE\" | grep -q -- '- $SHIM  (retired -- would be removed; instance-behind' && [ -f \"\$E/\$SHIM\" ]"
  sh "$KIT_DIR/install.sh" "$E" > "$T/e-install.txt" 2>&1
  check "$n copy: the install removes it, says so, and leaves the rewrite script in place" \
    "[ ! -e \"\$E/\$SHIM\" ] && grep -q 'removed retired $SHIM' \"\$T/e-install.txt\" && [ -f \"\$E/.claude/scripts/workstream-rewrite.py\" ]"
done
F="$T/f"; mk_shim "$F" "$NEWEST"
echo "# local edit" >> "$F/$SHIM"
set +e; OUTF=$(sh "$KIT_DIR/install.sh" "$F" 2>&1); RCF=$?; set -e
check "an edited copy is refused by name without --force, and still there" \
  "[ \"\$RCF\" -eq 1 ] && printf '%s' \"\$OUTF\" | grep -q -- '$SHIM  (RETIRED in this kit and locally modified' && [ -f \"\$F/\$SHIM\" ]"
sh "$KIT_DIR/install.sh" --force "$F" > "$T/f-force.txt" 2>&1
check "--force removes the edited copy of the forwarding script" "[ ! -e \"\$F/\$SHIM\" ] && grep -q 'removed retired $SHIM' \"\$T/f-force.txt\""

echo
if [ "$RESULT" -eq 0 ]; then
  echo "RETIRE ACCEPTANCE: ALL CHECKS PASS"
else
  echo "RETIRE ACCEPTANCE: FAILURES ABOVE"
fi
exit "$RESULT"
