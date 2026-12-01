#!/bin/bash
# Tests the FLEET-GATES stage/verify/swap functions in ./pstack-sync using temp dirs only.
# Reads (never writes) ~/pstack-sync/fleet-gates-patch and ~/.claude/skills/poteto-mode.
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
PSTACK_SYNC_LIB=1 . "$HERE/pstack-sync"
PATCH=$HOME/pstack-sync/fleet-gates-patch
REAL=$HOME/.claude/skills/poteto-mode
T=$(mktemp -d /tmp/fg-test.XXXXXX)
trap 'rm -rf "$T"' EXIT
# Never touch the real fetch-fail counter under ~/pstack-sync.
export FG_FAIL_STATE=$T/fetch-fail.state
PASS=0; FAIL=0
ok(){ if [ "$1" = 0 ]; then PASS=$((PASS+1)); echo "PASS $2"; else FAIL=$((FAIL+1)); echo "FAIL $2"; fi; }
treehash(){ (cd "$1" && find . | LC_ALL=C sort && find . -type f -exec shasum {} + | LC_ALL=C sort) | shasum | cut -c1-40; }
nstart(){ grep -o -F '<!-- LOCAL PATCH: FLEET-GATES.' "$1" | wc -l | tr -d ' '; }
nend(){ grep -o -F '<!-- END LOCAL PATCH: FLEET-GATES -->' "$1" | wc -l | tr -d ' '; }

# Unpatched fixture: the real files with any marker block removed (awk, independent of the python).
unpatch(){ awk '/<!-- LOCAL PATCH: FLEET-GATES\./{s=1} !s{print} /<!-- END LOCAL PATCH: FLEET-GATES -->/{s=0}' "$1"; }
mkdir -p "$T/fix"
unpatch "$REAL/SKILL.md" > "$T/fix/SKILL.md"
unpatch "$REAL/worker.md" > "$T/fix/worker.md"
# Expected bytes, built with head/tail: SKILL = frontmatter + block + body, worker = block + body.
FM=$(awk 'NR==1&&$0!="---"{exit} NR>1&&$0=="---"{print NR; exit}' "$T/fix/SKILL.md")
{ head -n "$FM" "$T/fix/SKILL.md"; cat "$PATCH/SKILL.block"; tail -n +"$((FM+1))" "$T/fix/SKILL.md"; } > "$T/exp-SKILL.md"
{ cat "$PATCH/worker.block"; cat "$T/fix/worker.md"; } > "$T/exp-worker.md"

mklive(){ # mklive DIR: a small skills tree with poteto-mode from the fixture
  rm -rf "$1"; mkdir -p "$1/poteto-mode/playbooks" "$1/other-skill"
  cp "$T/fix/SKILL.md" "$T/fix/worker.md" "$1/poteto-mode/"
  echo body > "$1/poteto-mode/playbooks/p.md"; echo other > "$1/other-skill/SKILL.md"
  echo "pstack 0.0.1 synced" > "$1/.pstack-version"
}
checkpatched(){ # checkpatched DIR LABEL
  cmp -s "$1/poteto-mode/SKILL.md" "$T/exp-SKILL.md"; ok $? "$2: SKILL.md == frontmatter+block+body"
  cmp -s "$1/poteto-mode/worker.md" "$T/exp-worker.md"; ok $? "$2: worker.md == block+body"
  local f; for f in SKILL.md worker.md; do
    [ "$(nstart "$1/poteto-mode/$f")" = 1 ] && [ "$(nend "$1/poteto-mode/$f")" = 1 ]; ok $? "$2: $f has 1 start + 1 end marker"
  done
  head -1 "$1/poteto-mode/worker.md" | grep -q -F '<!-- LOCAL PATCH: FLEET-GATES.'; ok $? "$2: worker.md line 1 is start marker"
  sed -n "$((FM+1))p" "$1/poteto-mode/SKILL.md" | grep -q -F '<!-- LOCAL PATCH: FLEET-GATES.'; ok $? "$2: SKILL.md start marker right after frontmatter (line $((FM+1)))"
}

echo "== canonical blocks"
for f in SKILL worker; do
  [ "$(nstart "$PATCH/$f.block")" = 1 ] && [ "$(nend "$PATCH/$f.block")" = 1 ]; ok $? "$f.block has 1 start + 1 end marker"
done
[ "$(nstart "$T/fix/SKILL.md")$(nend "$T/fix/SKILL.md")$(nstart "$T/fix/worker.md")" = 000 ]; ok $? "fixture is unpatched"

echo "== (a) unpatched files get the block"
L=$T/a/skills; mklive "$L"; mkdir -p "$T/a/stage"
fg_stage_and_swap "$L" "$PATCH" "$T/a/stage" "T1-pre-pstack-x-fleet-gates"; ok $? "(a) returns 0"
[ "$FG_RESULT" = applied ]; ok $? "(a) result=applied"
checkpatched "$L" "(a)"
cmp -s "$L.bak-T1-pre-pstack-x-fleet-gates/poteto-mode/SKILL.md" "$T/fix/SKILL.md"; ok $? "(a) previous tree kept as timestamped bak"
cmp -s "$L/other-skill/SKILL.md" <(echo other) && cmp -s "$L/poteto-mode/playbooks/p.md" <(echo body); ok $? "(a) rest of tree preserved"
[ -z "$(ls -A "$T/a/stage")" ]; ok $? "(a) staging dir cleaned"

echo "== idempotent re-run"
fg_stage_and_swap "$L" "$PATCH" "$T/a/stage" "T2-pre-pstack-x-fleet-gates"; ok $? "(idem) returns 0"
[ "$FG_RESULT" = current ] && [ ! -e "$L.bak-T2-pre-pstack-x-fleet-gates" ]; ok $? "(idem) no swap, no new bak"
checkpatched "$L" "(idem)"

