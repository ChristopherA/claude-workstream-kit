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

echo "== S0b: a merge that changed nothing says so and leaves its file alone"
# The settings are re-indented first: content the merge would keep, in a
# layout it would not.
jq --indent 4 . "$PROJ/.claude/settings.json" >"$WORK/s" && cp "$WORK/s" "$PROJ/.claude/settings.json"
for f in CLAUDE.md settings.json settings.local.json; do cp "$PROJ/.claude/$f" "$WORK/$f.was"; done
"$KIT_DIR/install.sh" "$PROJ" >"$WORK/noop" 2>&1
check "S0b CLAUDE.md, settings.json and settings.local.json are byte for byte what they were" \
  "(for f in CLAUDE.md settings.json settings.local.json; do cmp -s \"$PROJ/.claude/\$f\" \"$WORK/\$f.was\" || exit 1; done)"
check "S0b the log calls both merges a no-op, and neither an update" \
  "grep -q 'CLAUDE.md marker block matches kit (merge is a no-op)' \"$WORK/noop\" && grep -q 'settings.json merge is a no-op' \"$WORK/noop\" && ! grep -qE 'updated kit block|merged the session-start|recorded the kit path|registered status line' \"$WORK/noop\""
check "S0b no temporary file is left behind" "! ls \"$PROJ\"/.claude/*.tmp >/dev/null 2>&1"
printf '%s\n' '<!-- mine -->' >"$WORK/c"
awk '/claude-workstream-kit/ && !d {print; print "a line of an older block"; d=1; next} 1' "$PROJ/.claude/CLAUDE.md" >>"$WORK/c"
cp "$WORK/c" "$PROJ/.claude/CLAUDE.md"
jq 'del(.hooks.Stop)' "$PROJ/.claude/settings.json" >"$WORK/s" && cp "$WORK/s" "$PROJ/.claude/settings.json"
"$KIT_DIR/install.sh" "$PROJ" >"$WORK/merged" 2>&1
check "S0b control: a merge that did change them says updated and merged, and keeps the project's own line" \
  "grep -q 'updated kit block' \"$WORK/merged\" && grep -q 'merged the session-start' \"$WORK/merged\" && ! grep -q 'no-op' \"$WORK/merged\" && ! grep -q 'an older block' \"$PROJ/.claude/CLAUDE.md\" && grep -qx '<!-- mine -->' \"$PROJ/.claude/CLAUDE.md\" && jq -e .hooks.Stop \"$PROJ/.claude/settings.json\" >/dev/null"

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

echo "== S7: the target's source unplaced here, at the same VERSION (an unreleased build)"
# A target installed from a build this checkout holds on no branch -- kept
# only by a tag, or never fetched -- at the checkout's own VERSION: the
# checkout cannot tell a newer build from one a history rewrite left behind,
# so it read the build's files as local edits and advised a --force that,
# for a newer build, downgrades them.
U="$WORK/s7"
fx() { git -c commit.gpgsign=false -c tag.gpgsign=false -c user.name=fixture -c user.email=fixture@example.invalid "$@"; }
git clone -q "$KIT_DIR" "$U/kit"
cp "$KIT_DIR/install.sh" "$U/kit/install.sh"
# The checkout's VERSION too, as the suite reads it: at a release cut the
# bump is uncommitted, and a clone of the committed tree stamped the old
# VERSION, so the unplaced line named a version the suite did not expect.
cp "$KIT_DIR/VERSION" "$U/kit/VERSION"
fx -C "$U/kit" commit -qam 'the installer under test' >/dev/null 2>&1 || true
UBASE=$(git -C "$U/kit" rev-parse HEAD)
printf '# a later build\n' >> "$U/kit/.claude/scripts/workstream-rewrite.py"
fx -C "$U/kit" commit -qam 'a later unreleased build'
UNEW=$(git -C "$U/kit" rev-parse --short HEAD)
mkdir -p "$U/proj"
"$U/kit/install.sh" "$U/proj" >/dev/null 2>&1
fx -C "$U/kit" tag -a -m keep keep "$UNEW"
git -C "$U/kit" reset -q --hard "$UBASE"
git -C "$U/kit" update-ref refs/remotes/origin/main "$UBASE"
set +e; "$U/kit/install.sh" --dry-run "$U/proj" >"$WORK/out" 2>&1; rc=$?; set -e
check "S7 a source kept only by a tag: the dry run says it is unplaced, never checkout behind" \
  "[ \"$rc\" = 1 ] && grep -q \"^  ! installed source unplaced: the target's installed source $UNEW, stamped $VERSION like this checkout, is on no branch here\" \"$WORK/out\" && ! grep -q 'checkout behind' \"$WORK/out\""
