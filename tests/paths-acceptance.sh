#!/bin/sh
# Offline acceptance test for `workstream-record.py paths`: the review
# skill's cheapest staleness probe, every path-like token in Decisions
# and open task blocks with whether it exists. Cases: an existing path;
# a missing one; a path inside a code span; a URL not reported; a path
# in a struck-through span reported as struck; a `~` path against the
# home directory; a bare name listed apart, exists null, never missing; a
# `file:line` citation checked on its file; a word pair (and/or), a
# workstream reference and a metavariable not reported; a completed
# task's path out of scope. Plus the non-conforming fixture (wrapped
# open line, indented sub-task, suffixed heading) and a Decision lifted
# from the corpus.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SCRIPT="$KIT_DIR/.claude/scripts/workstream-record.py"
T=$(mktemp -d "${TMPDIR:-/tmp}/ws-paths-test.XXXXXX")
RESULT=0
trap 'rm -rf "$T"' EXIT

check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

mkdir -p "$T/.state/workstreams/feature/alpha" "$T/docs" "$T/.claude/scripts"
printf 'x\n' > "$T/docs/design.md"
printf 'x\n' > "$T/.claude/scripts/tool.py"
HOME_PROBE="$HOME"
cat > "$T/.state/workstreams/feature/alpha/workstream.md" <<'FIX'
---
name: alpha
type: feature
status: active
---
## Purpose
Alpha exercises the path probe.

## Backlog
### Build (BD) -- the heading carries a suffix, as real files do
- [ ] #BD-1: reconcile docs/design.md with the script core, wrapped
across a line against the convention, and read `.claude/scripts/tool.py`
  - [ ] #BD-1a: an indented sub-task naming docs/missing.md and CLAUDE.md
- [ ] #BD-2: ~~edit docs/gone.md~~ superseded; see https://example.invalid/docs/x.md and/or scope/name, not #XX-N/foo
- [x] #BD-3: done, its note naming docs/never-existed.md
- [ ] #BD-4: a kit file this project does not hold, tests/kitonly.sh, and docs/nowhere.md

## Decisions
### D1 (2026-09-04): A kit script is about the file, never about the session
Three tests, now in docs/design.md at kit bc65ba5 and binding on every
sub-command #DS-3 defines. (Lifted 2026-09-05 from
feature/kit-script-core D3 in the project that built this sub-command:
a Decision citing a path in the repo it describes.) The tag home
ws/old-one is a reference, not a path; the citation
`.claude/scripts/tool.py:12` names a line in an existing file, and
`git show ws/x:docs/a.md` is a command whose words are read apart.

### D2 (2026-01-01): Home paths
The rule lives at ~/.no-such-dir-for-this-suite/rule.md and the
templates at ~/ (the home itself); the metavariable
`~/.claude/projects/-Users-<user>-Workspace-<name>/` and the glob
`.claude/skills/*/SKILL.md` are neither.

## Learnings
- L1 (2026-01-01): A Learning naming docs/learning-only.md, out of scope.
FIX

env -u WORKSTREAM_KIT_DIR python3 "$SCRIPT" paths "$T" > "$T/out.json"
q() { jq -r "$1" "$T/out.json"; }
ent() { jq -r ".paths[] | select(.path == \"$1\") | \"\\(.exists) \\(.struck) \\(.anchored) \\(.owning_id) \\(.section)\"" "$T/out.json"; }

echo "== Sanity"
check "docs/design.md exists in the fixture and docs/missing.md does not" "[ -f \"$T/docs/design.md\" ] && [ ! -f \"$T/docs/missing.md\" ]"
check "#BD-1's code-span path sits on the wrapped second line" "grep -q '^across a line.*tool.py' \"$T/.state/workstreams/feature/alpha/workstream.md\""

