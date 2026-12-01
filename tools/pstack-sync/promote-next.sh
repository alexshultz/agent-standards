#!/bin/bash
# promote-next.sh [--dry-run] [<sha>]
# Optional "apply now" helper. pstack-sync already fetches the FLEET-GATES blocks from
# alexshultz/agent-standards main on every run, so a merge reaches ~/.claude/skills at
# the next sync without this script. Run it to apply right away.
#
# <sha> is a squash/merge SHA on main (main itself or an ancestor whose blocks still
# equal main's); without it, current main HEAD. Refuses a SHA that is not on main,
# because the next pstack-sync would pull main and undo it.
#
# Steps: fetch both files at <sha>, extract and verify both blocks (same rules as
# pstack-sync); if they differ from the cache, back up the cache (.bak-<time>) and
# stage + rename both blocks in (fg_update_cache); run pstack-sync; require rc=0 and
# that ~/.claude/skills/poteto-mode/{SKILL,worker}.md each contain the new block once.
#
# --dry-run (alias --test): fetch, verify, and report what would happen. Writes
# nothing under ~/pstack-sync or ~/.claude and does not run pstack-sync.
#
# Uses the functions in $PSTACK_SYNC (default ~/bin/pstack-sync), including its fetch
# hooks (FG_STANDARDS_DIR / FG_FETCH_FAIL) for tests.
set -euo pipefail
usage(){ echo "usage: $0 [--dry-run] [<agent-standards-main-sha>]" >&2; exit 2; }
die(){ echo "error: $*" >&2; exit 1; }
DRY=; SHA=
for a in "$@"; do
  case $a in
    --dry-run|--test) DRY=1 ;;
    -*) usage ;;
    *) [ -z "$SHA" ] || usage; SHA=$a ;;
  esac
done
[ -z "$SHA" ] || [[ "$SHA" =~ ^[0-9a-fA-F]{7,40}$ ]] || usage
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
PSTACK_SYNC=${PSTACK_SYNC:-$HOME/bin/pstack-sync}
PATCH_DIR=$HOME/pstack-sync/fleet-gates-patch
INSTALLED=$HOME/.claude/skills/poteto-mode
PSTACK_SYNC_LIB=1 . "$PSTACK_SYNC"
unset PSTACK_SYNC_LIB
declare -F fg_extract_block fg_update_cache >/dev/null \
  || die "$PSTACK_SYNC has no FLEET-GATES fetch support; install the new pstack-sync first"

T=$(mktemp -d /tmp/promote-next.XXXXXX)
trap 'rm -rf "$T"' EXIT

fg_fetch_main_sha "$T/main" || die "cannot read $FG_REPO main"
MAIN=; read -r MAIN < "$T/main" || true
[ -n "$MAIN" ] || die "empty main SHA from $FG_REPO"
if [ -z "$SHA" ]; then
  SHA=$MAIN
elif [ "$SHA" != "$MAIN" ]; then
  status=$(timeout "${FG_GH_TIMEOUT:-60}" gh api "repos/$FG_REPO/compare/${SHA}...${MAIN}" --jq .status) \
    || die "cannot compare $SHA with main $MAIN"
  case $status in
    identical|ahead) ;;
    *) die "$SHA is not on $FG_REPO main $MAIN (compare status: $status); the next pstack-sync would pull main and undo it" ;;
  esac
fi

fetch_blocks(){ # REF DIR
  local f
  mkdir -p "$2"
  for f in SKILL worker; do
    fg_fetch_standards_file "$1" "skills/poteto-mode/$f.md" "$2/$f.md" || die "cannot fetch skills/poteto-mode/$f.md at $1"
    fg_extract_block "$2/$f.md" "$2/$f.block" || die "malformed FLEET-GATES block in skills/poteto-mode/$f.md at $1"
  done
}
fetch_blocks "$SHA" "$T/at"
if [ "$SHA" != "$MAIN" ]; then
  fetch_blocks "$MAIN" "$T/main-blocks"
  for f in SKILL worker; do
    cmp -s "$T/at/$f.block" "$T/main-blocks/$f.block" \
      || die "$f block at $SHA differs from main $MAIN; pstack-sync would apply main's. Run without a SHA."
  done
fi

# installed_has BLOCK FILE: FILE contains BLOCK's bytes exactly once.
installed_has(){
  python3 -c 'import sys; b=open(sys.argv[1],"rb").read(); t=open(sys.argv[2],"rb").read(); sys.exit(t.count(b)!=1)' "$1" "$2" 2>/dev/null
}
cache_same=yes; inst=yes
for f in SKILL worker; do
  cmp -s "$T/at/$f.block" "$PATCH_DIR/$f.block" || cache_same=no
  installed_has "$T/at/$f.block" "$INSTALLED/$f.md" || inst=no
done

if [ -n "$DRY" ]; then
  echo "dry-run: $FG_REPO $SHA (main $MAIN): blocks well-formed"
  echo "dry-run: cache $PATCH_DIR equal to $SHA blocks: $cache_same"
  [ $cache_same = yes ] || for f in SKILL worker; do diff -u "$PATCH_DIR/$f.block" "$T/at/$f.block" || true; done
  echo "dry-run: $INSTALLED/{SKILL,worker}.md contain these blocks: $inst"
  if [ $cache_same = yes ] && [ $inst = yes ]; then
    echo "dry-run: no-op (nothing to promote)"
  else
    [ $cache_same = yes ] || echo "dry-run: would back up and replace $PATCH_DIR/{SKILL,worker}.block"
    echo "dry-run: would run $PSTACK_SYNC and verify the installed files"
  fi
  exit 0
fi

if [ $cache_same = no ]; then
  fg_update_cache "$PATCH_DIR" "$T/at" || die "$FG_ERR"
  echo "cache updated to $SHA blocks (previous kept as $PATCH_DIR/*.block.bak-*)"
fi
rc=0; /bin/bash "$PSTACK_SYNC" || rc=$?
[ $rc = 0 ] || die "pstack-sync rc=$rc (see ~/pstack-sync/sync.log)"
for f in SKILL worker; do
  if ! installed_has "$T/at/$f.block" "$INSTALLED/$f.md"; then
    NOW=; fg_fetch_main_sha "$T/main2" 2>/dev/null && read -r NOW < "$T/main2" || true
    [ -z "$NOW" ] || [ "$NOW" = "$MAIN" ] \
      || die "main moved from $MAIN to $NOW during promote; pstack-sync applied main's blocks, not $SHA's. Check ~/pstack-sync/sync.log."
    die "$INSTALLED/$f.md does not contain the $SHA block"
  fi
done
echo "promoted FLEET-GATES blocks at $SHA: pstack-sync rc=0, $INSTALLED/{SKILL,worker}.md verified"