echo "== (b) stale / duplicated block is replaced"
L=$T/b/skills; mklive "$L"; mkdir -p "$T/b/stage"
STALE=$'<!-- LOCAL PATCH: FLEET-GATES. old text -->\nstale line\n<!-- END LOCAL PATCH: FLEET-GATES -->'
{ head -n "$FM" "$T/fix/SKILL.md"; echo "$STALE"; tail -n +"$((FM+1))" "$T/fix/SKILL.md"; } > "$L/poteto-mode/SKILL.md"
{ echo "$STALE"; echo "$STALE"; cat "$T/fix/worker.md"; } > "$L/poteto-mode/worker.md"
fg_stage_and_swap "$L" "$PATCH" "$T/b/stage" "T1-x"; ok $? "(b) returns 0"
checkpatched "$L" "(b)"
! grep -q 'stale line' "$L/poteto-mode/SKILL.md" "$L/poteto-mode/worker.md"; ok $? "(b) stale text gone"

echo "== (c) truncated canonical block: verification fails, live untouched"
L=$T/c/skills; mklive "$L"; mkdir -p "$T/c/stage" "$T/c/patch"
head -c 800 "$PATCH/SKILL.block" > "$T/c/patch/SKILL.block"; cp "$PATCH/worker.block" "$T/c/patch/"
H0=$(treehash "$L")
fg_stage_and_swap "$L" "$T/c/patch" "$T/c/stage" "T1-x"; rc=$?
[ $rc -ne 0 ]; ok $? "(c) returns non-zero (rc=$rc): $FG_ERR"
[ "$(treehash "$L")" = "$H0" ]; ok $? "(c) live tree byte-identical"
[ ! -e "$L.bak-T1-x" ] && [ -z "$(ls -A "$T/c/stage")" ]; ok $? "(c) no bak, no staging left"

echo "== (c2) truncated canonical on the version-sync path: no upstream file reaches live"
mkdir -p "$T/c/src/poteto-mode" "$T/c/src/new-skill"
cp "$T/fix/SKILL.md" "$T/fix/worker.md" "$T/c/src/poteto-mode/"; echo upstream >> "$T/c/src/poteto-mode/worker.md"; echo n > "$T/c/src/new-skill/SKILL.md"
fg_stage_and_swap "$L" "$T/c/patch" "$T/c/stage" "T1-x" "$T/c/src" "pstack 9.9.9 synced"; rc=$?
[ $rc -ne 0 ] && [ "$(treehash "$L")" = "$H0" ] && [ ! -e "$L/new-skill" ]; ok $? "(c2) rc=$rc, live unchanged, upstream not copied"

echo "== (d) SKILL.md without frontmatter: verification fails, live untouched"
L=$T/d/skills; mklive "$L"; mkdir -p "$T/d/stage"
tail -n +"$((FM+1))" "$T/fix/SKILL.md" > "$L/poteto-mode/SKILL.md"
H0=$(treehash "$L")
fg_stage_and_swap "$L" "$PATCH" "$T/d/stage" "T1-x"; rc=$?
[ $rc -ne 0 ] && [ "$(treehash "$L")" = "$H0" ]; ok $? "(d) rc=$rc, live unchanged: $FG_ERR"

echo "== (e) second mv of the swap fails: previous tree restored"
L=$T/e/skills; mklive "$L"; mkdir -p "$T/e/stage"
H0=$(treehash "$L")
MVN=0
mv(){ MVN=$((MVN+1)); if [ $MVN = 2 ]; then return 1; fi; command mv "$@"; }
fg_stage_and_swap "$L" "$PATCH" "$T/e/stage" "T1-x"; rc=$?
unset -f mv
[ $rc -ne 0 ] && [ "$(treehash "$L")" = "$H0" ] && [ ! -e "$L.bak-T1-x" ] && [ -z "$(ls -A "$T/e/stage")" ]; ok $? "(e) rc=$rc, live restored, no leftovers: $FG_ERR"

echo "== (f) version-sync path: upstream copied, patched, old tree kept as bak"
L=$T/f/skills; mklive "$L"; mkdir -p "$T/f/stage"
H0=$(treehash "$L")
fg_stage_and_swap "$L" "$PATCH" "$T/f/stage" "T1-pre-pstack-9.9.9" "$T/c/src" "pstack 9.9.9 synced"; ok $? "(f) returns 0"
[ -f "$L/new-skill/SKILL.md" ] && [ "$(cat "$L/.pstack-version")" = "pstack 9.9.9 synced" ]; ok $? "(f) new upstream skill + version line"
{ cat "$PATCH/worker.block"; cat "$T/c/src/poteto-mode/worker.md"; } | cmp -s - "$L/poteto-mode/worker.md"; ok $? "(f) upstream worker.md patched"
[ "$(treehash "$L.bak-T1-pre-pstack-9.9.9")" = "$H0" ]; ok $? "(f) bak == previous live"

