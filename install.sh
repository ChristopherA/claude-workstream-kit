#!/bin/sh
# Install (or update) the Claude Workstream Kit into a target project.
# Usage: ./install.sh [--dry-run] [--force] [--record-kit-dir <path>] /path/to/project
#   --dry-run    (alias --check) report per-file drift and exit WITHOUT writing
#   --force      overwrite locally modified payload files instead of refusing
#   --record-kit-dir <path>
#                the kit checkout to record for the session-start hook, when it
#                is not the one this script runs from -- installing a release
#                from a temporary worktree while the persistent checkout sits
#                elsewhere recorded the temporary path, which then resolved
#                nowhere
# Exit codes: 0 in sync / installed, 1 drift or stamp-behind, 2 usage,
#             3 payload untrackable in the target (see ignored_payload_paths).
# Idempotent: re-run to update the .claude/ payload; existing .state/ is never touched.
# --dry-run compares the kit payload against the target and reports, per file,
# whether the target is in sync, behind the kit (stale), or ahead of it (locally
# modified -- a change to route back to the kit before re-installing), and names
# any RETIRED payload file (one the kit once shipped and no longer does) that a
# real run would remove, its hook registrations with it.
set -eu

# Normalize to absolute paths at entry.
KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

USAGE="Usage: $0 [--dry-run] [--force] [--record-kit-dir <path>] /path/to/project"
DRY_RUN=0
FORCE=0
TARGET_ARG=""
RECORD_ARG=""
while [ "$#" -gt 0 ]; do
  arg=$1
  case "$arg" in
    --dry-run|--check) DRY_RUN=1 ;;
    --force) FORCE=1 ;;
    --record-kit-dir)
      if [ "$#" -lt 2 ]; then
        echo "ERROR: --record-kit-dir needs a path" >&2
        exit 2
      fi
      shift; RECORD_ARG=$1 ;;
    --record-kit-dir=*) RECORD_ARG=${arg#--record-kit-dir=} ;;
    -*) echo "ERROR: unknown option '$arg'" >&2
        echo "$USAGE" >&2
        exit 2 ;;
    *) if [ -n "$TARGET_ARG" ]; then
         echo "ERROR: multiple target paths given" >&2
         exit 2
       fi
       TARGET_ARG="$arg" ;;
  esac
  shift
done
if [ -z "$TARGET_ARG" ]; then
  echo "$USAGE" >&2
  exit 2
fi
# The kit path recorded for the session-start hook: this checkout, unless
# --record-kit-dir names another, which must itself be a kit checkout.
RECORD_KIT_DIR=$KIT_DIR
if [ -n "$RECORD_ARG" ]; then
  RECORD_KIT_DIR=$(CDPATH= cd -- "$RECORD_ARG" 2>/dev/null && pwd) || {
    echo "ERROR: --record-kit-dir '$RECORD_ARG' is not a directory" >&2
    exit 2
  }
  if [ ! -f "$RECORD_KIT_DIR/VERSION" ] || [ ! -f "$RECORD_KIT_DIR/install.sh" ]; then
    echo "ERROR: --record-kit-dir '$RECORD_ARG' holds no VERSION and install.sh, so it is not a kit checkout" >&2
    exit 2
  fi
fi
TARGET=$(CDPATH= cd -- "$TARGET_ARG" 2>/dev/null && pwd) || {
  echo "ERROR: target directory '$TARGET_ARG' does not exist" >&2
  exit 2
}

VERSION=$(cat "$KIT_DIR/VERSION")
MARKER_BEGIN="<!-- workstream-kit:begin -->"
MARKER_END="<!-- workstream-kit:end -->"

# Source provenance: the exact kit commit this payload comes from. The semver
# stamp answers "which release", this answers "which commit" -- the only stamp
# that stays honest when installing from a mid-stream worktree or after a
# content change under a fixed VERSION.
if git -C "$KIT_DIR" rev-parse --git-dir >/dev/null 2>&1; then
  KIT_IS_GIT=1
  SRC_SHA=$(git -C "$KIT_DIR" rev-parse --short HEAD)
  SRC_DESC=$(git -C "$KIT_DIR" describe --tags --always 2>/dev/null || echo "$SRC_SHA")
  # Commits past the last release tag: the installer installs whatever the
  # checkout holds and stamps it with VERSION, so two consumers bootstrapped
  # from a checkout six commits past its tag recorded an unreleased build as
  # the release. Said before anything is written, in both modes.
  LAST_TAG=$(git -C "$KIT_DIR" describe --tags --abbrev=0 2>/dev/null || true)
  PAST_TAG=0
  if [ -n "$LAST_TAG" ]; then
    PAST_TAG=$(git -C "$KIT_DIR" rev-list --count "${LAST_TAG}..HEAD" 2>/dev/null || echo 0)
  fi
else
  KIT_IS_GIT=0
  LAST_TAG=""
  PAST_TAG=0
  SRC_SHA="unknown"
  SRC_DESC="unknown (kit is not a git checkout)"
fi

past_tag_warning() {
  [ "$PAST_TAG" -gt 0 ] || return 0
  echo "WARNING: this kit checkout is $PAST_TAG commit(s) past its last release tag $LAST_TAG, so this installs an unreleased build stamped $VERSION. To install the release, run install.sh from a checkout at $LAST_TAG (git worktree add --detach <dir> $LAST_TAG), with --record-kit-dir naming the persistent checkout." >&2
}

# The payload is what the kit's index says it is, not what sits on disk: a
# `find` over the payload directories once listed a scratch file and a
# python __pycache__ in the steward's checkout as files to install into every
# consumer. From a checkout, enumerate tracked files under the five payload
# directories; from a plain copy (no index to ask) fall back to find. Absolute
# paths, one per line, sorted; a tracked path deleted from the working tree is
# skipped rather than copied as nothing.
payload_files() {
  if [ "$KIT_IS_GIT" -eq 1 ]; then
    git -C "$KIT_DIR" ls-files -- .claude/rules .claude/skills .claude/agents .claude/hooks .claude/scripts \
      | while IFS= read -r pf; do [ -f "$KIT_DIR/$pf" ] && echo "$KIT_DIR/$pf"; done
  else
    for pf_d in rules skills agents hooks scripts; do
      find "$KIT_DIR/.claude/$pf_d" -type f
    done
  fi | sort
}