echo "== Existing, missing, code span, wrapped line, sub-task"
check "docs/design.md exists (reported twice: #BD-1 and D1)" '[ "$(ent docs/design.md | sort -u)" = "true false true #BD-1 ## Backlog
true false true null ## Decisions" ]'
check "the code-span path on #BD-1's wrapped line exists and cites the SECOND line" \
  '[ "$(q ".paths[] | select(.path == \".claude/scripts/tool.py\") | .line")" = "$(grep -n "^across a line" "$T/.state/workstreams/feature/alpha/workstream.md" | cut -d: -f1)" ]'
check "docs/missing.md in the indented sub-task is missing, owned by #BD-1a" '[ "$(ent docs/missing.md)" = "false false true #BD-1a ## Backlog" ]'
check "missing holds docs/missing.md, the command's docs/a.md, the ~ path and #BD-4's two (no kit named yet), and nothing that exists" \
  '[ "$(q "[.missing[].path] | sort | join(\",\")")" = "docs/a.md,docs/missing.md,docs/nowhere.md,tests/kitonly.sh,~/.no-such-dir-for-this-suite/rule.md" ]'

echo "== Struck, URL, word pair, workstream reference, metavariable, glob, command words"
check "docs/gone.md is reported with struck true and is not in missing" \
  '[ "$(ent docs/gone.md)" = "false true true #BD-2 ## Backlog" ] && [ "$(q "[.missing[] | select(.path == \"docs/gone.md\")] | length")" = "0" ]'
check "the URL is not reported" '[ "$(q "[.paths[] | select(.path | contains(\"example.invalid\"))] | length")" = "0" ]'
check "and/or, scope/name, #XX-N/foo, ws/old-one and feature/kit-script-core are not reported" \
  '[ "$(q "[.paths[] | select(.path == \"and/or\" or .path == \"scope/name\" or .path == \"#XX-N/foo\" or .path == \"ws/old-one\" or .path == \"feature/kit-script-core\")] | length")" = "0" ]'
check "the metavariable path and the glob are not reported" \
  '[ "$(q "[.paths[] | select(.path | test(\"<user>|\\\\*\"))] | length")" = "0" ]'
check "the command's path word docs/a.md is read apart from git show (reported, missing)" '[ "$(ent docs/a.md)" = "false false true null ## Decisions" ]'
check "ws/x:docs/a.md as one token is not reported" '[ "$(q "[.paths[] | select(.path | contains(\"ws/x:\"))] | length")" = "0" ]'

echo "== Home paths and file:line citations"
check "~/.no-such-dir-for-this-suite/rule.md is anchored and missing" '[ "$(ent "~/.no-such-dir-for-this-suite/rule.md")" = "false false true null ## Decisions" ]'
check "~/ exists (the home directory itself)" '[ "$(ent "~/")" = "true false true null ## Decisions" ]'
check ".claude/scripts/tool.py:12 is checked on its file and exists" '[ "$(ent ".claude/scripts/tool.py:12")" = "true false true null ## Decisions" ]'

echo "== Bare names listed apart, never missing"
check "CLAUDE.md is bare (anchored false), its exists is null rather than false, and it is absent from missing" \
  '[ "$(ent CLAUDE.md)" = "null false false #BD-1a ## Backlog" ] && [ "$(q "[.missing[] | select(.path == \"CLAUDE.md\")] | length")" = "0" ]'
check "bare lists exactly CLAUDE.md" '[ "$(q "[.bare[].path] | join(\",\")")" = "CLAUDE.md" ]'

echo "== Out of scope: a completed task's note and a Learning"
check "docs/never-existed.md (done task) and docs/learning-only.md (Learning) are not reported" \
  '[ "$(q "[.paths[] | select(.path == \"docs/never-existed.md\" or .path == \"docs/learning-only.md\")] | length")" = "0" ]'
# Vary one input that must change the verdict: create the missing file.
printf 'x\n' > "$T/docs/missing.md"
check "creating docs/missing.md removes it from missing" \
  '[ "$(python3 "$SCRIPT" paths "$T" | jq -r "[.missing[] | select(.path == \"docs/missing.md\")] | length")" = "0" ]'