# ---------------------------------------------------------------------------
# Fetch from agent-standards main. No test talks to GitHub: a fake `gh` is first in
# PATH and refuses any call unless GHFIX points it at a fixture dir.
mkdir -p "$T/bin"
cat > "$T/bin/gh" <<'GH'
#!/bin/bash
echo "$*" >> "${GHLOG:-/dev/null}"
[ -z "${GHHOME:-}" ] || echo "HOME=${HOME-<unset>}" >> "$GHHOME"
[ -n "${GHFIX:-}" ] || { echo "fake gh: unexpected call: $*" >&2; exit 1; }
[ ! -e "$GHFIX/fail" ] || { echo "gh: Bad Gateway (HTTP 502)" >&2; exit 1; }
for a; do case $a in
  repos/*/commits/main) cat "$GHFIX/main.sha"; exit ;;
  repos/*/compare/*) c=${a#*/compare/}; cat "$GHFIX/compare/${c%%...*}" 2>/dev/null || echo diverged; exit ;;
  repos/*/contents/*) p=${a#*/contents/}; ref=${p#*\?ref=}; p=${p%%\?*}
    [ -f "$GHFIX/$ref/$p" ] || { echo "gh: Not Found (HTTP 404)" >&2; exit 1; }; cat "$GHFIX/$ref/$p"; exit ;;
esac; done
echo "fake gh: unhandled: $*" >&2; exit 1
GH
chmod +x "$T/bin/gh"
export PATH="$T/bin:$PATH"
unset FG_STANDARDS_DIR FG_FETCH_FAIL GHFIX
mkdir -p "$T/h/bin"; printf '#!/bin/bash\nprintf "%%s|" "$@" >> "$HOME/alerts.log"; echo >> "$HOME/alerts.log"\n' > "$T/h/bin/alert"; chmod +x "$T/h/bin/alert"
ALERT_PREFIX='--from|Fleet|--severity|act-now|--title|pstack-sync FLEET-GATES re-apply failed|'
NEW=$T/newblocks; mkdir -p "$NEW"
for f in SKILL worker; do
  awk '/<!-- END LOCAL PATCH: FLEET-GATES -->/{print "New wording from a merged PR."} {print}' "$PATCH/$f.block" > "$NEW/$f.block"
done
# std DIR SKILL_BLOCK WORKER_BLOCK: agent-standards-shaped fixture files built from blocks.
std(){
  mkdir -p "$1/skills/poteto-mode"
  { head -n "$FM" "$T/fix/SKILL.md"; cat "$2"; tail -n +"$((FM+1))" "$T/fix/SKILL.md"; } > "$1/skills/poteto-mode/SKILL.md"
  { cat "$3"; cat "$T/fix/worker.md"; } > "$1/skills/poteto-mode/worker.md"
}
std "$T/std-eq" "$PATCH/SKILL.block" "$PATCH/worker.block"
std "$T/std-new" "$NEW/SKILL.block" "$NEW/worker.block"
mkcache(){ rm -rf "$1"; mkdir -p "$1"; cp -p "$PATCH/SKILL.block" "$PATCH/worker.block" "$1/"; }
cachehash(){ (cd "$1" && ls -A | LC_ALL=C sort && shasum SKILL.block worker.block 2>/dev/null) | shasum | cut -c1-40; }
nbak(){ ls "$1" | grep -c '\.bak-' ; }
# mainflow PDIR LIVE STAGE: the order pstack-sync's main body runs, with the real
# fail_gates; HOME is a temp dir whose bin/alert records argv. Prints rc.
mainflow(){
  ( HOME=$T/h; LOG=$T/h/sync.log
    fg_refresh_cache "$1" || fail_gates "$FG_ERR"
    fg_stage_and_swap "$2" "$1" "$3" "T9-pre-pstack-x-fleet-gates" || fail_gates "$FG_ERR"
    exit 0 ) 2>/dev/null
  echo $?
}

echo "== (g) fetch ok, blocks changed: cache refreshed as a pair, new bytes applied"
P=$T/g/patch; mkcache "$P"; L=$T/g/skills; mklive "$L"; mkdir -p "$T/g/stage"
fg_stage_and_swap "$L" "$P" "$T/g/stage" "T0-x" >/dev/null; mv "$L.bak-T0-x" "$T/g/old-tree"
FG_STANDARDS_DIR=$T/std-new FG_STANDARDS_SHA=1111111111111111111111111111111111111111 fg_refresh_cache "$P"; ok $? "(g) refresh returns 0"
[ "$FG_CACHE" = refreshed ] && [ "$FG_SHA" = 1111111111111111111111111111111111111111 ]; ok $? "(g) FG_CACHE=$FG_CACHE FG_SHA=$FG_SHA"
cmp -s "$P/SKILL.block" "$NEW/SKILL.block" && cmp -s "$P/worker.block" "$NEW/worker.block"; ok $? "(g) cache == extracted new blocks"
cmp -s "$P"/SKILL.block.bak-* "$PATCH/SKILL.block" && cmp -s "$P"/worker.block.bak-* "$PATCH/worker.block"; ok $? "(g) previous cache kept as .bak copies"
[ "$(ls -A "$P" | grep -c -v -e '^SKILL.block' -e '^worker.block')" = 0 ]; ok $? "(g) no staging/fetch dirs left in cache dir"
fg_stage_and_swap "$L" "$P" "$T/g/stage" "T1-x"; ok $? "(g) apply returns 0"
[ "$FG_RESULT" = applied ]; ok $? "(g) result=applied"
{ head -n "$FM" "$T/fix/SKILL.md"; cat "$NEW/SKILL.block"; tail -n +"$((FM+1))" "$T/fix/SKILL.md"; } | cmp -s - "$L/poteto-mode/SKILL.md"; ok $? "(g) installed SKILL.md has the new block bytes"
{ cat "$NEW/worker.block"; cat "$T/fix/worker.md"; } | cmp -s - "$L/poteto-mode/worker.md"; ok $? "(g) installed worker.md has the new block bytes"

echo "== (g2) second cache rename fails: previous cache restored, rc!=0"
P=$T/g2/patch; mkcache "$P"; H0=$(shasum "$P/SKILL.block" "$P/worker.block")
MVN=0
mv(){ MVN=$((MVN+1)); if [ $MVN = 2 ]; then return 1; fi; command mv "$@"; }
FG_STANDARDS_DIR=$T/std-new fg_refresh_cache "$P"; rc=$?
unset -f mv
[ $rc -ne 0 ] && [ "$H0" = "$(shasum "$P/SKILL.block" "$P/worker.block")" ]; ok $? "(g2) rc=$rc, cache blocks unchanged: $FG_ERR"
[ "$(ls -A "$P" | grep -c -v -e '^SKILL.block' -e '^worker.block')" = 0 ]; ok $? "(g2) no staging left"
P=$T/g2/patch2; mkcache "$P"; L=$T/g2/skills; mklive "$L"; mkdir -p "$T/g2/stage"; H0=$(cachehash "$P"); HL=$(treehash "$L"); : > "$T/h/alerts.log"
MVN=0
mv(){ MVN=$((MVN+1)); if [ $MVN = 2 ]; then return 1; fi; command mv "$@"; }
rc=$(FG_STANDARDS_DIR=$T/std-new mainflow "$P" "$L" "$T/g2/stage")
unset -f mv
[ "$rc" = 1 ] && [ "$(treehash "$L")" = "$HL" ] && grep -q -F -- "$ALERT_PREFIX" "$T/h/alerts.log"; ok $? "(g2) main flow: rc=$rc, live tree unchanged, Fleet alert sent"

echo "== (g3) only one of the two files fetched: cache untouched (pair or nothing)"
P=$T/g3/patch; mkcache "$P"; H0=$(cachehash "$P")
fg_fetch_main_sha(){ echo 1111111111111111111111111111111111111111 > "$1"; }
fg_fetch_standards_file(){ case $2 in *worker.md) echo "HTTP 500" >&2; return 1;; esac; cp "$T/std-new/$2" "$3"; }
LOG=$T/g3.log fg_refresh_cache "$P" 2>/dev/null; rc=$?; cache=$FG_CACHE
unset -f fg_fetch_main_sha fg_fetch_standards_file; PSTACK_SYNC_LIB=1 . "$HERE/pstack-sync"
[ $rc = 0 ] && [ "$cache" = fallback ] && [ "$(cachehash "$P")" = "$H0" ] && grep -q 'HTTP 500' "$T/g3.log"; ok $? "(g3) rc=$rc FG_CACHE=$cache, cache unchanged, reason logged"

