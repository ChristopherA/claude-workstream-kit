#!/bin/sh
# Offline acceptance test for `workstream-record.py git`: the status
# skill's three git reads and, with --tags, the closure reads. Builds a
# repository with a bare clone as its remote: a tag whose commit is
# pushed and whose ref is not (ref-only); a tag on an unpushed commit,
# with the count; an annotated tag, so the ^{} dereference is filtered
# and the remote count is not doubled; a repository with no remote,
# reported as such rather than as every tag dangling; a repository with
# no upstream set and --remote naming the branch. Fixture state is
# asserted before each negative.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SCRIPT="$KIT_DIR/.claude/scripts/workstream-record.py"
T=$(mktemp -d "${TMPDIR:-/tmp}/ws-git-test.XXXXXX")
RESULT=0
trap 'rm -rf "$T"' EXIT

check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

git init -q --bare "$T/remote.git"
mkdir -p "$T/work" && cd "$T/work"
git init -q -b main
git config user.email fixture@example.invalid
git config user.name Fixture
git config commit.gpgsign false
# A user config forcing signed or annotated tags would turn the
# lightweight fixture tag into an annotated one and ask for a message.
git config tag.gpgsign false
git config tag.forceSignAnnotated false
mkdir -p .state/workstreams/feature/a
printf -- '---\nworkstream: feature/a\ntask: none\n---\n## Now\nx\n' > .state/ACTIVE.md
printf -- '## Backlog\n- [ ] #A-1: task\n' > .state/workstreams/feature/a/workstream.md
git add -A && git commit -q -m "one"
git remote add origin "$T/remote.git"
git push -q -u origin main
git tag -a ws/pushed-commit -m "annotated, commit pushed, ref not"
git tag ws/on-remote
git push -q origin ws/on-remote
printf -- '- [ ] #A-2: second task\n' >> .state/workstreams/feature/a/workstream.md
git add -A && git commit -q -m "two (unpushed)"
git tag -a ws/unpushed -m "annotated tag on an unpushed commit"
printf 'uncommitted\n' >> .state/ACTIVE.md

python3 "$SCRIPT" git "$T/work" --tags > "$T/out.json"
q() { jq -r "$1" "$T/out.json"; }
tagq() { jq -r ".tags.entries[] | select(.tag == \"$1\") | $2" "$T/out.json"; }

echo "== Sanity"
check "the remote holds main at commit one and only ws/on-remote as a tag" \
  "[ \"\$(git -C $T/remote.git rev-list --count main)\" = 1 ] && [ \"\$(git -C $T/remote.git tag -l)\" = ws/on-remote ]"
check "ws/pushed-commit and ws/unpushed are annotated (cat-file -t is tag)" \
  "[ \"\$(git cat-file -t ws/pushed-commit)\" = tag ] && [ \"\$(git cat-file -t ws/unpushed)\" = tag ]"
check "an unfiltered ls-remote lists the one lightweight tag on the remote once" \
  "[ \"\$(git ls-remote --tags origin 'refs/tags/ws/*' | wc -l | tr -d ' ')\" = 1 ]"

echo "== The three status reads"
check "branch main, upstream origin/main, ahead 1" '[ "$(q ".branch") $(q ".upstream") $(q ".ahead")" = "main origin/main 1" ]'
check "last_commit is set for the workstream file and ACTIVE.md" \
  '[ "$(q "[.files[] | select(.last_commit != null)] | length")" = "2" ]'
check "uncommitted lists ACTIVE.md" '[ "$(q ".uncommitted | join(\",\")")" = " M .state/ACTIVE.md" ]'

echo "== The closure reads"
check "ws/pushed-commit: commit on remote, tag not -- ref-only" \
  '[ "$(tagq ws/pushed-commit "\"\(.commit_on_remote) \(.tag_on_remote) \(.unpushed_commits)\"")" = "true false 0" ]'
check "ws/on-remote: commit and tag both on the remote" \
  '[ "$(tagq ws/on-remote "\"\(.commit_on_remote) \(.tag_on_remote)\"")" = "true true" ]'
check "ws/unpushed: commit not on the remote, carrying 1 unpushed commit" \
  '[ "$(tagq ws/unpushed "\"\(.commit_on_remote) \(.tag_on_remote) \(.unpushed_commits)\"")" = "false false 1" ]'