# The settings.json hook program -- single source of truth for both the real
# install and the --dry-run no-op check. It adds the session-start registration
# if its command is absent (idempotent), and REMOVES the registrations of a hook
# the kit no longer ships: capture-nudge.sh printed the capture sweep on
# PreCompact and SessionEnd, two events whose hook output reaches only the
# debug log, so it never reached the model, and a registration left behind
# would run a script the payload no longer carries. Groups emptied by the
# removal go, and so does an event key left with no groups. It also REMOVES
# the WORKSTREAM_KIT_DIR env entry earlier installs wrote here: the path is
# one machine's, and in a tracked file it churned between machines whose
# checkouts sat at different paths and would publish an installing machine's
# account name from a public consumer. The entry now lives in the untracked
# settings.local.json (LOCAL_MERGE_JQ below), where the session-start hook
# still reads it through Claude Code's env.
#
# The gloss guard is registered twice, under Stop for the turn's final
# message and under PreToolUse with the matcher AskUserQuestion for a
# question dialog, which is shown before any Stop hook runs; one script
# answers both events. The gloss reminder is registered under
# UserPromptSubmit: it prints one line of the rule with every prompt, for
# the messages earlier in a turn, which the Stop check never reads.
#
# Both hooks are registered THROUGH THEIR INTERPRETER, so the mode bit is not
# load-bearing: registered by path, a checkout whose executables lost their
# mode (a permission-dropping copy or sync) failed both hooks with exit 126,
# and the session-start hook is the one that would have reported the stale
# checkout behind it. A registration in the older path form is rewritten in
# place rather than left beside the new one, which would run the hook twice.
SS_CMD='sh "$CLAUDE_PROJECT_DIR"/.claude/hooks/session-start.sh'
BI_CMD='python3 "$CLAUDE_PROJECT_DIR"/.claude/hooks/bare-id-guard.py'
GR_CMD='sh "$CLAUDE_PROJECT_DIR"/.claude/hooks/gloss-reminder.sh'
OLD_SS_CMD='"$CLAUDE_PROJECT_DIR"/.claude/hooks/session-start.sh'
OLD_BI_CMD='"$CLAUDE_PROJECT_DIR"/.claude/hooks/bare-id-guard.py'
RETIRED_HOOK_CMD='"$CLAUDE_PROJECT_DIR"/.claude/hooks/capture-nudge.sh'
# Retired payload paths, space-separated: present in a target, a real run removes
# each one (refusing a locally modified copy without --force, like any payload).
RETIRED_PAYLOAD='.claude/hooks/capture-nudge.sh .claude/scripts/condense-completed-records.py'
HOOK_MERGE_JQ='
  (if (.env | type) == "object" then (.env |= del(.WORKSTREAM_KIT_DIR)) | (if .env == {} then del(.env) else . end) else . end)
  | .hooks //= {}
  | .hooks |= with_entries(
      if (.value | type) == "array" then
        .value |= map(if (.hooks | type) == "array" then
          .hooks |= map(if .command == $oss then .command = $ss
                        elif .command == $obi then .command = $bi else . end)
          else . end)
      else . end)
  | (if any((.hooks.SessionStart // [])[]?.hooks[]?; .command == $ss) then . else .hooks.SessionStart = ((.hooks.SessionStart // []) + [{"hooks":[{"type":"command","command":$ss}]}]) end)
  | (if any((.hooks.Stop // [])[]?.hooks[]?; .command == $bi) then . else .hooks.Stop = ((.hooks.Stop // []) + [{"hooks":[{"type":"command","command":$bi}]}]) end)
  | (if any((.hooks.PreToolUse // [])[]?; .matcher == "AskUserQuestion" and any(.hooks[]?; .command == $bi)) then . else .hooks.PreToolUse = ((.hooks.PreToolUse // []) + [{"matcher":"AskUserQuestion","hooks":[{"type":"command","command":$bi}]}]) end)
  | (if any((.hooks.UserPromptSubmit // [])[]?.hooks[]?; .command == $gr) then . else .hooks.UserPromptSubmit = ((.hooks.UserPromptSubmit // []) + [{"hooks":[{"type":"command","command":$gr}]}]) end)
  | .hooks |= with_entries(
      if (.key == "PreCompact" or .key == "SessionEnd") and ((.value | type) == "array") then
        .value |= (map(.hooks |= map(select(.command != $cn))) | map(select((.hooks | length) > 0)))
      else . end)
  | .hooks |= with_entries(select(((.value | type) == "array" and (.value | length) == 0) | not))
'

# The kit checkout's path, written to .claude/settings.local.json, which
# Claude Code reads beside settings.json and which the target's git ignores
# (local_settings_unignored below): the session-start hook compares the
# installed version against the checkout found there, so it needs no layout
# convention of its own.
LOCAL_MERGE_JQ='.env //= {} | .env.WORKSTREAM_KIT_DIR = $kd'
LOCAL_IGNORE_COMMENT='# One machine'"'"'s Claude Code settings, the kit checkout path among them, are never committed (claude-workstream-kit install.sh).'

# True when the target is a git repository whose ignores do NOT cover
# .claude/settings.local.json. Like the bytecode test, it asks the patterns
# alone, global excludes included.
local_settings_unignored() {
  git -C "$TARGET" rev-parse --git-dir >/dev/null 2>&1 || return 1
  ! git -C "$TARGET" check-ignore -q --no-index .claude/settings.local.json 2>/dev/null
}

# Classify a target file that DIFFERS from the kit HEAD version. Walk the kit's
# history for that path: if the target's content equals any blob the kit ever
# shipped there, the target is merely BEHIND (an older kit version -- a re-install
# updates it safely). If it matches no shipped blob, the target is AHEAD (edited
# locally, never a kit version -- route the change to the kit before re-installing,
# or the re-install overwrites it). Needs no stamp; works on any consumer.
# Args: <repo-relative-path> <file-to-classify>
classify_direction() {
  cd_rel=$1
  cd_file=$2
  if [ "$KIT_IS_GIT" -ne 1 ]; then
    echo "direction unknown -- kit is not a git checkout"
    return
  fi
  cd_sha=$(git -C "$KIT_DIR" hash-object "$cd_file")
  for cd_c in $(git -C "$KIT_DIR" log --format=%H -- "$cd_rel"); do
    cd_blob=$(git -C "$KIT_DIR" rev-parse "$cd_c:$cd_rel" 2>/dev/null) || continue
    if [ "$cd_blob" = "$cd_sha" ]; then
      echo "instance-behind: an older kit version, re-install updates it"
      return
    fi
  done
  # Not in HEAD's history, but the very copy the target's own stamped source
  # shipped: a build this checkout holds on no branch (a newer one, or one a
  # history rewrite left behind), never a local edit. Without this, every file
  # such a build changed was reported locally modified and the advice was a
  # --force that downgrades it.
  cd_src=$(stamped_source)
  if [ -n "$cd_src" ] &&
     [ "$(git -C "$KIT_DIR" rev-parse -q --verify "${cd_src}:${cd_rel}" 2>/dev/null)" = "$cd_sha" ]; then
    echo "instance-unplaced: the copy the target's installed source $cd_src shipped, a build outside this checkout's HEAD history -- not a local edit"
    return
  fi
  echo "instance-ahead: locally modified, route it to the kit before re-install"
}

# The source commit the target's stamp names, or nothing.
stamped_source() {
  sed -n 's/^source: //p' "$TARGET/.claude/workstream-kit.source" 2>/dev/null | head -n1 | tr -d ' ' || true
}

# Versions compared as numbers, field by field: lt, eq, gt, or unknown for a
# form that is not dotted digits. A string comparison cannot order 0.11.10
# after 0.11.9, and an inequality alone cannot say which side is behind.
version_cmp() {
  awk -v a="$1" -v b="$2" 'BEGIN {
    if (a !~ /^[0-9]+(\.[0-9]+)*$/ || b !~ /^[0-9]+(\.[0-9]+)*$/) { print "unknown"; exit }
    na = split(a, x, "."); nb = split(b, y, "."); n = (na > nb) ? na : nb
    for (i = 1; i <= n; i++) {
      p = (i <= na) ? x[i] + 0 : 0; q = (i <= nb) ? y[i] + 0 : 0
      if (p < q) { print "lt"; exit }
      if (p > q) { print "gt"; exit }
    }
    print "eq" }'
}

# Prints why the kit block in the target's CLAUDE.md cannot be told from the
# project's own lines, true when it cannot. The merge matches a marker as a
# whole line, so any other line that STARTS with one -- a trailing space or
# text, a Windows line end, changed spacing, a quote mark or a byte-order
# mark before it -- is altered, and no marker to the merge. With no block to
# go by, it is refused, as is a marker with no partner, since the merge would
# append a second block beside the old text. A marker later in a line is
# prose, except inside an open block, where only the kit's text belongs and
# it may be where that text really ended.
# Bytes, not characters: macOS awk dies on a byte that is not UTF-8, so the
# locale is C here and in the merge, and any other failure is a refusal,
# never a file found readable. A NUL ends a line for awk, so a UTF-16 file
# lost every line it had: a file that holds one is refused.
BLOCK_WHY=""
block_unreadable() {
  [ -f "$TARGET/.claude/CLAUDE.md" ] || return 1
  if ! LC_ALL=C tr -d '\000' <"$TARGET/.claude/CLAUDE.md" | cmp -s - "$TARGET/.claude/CLAUDE.md"; then
    echo "the file holds a NUL byte, as a UTF-16 file does, or cannot be read; save it as UTF-8"
    return 0
  fi
  bu_rc=0
  bu_why=$(LC_ALL=C awk -v b="$MARKER_BEGIN" -v e="$MARKER_END" '
    $0 == b { if (open) { why = "a second begin marker on line " NR " before the block opened on line " open " ends"; exit }
              open = NR; next }
    $0 == e { if (!open) { if (!stray) stray = NR; next }
              open = 0
              if (++blocks == 2) { why = "a second kit block ends on line " NR; exit }
              next }
    { l = tolower($0); bom = sub(/^\357\273\277/, "", l); sub(/^[ \t>]+/, "", l) }
    open && l ~ /<!--[ \t]*workstream-kit:[ \t]*(begin|end)/ {
              why = "line " NR ", inside the block opened on line " open ", holds an altered marker"; exit }
    l ~ /^<!--[ \t]*workstream-kit:[ \t]*(begin|end)/ {
              if (bom) { why = "an invisible byte-order mark stands before the marker on line " NR "; save the file without one"; exit }
              if (!stray) stray = NR }
    END {
      if (why == "" && open) why = "the block opened on line " open " has no line holding exactly " e
      if (why == "" && !blocks && stray) why = "the marker on line " stray " is altered or has no partner"
      if (why == "") exit 1
      print why
    }' "$TARGET/.claude/CLAUDE.md" 2>/dev/null) || bu_rc=$?
  case "$bu_rc" in
    0) echo "$bu_why" ;;
    1) return 1 ;;
    *) echo "awk could not read the file (exit $bu_rc)" ;;
  esac
}

# Succeeds, printing why, when the target was installed from a kit NEWER than
# this checkout: a project upgraded on one machine and pulled on another whose
# kit checkout was not. Every file the newer release changed then matches no
# blob this checkout ever shipped and reads as a local edit, and the stamp
# reads as one to rewrite, so the run advised an install that downgrades.
# Ancestry decides where the installed source sits on a branch here (local or
# remote-tracking; a commit kept only by a backup tag is a re-cut's leftover);
# otherwise the two versions, compared as numbers.
target_newer() {
  tn_ver=$(head -n1 "$TARGET/.claude/workstream-kit.version" 2>/dev/null | tr -d ' ' || true)
  tn_src=$(sed -n 's/^source: //p' "$TARGET/.claude/workstream-kit.source" 2>/dev/null | head -n1 | tr -d ' ' || true)
  if [ "$KIT_IS_GIT" -eq 1 ] && [ -n "$tn_src" ]; then
    if git -C "$KIT_DIR" merge-base --is-ancestor "$tn_src" HEAD 2>/dev/null; then
      return 1
    fi
    if git -C "$KIT_DIR" merge-base --is-ancestor HEAD "$tn_src" 2>/dev/null &&
       [ -n "$(git -C "$KIT_DIR" for-each-ref --contains "$tn_src" --format='%(refname)' refs/heads refs/remotes 2>/dev/null)" ]; then
      echo "the target's installed source $tn_src is $(git -C "$KIT_DIR" rev-list --count "HEAD..$tn_src") commit(s) past this kit checkout's HEAD"
      return 0
    fi
  fi
  if [ -n "$tn_ver" ] && [ "$(version_cmp "$tn_ver" "$VERSION")" = gt ]; then
    echo "the target was installed at $tn_ver${tn_src:+ from $tn_src}, newer than this kit checkout's $VERSION"
    return 0
  fi
  return 1
}

# Succeeds, printing why, when target_newer cannot decide: the target's stamp
# carries this checkout's VERSION, and its source is neither an ancestor of
# HEAD nor on any branch here -- absent (never fetched), or kept only by a tag.
# Such a source is either a newer unreleased build or one a history rewrite
# left behind, and the checkout cannot tell which, so it must not call that
# build's files local edits nor advise the --force that would downgrade them.
source_unplaced() {
  [ "$KIT_IS_GIT" -eq 1 ] || return 1
  su_src=$(stamped_source)
  [ -n "$su_src" ] || return 1
  su_ver=$(head -n1 "$TARGET/.claude/workstream-kit.version" 2>/dev/null | tr -d ' ' || true)
  [ "$(version_cmp "$su_ver" "$VERSION")" = eq ] || return 1
  if ! git -C "$KIT_DIR" cat-file -e "${su_src}^{commit}" 2>/dev/null; then
    echo "the target's installed source $su_src, stamped $su_ver like this checkout, is not in this kit checkout"
    return 0
  fi
  git -C "$KIT_DIR" merge-base --is-ancestor "$su_src" HEAD 2>/dev/null && return 1
  [ -z "$(git -C "$KIT_DIR" for-each-ref --contains "$su_src" --format='%(refname)' refs/heads refs/remotes 2>/dev/null)" ] || return 1
  echo "the target's installed source $su_src, stamped $su_ver like this checkout, is on no branch here"
  return 0
}

# Payload paths the TARGET's git cannot track. The kit's stated value is
# durability that travels with the repo like tests or docs, and a payload hidden
# by the target's .gitignore defeats exactly that while presenting as success:
# every file is written, the run reports done, and none of it can be committed.
#
# Only check-ignore answers this. `git status --porcelain` and `git diff` are
# both EMPTY over an ignored file, so a guard built on "uncommitted changes"
# sees nothing and concludes the overwrite is safe -- inverting precisely where
# the cost is highest, since a committed edit is recoverable and an ignored one
# never was. check-ignore does not report a path the target already tracks
# (tracking beats a matching pattern), so a force-added payload stays silent.
#
# Prints repo-relative paths, one per line; empty when the target is not a git
# repo, which is a target with nothing to track rather than a defect.
BYTECODE_IGNORE_COMMENT='# Python bytecode under .claude/ is never committed (claude-workstream-kit install.sh).'

# True when the target is a git repository whose ignores do NOT cover Python
# bytecode under .claude/. --no-index asks the patterns alone, so a stray
# tracked .pyc does not answer for them.
bytecode_unignored() {
  git -C "$TARGET" rev-parse --git-dir >/dev/null 2>&1 || return 1
  ! git -C "$TARGET" check-ignore -q --no-index .claude/scripts/__pycache__/x.cpython-3.pyc 2>/dev/null
}

# True when the target is a git repository whose ignores do NOT cover
# .claude/worktrees/, where Claude Code puts a session's own git worktree.
# Uncovered, the upgrade skill's `git stash push -u` takes a live worktree
# whenever anything else is uncommitted, and its `git add -A -- .claude`
# stages one as an embedded repository, a gitlink in the upgrade commit.
WORKTREES_IGNORE_COMMENT='# Claude Code session worktrees are never stashed or committed (claude-workstream-kit install.sh).'
worktrees_unignored() {
  git -C "$TARGET" rev-parse --git-dir >/dev/null 2>&1 || return 1
  ! git -C "$TARGET" check-ignore -q --no-index .claude/worktrees/session/file 2>/dev/null
}

# Append to .claude/.gitignore on a line of its own: a file whose last line
# has no newline would otherwise have the new pattern glued onto its last.
gitignore_open_line() {
  [ -s "$TARGET/.claude/.gitignore" ] || return 0
  [ -z "$(tail -c 1 "$TARGET/.claude/.gitignore")" ] || printf '\n' >> "$TARGET/.claude/.gitignore"
}

ignored_payload_paths() {
  if ! git -C "$TARGET" rev-parse --git-dir >/dev/null 2>&1; then
    return 0
  fi
  {
    payload_files | while IFS= read -r ip_f; do echo "${ip_f#"$KIT_DIR"/}"; done
    # The merged files and the provenance stamps live under .claude/ too, so an
    # ignored .claude/ takes the version and source stamps with it.
    echo ".claude/CLAUDE.md"
    echo ".claude/settings.json"
    echo ".claude/workstream-kit.version"
    echo ".claude/workstream-kit.source"
  } | sort | while IFS= read -r ip_rel; do
    if git -C "$TARGET" check-ignore -q "$ip_rel" 2>/dev/null; then
      echo "$ip_rel"
    fi
  done
}

# --- --dry-run: compare only, write nothing, then exit ----------------------
if [ "$DRY_RUN" -eq 1 ]; then
  echo "DRY RUN: kit $VERSION ($SRC_DESC) vs $TARGET"
  past_tag_warning
  echo "  legend: = in sync / no-op   ~ would change   + would create   - retired, would remove   ! untrackable (ignored by the target)   ? indeterminate"

  # Currency summary from the target's own stamps.
  tgt_ver="(none)"
  [ -f "$TARGET/.claude/workstream-kit.version" ] && tgt_ver=$(head -n1 "$TARGET/.claude/workstream-kit.version")
  tgt_src=""
  if [ -f "$TARGET/.claude/workstream-kit.source" ]; then
    tgt_src=$(sed -n 's/^source: //p' "$TARGET/.claude/workstream-kit.source" | head -n1)
  fi
  echo "  target stamp: version $tgt_ver${tgt_src:+, source $tgt_src}"
  if [ "$KIT_IS_GIT" -eq 1 ] && [ -n "$tgt_src" ]; then
    if git -C "$KIT_DIR" merge-base --is-ancestor "$tgt_src" HEAD 2>/dev/null; then
      n=$(git -C "$KIT_DIR" rev-list --count "$tgt_src..HEAD" 2>/dev/null || echo '?')
      [ "$n" = "0" ] && echo "  currency: installed source is kit HEAD" \
                     || echo "  currency: kit is $n commit(s) ahead of the installed source"
    # Not an ancestor is one of two things, and "not in this kit's history"
    # named neither: printed above "checkout behind ... N commit(s) past this
    # kit checkout's HEAD", it read as a re-cut while the true case was a
    # stale checkout. A commit the checkout holds is a newer release or a
    # re-cut's leftover (the lines below say which); one it lacks was never
    # fetched here.
    elif git -C "$KIT_DIR" cat-file -e "${tgt_src}^{commit}" 2>/dev/null; then
      echo "  currency: installed source $tgt_src is not an ancestor of this checkout's HEAD"
    else
      echo "  currency: installed source $tgt_src is not in this kit checkout"
    fi
  fi
  BEHIND=0
  if BEHIND_WHY=$(target_newer); then
    BEHIND=1
    echo "  ! checkout behind: $BEHIND_WHY -- pull this kit checkout and re-run; drift below is this checkout's age, not the target's edits"
  fi
  UNPLACED=0
  if [ "$BEHIND" -eq 0 ] && UNPLACED_WHY=$(source_unplaced); then
    UNPLACED=1
    echo "  ! installed source unplaced: $UNPLACED_WHY -- a newer build this checkout has not fetched, or one a history rewrite left behind; drift below that matches no version here may be that build's copy, not the target's edits"
  fi

  drift=0

  # Payload files (rules/skills/agents/hooks/scripts). In-sync files are silent;
  # a summary line affirms how many were checked.
  payload_list=$(mktemp)
  payload_files > "$payload_list"
  checked=0
  pdrift=0
  while IFS= read -r f; do
    rel=${f#"$KIT_DIR"/}
    tf="$TARGET/$rel"
    checked=$((checked + 1))
    if [ ! -f "$tf" ]; then
      echo "  + $rel  (absent in target -- would be created)"
      pdrift=$((pdrift + 1))
    elif cmp -s "$f" "$tf"; then
      :
    else
      cls=$(classify_direction "$rel" "$tf")
      case "$BEHIND:$cls" in
        1:instance-ahead*) cls="not a version this checkout knows -- the checkout is behind, so the target likely holds the newer release's copy; pull before reading it as a local edit" ;;
      esac
      case "$UNPLACED:$cls" in
        1:instance-ahead*) cls="not a version this checkout knows -- the installed source is not in this checkout, so this may be that build's copy; fetch the kit before reading it as a local edit" ;;
      esac
      echo "  ~ $rel  ($cls)"
      pdrift=$((pdrift + 1))
    fi
  done < "$payload_list"
  rm -f "$payload_list"
  # Retired payload: shipped by an earlier kit, present here, removed by a real run.
  for rp in $RETIRED_PAYLOAD; do
    if [ -f "$TARGET/$rp" ]; then
      echo "  - $rp  (retired -- would be removed; $(classify_direction "$rp" "$TARGET/$rp"))"
      pdrift=$((pdrift + 1))
    fi
  done
  echo "  payload: $checked files checked, $((checked - pdrift)) in sync, $pdrift drifted"
  [ "$pdrift" -eq 0 ] || drift=1

  # A third condition beside in-sync and drift: a payload the target CANNOT
  # track. These files may match the kit byte for byte and still be invisible
  # to git, so it is reported on its own rather than folded into drift.
  untrackable=0
  ign_list=$(mktemp)
  ignored_payload_paths > "$ign_list"
  if [ -s "$ign_list" ]; then
    untrackable=1
    echo "  ! untrackable: $(wc -l < "$ign_list" | tr -d ' ') payload path(s) ignored by the target's git:"
    sed 's/^/        /' "$ign_list"
  fi
  rm -f "$ign_list"

  # Bytecode ignore (append-once).
  if bytecode_unignored; then
    echo "  + .claude/.gitignore  (would ignore Python bytecode: the target's ignores do not cover it under .claude/)"
    drift=1
  fi
  if local_settings_unignored; then
    echo "  + .claude/.gitignore  (would ignore settings.local.json, where the kit path is recorded: the target's ignores do not cover it)"
    drift=1
  fi
  if worktrees_unignored; then
    echo "  + .claude/.gitignore  (would ignore worktrees/, where Claude Code keeps session worktrees: the target's ignores do not cover it)"
    drift=1
  fi

  # CLAUDE.md marker block.
  tcm="$TARGET/.claude/CLAUDE.md"
  if [ ! -f "$tcm" ]; then
    echo "  + .claude/CLAUDE.md  (absent -- would be created with the kit block)"
    drift=1
  elif BLOCK_WHY=$(block_unreadable); then
    echo "  ! .claude/CLAUDE.md  kit block cannot be read: $BLOCK_WHY"
    drift=1
  elif LC_ALL=C grep -qxF "$MARKER_BEGIN" "$tcm"; then
    mb=$(mktemp)
    LC_ALL=C awk -v b="$MARKER_BEGIN" -v e="$MARKER_END" '$0==b{f=1;next} $0==e{f=0} f' "$tcm" > "$mb"
    if cmp -s "$mb" "$KIT_DIR/.claude/CLAUDE.md"; then
      echo "  = .claude/CLAUDE.md  marker block matches kit (merge is a no-op)"
    else
      echo "  ~ .claude/CLAUDE.md  marker block would update ($(classify_direction ".claude/CLAUDE.md" "$mb"))"
      drift=1
    fi
    rm -f "$mb"
  else
    echo "  + .claude/CLAUDE.md  (no kit marker -- block would be appended)"
    drift=1
  fi

  # settings.json merge: hook registrations and the kit path (additive-only;
  # no "ahead" case).
  tsj="$TARGET/.claude/settings.json"
  if [ ! -f "$tsj" ]; then
    echo "  + .claude/settings.json  (absent -- would be created from the kit)"
    drift=1
  elif command -v jq >/dev/null 2>&1; then
    merged=$(mktemp)
    cur=$(mktemp)
    jq --arg ss "$SS_CMD" --arg bi "$BI_CMD" --arg gr "$GR_CMD" --arg oss "$OLD_SS_CMD" --arg obi "$OLD_BI_CMD" --arg cn "$RETIRED_HOOK_CMD" "$HOOK_MERGE_JQ" "$tsj" | jq -S . > "$merged"
    jq -S . "$tsj" > "$cur"
    if cmp -s "$merged" "$cur"; then
      echo "  = .claude/settings.json  settings merge is a no-op (session-start registered, no kit path in the tracked file, nothing retired)"
    else
      echo "  ~ .claude/settings.json  settings merge would change registrations or move the kit path out to settings.local.json:"
      diff "$cur" "$merged" | sed 's/^/        /' || true
      drift=1
    fi
    rm -f "$merged" "$cur"
  else
    echo "  ? .claude/settings.json  jq absent -- cannot check the hook merge"
  fi

  # settings.local.json: the recorded kit path (one machine's, never committed).
  tlj="$TARGET/.claude/settings.local.json"
  if ! command -v jq >/dev/null 2>&1; then
    echo "  ? .claude/settings.local.json  jq absent -- cannot check the recorded kit path"
  elif [ ! -f "$tlj" ]; then
    echo "  + .claude/settings.local.json  (absent -- would record the kit path $RECORD_KIT_DIR)"
    drift=1
  elif [ "$(jq -r '.env.WORKSTREAM_KIT_DIR // ""' "$tlj" 2>/dev/null)" = "$RECORD_KIT_DIR" ]; then
    echo "  = .claude/settings.local.json  records the kit path $RECORD_KIT_DIR"
  else
    echo "  ~ .claude/settings.local.json  would record the kit path $RECORD_KIT_DIR (now: $(jq -r '.env.WORKSTREAM_KIT_DIR // "none"' "$tlj" 2>/dev/null || echo unreadable))"
    drift=1
  fi

  # Status-line merge (set-if-absent, never clobber).
  if [ -f "$tsj" ] && command -v jq >/dev/null 2>&1; then
    if jq -e '.statusLine' "$tsj" >/dev/null 2>&1; then
      echo "  = statusLine  already set (kept as-is, never clobbered)"
    else
      echo "  ~ statusLine  would be registered (none set)"
      drift=1
    fi
  fi

  # Version + source stamps a real install WOULD write, compared against the
  # target's current stamps. A version stamp behind the kit VERSION, or an absent
  # .source, is "stamp-behind" -- out of sync (a real install rewrites it), but a
  # SAFE stamp-only apply when the payload is otherwise in sync. A source commit
  # merely older than kit HEAD while the version matches is CURRENCY (reported
  # above as "kit is N ahead"), not drift -- it stays exit 0.
  sdrift=0
  stamp_reason=""
  if [ "$tgt_ver" != "$VERSION" ]; then
    sdrift=1
    stamp_reason="version $tgt_ver -> $VERSION"
  fi
  if [ ! -f "$TARGET/.claude/workstream-kit.source" ]; then
    sdrift=1
    stamp_reason="${stamp_reason:+$stamp_reason; }.source absent -> would be created"
  fi
  if [ "$BEHIND" -eq 1 ]; then
    echo "  ! stamp-ahead (version $tgt_ver -> $VERSION would DOWNGRADE the target) -- not a safe apply; pull the kit checkout"
  elif [ "$sdrift" -eq 1 ]; then
    echo "  ~ stamp-behind ($stamp_reason) -- SAFE stamp-only apply"
    echo "        real install would write .version -> $VERSION, .source -> source: $SRC_SHA, ref: $SRC_DESC"
  else
    echo "  = stamp current (version $VERSION); a real install refreshes .source to $SRC_SHA (provenance only)"
  fi

  if [ "$untrackable" -eq 1 ]; then
    echo "Untrackable: the target's git ignores the payload paths listed above, so an install there cannot be committed and the kit does not travel with the repo -- on another machine the state files arrive with no hook, no rule and no skills to operate on them. Make .claude/ trackable (see README, 'Payload visibility'), then re-run. This dry run made no changes."
    exit 3
  elif [ "$BEHIND" -eq 1 ]; then
    echo "Checkout behind: $BEHIND_WHY. Pull this kit checkout (git -C $KIT_DIR pull) and re-run; an install from it now would downgrade the target. This dry run made no changes."
    exit 1
  elif [ -n "$BLOCK_WHY" ]; then
    echo "Kit block unreadable: in $TARGET/.claude/CLAUDE.md, $BLOCK_WHY. A real install refuses, with --force too, since it could not tell the kit's lines from the project's. Repair the marker lines by hand and re-run. This dry run made no changes."
    exit 1
  elif [ "$UNPLACED" -eq 1 ] && [ "$drift" -ne 0 ]; then
    echo "Source unplaced: $UNPLACED_WHY. Fetch this kit checkout and re-run; if the checkout is current and that build was rewritten away, its replacement is here and a real install with --force takes it. This dry run made no changes."
    exit 1
  elif [ "$drift" -eq 0 ] && [ "$sdrift" -eq 0 ]; then
    echo "In sync: payload, merges, and version stamp match the kit; a real install would make no required change (it may refresh .source provenance -- see any currency note above). This dry run made no changes."
    exit 0
  elif [ "$drift" -eq 0 ]; then
    echo "Stamp-behind: payload and merges match the kit, but the version/source stamp is behind -- a re-install updates only the stamp (safe stamp-only apply). This dry run made no changes."
    exit 1
  else
    echo "Drift above. Re-run without --dry-run to apply; route any 'instance-ahead' file to the kit FIRST. Nothing written."
    exit 1
  fi
fi

# --- refuse a CLAUDE.md whose kit block cannot be read ----------------------
# The merge replaces what stands between the markers. With no end marker it
# once took everything to the end of the file, the project's own rules
# included, and reported an update. --force does not override this: it
# discards edits to the kit's files, and these lines are not the kit's.
if BLOCK_WHY=$(block_unreadable); then
  echo "ERROR: refusing to install: the kit block in $TARGET/.claude/CLAUDE.md cannot be read: $BLOCK_WHY." >&2
  echo "Installing would replace or keep the wrong lines. The block is one line holding exactly" >&2
  echo "  $MARKER_BEGIN" >&2
  echo "then the kit's text, then one line holding exactly" >&2
  echo "  $MARKER_END" >&2
  echo "Repair those lines and re-run. Nothing was written, and --force does not override this." >&2
  exit 1
fi

# --- refuse to downgrade from a checkout behind the target -----------------
# Without this the local-edit refusal below fired on every file the newer
# release changed and told the user to route them to the kit.
if [ "$FORCE" -eq 0 ] && BEHIND_WHY=$(target_newer); then
  echo "ERROR: refusing to install: $BEHIND_WHY." >&2
  echo "This kit checkout is behind the target, so installing from it would downgrade it." >&2
  echo "Pull the checkout (git -C $KIT_DIR pull) and re-run, or re-run with --force to downgrade deliberately." >&2
  exit 1
fi

# --- refuse to overwrite a build this checkout cannot place -----------------
# Same VERSION, source on no branch here: the local-edit refusal below read
# that build's files as edits and advised a --force that discards "a redundant
# copy" -- which, when the build is newer, is a downgrade.
if [ "$FORCE" -eq 0 ] && UNPLACED_WHY=$(source_unplaced); then
  up_file=$(mktemp)
  payload_files | while IFS= read -r f; do
    rel=${f#"$KIT_DIR"/}
    tf="$TARGET/$rel"
    [ -f "$tf" ] || continue
    cmp -s "$f" "$tf" && continue
    case "$(classify_direction "$rel" "$tf")" in
      instance-unplaced*) echo "  $rel  (that build's copy)" >> "$up_file" ;;
      instance-ahead*) echo "  $rel  (matches no version this checkout knows)" >> "$up_file" ;;
    esac
  done
  if [ -s "$up_file" ]; then
    echo "ERROR: refusing to install: $UNPLACED_WHY." >&2
    echo "That build is either newer than this checkout -- installing would downgrade these files --" >&2
    echo "or one a history rewrite left behind. These files differ from this checkout:" >&2
    cat "$up_file" >&2
    echo "Fetch or pull this kit checkout and re-run. If the checkout is current and that build was" >&2
    echo "rewritten away, its replacement is here: re-run with --force to install it. A file marked" >&2
    echo "'matches no version' with the source present here is a local edit; route it to the kit first." >&2
    rm -f "$up_file"
    exit 1
  fi
  rm -f "$up_file"
fi

# --- refuse to overwrite locally modified payload files ---------------------
# The dry run reports drift direction to whoever asks for it. This fires
# whether or not anyone asked, because the real run is where an unrouted
# local improvement is actually lost.
if [ "$FORCE" -eq 0 ] && [ "$KIT_IS_GIT" -eq 1 ]; then
  ahead_file=$(mktemp)
  payload_files | while IFS= read -r f; do
    rel=${f#"$KIT_DIR"/}
    tf="$TARGET/$rel"
    if [ ! -f "$tf" ]; then
      continue
    elif cmp -s "$f" "$tf"; then
      continue
    fi
    case "$(classify_direction "$rel" "$tf")" in
      instance-ahead*)
        if git -C "$TARGET" rev-parse --git-dir >/dev/null 2>&1 &&
           ! git -C "$TARGET" ls-files --error-unmatch "$rel" >/dev/null 2>&1; then
          echo "  $rel  (UNTRACKED in the target -- no baseline to restore from)" >> "$ahead_file"
        else
          echo "  $rel" >> "$ahead_file"
        fi
        ;;
    esac
  done
  for rp in $RETIRED_PAYLOAD; do
    [ -f "$TARGET/$rp" ] || continue
    case "$(classify_direction "$rp" "$TARGET/$rp")" in
      instance-ahead*) echo "  $rp  (RETIRED in this kit and locally modified -- --force removes it)" >> "$ahead_file" ;;
    esac
  done
  if [ -s "$ahead_file" ]; then
    echo "ERROR: refusing to overwrite locally modified payload files:" >&2
    cat "$ahead_file" >&2
    echo "Route them to the kit first, or re-run with --force to discard them." >&2
    echo "A line marked UNTRACKED has no copy in the target's git, so --force discards it" >&2
    echo "permanently -- the recovery this message otherwise assumes does not exist there." >&2
    echo "If a change of yours was already adopted upstream, this is expected: the kit may" >&2
    echo "carry it reworded, or in a different file, so your copy no longer matches. Check the" >&2
    echo "current release for the substance before assuming it is unrouted -- if it is there," >&2
    echo "--force discards a redundant copy rather than your work." >&2
    rm -f "$ahead_file"
    exit 1
  fi
  rm -f "$ahead_file"
fi

if [ "$FORCE" -eq 1 ]; then
  force_ign=$(mktemp)
  ignored_payload_paths | while IFS= read -r fi_rel; do
    if [ -f "$TARGET/$fi_rel" ] && ! cmp -s "$KIT_DIR/$fi_rel" "$TARGET/$fi_rel"; then
      echo "  $fi_rel" >> "$force_ign"
    fi
  done
  if [ -s "$force_ign" ]; then
    echo "WARNING: --force is about to overwrite payload files the target's git never tracked:" >&2
    cat "$force_ign" >&2
    echo "There is no committed baseline for these, so the discard is permanent." >&2
  fi
  rm -f "$force_ign"
fi

echo "Installing claude-workstream-kit $VERSION ($SRC_DESC) into $TARGET"
past_tag_warning

# The target's stamp BEFORE this run rewrites it, so the closing line can
# say whether this was an upgrade: an upgrade once closed with the
# first-install line on a project that already had eight workstreams.
prev_ver=""; prev_src=""
if [ -f "$TARGET/.claude/workstream-kit.version" ]; then
  prev_ver=$(head -n1 "$TARGET/.claude/workstream-kit.version")
  [ -f "$TARGET/.claude/workstream-kit.source" ] &&
    prev_src=$(sed -n 's/^source: //p' "$TARGET/.claude/workstream-kit.source" | head -n1)
fi

# --- .claude/ payload (skills, agents, hooks, rule) -------------------------
mkdir -p "$TARGET/.claude"
for d in rules skills agents hooks scripts; do
  mkdir -p "$TARGET/.claude/$d"
done
payload_files | while IFS= read -r f; do
  rel=${f#"$KIT_DIR"/}
  mkdir -p "$TARGET/$(dirname "$rel")"
  cp "$f" "$TARGET/$rel"
done
for rp in $RETIRED_PAYLOAD; do
  if [ -f "$TARGET/$rp" ]; then
    rm -f "$TARGET/$rp"
    echo "  removed retired $rp"
  fi
done
for x in "$KIT_DIR"/.claude/hooks/* "$KIT_DIR"/.claude/scripts/*; do
  # Only what the payload actually copied: a file on disk in the checkout
  # that the index does not track (a hook being written) was never copied,
  # and a chmod on its absent target would abort the install under set -e.
  [ -f "$TARGET/${x#"$KIT_DIR"/}" ] && chmod +x "$TARGET/${x#"$KIT_DIR"/}"
done

# --- CLAUDE.md: write fresh, or append once under markers -------------------
if [ ! -f "$TARGET/.claude/CLAUDE.md" ]; then
  {
    echo "$MARKER_BEGIN"
    cat "$KIT_DIR/.claude/CLAUDE.md"
    echo "$MARKER_END"
  } > "$TARGET/.claude/CLAUDE.md"
  echo "  wrote .claude/CLAUDE.md"
elif LC_ALL=C grep -qxF "$MARKER_BEGIN" "$TARGET/.claude/CLAUDE.md"; then
  # Replace the marker block with the current version (POSIX awk).
  LC_ALL=C awk -v begin="$MARKER_BEGIN" -v end="$MARKER_END" -v src="$KIT_DIR/.claude/CLAUDE.md" '
    $0 == begin { print; while ((getline line < src) > 0) print line; close(src); skip=1; next }
    $0 == end   { skip=0 }
    !skip { print }
  ' "$TARGET/.claude/CLAUDE.md" > "$TARGET/.claude/CLAUDE.md.tmp"
  # A merge that changed nothing says so, in the dry run's words, and leaves
  # the file alone: an upgrade log once read as changing two files that its
  # own commit did not hold.
  if cmp -s "$TARGET/.claude/CLAUDE.md.tmp" "$TARGET/.claude/CLAUDE.md"; then
    rm -f "$TARGET/.claude/CLAUDE.md.tmp"
    echo "  .claude/CLAUDE.md marker block matches kit (merge is a no-op)"
  else
    mv "$TARGET/.claude/CLAUDE.md.tmp" "$TARGET/.claude/CLAUDE.md"
    echo "  updated kit block in existing .claude/CLAUDE.md"
  fi
else
  {
    echo ""
    echo "$MARKER_BEGIN"
    cat "$KIT_DIR/.claude/CLAUDE.md"
    echo "$MARKER_END"
  } >> "$TARGET/.claude/CLAUDE.md"
  echo "  appended kit block to existing .claude/CLAUDE.md"
fi

# --- settings.json: merge hook registrations; settings.local.json: the kit path
if [ ! -f "$TARGET/.claude/settings.json" ] && ! command -v jq >/dev/null 2>&1; then
  cp "$KIT_DIR/.claude/settings.json" "$TARGET/.claude/settings.json"
  echo "  wrote .claude/settings.json (session-start, bare-id-guard and gloss-reminder hooks registered)"
  echo "  ACTION REQUIRED: jq absent -- add to .claude/settings.local.json by hand:"
  echo "    env -> WORKSTREAM_KIT_DIR: $RECORD_KIT_DIR"
elif command -v jq >/dev/null 2>&1; then
  if [ ! -f "$TARGET/.claude/settings.json" ]; then
    cp "$KIT_DIR/.claude/settings.json" "$TARGET/.claude/settings.json"
    echo "  wrote .claude/settings.json"
  fi
  jq --arg ss "$SS_CMD" --arg bi "$BI_CMD" --arg gr "$GR_CMD" --arg oss "$OLD_SS_CMD" --arg obi "$OLD_BI_CMD" --arg cn "$RETIRED_HOOK_CMD" "$HOOK_MERGE_JQ" \
    "$TARGET/.claude/settings.json" > "$TARGET/.claude/settings.json.tmp"
  # Compared by content, as the dry run compares it: a file the merge would
  # only re-indent is left as its project formats it.
  if [ "$(jq -S . "$TARGET/.claude/settings.json.tmp")" = "$(jq -S . "$TARGET/.claude/settings.json")" ]; then
    rm -f "$TARGET/.claude/settings.json.tmp"
    echo "  .claude/settings.json merge is a no-op (session-start, bare-id-guard and gloss-reminder hooks registered, no kit path in the tracked file, nothing retired)"
  else
    mv "$TARGET/.claude/settings.json.tmp" "$TARGET/.claude/settings.json"
    echo "  merged the session-start, bare-id-guard and gloss-reminder hooks into settings.json (retired registrations and any kit path removed)"
  fi
  tlj="$TARGET/.claude/settings.local.json"
  if [ -f "$tlj" ] && [ "$(jq -r '.env.WORKSTREAM_KIT_DIR // ""' "$tlj" 2>/dev/null)" = "$RECORD_KIT_DIR" ]; then
    echo "  settings.local.json records the kit path $RECORD_KIT_DIR already"
  else
    [ -f "$tlj" ] || printf '{}\n' > "$tlj"
    jq --arg kd "$RECORD_KIT_DIR" "$LOCAL_MERGE_JQ" "$tlj" > "$tlj.tmp"
    mv "$tlj.tmp" "$tlj"
    echo "  recorded the kit path $RECORD_KIT_DIR in settings.local.json"
  fi
  if git -C "$TARGET" ls-files --error-unmatch .claude/settings.local.json >/dev/null 2>&1; then
    echo "  WARNING: .claude/settings.local.json is TRACKED in this project, so the machine path in it will be committed; untrack it with git rm --cached .claude/settings.local.json" >&2
  fi
else
  echo "  ACTION REQUIRED: edit .claude/settings.json by hand:"
  echo "    SessionStart -> command: $SS_CMD"
  echo "    Stop -> command: $BI_CMD"
  echo "    PreToolUse, matcher AskUserQuestion -> command: $BI_CMD"
  echo "    UserPromptSubmit -> command: $GR_CMD"
  echo "    remove any PreCompact or SessionEnd entry running: $RETIRED_HOOK_CMD"
  echo "    remove any env -> WORKSTREAM_KIT_DIR entry, and record it in .claude/settings.local.json instead:"
  echo "    env -> WORKSTREAM_KIT_DIR: $RECORD_KIT_DIR"
fi

# --- statusLine: workstream-aware status line (set-if-absent) ----------------
# Registered on every install, but only when the target has no status line of its
# own -- an existing statusLine is never clobbered. statusLine commands get no
# $CLAUDE_PROJECT_DIR, so the command derives the project dir from the JSON on
# stdin and re-pipes it to the project-local script.
SL_CMD='i=$(cat); d=$(printf %s "$i" | jq -r .workspace.project_dir); printf %s "$i" | sh "$d/.claude/scripts/status-line.sh"'
if command -v jq >/dev/null 2>&1 && jq -e '.statusLine' "$TARGET/.claude/settings.json" >/dev/null 2>&1; then
  echo "  statusLine already set in settings.json (kept as-is, never clobbered)"
elif command -v jq >/dev/null 2>&1; then
  jq --arg cmd "$SL_CMD" '
    .statusLine = {"type":"command","command":$cmd}
  ' "$TARGET/.claude/settings.json" > "$TARGET/.claude/settings.json.tmp"
  mv "$TARGET/.claude/settings.json.tmp" "$TARGET/.claude/settings.json"
  echo "  registered status line in settings.json"
else
  echo "  ACTION REQUIRED: install jq and re-run, or add this statusLine"
  echo "  command to .claude/settings.json manually:"
  printf '    %s\n' "$SL_CMD"
fi

# --- bytecode ignore: .claude/.gitignore (append once, never rewrite) --------
# A check that compiles a kit script writes __pycache__/ beside it, and the
# upgrade skill stages all of .claude/, so in a target whose own ignores do not
# cover bytecode it lands in the upgrade commit. One line closes that for every
# writer; a target that already ignores bytecode is left as it is.
if bytecode_unignored; then
  gitignore_open_line
  [ -f "$TARGET/.claude/.gitignore" ] || printf '%s\n' "$BYTECODE_IGNORE_COMMENT" > "$TARGET/.claude/.gitignore"
  printf '%s\n' '__pycache__/' >> "$TARGET/.claude/.gitignore"
  echo "  added __pycache__/ to .claude/.gitignore (commit it with the payload)"
fi
if local_settings_unignored; then
  gitignore_open_line
  [ -f "$TARGET/.claude/.gitignore" ] || : > "$TARGET/.claude/.gitignore"
  printf '%s\n%s\n' "$LOCAL_IGNORE_COMMENT" 'settings.local.json' >> "$TARGET/.claude/.gitignore"
  echo "  added settings.local.json to .claude/.gitignore (commit it with the payload)"
fi
if worktrees_unignored; then
  gitignore_open_line
  printf '%s\n%s\n' "$WORKTREES_IGNORE_COMMENT" 'worktrees/' >> "$TARGET/.claude/.gitignore"
  echo "  added worktrees/ to .claude/.gitignore (commit it with the payload)"
fi

# --- .state/ seed (never overwrite existing state) --------------------------
mkdir -p "$TARGET/.state/workstreams" "$TARGET/.state/handoffs"
[ -f "$TARGET/.state/handoffs/.gitkeep" ] || touch "$TARGET/.state/handoffs/.gitkeep"
[ -f "$TARGET/.state/ACTIVE.md" ] || cp "$KIT_DIR/.state-seed/ACTIVE.md" "$TARGET/.state/ACTIVE.md"
[ -f "$TARGET/.state/PROJECT.md" ] || cp "$KIT_DIR/.state-seed/PROJECT.md" "$TARGET/.state/PROJECT.md"
[ -f "$TARGET/.state/workstreams/ARCHIVE.md" ] || cp "$KIT_DIR/.state-seed/workstreams/ARCHIVE.md" "$TARGET/.state/workstreams/ARCHIVE.md"

# Stage what this block seeds, when the target is a git repo, so the next
# commit picks the files up however it is made. This is the installer's
# only write into a target's git. A fresh install runs no commit step, and
# a seeded file nobody edits -- PROJECT.md above all -- sat untracked for
# weeks in consumers as `?? .state/PROJECT.md`. Scoped to the whole seed
# block rather than to that one file, since the other two are committed
# only incidentally, by the first session that touches them. Only an
# UNTRACKED file is staged: staging a tracked one would sweep local edits
# into a commit the user did not scope, and an ignored one is left alone.
if git -C "$TARGET" rev-parse --git-dir >/dev/null 2>&1; then
  for seed_rel in .state/ACTIVE.md .state/PROJECT.md .state/workstreams/ARCHIVE.md .state/handoffs/.gitkeep; do
    [ -f "$TARGET/$seed_rel" ] || continue
    git -C "$TARGET" ls-files --error-unmatch "$seed_rel" >/dev/null 2>&1 && continue
    git -C "$TARGET" check-ignore -q "$seed_rel" 2>/dev/null && continue
    git -C "$TARGET" add -- "$seed_rel" 2>/dev/null && echo "  staged $seed_rel (seeded; commit it with the payload)"
  done
fi

# --- version + source stamps -------------------------------------------------
# .version stays a bare semver (existence- and value-checked by adopters).
# .source records the exact commit installed from -- the currency signal the
# semver alone cannot give.
printf '%s\n' "$VERSION" > "$TARGET/.claude/workstream-kit.version"
printf 'version: %s\nsource: %s\nref: %s\n' "$VERSION" "$SRC_SHA" "$SRC_DESC" \
  > "$TARGET/.claude/workstream-kit.source"

post_ign=$(mktemp)
ignored_payload_paths > "$post_ign"
if [ -s "$post_ign" ]; then
  echo
  echo "WARNING: the target's git ignores these installed payload paths:" >&2
  sed 's/^/  /' "$post_ign" >&2
  echo "The usual 'commit the new files' step cannot be followed for them: they are" >&2
  echo "installed and invisible to git, so the kit does not travel with the repo. A" >&2
  echo "clone elsewhere gets .state/ with no hook, no rule and no skills to run on it." >&2
  echo "Relax the target's .gitignore for .claude/ and re-run -- see README, 'Payload" >&2
  echo "visibility'. Note also that this installer's refusal to overwrite a locally" >&2
  echo "modified payload file CANNOT extend to the same file arriving over git: an" >&2
  echo "ignored path loses git's own protection, so a pull replaces it silently and" >&2
  echo "exits 0. Tracking the payload is what restores that protection." >&2
  # The closing line must not repeat an instruction this warning just said
  # cannot be followed.
  echo "Done, but the payload above is not committable as the target stands. Fix its .gitignore, re-run, then commit."
  rm -f "$post_ign"
  exit 0
fi
rm -f "$post_ign"

if [ -n "$prev_ver" ]; then
  echo "Upgraded from $prev_ver${prev_src:+ ($prev_src)} to $VERSION ($SRC_SHA). Review the diff to .claude/ and commit the kit-owned changes (the /workstream-upgrade skill's next step)."
else
  echo "Done. Commit the new files, then start a Claude Code session and run /workstream-create."
fi