echo "== (h) fetch fails: WARN logged, cache untouched, apply uses cache"
P=$T/h1/patch; mkcache "$P"; L=$T/h1/skills; mklive "$L"; mkdir -p "$T/h1/stage"; H0=$(cachehash "$P")
LOG=$T/h1/sync.log FG_FETCH_FAIL=1 fg_refresh_cache "$P" 2>"$T/h1/stderr"; rc=$?
[ $rc = 0 ] && [ "$FG_CACHE" = fallback ] && [ "$(cachehash "$P")" = "$H0" ]; ok $? "(h) rc=$rc FG_CACHE=$FG_CACHE, cache unchanged"
grep -q -E '^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9:]{8} WARN: fleet-gates fetch from alexshultz/agent-standards main failed' "$T/h1/sync.log"; ok $? "(h) dated WARN line in sync log"
grep -q '^WARN: fleet-gates fetch' "$T/h1/stderr"; ok $? "(h) WARN on stderr"
rc=$(FG_FETCH_FAIL=1 mainflow "$P" "$L" "$T/h1/stage")
[ "$rc" = 0 ]; ok $? "(h) good cache: main flow rc=0"
checkpatched "$L" "(h) fallback apply"
echo "-- (h) real gh path: HTTP error from gh -> fallback"
mkdir -p "$T/ghfix-fail"; : > "$T/ghfix-fail/fail"
GHFIX=$T/ghfix-fail LOG=$T/h1/sync2.log fg_refresh_cache "$P" 2>/dev/null; rc=$?
[ $rc = 0 ] && [ "$FG_CACHE" = fallback ] && grep -q 'HTTP 502' "$T/h1/sync2.log" && [ "$(cachehash "$P")" = "$H0" ]; ok $? "(h) gh 502: fallback, reason logged, cache unchanged"
for bad in truncated missing; do
  P=$T/h-$bad/patch; mkcache "$P"; L=$T/h-$bad/skills; mklive "$L"; mkdir -p "$T/h-$bad/stage"
  if [ $bad = truncated ]; then head -c 500 "$PATCH/worker.block" > "$P/worker.block"; else rm "$P/worker.block"; fi
  HL=$(treehash "$L"); H0=$(cachehash "$P"); : > "$T/h/alerts.log"
  rc=$(FG_FETCH_FAIL=1 mainflow "$P" "$L" "$T/h-$bad/stage")
  [ "$rc" = 1 ] && [ "$(treehash "$L")" = "$HL" ] && [ "$(cachehash "$P")" = "$H0" ]; ok $? "(h) fetch fail + $bad cache: rc=$rc, tree and cache unchanged"
  grep -q -F -- "$ALERT_PREFIX" "$T/h/alerts.log" && grep -q -F 'Alert Chief of Staff (priority true).|' "$T/h/alerts.log"; ok $? "(h) fetch fail + $bad cache: Fleet act-now alert"
done