check "ref_only is exactly ws/pushed-commit and carrying_unpushed exactly ws/unpushed" \
  '[ "$(q ".tags.ref_only | join(\",\")")" = "ws/pushed-commit" ] && [ "$(q ".tags.carrying_unpushed | join(\",\")")" = "ws/unpushed" ]'
check "annotated is reported true for the two annotated tags and false for the lightweight one" \
  '[ "$(tagq ws/pushed-commit .annotated) $(tagq ws/unpushed .annotated) $(tagq ws/on-remote .annotated)" = "true true false" ]'
# Vary one input: push the ref-only tag and it leaves ref_only.
git push -q origin ws/pushed-commit
check "fixture: the unfiltered remote listing now has THREE lines for two tags (the annotated one lists twice, once as ^{})" \
  "[ \"\$(git ls-remote --tags origin 'refs/tags/ws/*' | wc -l | tr -d ' ')\" = 3 ]"
check "after pushing ws/pushed-commit its ref is on the remote and ref_only is empty (the ^{} line did not double it)" \
  '[ "$(python3 "$SCRIPT" git "$T/work" --tags | jq -r ".tags | \"\(.ref_only | length) \(.entries[] | select(.tag == \"ws/pushed-commit\") | .tag_on_remote)\"")" = "0 true" ]'

echo "== Without --tags no remote listing is taken"
check "tags is null without --tags" '[ "$(python3 "$SCRIPT" git "$T/work" | jq -r ".tags")" = "null" ]'

echo "== No upstream set: --remote names the branch"
git branch -q --unset-upstream
check "fixture: no upstream now" "! git rev-parse --abbrev-ref @{upstream} >/dev/null 2>&1"
check "without --remote, ahead is null and upstream null" \
  '[ "$(python3 "$SCRIPT" git "$T/work" | jq -r "\"\(.upstream) \(.ahead)\"")" = "null null" ]'
check "--remote origin compares against origin/<branch>: ahead 1" \
  '[ "$(python3 "$SCRIPT" git "$T/work" --remote origin | jq -r "\"\(.compare) \(.ahead)\"")" = "origin/main 1" ]'
check "--remote origin/main names the branch outright: ahead 1, and --tags still counts ws/unpushed" \
  '[ "$(python3 "$SCRIPT" git "$T/work" --remote origin/main --tags | jq -r "\"\(.ahead) \(.tags.entries[] | select(.tag == \"ws/unpushed\") | .unpushed_commits)\"")" = "1 1" ]'

echo "== No remote configured: reported as such, not as every tag dangling"
git remote remove origin
check "fixture: no remote" "[ -z \"\$(git remote)\" ]"
check "tags.remote is null with the note, entries still list the three tags" \
  '[ "$(python3 "$SCRIPT" git "$T/work" --tags | jq -r "\"\(.tags.remote) \(.tags.note) \(.tags.entries | length)\"")" = "null no remote configured 3" ]'