check "S7 that build's own copy is named as such, never locally modified" \
  "grep -q \"workstream-rewrite.py  (instance-unplaced: the copy the target's installed source $UNEW shipped\" \"$WORK/out\" && ! grep -q 'locally modified' \"$WORK/out\""
set +e; "$U/kit/install.sh" "$U/proj" >"$WORK/real" 2>&1; rc=$?; set -e
check "S7 a real install refuses on the unplaced source, writes nothing, and never calls the copy redundant" \
  "[ \"$rc\" = 1 ] && grep -q \"refusing to install: the target's installed source $UNEW\" \"$WORK/real\" && ! grep -q 'redundant copy' \"$WORK/real\" && grep -q '^# a later build' \"$U/proj/.claude/scripts/workstream-rewrite.py\""
git clone -q --no-local --single-branch "$U/kit" "$U/kit2"
git -C "$U/kit2" tag -d keep >/dev/null 2>&1 || true
set +e; "$U/kit2/install.sh" --dry-run "$U/proj" >"$WORK/out" 2>&1; rc=$?; set -e
check "S7 a source never fetched: unplaced, and the drift may be that build's copy, not locally modified" \
  "[ \"$rc\" = 1 ] && grep -q 'is not in this kit checkout -- a newer build' \"$WORK/out\" && grep -q 'workstream-rewrite.py  (not a version this checkout knows -- the installed source is not in this checkout' \"$WORK/out\" && ! grep -q 'locally modified' \"$WORK/out\""
git -C "$U/kit" reset -q --hard keep
printf '# a local edit\n' >> "$U/proj/.claude/scripts/workstream-rewrite.py"
set +e; "$U/kit/install.sh" --dry-run "$U/proj" >"$WORK/out" 2>&1; set -e
check "S7 control: with the source placed, a real local edit is still locally modified" \
  "! grep -q 'unplaced' \"$WORK/out\" && grep -q 'workstream-rewrite.py  (instance-ahead: locally modified' \"$WORK/out\""