echo "== (i) fetched blocks malformed: old tree, old cache, Fleet alert, rc=1"
MAL=$T/mal; mkdir -p "$MAL"
S0=$'<!-- LOCAL PATCH: FLEET-GATES. x -->'; E0='<!-- END LOCAL PATCH: FLEET-GATES -->'
printf '%s\nbody\n'           "$S0"              > "$MAL/no-end"
printf 'body\n%s\n'           "$E0"              > "$MAL/no-start"
printf '%s\n%s\na\n%s\n'      "$S0" "$S0" "$E0"  > "$MAL/two-starts"
printf '%s\na\n%s\n%s\n'      "$S0" "$E0" "$E0"  > "$MAL/two-ends"
printf '%s\na\n%s\n'          "<!-- LOCAL PATCH: FLEET-GATES -->" "$E0" > "$MAL/start-no-period"
printf '%s\na\n%s\n'          "$S0" "<!-- END LOCAL PATCH: FLEET-GATES-->"  > "$MAL/bad-end"
printf '%s\na\n%s\n'          "$E0" "$S0"        > "$MAL/end-before-start"
head -c 700 "$T/std-new/skills/poteto-mode/worker.md" > "$MAL/truncated"
: > "$MAL/empty"
for m in no-end no-start two-starts two-ends start-no-period bad-end end-before-start truncated empty; do
  for which in SKILL worker; do
    D=$T/i-$m-$which; rm -rf "$D"; cp -a "$T/std-new" "$D/"; mkdir -p "$D/stage"
    if [ $which = SKILL ]; then
      { head -n "$FM" "$T/fix/SKILL.md"; cat "$MAL/$m"; tail -n +"$((FM+1))" "$T/fix/SKILL.md"; } > "$D/skills/poteto-mode/SKILL.md"
    else cp "$MAL/$m" "$D/skills/poteto-mode/worker.md"; fi
    [ $m = truncated ] && [ $which = SKILL ] && head -c 900 "$T/std-new/skills/poteto-mode/SKILL.md" > "$D/skills/poteto-mode/SKILL.md"
    P=$D/patch; mkcache "$P"; L=$D/live; mklive "$L"; fg_stage_and_swap "$L" "$P" "$D/stage" "T0" >/dev/null; rm -rf "$L.bak-T0"
    HL=$(treehash "$L"); H0=$(cachehash "$P"); : > "$T/h/alerts.log"
    rc=$(FG_STANDARDS_DIR=$D mainflow "$P" "$L" "$D/stage")
    [ "$rc" = 1 ] && [ "$(treehash "$L")" = "$HL" ] && [ "$(cachehash "$P")" = "$H0" ] && [ "$(nbak "$P")" = 0 ] \
      && [ ! -e "$L.bak-T9-pre-pstack-x-fleet-gates" ] && grep -q -F -- "$ALERT_PREFIX" "$T/h/alerts.log" \
      && grep -q -F 'malformed FLEET-GATES block' "$T/h/alerts.log" && grep -q -F 'Alert Chief of Staff (priority true).|' "$T/h/alerts.log"
    ok $? "(i) $m in $which.md: rc=$rc, tree + cache unchanged, no .bak, Fleet alert"
  done
done

echo "== (j) fetched blocks equal to cache: no rewrite, no swap"
P=$T/j/patch; mkcache "$P"; L=$T/j/skills; mklive "$L"; mkdir -p "$T/j/stage"
fg_stage_and_swap "$L" "$P" "$T/j/stage" "T0" >/dev/null; rm -rf "$L.bak-T0"
I0=$(ls -li "$P/SKILL.block" "$P/worker.block"); HL=$(treehash "$L"); H0=$(cachehash "$P")
FG_STANDARDS_DIR=$T/std-eq fg_refresh_cache "$P"; ok $? "(j) refresh returns 0"
[ "$FG_CACHE" = equal ]; ok $? "(j) FG_CACHE=$FG_CACHE"
[ "$(ls -li "$P/SKILL.block" "$P/worker.block")" = "$I0" ] && [ "$(cachehash "$P")" = "$H0" ] && [ "$(nbak "$P")" = 0 ]; ok $? "(j) cache files same inode/mtime, no .bak"
fg_stage_and_swap "$L" "$P" "$T/j/stage" "T1-x"; ok $? "(j) apply returns 0"
[ "$FG_RESULT" = current ] && [ ! -e "$L.bak-T1-x" ] && [ "$(treehash "$L")" = "$HL" ]; ok $? "(j) already current, no swap, no bak"

echo "== (k) real gh code path against the fake gh (argv, one SHA for both files)"
G=$T/ghfix; mkdir -p "$G/2222222222222222222222222222222222222222"; echo 2222222222222222222222222222222222222222 > "$G/main.sha"
cp -a "$T/std-new/skills" "$G/2222222222222222222222222222222222222222/"
P=$T/k/patch; mkcache "$P"; : > "$T/k.ghlog"
GHFIX=$G GHLOG=$T/k.ghlog fg_refresh_cache "$P"; rc=$?
[ $rc = 0 ] && [ "$FG_CACHE" = refreshed ] && [ "$FG_SHA" = 2222222222222222222222222222222222222222 ] && cmp -s "$P/worker.block" "$NEW/worker.block"; ok $? "(k) rc=$rc refreshed from main SHA"
printf '%s\n' "api repos/alexshultz/agent-standards/commits/main --jq .sha" \
  "api -H Accept: application/vnd.github.raw repos/alexshultz/agent-standards/contents/skills/poteto-mode/SKILL.md?ref=2222222222222222222222222222222222222222" \
  "api -H Accept: application/vnd.github.raw repos/alexshultz/agent-standards/contents/skills/poteto-mode/worker.md?ref=2222222222222222222222222222222222222222" | cmp -s - "$T/k.ghlog"; ok $? "(k) gh argv: main SHA, then both files at that SHA"
! grep -n 'GH_TOKEN' "$HERE/pstack-sync" "$HERE/promote-next.sh" >/dev/null; ok $? "(k) scripts never mention GH_TOKEN"

