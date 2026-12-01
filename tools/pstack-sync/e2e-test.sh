#!/bin/bash
# End-to-end run of ./pstack-sync with HOME pointed at a temp dir (no ~/bin/alert there, so no alerts).
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
F=$(mktemp -d /tmp/fg-e2e.XXXXXX); trap 'rm -rf "$F"' EXIT
mkdir -p "$F/.claude" "$F/.cursor/skills" "$F/.cursor/plugins/local/pstack/.cursor-plugin" "$F/pstack-sync"
cp -a ~/pstack-sync/repo "$F/pstack-sync/repo"
git -C "$F/pstack-sync/repo" remote set-url origin "file://$HOME/pstack-sync/repo"  # offline: fetch from the local clone
cp -a ~/pstack-sync/fleet-gates-patch "$F/pstack-sync/"
cp -a ~/.claude/skills "$F/.claude/skills"
cp -a ~/.claude/agents "$F/.claude/agents"
cp ~/.cursor/skills/.pstack-version "$F/.cursor/skills/"
cp ~/.cursor/plugins/local/pstack/.cursor-plugin/plugin.json "$F/.cursor/plugins/local/pstack/.cursor-plugin/"
mkdir -p "$F/bin"; printf '#!/bin/bash\nprintf "%%s|" "$@" >> "$HOME/alerts.log"; echo >> "$HOME/alerts.log"\n' > "$F/bin/alert"; chmod +x "$F/bin/alert"
# agent-standards fixtures (FG_STANDARDS_DIR hook; nothing here talks to GitHub):
#   std-eq  = main whose blocks equal the cache; std-new = main with new wording; std-bad = no end marker in worker.md
mkstd(){ mkdir -p "$F/$1/skills/poteto-mode"; cp ~/.claude/skills/poteto-mode/SKILL.md ~/.claude/skills/poteto-mode/worker.md "$F/$1/skills/poteto-mode/"; }
mkstd std-eq; mkstd std-new; mkstd std-bad
for f in SKILL worker; do
  perl -0pi -e 's/(<!-- END LOCAL PATCH: FLEET-GATES -->)/New wording from a merged PR.\n$1/' "$F/std-new/skills/poteto-mode/$f.md"