echo "== S8: a kit block whose markers cannot be read is refused, never merged"
MB='<!-- workstream-kit:begin -->'; ME='<!-- workstream-kit:end -->'
CM="$PROJ/.claude/CLAUDE.md"
refused() { # <name> <text the reason holds>: both runs refuse and the file is untouched
  cp "$CM" "$WORK/cm.was"; find "$PROJ" -type f -exec cksum {} + | sort >"$WORK/tree.was"
  rc=$(run_dry); [ "$rc" = 1 ] && r1=y || r1=n
  rc=0; "$KIT_DIR/install.sh" --force "$PROJ" >"$WORK/real" 2>&1 || rc=$?
  find "$PROJ" -type f -exec cksum {} + | sort >"$WORK/tree.now"
  check "S8 $1: the dry run says so, a forced install refuses, and nothing is written" \
    "[ $r1 = y ] && [ $rc = 1 ] && grep -qF 'kit block cannot be read: ' \"$WORK/out\" && grep -q '^Kit block unreadable: ' \"$WORK/out\" && grep -F 'refusing to install: the kit block' \"$WORK/real\" | grep -qF \"$2\" && cmp -s \"$WORK/cm.was\" \"$CM\" && cmp -s \"$WORK/tree.was\" \"$WORK/tree.now\""
}
printf '%s\n' '# Mine' "$MB" 'old text' '## My rules' >"$CM"; refused "no end marker" "opened on line 2 has no line"
printf '%s\n' "$MB" 'old text' "$ME " '## My rules' >"$CM"; refused "a trailing space on the end marker" "line 3, inside the block opened on line 1"
printf '%s\n' "$MB" 'old text' '## My rules' "$MB" 'old text' "$ME" >"$CM"; refused "a second begin marker" "second begin marker on line 4"
printf '%s\r\n' "$MB" 'old text' "$ME" '## My rules' >"$CM"; refused "Windows line ends" "marker on line 1 is altered or has no partner"
printf '%s\n' "$MB" 'old text' "$ME " '## My rules' "$ME" >"$CM"; refused "an altered end marker before an exact one" "line 3, inside the block opened on line 1"
printf '%s\n' 'old text' "$ME" '## My rules' >"$CM"; refused "an end marker with no begin" "marker on line 2 is altered or has no partner"
printf '%s\n' '<!-- workstream-kit:begin-->' 'old text' "$ME" '## My rules' >"$CM"; refused "a begin marker with changed spacing" "marker on line 1 is altered or has no partner"
printf '%s\n' "$MB" 'old text' "$ME" '## My rules' "$MB" 'old text' "$ME" >"$CM"; refused "two complete blocks" "a second kit block ends on line 7"
printf '%s\n' "$MB" 'old text' '<!-- workstream-kit: end -->' '## My rules' "$ME" >"$CM"; refused "a respaced end marker before an exact one" "line 3, inside the block opened on line 1"
printf '%s\n' "$MB" 'old text' "- $ME" '## My rules' "$ME" >"$CM"; refused "an end marker later in a line of the open block" "line 3, inside the block opened on line 1"
printf '%s\n' "$MB" 'old text' '<!-- workstream-kit:END -->' '## My rules' "$ME" >"$CM"; refused "an end marker in capitals" "line 3, inside the block opened on line 1"
printf '\357\273\277%s\n' "$MB" >"$CM"; printf '%s\n' 'old text' "$ME" '## My rules' >>"$CM"; refused "a byte-order mark before the begin marker" "invisible byte-order mark stands before the marker on line 1"
printf '%s\n' "$MB" 'old text' "$ME" >"$CM"; printf 'a rule\000 cut here\n' >>"$CM"; refused "a NUL byte" "holds a NUL byte"
mkdir -p "$WORK/bin"; printf '#!/bin/sh\nfor a in "$@"; do case "$a" in b=*) exit 3;; esac; done\nexec /usr/bin/awk "$@"\n' >"$WORK/bin/awk"; chmod +x "$WORK/bin/awk"
printf '%s\n' "$MB" 'old text' "$ME" '## My rules' >"$CM"
OLDPATH=$PATH; PATH="$WORK/bin:$PATH"; refused "an awk that fails" "awk could not read the file (exit 3)"; PATH=$OLDPATH
printf '%s\n' "$MB do not edit" 'old text' "$ME do not edit" '## My rules' >"$CM"; refused "both markers followed by text" "marker on line 1 is altered or has no partner"
printf '%s\n' "> $MB" '> old text' "> $ME" '## My rules' >"$CM"; refused "a block quoted line by line" "marker on line 1 is altered or has no partner"
printf '%s\n' "$MB" 'old text' '## My rules' >"$CM"; printf 'caf\351\n' >>"$CM"
LC_ALL=en_US.UTF-8; export LC_ALL; refused "a byte that is not UTF-8, with no end marker" "opened on line 1 has no line"
printf '%s\n' "$MB" 'old text' "$ME" '## My rules' >"$CM"; printf 'caf\351\n' >>"$CM"
"$KIT_DIR/install.sh" "$PROJ" >"$WORK/real" 2>&1; unset LC_ALL
check "S8 control: that byte beside a readable block is merged around and kept" \
  "grep -q 'updated kit block' \"$WORK/real\" && [ \"\$(LC_ALL=C tail -n 1 \"$CM\" | od -An -tx1 | tr -d ' \n')\" = 636166e90a ]"
printf '%s\n' "The $MB line opens the kit block." '## My rules' >"$CM"
"$KIT_DIR/install.sh" "$PROJ" >"$WORK/real" 2>&1
check "S8 control: a marker only mentioned in prose is no block, so the block is appended once" \
  "grep -q 'appended kit block' \"$WORK/real\" && [ \"\$(grep -cxF '$MB' \"$CM\")\" = 1 ] && grep -qx '## My rules' \"$CM\" && [ \"\$(run_dry)\" = 0 ]"
printf '%s\n' "The $MB line opens the kit block." "$MB" 'old text' "$ME" '## My rules' >"$CM"
"$KIT_DIR/install.sh" "$PROJ" >"$WORK/real" 2>&1
check "S8 control: a marker quoted in prose beside a readable block is no fault, and the project's lines stay" \
  "grep -q 'updated kit block' \"$WORK/real\" && grep -qx '## My rules' \"$CM\" && grep -q '^The .* line opens' \"$CM\" && ! grep -qx 'old text' \"$CM\""

echo
if [ "$RESULT" -eq 0 ]; then
  echo "STAMP-DRIFT ACCEPTANCE: ALL CHECKS PASS"
else
  echo "STAMP-DRIFT ACCEPTANCE: FAILURES ABOVE"
fi
exit "$RESULT"