echo "== (p) promote-next.sh --dry-run (temp HOME, fake gh)"
PH=$T/ph; mkdir -p "$PH/pstack-sync" "$PH/.claude/skills"
mkcache "$PH/pstack-sync/fleet-gates-patch"; mklive "$PH/.claude/skills"; mkdir -p "$T/p/stage"
fg_stage_and_swap "$PH/.claude/skills" "$PH/pstack-sync/fleet-gates-patch" "$T/p/stage" T0 >/dev/null; rm -rf "$PH/.claude/skills.bak-T0"
G=$T/pfix; MAIN=3333333333333333333333333333333333333333; OLD=4444444444444444444444444444444444444444
mkdir -p "$G/$MAIN" "$G/$OLD" "$G/compare"; echo $MAIN > "$G/main.sha"; echo ahead > "$G/compare/$OLD"
cp -a "$T/std-eq/skills" "$G/$MAIN/"; cp -a "$T/std-new/skills" "$G/$OLD/"
ph(){ HOME=$PH GHFIX=$G PSTACK_SYNC=$HERE/pstack-sync /bin/bash "$HERE/promote-next.sh" "$@" > "$T/p.out" 2>&1; echo $?; }
PH0=$( (treehash "$PH"; ls -lAR "$PH") | tee "$T/ph0" | shasum)
rc=$(ph --dry-run); [ "$rc" = 0 ] && grep -q 'no-op (nothing to promote)' "$T/p.out"; ok $? "(p) main equals cache: dry-run no-op (rc=$rc)"
rc=$(ph --dry-run $MAIN); [ "$rc" = 0 ] && grep -q 'no-op' "$T/p.out"; ok $? "(p) explicit main SHA: dry-run no-op"
rc=$(ph --dry-run 5555555555555555555555555555555555555555); [ "$rc" = 1 ] && grep -q 'is not on alexshultz/agent-standards main' "$T/p.out"; ok $? "(p) SHA not on main refused (rc=$rc)"
rc=$(ph --dry-run $OLD); [ "$rc" = 1 ] && grep -q 'differs from main' "$T/p.out"; ok $? "(p) ancestor whose blocks differ from main refused (rc=$rc)"
cp -a "$T/std-new/skills" "$G/$MAIN/"
rc=$(ph --dry-run); [ "$rc" = 0 ] && grep -q 'would back up and replace' "$T/p.out" && grep -q '^+New wording from a merged PR.' "$T/p.out"; ok $? "(p) main changed: dry-run reports the diff and the would-do"
rc=$(ph --test $OLD); [ "$rc" = 0 ] && grep -q 'would back up' "$T/p.out"; ok $? "(p) --test alias; ancestor equal to main accepted"
cp "$MAL/no-end" "$G/$MAIN/skills/poteto-mode/worker.md"
rc=$(ph --dry-run); [ "$rc" = 1 ] && grep -q 'malformed FLEET-GATES block' "$T/p.out"; ok $? "(p) malformed block at SHA refused (rc=$rc)"
rc=$(ph --bogus); [ "$rc" = 2 ]; ok $? "(p) bad option -> usage rc=2"
[ "$PH0" = "$( (treehash "$PH"; ls -lAR "$PH") | tee "$T/ph1" | shasum)" ] || diff "$T/ph0" "$T/ph1"; ok $? "(p) dry-runs wrote nothing under temp HOME"

# ---------------------------------------------------------------------------
# Content validation, fetch-fail counter, HOME default.
FX=$HERE/fixtures
GATE_TITLE='pstack-sync FLEET-GATES re-apply failed'
# dropgate SRC PHRASE DEST: SRC with every occurrence of PHRASE replaced.
dropgate(){ python3 -c 'import sys; t=open(sys.argv[1]).read(); open(sys.argv[3],"w").write(t.replace(sys.argv[2],"[gone]"))' "$1" "$2" "$3"; }
# addline SRC LINE DEST: SRC with LINE inserted just before the end marker.
addline(){ awk -v l="$2" '/<!-- END LOCAL PATCH: FLEET-GATES -->/{print l; print ""} {print}' "$1" > "$3"; }

echo "== (v) fg_validate_block: current main and PR #3 wording pass"
V=$T/v; mkdir -p "$V"
for w in main pr3; do for f in SKILL worker; do
  fg_validate_block "$FX/$w/$f.block"; ok $? "(v) fixtures/$w/$f.block passes"
done; done
for f in SKILL worker; do fg_validate_block "$PATCH/$f.block"; ok $? "(v) live cache $f.block passes"; done
tr ' ' '\n' < "$FX/pr3/SKILL.block" > "$V/rewrapped"; fg_validate_block "$V/rewrapped"; ok $? "(v) rewrapped (one word per line) still passes"

echo "== (v) empty blocks fail"
printf '%s\n%s\n' "$S0" "$E0" > "$V/markers-only"
printf '%s\n   \n\t\n\n%s\n' "$S0" "$E0" > "$V/whitespace-only"
: > "$V/zero-bytes"
for e in markers-only whitespace-only zero-bytes; do
  fg_validate_block "$V/$e" 2>"$V/err"; rc=$?
  [ $rc = 1 ] && grep -q "missing required gate content" "$V/err" && grep -q "'Chief of Staff'" "$V/err"; ok $? "(v) $e block fails (rc=$rc)"
done
cp "$V/markers-only" "$V/x.md"; fg_extract_block "$V/x.md" "$V/x.block" 2>/dev/null; rc=$?
[ $rc != 0 ] && [ ! -e "$V/x.block" ]; ok $? "(v) fg_extract_block on markers-only: rc=$rc, no DEST left"

echo "== (v) a block missing one gate fails, naming it"
for i in "${!FG_REQUIRED[@]}"; do
  g=${FG_REQUIRED[$i]}
  for w in main pr3; do
    dropgate "$FX/$w/SKILL.block" "$g" "$V/drop-$w-$i"
    fg_validate_block "$V/drop-$w-$i" 2>"$V/err"; rc=$?
    [ $rc = 1 ] && grep -q -F "'$g'" "$V/err" && [ "$(grep -o -F "', '" "$V/err" | wc -l | tr -d ' ')" = 0 ]; ok $? "(v) $w without '$g' fails (only that phrase named)"
  done
done

echo "== (v) TrueNAS: never-delete required only when TrueNAS is mentioned"
addline "$FX/pr3/SKILL.block" "TrueNAS shares hold the library." "$V/tn-bad"
addline "$FX/pr3/SKILL.block" "Nothing on TrueNAS is ever deleted." "$V/tn-ok1"
addline "$FX/pr3/SKILL.block" "Files on TrueNAS are never deleted." "$V/tn-ok2"
fg_validate_block "$V/tn-bad" 2>"$V/err"; [ $? = 1 ] && grep -q 'TrueNAS never-delete' "$V/err"; ok $? "(v) TrueNAS without never-delete fails"
fg_validate_block "$V/tn-ok1"; ok $? "(v) 'Nothing on TrueNAS is ever deleted' passes"
fg_validate_block "$V/tn-ok2"; ok $? "(v) TrueNAS + 'never deleted' passes"
! grep -q TrueNAS "$FX/main/SKILL.block" "$FX/pr3/SKILL.block" "$FX/main/worker.block" "$FX/pr3/worker.block"; ok $? "(v) current blocks do not mention TrueNAS (pass without it)"