echo "== The last review, from the review commit's fixed title"
# The bare review reads when a workstream was last reviewed; the review
# skill's Move 6 commit is titled `Review <type/name>: ...`.
mkdir -p "$T/rv" && cd "$T/rv" && git init -q -b main && git config user.email f@example.invalid && git config user.name F && git config commit.gpgsign false
mkdir -p .state/workstreams/feature/r .state/workstreams/feature/n
printf -- '## Backlog\n- [ ] #RV-1: task\n' > .state/workstreams/feature/r/workstream.md
printf -- '## Backlog\n- [ ] #NV-1: task\n' > .state/workstreams/feature/n/workstream.md
git add -A && GIT_COMMITTER_DATE='2026-01-01T00:00:00+0000' git commit -q -m "fixture"
printf -- '- [ ] #RV-2: restructured\n' >> .state/workstreams/feature/r/workstream.md
git add -A && GIT_COMMITTER_DATE='2026-01-02T00:00:00+0000' git commit -q -m "Review feature/r: restructure the backlog"
printf -- '- [ ] #RV-3: later\n' >> .state/workstreams/feature/r/workstream.md
printf -- '- [ ] #NV-2: a capture that mentions a review\n' >> .state/workstreams/feature/n/workstream.md
git add -A && GIT_COMMITTER_DATE='2026-01-03T00:00:00+0000' git commit -q -m "Capture the session after the Review of feature/r" -m "Review feature/n: a body line opening like a review title."
rvq() { python3 "$SCRIPT" git "$T/rv" | jq -r ".files[] | select(.path == \".state/workstreams/feature/$1/workstream.md\") | .last_review"; }
check "a workstream's last_review is its newest commit titled Review, not its newest commit" 'rvq r | grep -q "^2026-01-02 "'
check "a workstream never reviewed has last_review null: a title merely mentioning a review, and a body line opening Review, not counted" '[ "$(rvq n)" = "null" ]'
# One review leaves a note in a second workstream; the title names one.
rvu() { python3 "$SCRIPT" git "$T/rv" | jq -r ".files[] | select(.path == \".state/workstreams/feature/$1/workstream.md\") | .unattributed_reviews | map(\"\(.date) \(.title)\") | join(\"|\")"; }
rvc() { # <date> <title>: a commit touching both workstreams
  for w in r n; do printf -- '- [ ] #RV-9: %s\n' "$1" >> ".state/workstreams/feature/$w/workstream.md"; done
  git add -A && GIT_COMMITTER_DATE="$1T00:00:00+0000" git commit -q -m "$2"
}
rvc 2026-01-04 "Review feature/r: two tasks move to feature/n"
check "a review titled for one workstream dates that one" 'rvq r | grep -q "^2026-01-04 "'
check "the second workstream the same review touched stays null, named after the colon though it is" '[ "$(rvq n)" = "null" ]'
check "a review naming another workstream is not reported as unattributed" '[ -z "$(rvu n)" ]'
rvc 2026-01-05 "Review cycle 3: queue hygiene"
check "a review title naming no workstream is reported with its date and title, credited to neither" \
  'rvu n | grep -q "^2026-01-05 .*Review cycle 3: queue hygiene$" && rvu r | grep -q "^2026-01-05 " && [ "$(rvq n)" = "null" ] && rvq r | grep -q "^2026-01-04 "'
rvc 2026-01-05 "Review the r backlog: a bare name"
check "every newer unattributed title is listed, so a later one hides none before it" \
  'rvu n | grep -q "Review the r backlog: a bare name|2026-01-05 .*Review cycle 3: queue hygiene$"'
rvc 2026-01-05 "Review feature/r, two tasks move to feature/n"
check "with no colon only the workstream the title opens on is dated, and the other is given the title" 'rvq r | grep -q "^2026-01-05 " && [ "$(rvq n)" = "null" ] && rvu n | grep -q "Review feature/r, two tasks move to feature/n"'
rvc 2026-01-05 "Review docs/sources.md and old/feature/n: wording"
check "a docs path, and a type/name inside a longer path, name no workstream" 'rvu n | grep -q "Review docs/sources.md" && [ "$(rvq n)" = "null" ]'
rvc 2026-01-06 "Review feature/r and feature/n: one path for both"
check "a title naming both before its colon dates both, and an older unattributed one is no longer reported" \
  'rvq r | grep -q "^2026-01-06 " && rvq n | grep -q "^2026-01-06 " && [ -z "$(rvu r)$(rvu n)" ]'
rvc 2026-01-07 "Review feature/r-two: a longer name"
check "a longer name holding this one is another workstream" 'rvq r | grep -q "^2026-01-06 "'
cd "$T/work"

echo "== Exit codes and a non-repository"
rc=0; python3 "$SCRIPT" git >/dev/null 2>&1 || rc=$?
check "git with no root: exit 2" '[ "$rc" -eq 2 ]'
mkdir -p "$T/norepo/.state"
check "a root that is not a repository reports the error rather than failing" \
  '[ "$(python3 "$SCRIPT" git "$T/norepo" | jq -r ".error")" = "not a git repository" ]'
check "beside the error, uncommitted and files are null, not lists that read as a clean tree" \
  '[ "$(python3 "$SCRIPT" git "$T/norepo" | jq -c "[.uncommitted, .files]")" = "[null,null]" ]'

echo
if [ "$RESULT" -eq 0 ]; then echo "GIT ACCEPTANCE: ALL CHECKS PASS"; else echo "GIT ACCEPTANCE: FAILURES ABOVE"; fi
exit "$RESULT"
