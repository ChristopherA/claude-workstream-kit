#!/bin/sh
# Acceptance test for install.sh --dry-run stamp-currency detection.
# Pure shell -- no Claude session. Run from anywhere:
#   sh tests/stamp-drift-acceptance.sh
#
# Verifies the dry-run's stamp contract (README: "exits non-zero when anything is
# out of sync"): a consumer whose payload matches the kit but whose version/source
# STAMP is behind is reported stamp-behind and exits non-zero, while a fully
# current consumer stays in sync at exit 0. Each stamp dimension (version-behind,
# .source-absent) is exercised in isolation, not as a convenient composite, so a
# regression in one limb cannot hide behind the other.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
VERSION=$(cat "$KIT_DIR/VERSION")
RESULT=0
check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
PROJ="$WORK/proj"
mkdir -p "$PROJ"

# Baseline: a real install populates the current payload and current stamps.
"$KIT_DIR/install.sh" "$PROJ" >"$WORK/first" 2>&1

echo "== S0: the closing line says first install or upgrade, by the target's prior stamp"
check "S0 first install closes with the first-install line" "grep -qF 'Done. Commit the new files' \"$WORK/first\""
check "S0 first install does not claim an upgrade" "! grep -q '^Upgraded from' \"$WORK/first\""
printf '0.4.0\n' > "$PROJ/.claude/workstream-kit.version"
printf 'version: 0.4.0\nsource: abc1234\nref: v0.4.0\n' > "$PROJ/.claude/workstream-kit.source"
"$KIT_DIR/install.sh" "$PROJ" >"$WORK/second" 2>&1
check "S0 re-install over a stamped target closes with Upgraded from <prior version> (<prior source>) to <VERSION>" \
  "grep -q \"^Upgraded from 0.4.0 (abc1234) to $VERSION (\" \"$WORK/second\""
check "S0 the upgrade line names the upgrade skill's next step, not /workstream-create" \
  "grep -q '^Upgraded from.*commit the kit-owned changes' \"$WORK/second\" && ! grep -qF 'Done. Commit the new files' \"$WORK/second\""
check "S0 the stamp is current again after the re-install" "[ \"\$(head -n1 \"$PROJ/.claude/workstream-kit.version\")\" = \"$VERSION\" ]"

# Run the dry run without tripping set -e on its intended non-zero exit.
run_dry() {
  set +e
  "$KIT_DIR/install.sh" --dry-run "$PROJ" >"$WORK/out" 2>&1
  rc=$?
  set -e
  echo "$rc"
}

echo "== S2: fully-current consumer is In sync at exit 0 (guards against over-firing)"
rc=$(run_dry)
check "S2 exit 0"                  "[ \"$rc\" = 0 ]"
check "S2 prints In sync verdict"  "grep -qF 'In sync:' \"$WORK/out\""
check "S2 no stamp-behind"         "! grep -qi 'stamp-behind' \"$WORK/out\""

echo "== S1: version behind AND .source absent (the reported fleet case)"
printf '0.4.0\n' > "$PROJ/.claude/workstream-kit.version"
rm -f "$PROJ/.claude/workstream-kit.source"
rc=$(run_dry)
check "S1 exit non-zero"           "[ \"$rc\" != 0 ]"
check "S1 prints stamp-behind"     "grep -qi 'stamp-behind' \"$WORK/out\""
check "S1 no In sync verdict"      "! grep -qF 'In sync:' \"$WORK/out\""
check "S1 no 'Nothing written'"    "! grep -qF 'Nothing written' \"$WORK/out\""
check "S1 payload still in sync"   "grep -qE 'payload:.*0 drifted' \"$WORK/out\""

echo "== S3: version current, .source absent (isolates the .source limb)"
printf '%s\n' "$VERSION" > "$PROJ/.claude/workstream-kit.version"
rm -f "$PROJ/.claude/workstream-kit.source"
rc=$(run_dry)
check "S3 exit non-zero"           "[ \"$rc\" != 0 ]"
check "S3 prints stamp-behind"     "grep -qi 'stamp-behind' \"$WORK/out\""

echo "== S4: version behind, .source present and current (isolates the version limb)"
"$KIT_DIR/install.sh" "$PROJ" >/dev/null 2>&1   # restore current stamps
printf '0.4.0\n' > "$PROJ/.claude/workstream-kit.version"
rc=$(run_dry)
check "S4 exit non-zero"           "[ \"$rc\" != 0 ]"
check "S4 prints stamp-behind"     "grep -qi 'stamp-behind' \"$WORK/out\""