echo "== A relative path that exists only in the kit checkout"
mkdir -p "$T/kit/tests" && printf 'x\n' > "$T/kit/tests/kitonly.sh"
check "fixture: tests/kitonly.sh is absent from the project and present in the kit" "[ ! -e \"$T/tests/kitonly.sh\" ] && [ -f \"$T/kit/tests/kitonly.sh\" ]"
check "with no kit named, tests/kitonly.sh is missing" \
  '[ "$(env -u WORKSTREAM_KIT_DIR python3 "$SCRIPT" paths "$T" | jq -r "[.missing[] | select(.path == \"tests/kitonly.sh\")] | length")" = "1" ]'
check "with WORKSTREAM_KIT_DIR in the environment, it exists, resolved_in kit, listed under kit, absent from missing" \
  '[ "$(WORKSTREAM_KIT_DIR="$T/kit" python3 "$SCRIPT" paths "$T" | jq -r "[(.paths[] | select(.path == \"tests/kitonly.sh\") | \"\\(.exists) \\(.resolved_in)\"), ([.kit[].path] | join(\",\")), ([.missing[] | select(.path == \"tests/kitonly.sh\")] | length)] | join(\" \")")" = "true kit tests/kitonly.sh 0" ]'
printf '{"env": {"WORKSTREAM_KIT_DIR": "%s"}}\n' "$T/kit" > "$T/.claude/settings.local.json"
check "with the kit named only in settings.local.json env (as install.sh writes it), the same" \
  '[ "$(env -u WORKSTREAM_KIT_DIR python3 "$SCRIPT" paths "$T" | jq -r ".paths[] | select(.path == \"tests/kitonly.sh\") | .resolved_in")" = "kit" ]'
rm -f "$T/.claude/settings.local.json"
printf '{"env": {"WORKSTREAM_KIT_DIR": "%s"}}\n' "$T/kit" > "$T/.claude/settings.json"
check "with the kit named only in settings.json env (where earlier installs wrote it), the same" \
  '[ "$(env -u WORKSTREAM_KIT_DIR python3 "$SCRIPT" paths "$T" | jq -r ".paths[] | select(.path == \"tests/kitonly.sh\") | .resolved_in")" = "kit" ]'
check "docs/nowhere.md on the same line stays missing with the kit named" \
  '[ "$(WORKSTREAM_KIT_DIR="$T/kit" python3 "$SCRIPT" paths "$T" | jq -r "[.missing[] | select(.path == \"docs/nowhere.md\")] | length")" = "1" ]'
check "a project path reports resolved_in project" \
  '[ "$(q ".paths[] | select(.path == \"docs/design.md\") | .resolved_in" | sort -u)" = "project" ]'

echo "== Shapes that resolve nowhere and are not missing files"
P="$T/ws/proj"
mkdir -p "$P/.state/workstreams/feature/s" "$P/docs" "$T/ws/other-tool/.git"
printf 'x\n' > "$P/docs/audit-2026-01-01.md"; printf 'x\n' > "$P/docs/tooling.md"
printf -- '## Backlog\n### Shapes (SH)\n- [ ] #SH-1: fork acme-corp/widget-tools; the 2026-07-24/25 sessions.\n- [ ] #SH-2: write `docs/audit-YYYY-MM-DD.md`; read `docs/tooling.md`.\n- [ ] #SH-3: in acme-corp/widget-tools edit `apps/forge/wrangler.jsonc`, and add `docs/new-report.md` here.\n- [ ] #SH-4: in other-tool, `src/main.c` changes.\n- [ ] #SH-5: create `newtop/sub/file.md` and `.claude/new-rule.md`.\n' > "$P/.state/workstreams/feature/s/workstream.md"
sq() { env -u WORKSTREAM_KIT_DIR python3 "$SCRIPT" paths "$P" | jq -r "$1"; }
check "fixture: other-tool is a sibling checkout, and no top directory apps, src or newtop exists here" \
  '[ -d "$T/ws/other-tool/.git" ] && [ ! -e "$P/apps" ] && [ ! -e "$P/src" ] && [ ! -e "$P/newtop" ]'