done
perl -0pi -e 's/<!-- END LOCAL PATCH: FLEET-GATES -->\n//' "$F/std-bad/skills/poteto-mode/worker.md"
export FG_STANDARDS_DIR=$F/std-eq FG_STANDARDS_SHA=e2e-fixture
run(){ HOME=$F /bin/bash "$HERE/pstack-sync" 2>"$F/stderr"; echo "rc=$?"; tail -n 3 "$F/pstack-sync/sync.log"; sed 's/^/stderr: /' "$F/stderr"; }
treeh(){ (cd "$F/.claude/skills" && find . -type f -exec shasum {} + | sort | shasum); }
cacheh(){ (ls -A "$F/pstack-sync/fleet-gates-patch"; shasum "$F"/pstack-sync/fleet-gates-patch/*.block 2>/dev/null) | shasum; }
c(){ grep -o -F "$1" "$2" | wc -l | tr -d ' '; }
S=$F/.claude/skills/poteto-mode
echo "-- run 1 (version current; no-op path must still patch)"; run
echo "markers SKILL start/end=$(c '<!-- LOCAL PATCH: FLEET-GATES.' $S/SKILL.md)/$(c '<!-- END LOCAL PATCH: FLEET-GATES -->' $S/SKILL.md) worker=$(c '<!-- LOCAL PATCH: FLEET-GATES.' $S/worker.md)/$(c '<!-- END LOCAL PATCH: FLEET-GATES -->' $S/worker.md)"
sed -n '6,8p' $S/SKILL.md; head -1 $S/worker.md
ls -d "$F"/.claude/skills.bak-* 2>/dev/null | sed "s|$F|~|"
echo "-- run 2 (already patched)"; run
echo "-- run 3 (truncated cache, fetch fails -> WARN, fallback, fail closed)"
H0=$(treeh)
head -c 500 "$F/pstack-sync/fleet-gates-patch/worker.block" > "$F/x" && mv "$F/x" "$F/pstack-sync/fleet-gates-patch/worker.block"
FG_FETCH_FAIL=1 run
[ "$H0" = "$(treeh)" ] && echo "live tree unchanged after failed run"
ls "$F/pstack-sync" | grep stage || echo "no staging left"
echo "alert argv: $(cat "$F/alerts.log" 2>/dev/null | sed "s|$F|~|g")"
echo "-- run 3b (truncated cache, fetch from main ok -> cache repaired, tree already current)"
run
cmp -s ~/pstack-sync/fleet-gates-patch/worker.block "$F/pstack-sync/fleet-gates-patch/worker.block" && echo "cache worker.block repaired from main"
[ "$H0" = "$(treeh)" ] && echo "live tree unchanged (already current)"
ls "$F/pstack-sync/fleet-gates-patch" | grep '\.bak-' | sed 's/-[0-9]*$/-<time>/'
echo "-- run 3c (main has a malformed block -> old tree, old cache, alert)"
C0=$(cacheh); : > "$F/alerts.log"
FG_STANDARDS_DIR=$F/std-bad run
[ "$H0" = "$(treeh)" ] && [ "$C0" = "$(cacheh)" ] && echo "live tree and cache unchanged"
echo "alert argv: $(sed "s|$F|~|g" "$F/alerts.log")"
echo "-- run 3c2 (main block well-marked but missing 'Never message Alex' -> old tree, old cache, alert)"
mkstd std-gate; perl -0pi -e 's/Never message Alex directly\. //' "$F/std-gate/skills/poteto-mode/worker.md"
C0=$(cacheh); : > "$F/alerts.log"
FG_STANDARDS_DIR=$F/std-gate run
[ "$H0" = "$(treeh)" ] && [ "$C0" = "$(cacheh)" ] && echo "live tree and cache unchanged"
echo "alert argv: $(sed "s|$F|~|g" "$F/alerts.log")"
echo "-- run 3d (main has new wording -> cache refreshed, new bytes applied)"
FG_STANDARDS_DIR=$F/std-new run
echo "installed lines with new wording: SKILL=$(c 'New wording from a merged PR.' $S/SKILL.md) worker=$(c 'New wording from a merged PR.' $S/worker.md)"
echo "-- run 3e (same again -> equal, no swap)"
C0=$(cacheh); H1=$(treeh)
FG_STANDARDS_DIR=$F/std-new run
[ "$C0" = "$(cacheh)" ] && [ "$H1" = "$(treeh)" ] && echo "cache and tree untouched"
echo "-- run 4 (main back to current wording, claude version stale -> version-sync path)"
cp "$F/.claude/skills/.pstack-version" "$F/ver.real"; echo "pstack 0.0.1 synced" > "$F/.claude/skills/.pstack-version"
run
cmp -s "$F/ver.real" "$F/.claude/skills/.pstack-version" || echo "version line: $(cat "$F/.claude/skills/.pstack-version")"
echo "markers worker=$(c '<!-- LOCAL PATCH: FLEET-GATES.' $S/worker.md)/$(c '<!-- END LOCAL PATCH: FLEET-GATES -->' $S/worker.md) SKILL=$(c '<!-- LOCAL PATCH: FLEET-GATES.' $S/SKILL.md)/$(c '<!-- END LOCAL PATCH: FLEET-GATES -->' $S/SKILL.md)"
ls -d "$F"/.claude/*.bak-* | sed "s|$F|~|"
echo "alerts total: $(wc -l < "$F/alerts.log" | tr -d ' ')"
echo "-- run 5 (promote-next.sh: --dry-run then apply, main = new wording)"
C0=$(cacheh); H1=$(treeh)
HOME=$F FG_STANDARDS_DIR=$F/std-new PSTACK_SYNC=$HERE/pstack-sync /bin/bash "$HERE/promote-next.sh" --dry-run 2>&1 | grep '^dry-run' | sed "s|$F|~|g"
[ "$C0" = "$(cacheh)" ] && [ "$H1" = "$(treeh)" ] && echo "dry-run wrote nothing"
HOME=$F FG_STANDARDS_DIR=$F/std-new PSTACK_SYNC=$HERE/pstack-sync /bin/bash "$HERE/promote-next.sh" 2>&1 | sed "s|$F|~|g"; echo "promote rc=${PIPESTATUS[0]}"
tail -n 2 "$F/pstack-sync/sync.log"
echo "installed lines with new wording: SKILL=$(c 'New wording from a merged PR.' $S/SKILL.md) worker=$(c 'New wording from a merged PR.' $S/worker.md)"
echo "-- run 6 (fetch fails 3 runs in a row -> WARN each run, Fleet act-now on the 3rd; then success resets)"
: > "$F/alerts.log"
for i in 1 2 3; do FG_FETCH_FAIL=1 run | head -1; echo "counter=$(cat "$F/pstack-sync/fleet-gates-fetch-fail.state") alerts=$(wc -l < "$F/alerts.log" | tr -d ' ')"; done
echo "alert argv: $(sed "s|$F|~|g" "$F/alerts.log")"
FG_STANDARDS_DIR=$F/std-new run | head -1; echo "after success counter=$(cat "$F/pstack-sync/fleet-gates-fetch-fail.state")"
