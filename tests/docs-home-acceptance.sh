#!/bin/sh
# Offline acceptance test for the `docs` workstream type as a home. A
# `docs/<name>` reference is a home only where the project has that
# workstream -- a directory under .state/workstreams/docs/, or a docs/
# name in the archive ledger -- since `docs/` is also an ordinary
# directory. Before the type joined the shared pattern, an ID homed in
# a docs workstream scored unhomed, or, where the reading file's own
# workstream defined the same code, as that workstream's ID with no
# home at all.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SCRIPT="$KIT_DIR/.claude/scripts/workstream-record.py"
SCRIPTS="$KIT_DIR/.claude/scripts"
T=$(mktemp -d "${TMPDIR:-/tmp}/ws-docs-home-test.XXXXXX")
RESULT=0
O=$(mktemp -d "${TMPDIR:-/tmp}/ws-docs-home-out.XXXXXX")
trap 'rm -rf "$T" "$O"' EXIT

check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

cd "$T"
git init -q -b main
git config user.email fixture@example.invalid
git config user.name Fixture
git config commit.gpgsign false
mkdir -p .state/workstreams/docs/alpha-map .state/workstreams/explore/beta docs

ws() {
  cat <<FIX
---
name: $1
type: $2
status: active
created: 2026-01-01
---
## Purpose
Purpose.

## Backlog
### Phase (QD)
- [ ] #QD-1: a task
- [ ] #G-QD: USER CHECKPOINT -- a gate

## Decisions
### D1 (2026-01-01): A decision
Reasoning.

## Learnings

## Open Questions

## Deletion Criteria
FIX
}
ws alpha-map docs > .state/workstreams/docs/alpha-map/workstream.md
ws beta explore | sed 's|^- \[ \] #QD-1: a task$|&\
- [ ] #QD-2: was blocked on #G-QD in docs/alpha-map (the alpha gate), the map kept in `docs/alpha-map`; the list is in `docs/sources.md`, not `docs/absent.md`|' > .state/workstreams/explore/beta/workstream.md
grep -q '^- \[ \] #QD-2:' .state/workstreams/explore/beta/workstream.md || { echo "FIXTURE: the open task carrying the paths was not written"; exit 1; }
printf '# Sources\n' > docs/sources.md
cat > .state/workstreams/ARCHIVE.md <<'FIX'
# Closed Workstreams

- 2026-01-01 docs/gone -- closed (tag: ws/gone)
FIX
cat > .state/ACTIVE.md <<'FIX'
---
workstream: explore/beta
task: none
---
## Now
Waits on #G-QD in docs/alpha-map (the alpha gate) and on #G-QD in
explore/beta (the beta gate). D1 in docs/alpha-map (the alpha decision)
stands. #QD-1 in docs/gone (the closed task) is history. The list is
in `docs/sources.md` and `docs/absent.md`.

## Next
None.

## Blockers
None
FIX
git add -A && git commit -q -m fixture

python3 "$SCRIPT" refs "$T" > "$O/refs.json" 2>/dev/null
# rq CLASS ID: the homes ACTIVE.md's rows of that class and ID carry,
# one per line, "null" for none.
rq() { jq -r --arg c "$1" --arg i "$2" '.classes[$c][] | select(.file == ".state/ACTIVE.md" and .id == $i) | (.home // "null")' "$O/refs.json"; }
# rany ID HOME: rows of any class for that ID and home.
rany() { jq -r --arg i "$1" --arg h "$2" '[.classes[][] | select(.file == ".state/ACTIVE.md" and .id == $i and .home == $h)] | length' "$O/refs.json"; }

echo "== refs"
check "an ID homed in docs/alpha-map resolves there" '[ "$(rq homed_resolved "#G-QD" | grep -c "^docs/alpha-map$")" = 1 ]'
check "the explore/beta control on the same line still resolves" '[ "$(rq homed_resolved "#G-QD" | grep -c "^explore/beta$")" = 1 ]'
check "the docs-homed ID is not read as the pointer workstream's own" '[ -z "$(rq defined_here "#G-QD")" ]'
check "a Decision homed in docs/alpha-map resolves there" '[ "$(rq homed_resolved D1)" = "docs/alpha-map" ]'
check "a home named only in the archive ledger is bound, not unhomed" '[ -z "$(rq unhomed "#QD-1")" ] && [ "$(rany "#QD-1" docs/gone)" -ge 1 ]'

echo "== bare-ids"
python3 "$SCRIPT" bare-ids "$T" > "$O/bare.json" 2>/dev/null
check "ID, then a docs home, then a gloss is glossed" '[ "$(jq -r "[.. | objects | select(.path? == \".state/ACTIVE.md\") | .count] | add" "$O/bare.json")" = 0 ]'

echo "== paths"
python3 "$SCRIPT" paths "$T" > "$O/paths.json" 2>/dev/null
check "docs/alpha-map, a docs workstream, is not a missing path" '[ "$(jq -r "[.missing[] | select(.path == \"docs/alpha-map\")] | length" "$O/paths.json")" = 0 ]'
check "docs/absent.md, a docs/ file, is still a missing path" '[ "$(jq -r "[.missing[] | select(.path == \"docs/absent.md\")] | length" "$O/paths.json")" -ge 1 ]'

echo "== the shared pattern"
cat > "$O/probe.py" <<'PY'
import importlib.util
import sys
sys.dont_write_bytecode = True
sys.path.insert(0, sys.argv[1])
import workstream_state as s
s.load_docs_homes(sys.argv[2])
print(" ".join(sorted(s.DOCS_HOMES)))
print(" ".join(m.group(0) for m in s.CROSS_REF_WS_RE.finditer(
    "docs/alpha-map, docs/sources.md, docs/gone, explore/beta, ml-explore/mlx")))
s.load_docs_homes(None)
print(" ".join(m.group(0) for m in s.CROSS_REF_WS_RE.finditer("docs/alpha-map and explore/beta")))
spec = importlib.util.spec_from_file_location("rw", sys.argv[1] + "/workstream-rewrite.py")
rw = importlib.util.module_from_spec(spec)
spec.loader.exec_module(rw)
s.load_docs_homes(sys.argv[2])
print(bool(rw.ID_HOME_RE.match("#QD-1 in docs/alpha-map", 5)), bool(rw.ID_HOME_RE.match("#QD-1 in docs/sources.md", 5)))
PY
python3 "$O/probe.py" "$SCRIPTS" "$T" > "$O/probe.out" 2>/dev/null || true
line() { sed -n "$1p" "$O/probe.out"; }
check "the docs set is the live directory plus the ledger name" '[ "$(line 1)" = "docs/alpha-map docs/gone" ]'
check "the pattern takes docs workstreams and explore, not a docs file or a repository" '[ "$(line 2)" = "docs/alpha-map docs/gone explore/beta" ]'
check "with no project loaded, no docs/ match is a home" '[ "$(line 3)" = "explore/beta" ]'
check "the rewrite script reads the same homes" '[ "$(line 4)" = "True False" ]'

check "the run wrote nothing (git status clean)" '[ -z "$(git status --porcelain)" ]'

echo
if [ "$RESULT" -eq 0 ]; then echo "DOCS HOME ACCEPTANCE: ALL CHECKS PASS"; else echo "DOCS HOME ACCEPTANCE: FAILURES ABOVE"; fi
exit "$RESULT"
