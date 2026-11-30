#!/bin/sh
# Offline acceptance test for the end-to-end suite's pre-flight: before
# tests/va3-acceptance.sh touches a fixture it runs one bounded `claude -p`,
# and a login that fails or hangs ends the run with exit 3 and nothing set
# up; once it answers, the fixture repository declares its commits
# unsigned. A stand-in `claude` first on PATH plays each case, so no
# session runs and no account is needed.
#   sh tests/va3-preflight-acceptance.sh
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
VA3="$KIT_DIR/tests/va3-acceptance.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-va3-preflight.XXXXXX")
RESULT=0
trap 'rm -rf "$T"' EXIT
check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

fake() { # <dir> <body>: a stand-in claude in <dir>/claude
  mkdir -p "$1"
  printf '#!/bin/sh\n%s\n' "$2" > "$1/claude"
  chmod +x "$1/claude"
}

echo "== A login that fails ends the run before setup"
fake "$T/bin-fail" 'echo "Not logged in"; exit 1'
mkdir -p "$T/tmp-fail"
set +e
OUT=$(PATH="$T/bin-fail:$PATH" TMPDIR="$T/tmp-fail" sh "$VA3" 2>&1); RC=$?
set -e
check "exit 3" "[ \"\$RC\" -eq 3 ]"
check "it says PRE-FLIGHT FAILED and quotes what claude printed" \
  "printf '%s\n' \"\$OUT\" | grep -q '^PRE-FLIGHT FAILED' && printf '%s\n' \"\$OUT\" | grep -q 'Not logged in'"
check "no setup ran" "! printf '%s\n' \"\$OUT\" | grep -q '== Setup'"
check "the empty project directory is removed" "! ls \"\$T/tmp-fail\" | grep -q '^va3-proj\\.'"

echo "== A login that hangs is killed at the timeout"
fake "$T/bin-hang" 'sleep 30; echo OK'
mkdir -p "$T/tmp-hang"
START=$(date +%s)
set +e
OUT=$(PATH="$T/bin-hang:$PATH" TMPDIR="$T/tmp-hang" VA3_LOGIN_TIMEOUT=2 sh "$VA3" 2>&1); RC=$?
set -e
ELAPSED=$(( $(date +%s) - START ))
check "exit 3" "[ \"\$RC\" -eq 3 ]"
check "it names the timeout" "printf '%s\n' \"\$OUT\" | grep -q 'did not answer within 2s'"
check "it returns well before the stand-in would have answered (${ELAPSED}s)" "[ \"\$ELAPSED\" -lt 15 ]"

echo "== A login that answers goes on to a fixture that declares its commits unsigned"
fake "$T/bin-ok" 'echo OK'
mkdir -p "$T/tmp-ok"
set +e
OUT=$(PATH="$T/bin-ok:$PATH" TMPDIR="$T/tmp-ok" sh "$VA3" 2>&1); RC=$?
set -e
PROJ=$(ls -d "$T/tmp-ok"/va3-proj.* 2>/dev/null | head -1)
check "control: the pre-flight passes and setup runs" \
  "printf '%s\n' \"\$OUT\" | grep -q '^PASS: claude -p answered' && printf '%s\n' \"\$OUT\" | grep -q '== Setup'"
check "the run is not exit 3 (the stand-in sessions do nothing, so later checks fail)" "[ \"\$RC\" -ne 3 ]"
check "it says the fixture commits are unsigned" "printf '%s\n' \"\$OUT\" | grep -q '^NOTE: fixture commits and tags are unsigned'"
check "the fixture repository sets commit.gpgsign and tag.gpgSign false" \
  "[ -n \"\$PROJ\" ] && [ \"\$(git -C \"\$PROJ\" config --get commit.gpgsign)\" = false ] && [ \"\$(git -C \"\$PROJ\" config --get tag.gpgSign)\" = false ]"

echo
if [ "$RESULT" -eq 0 ]; then echo "VA3-PREFLIGHT ACCEPTANCE: ALL CHECKS PASS"; else echo "VA3-PREFLIGHT ACCEPTANCE: FAILURES ABOVE"; fi
exit "$RESULT"