echo "== (q) fetched block well-marked but content-invalid: old tree, old cache, Fleet alert, counter untouched"
dropgate "$FX/pr3/worker.block" "Never message Alex" "$V/w-nomsg"
dropgate "$FX/pr3/SKILL.block" "ANTHROPIC_API_KEY" "$V/s-nokey"
for c in "empty-SKILL:$V/markers-only:$FX/pr3/worker.block" "empty-worker:$FX/pr3/SKILL.block:$V/whitespace-only" \
         "nomsg-worker:$FX/pr3/SKILL.block:$V/w-nomsg" "nokey-SKILL:$V/s-nokey:$FX/pr3/worker.block" \
         "truenas-SKILL:$V/tn-bad:$FX/pr3/worker.block"; do
  IFS=: read -r name sb wb <<<"$c"
  D=$T/q-$name; std "$D" "$sb" "$wb"; mkdir -p "$D/stage"
  P=$D/patch; mkcache "$P"; L=$D/live; mklive "$L"; fg_stage_and_swap "$L" "$P" "$D/stage" T0 >/dev/null; rm -rf "$L.bak-T0"
  HL=$(treehash "$L"); H0=$(cachehash "$P"); : > "$T/h/alerts.log"; echo 2 > "$FG_FAIL_STATE"
  rc=$(FG_STANDARDS_DIR=$D mainflow "$P" "$L" "$D/stage")
  [ "$rc" = 1 ] && [ "$(treehash "$L")" = "$HL" ] && [ "$(cachehash "$P")" = "$H0" ] && [ "$(nbak "$P")" = 0 ] \
    && [ ! -e "$L.bak-T9-pre-pstack-x-fleet-gates" ] && [ -z "$(ls -A "$D/stage")" ]; ok $? "(q) $name: rc=$rc, tree + cache unchanged, no .bak, no staging"
  grep -q -F -- "$ALERT_PREFIX" "$T/h/alerts.log" && grep -q 'missing required gate content' "$T/h/alerts.log" \
    && grep -q -F 'Alert Chief of Staff (priority true).|' "$T/h/alerts.log"; ok $? "(q) $name: Fleet act-now fail_gates alert names the missing content"
  [ "$(cat "$FG_FAIL_STATE")" = 2 ]; ok $? "(q) $name: fetch-fail counter not incremented"
done

echo "== (q) PR #3 wording fetched: refreshed and applied"
D=$T/q-pr3; std "$D" "$FX/pr3/SKILL.block" "$FX/pr3/worker.block"; mkdir -p "$D/stage"
P=$D/patch; mkcache "$P"; L=$D/live; mklive "$L"; : > "$T/h/alerts.log"
rc=$(FG_STANDARDS_DIR=$D mainflow "$P" "$L" "$D/stage")
[ "$rc" = 0 ] && cmp -s "$P/SKILL.block" "$FX/pr3/SKILL.block" && cmp -s "$P/worker.block" "$FX/pr3/worker.block" && [ ! -s "$T/h/alerts.log" ]; ok $? "(q) pr3: rc=$rc, cache == PR #3 blocks, no alert"
{ cat "$FX/pr3/worker.block"; cat "$T/fix/worker.md"; } | cmp -s - "$L/poteto-mode/worker.md"; ok $? "(q) pr3: installed worker.md carries the PR #3 block"

echo "== (q) cache content-invalid and fetch fails: tree unchanged, Fleet alert"
P=$T/q-cache/patch; mkcache "$P"; dropgate "$PATCH/SKILL.block" "rm -rf" "$P/SKILL.block"
L=$T/q-cache/live; mklive "$L"; mkdir -p "$T/q-cache/stage"; HL=$(treehash "$L"); : > "$T/h/alerts.log"; echo 0 > "$FG_FAIL_STATE"
rc=$(FG_FETCH_FAIL=1 mainflow "$P" "$L" "$T/q-cache/stage")
[ "$rc" = 1 ] && [ "$(treehash "$L")" = "$HL" ] && [ -z "$(ls -A "$T/q-cache/stage")" ] && grep -q -F -- "$ALERT_PREFIX" "$T/h/alerts.log" \
  && grep -q -F "canonical" "$T/h/alerts.log" && grep -q -F "'rm -rf'" "$T/h/alerts.log"; ok $? "(q) invalid cache: rc=$rc, tree unchanged, alert names 'rm -rf'"

echo "== (n) 3 consecutive fetch-fail WARNs -> Fleet act-now; success resets"
N_TITLE='--from|Fleet|--severity|act-now|--title|pstack-sync FLEET-GATES fetch failed 3 times|'
P=$T/n/patch; mkcache "$P"; rm -f "$FG_FAIL_STATE"; : > "$T/h/alerts.log"
nfetch(){ ( HOME=$T/h LOG=$T/n.log; fg_refresh_cache "$P" 2>/dev/null; echo "$?:$FG_CACHE" ) ; }
nalerts(){ wc -l < "$T/h/alerts.log" | tr -d ' '; }
for i in 1 2; do
  r=$(FG_FETCH_FAIL=1 nfetch)
  [ "$r" = 0:fallback ] && [ "$(cat "$FG_FAIL_STATE")" = $i ] && [ "$(nalerts)" = 0 ]; ok $? "(n) fail $i: WARN only, counter=$(cat "$FG_FAIL_STATE"), alerts=$(nalerts)"