check "an owner/repository and a date range are names, not missing" \
  '[ "$(sq "[.unverifiable[] | select(.shape == \"name\") | .path] | unique | join(\",\")")" = "2026-07-24/25,acme-corp/widget-tools" ]'
check "a filename template is a template, and a real path beside it resolves" \
  '[ "$(sq "[.unverifiable[] | select(.shape == \"template\") | .path] | join(\",\")")" = "docs/audit-YYYY-MM-DD.md" ] && [ "$(sq "[.paths[] | select(.exists == true) | .path] | join(\",\")")" = "docs/tooling.md" ]'
check "a path in a block naming another repository, by owner/name or by a sibling's name, is elsewhere" \
  '[ "$(sq "[.unverifiable[] | select(.shape == \"elsewhere\") | .path] | join(\",\")")" = "apps/forge/wrangler.jsonc,src/main.c" ]'
check "must stay missing: a file under a directory that exists here, even beside another repository, and new paths in a block naming none" \
  '[ "$(sq "[.missing[].path] | join(\",\")")" = "docs/new-report.md,newtop/sub/file.md,.claude/new-rule.md" ]'

echo "== A sibling named as ../<name>, and a path read inside the sibling"
# Two of two missing rows were files that exist in the sibling the block
# named as ../<name>: the matcher refused the slash, and a first
# directory that also exists here kept the path in missing.
mkdir -p "$T/ws/side-site/.git" "$T/ws/side-site/docs" && printf 'x\n' > "$T/ws/side-site/docs/page.md"
printf -- '- [ ] #SH-6: in ../side-site, `docs/page.md` and `lib/util.c` change; `docs/absent.md` is written there.\n' >> "$P/.state/workstreams/feature/s/workstream.md"
check "a path in a block naming ../<sibling> that exists in the sibling resolves there" \
  '[ "$(sq ".paths[] | select(.path == \"docs/page.md\") | \"\\(.exists) \\(.resolved_in)\"")" = "true sibling:side-site" ]'
check "a path whose first directory is absent here, beside ../<sibling>, is elsewhere" \
  '[ "$(sq "[.unverifiable[] | select(.path == \"lib/util.c\") | .shape] | join(\",\")")" = "elsewhere" ]'
check "control: a path under a directory here, found in neither checkout, stays missing" \
  '[ "$(sq "[.missing[] | select(.path == \"docs/absent.md\")] | length")" = "1" ]'

echo "== A dispositioned Learning's targets"
# Extract's full sweep checks each dispositioned Learning against the
# file it names; paths does the cheap half: the disposition's paths
# exist, and an identifier the insight quotes still occurs there.
L="$T/lt"; mkdir -p "$L/.state/workstreams/feature/l" "$L/docs"
printf 'Use the `--no-ignore` flag here.\n' > "$L/docs/kept.md"
printf 'Rewritten without the flag.\n' > "$L/docs/drifted.md"
printf -- '## Learnings\n- L1 (2026-01-01): sweeps need `--no-ignore` under a deny-all ignore, see `docs/notes.md`. APPLIED 2026-01-02 to `docs/kept.md`.\n- L2 (2026-01-01): sweeps need `--no-ignore` here. APPLIED 2026-01-02 to `docs/drifted.md`.\n- L3 (2026-01-01): an insight. APPLIED 2026-01-02 to `docs/gone.md`.\n- L4 (2026-01-01): an open insight naming `docs/gone.md`, no marker.\n' > "$L/.state/workstreams/feature/l/workstream.md"
lq() { env -u WORKSTREAM_KIT_DIR python3 "$SCRIPT" paths "$L" | jq -r "$1"; }
check "a target that still holds the quoted identifier: exists, phrase found" \
  '[ "$(lq ".learning_targets[] | select(.id == \"L1\") | \"\(.path) \(.exists) \(.phrase_found)\"")" = "docs/kept.md true true" ]'