echo "== S5: the target installed from a NEWER kit than this checkout (by version)"
# A project upgraded on one machine and pulled on another whose checkout was
# not: every file the newer release changed read as a local edit and the
# stamp as a SAFE stamp-only apply, so the advice was a downgrade.
"$KIT_DIR/install.sh" "$PROJ" >/dev/null 2>&1   # restore current stamps
printf '99.0.0\n' > "$PROJ/.claude/workstream-kit.version"
printf 'version: 99.0.0\nsource: 0123abc\nref: v99.0.0\n' > "$PROJ/.claude/workstream-kit.source"
rc=$(run_dry)
check "S5 exit non-zero"                       "[ \"$rc\" != 0 ]"
check "S5 says the checkout is behind and to pull" "grep -q '^  ! checkout behind: the target was installed at 99.0.0 from 0123abc, newer than this kit checkout' \"$WORK/out\" && grep -q '^Checkout behind: .*Pull this kit checkout' \"$WORK/out\""
check "S5 a source this checkout lacks: currency says it is not in this kit checkout" "grep -q '^  currency: installed source 0123abc is not in this kit checkout$' \"$WORK/out\""
check "S5 the stamp is a downgrade, never a SAFE stamp-only apply" "grep -q 'stamp-ahead (version 99.0.0 -> $VERSION would DOWNGRADE' \"$WORK/out\" && ! grep -q 'SAFE stamp-only' \"$WORK/out\""
set +e; "$KIT_DIR/install.sh" "$PROJ" >"$WORK/real" 2>&1; rc=$?; set -e
check "S5 a real install refuses (exit 1) and leaves the stamp alone" "[ \"$rc\" = 1 ] && grep -q 'refusing to install: the target was installed at 99.0.0' \"$WORK/real\" && [ \"\$(head -n1 \"$PROJ/.claude/workstream-kit.version\")\" = 99.0.0 ]"
"$KIT_DIR/install.sh" --force "$PROJ" >/dev/null 2>&1
check "S5 --force downgrades deliberately" "[ \"\$(head -n1 \"$PROJ/.claude/workstream-kit.version\")\" = \"$VERSION\" ]"

echo "== S6: the target's source one commit past this checkout (by ancestry)"
CL="$WORK/kitclone"
git clone -q "$KIT_DIR" "$CL"
cp "$KIT_DIR/install.sh" "$CL/install.sh"   # the edited installer, over the clone's committed copy
git -C "$CL" config commit.gpgsign false
git -C "$CL" config user.name fixture
git -C "$CL" config user.email fixture@example.invalid
git -C "$CL" commit -q --allow-empty -m 'a later release'
NEWER=$(git -C "$CL" rev-parse --short HEAD)
git -C "$CL" checkout -q --detach HEAD~1
printf '%s\n' "$VERSION" > "$PROJ/.claude/workstream-kit.version"
printf 'version: %s\nsource: %s\nref: later\n' "$VERSION" "$NEWER" > "$PROJ/.claude/workstream-kit.source"
set +e; "$CL/install.sh" --dry-run "$PROJ" >"$WORK/out" 2>&1; rc=$?; set -e
check "S6 a source one commit past the checkout's HEAD, at the same VERSION: checkout behind" \
  "[ \"$rc\" = 1 ] && grep -q \"checkout behind: the target's installed source $NEWER is 1 commit(s) past this kit checkout's HEAD\" \"$WORK/out\""
check "S6 the currency line agrees with the behind line: not an ancestor of this checkout's HEAD, never not in its history" \
  "grep -q \"^  currency: installed source $NEWER is not an ancestor of this checkout's HEAD\" \"$WORK/out\" && ! grep -q \"not in this kit\" \"$WORK/out\""
git -C "$CL" checkout -q -- install.sh
git -C "$CL" checkout -q "$(git -C "$CL" rev-parse --abbrev-ref '@{-1}' 2>/dev/null || echo main)"
cp "$KIT_DIR/install.sh" "$CL/install.sh"
set +e; "$CL/install.sh" --dry-run "$PROJ" >"$WORK/out" 2>&1; set -e
check "S6 control: the same stamp read from the checkout at that commit is not behind" "! grep -q 'checkout behind' \"$WORK/out\""

echo
if [ "$RESULT" -eq 0 ]; then
  echo "STAMP-DRIFT ACCEPTANCE: ALL CHECKS PASS"
else
  echo "STAMP-DRIFT ACCEPTANCE: FAILURES ABOVE"
fi
exit "$RESULT"