done
[ "$(grep -c 'WARN: fleet-gates fetch' "$T/n.log")" = 2 ]; ok $? "(n) two WARN lines logged"
r=$(FG_FETCH_FAIL=1 nfetch)
[ "$r" = 0:fallback ] && [ "$(cat "$FG_FAIL_STATE")" = 3 ] && [ "$(nalerts)" = 1 ] && grep -q -F -- "$N_TITLE" "$T/h/alerts.log" \
  && grep -q 'Chief of Staff' "$T/h/alerts.log"; ok $? "(n) fail 3: one Fleet act-now alert, title + CoS"
[ "$(cat "$FG_FAIL_STATE")" = 3 ] && [ "$(wc -l < "$FG_FAIL_STATE" | tr -d ' ')" = 1 ] && ! grep -q -i -E 'token|gh[pousr]_' "$FG_FAIL_STATE"; ok $? "(n) state file is one integer, nothing else"
r=$(FG_STANDARDS_DIR=$T/std-eq nfetch)
[ "$r" = 0:equal ] && [ "$(cat "$FG_FAIL_STATE")" = 0 ]; ok $? "(n) successful fetch (equal) resets counter to 0"
r=$(FG_FETCH_FAIL=1 nfetch)
[ "$(cat "$FG_FAIL_STATE")" = 1 ] && [ "$(nalerts)" = 1 ]; ok $? "(n) fail after reset: counter=1, no new alert"
FG_FETCH_FAIL=1 nfetch >/dev/null
r=$(FG_STANDARDS_DIR=$T/std-new nfetch)
[ "$r" = 0:refreshed ] && [ "$(cat "$FG_FAIL_STATE")" = 0 ]; ok $? "(n) successful fetch (refreshed) resets counter to 0"
for i in 1 2 3 4 5; do FG_FETCH_FAIL=1 nfetch >/dev/null; done
[ "$(cat "$FG_FAIL_STATE")" = 5 ] && [ "$(nalerts)" = 2 ]; ok $? "(n) fails 1-5: one more alert at 3, none at 4/5"
FG_FETCH_FAIL=1 nfetch >/dev/null
[ "$(nalerts)" = 3 ] && tail -1 "$T/h/alerts.log" | grep -q 'fetch failed 6 times'; ok $? "(n) fail 6: re-alert (every 3rd)"
echo junk > "$FG_FAIL_STATE"; FG_FETCH_FAIL=1 nfetch >/dev/null
[ "$(cat "$FG_FAIL_STATE")" = 1 ]; ok $? "(n) unreadable counter treated as 0"
echo 2 > "$FG_FAIL_STATE"; GHFIX=$T/ghfix-fail nfetch >/dev/null
[ "$(cat "$FG_FAIL_STATE")" = 3 ] && [ "$(nalerts)" = 4 ]; ok $? "(n) real gh 502 path counts too (3rd -> alert)"

echo "== (home) HOME unset or empty: exported before any gh call"
for how in unset empty; do
  if [ $how = unset ]; then r=$(env -u HOME PSTACK_SYNC_LIB=1 /bin/bash -c '. "$1"; echo "$HOME"' _ "$HERE/pstack-sync")
  else r=$(HOME= PSTACK_SYNC_LIB=1 /bin/bash -c '. "$1"; echo "$HOME"' _ "$HERE/pstack-sync"); fi
  [ "$r" = /Users/alex ]; ok $? "(home) HOME $how -> $r"
done
r=$(HOME=$T/h PSTACK_SYNC_LIB=1 /bin/bash -c '. "$1"; echo "$HOME"' _ "$HERE/pstack-sync"); [ "$r" = "$T/h" ]; ok $? "(home) set HOME is kept"
P=$T/home/patch; mkcache "$P"; : > "$T/home.gh"
env -u HOME GHFIX=$T/ghfix GHHOME=$T/home.gh LOG=$T/home.log PSTACK_SYNC_LIB=1 /bin/bash -c '. "$1"; fg_refresh_cache "$2"; echo "$FG_CACHE"' _ "$HERE/pstack-sync" "$P" > "$T/home.out" 2>&1
[ "$(cat "$T/home.out")" = refreshed ] && [ "$(sort -u "$T/home.gh")" = HOME=/Users/alex ] && [ "$(wc -l < "$T/home.gh" | tr -d ' ')" = 3 ]; ok $? "(home) fetch with HOME unset: all 3 gh calls saw HOME=/Users/alex"
hl=$(grep -n 'export HOME=/Users/alex' "$HERE/pstack-sync" | cut -d: -f1); gl=$(grep -n -E '(^|[^_])gh api' "$HERE/pstack-sync" | head -1 | cut -d: -f1)
[ -n "$hl" ] && [ -n "$gl" ] && [ "$hl" -lt "$gl" ] && [ "$hl" -lt "$(grep -n 'PSTACK_SYNC_LIB:-' "$HERE/pstack-sync" | cut -d: -f1)" ]; ok $? "(home) HOME default (line $hl) precedes first gh call (line $gl) and the lib return"

echo "== (p2) promote-next.sh rejects a SHA whose block fails content validation"
cp -a "$T/std-new/skills" "$G/$MAIN/"; cp "$V/w-nomsg" "$T/p2-w"; std "$T/p2std" "$FX/pr3/SKILL.block" "$T/p2-w"; cp -a "$T/p2std/skills" "$G/$MAIN/"
PH1=$( (treehash "$PH"; ls -lAR "$PH") | shasum)
for mode in --dry-run ""; do
  rc=$(ph $mode); [ "$rc" = 1 ] && grep -q 'malformed FLEET-GATES block' "$T/p.out" && grep -q "'Never message Alex'" "$T/p.out"; ok $? "(p2) ${mode:-apply}: content-invalid block refused (rc=$rc)"
done
[ "$PH1" = "$( (treehash "$PH"; ls -lAR "$PH") | shasum)" ]; ok $? "(p2) nothing written under temp HOME (cache, tree)"

echo
echo "passed=$PASS failed=$FAIL"
[ $FAIL = 0 ]