check "a path in the insight, before the marker, is not a target" '[ -z "$(lq ".learning_targets[] | select(.path == \"docs/notes.md\") | .id")" ]'
check "a target that lost the quoted identifier is listed in targets_phrase_absent" '[ "$(lq "[.targets_phrase_absent[].id] | join(\",\")")" = "L2" ]'
check "a target that is gone is listed in targets_missing, and an undispositioned Learning is not read" \
  '[ "$(lq "[.targets_missing[] | \"\(.id) \(.path)\"] | join(\",\")")" = "L3 docs/gone.md" ]'

echo "== A Learning's target inside a skill, and a name that is no path"
# A skill's references are a Learning's commonest destination: read
# from the root alone, a third of real targets sat there and were
# called missing, and the skill's own name, quoted in the insight, read
# as a phrase its file had lost.
SK="$T/sk"; mkdir -p "$SK/.state/workstreams/feature/k" "$SK/.claude/skills/craft-guide/references"
printf 'Use `pad_mark` on every face.\n' > "$SK/.claude/skills/craft-guide/references/style.md"
printf -- '## Learnings\n- L1 (2026-01-01): faces need `pad_mark`. APPLIED 2026-01-02 to `craft-guide/references/style.md`.\n- L2 (2026-01-01): the `craft-guide` skill says it. APPLIED 2026-01-02 to `references/style.md`.\n- L3 (2026-01-01): an insight. APPLIED 2026-01-02 upstream at acme-corp/widget-tools.\n- L4 (2026-01-01): an insight. APPLIED 2026-01-02 to `craft-guide/references/gone.md`.\n' > "$SK/.state/workstreams/feature/k/workstream.md"
kq() { env -u WORKSTREAM_KIT_DIR python3 "$SCRIPT" paths "$SK" | jq -r "$1"; }
check "fixture: no craft-guide or references directory at the root" '[ ! -e "$SK/craft-guide" ] && [ ! -e "$SK/references" ]'
check "a target written from the skills directory resolves, and its quoted identifier is found there" \
  '[ "$(kq ".learning_targets[] | select(.id == \"L1\") | \"\(.exists) \(.resolved_in) \(.phrase_found)\"")" = "true project true" ]'
check "a target written inside one skill resolves, and the skill name it quotes is not a phrase the file lost" \
  '[ "$(kq ".learning_targets[] | select(.id == \"L2\") | \"\(.exists) \(.phrase_found)\"")" = "true null" ] && [ "$(kq "[.targets_phrase_absent[].id] | join(\",\")")" = "" ]'
check "an owner/repository target is a name, not a missing file" \
  '[ "$(kq ".learning_targets[] | select(.id == \"L3\") | .shape")" = "name" ]'
check "control: a file the skill does not hold stays missing, alone" \
  '[ "$(kq "[.targets_missing[] | \"\(.id) \(.path)\"] | join(\",\")")" = "L4 craft-guide/references/gone.md" ]'

echo "== Exit codes"
rc=0; python3 "$SCRIPT" paths >/dev/null 2>&1 || rc=$?
check "paths with no root: exit 2" '[ "$rc" -eq 2 ]'
rc=0; python3 "$SCRIPT" paths "$T/nowhere" >/dev/null 2>&1 || rc=$?
check "paths on a root with no .state: exit 2" '[ "$rc" -eq 2 ]'

echo
if [ "$RESULT" -eq 0 ]; then echo "PATHS ACCEPTANCE: ALL CHECKS PASS"; else echo "PATHS ACCEPTANCE: FAILURES ABOVE"; fi
exit "$RESULT"
