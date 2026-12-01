# Upstream

Pinned vendor of official poteto-mode (poteto / Lauren Tan, pstack, MIT).

| | |
|---|---|
| Official source | https://github.com/cursor/plugins |
| Vendored from | `harness/pstack/claude-code/skills/poteto-mode/` |
| Cursor plugin twin | `pstack/skills/poteto-mode/` (at the official pin, playbooks, scripts, references, and `worker.md` match the harness tree; only official `SKILL.md` differs, by the Claude Code adapter paragraph). In this vendor, both `SKILL.md` and `worker.md` also carry the local FLEET-GATES patch. |
| Repo pin | `43fc4fd50d73f4f32cca95cf8563a4c7b24b80c9` (cursor/plugins `main` as of 2026-12-01) |
| Pin date (commit) | 2026-12-01 |
| pstack version | 0.15.50 (`pstack/plugin.json` and `harness/pstack/claude-code/plugin.json`) |
| Last commit that edited poteto-mode files | `dd24b6707267cd89c6621c4efc6fa91a1d0666ec` (2026-11-19, v0.15.45). Later version bumps through 0.15.50 did not change this skill tree. |
| License | MIT, (c) 2026 Lauren Tan (`LICENSE`, copied verbatim from `pstack/LICENSE`) |

## Studio pstack-sync (verified 2026-12-01, read-only)

The installed skill directory `~/.claude/skills/poteto-mode/` does not record a git SHA. What it records is `~/.claude/skills/.pstack-version`:

```
pstack 0.15.50 synced 2026-12-01 from github cursor/plugins harness
```

That file was written at 2026-12-01 05:15 CST when `pstack-sync` installed 0.15.50. On that morning check, the installed `SKILL.md` matched `~/pstack-sync/repo/harness/pstack/claude-code/skills/poteto-mode/SKILL.md` byte-for-byte (and differed from the Cursor plugin copy), `~/pstack-sync/repo` HEAD was `43fc4fd50d73f4f32cca95cf8563a4c7b24b80c9`, and the installed `SKILL.md` mtime was 2026-11-23 because `pstack-sync` uses `cp -a` and these files did not change after v0.15.45. That pin matched the sync repo and the installed tree on that morning, but the installed skill itself only claims version 0.15.50, not a SHA.

As of 2026-12-01 2:34 PM CT, the live Studio Claude Code `~/.claude/skills/poteto-mode/SKILL.md` is 13,016 B, mtime 2026-12-01 2:34 PM CT, and is patched. Studio's pstack-sync re-applies this patch fail-closed after every sync into `~/.claude/skills` on Studio (it verifies, keeps the previous tree, and alerts on failure). Studio's `~/.cursor/skills/poteto-mode` and any other Mac are not patched; agents there rely on pstack-fleet.

## Why this tree, not `pstack/skills/poteto-mode`

The fleet runs coding work with `claude -p` on Studio. Daily `~/bin/pstack-sync` installs `harness/pstack/claude-code/skills/` into `~/.claude/skills`. The only official SKILL.md difference at this pin is that the harness copy adds one paragraph telling Claude Code to read the Claude Code adapter (`../../docs/harness/claude-code.md` from this file). The Cursor plugin copy of SKILL.md is otherwise the same.

That relative path would dangle in this repo (`skills/poteto-mode/../../docs/harness/claude-code.md`). The adapter is small (68 lines, 6020 bytes) and is in the same pin at `harness/pstack/claude-code/docs/harness/claude-code.md`, so it is vendored here as `docs/harness/claude-code.md` to make the existing link resolve. Do not rewrite the link in SKILL.md; refresh the doc from the same upstream path on re-sync.

Do not vendor from koolamusic/claudefiles. That tree is a 2026-10-12 port of pstack `1dcc2bacde73ddd284803b7af28164d0436198fc` (v0.15.21), not poteto's live pstack.

## Local patches (re-apply on every re-sync)

Vendored playbooks, scripts, references, and `LICENSE` stay verbatim. `SKILL.md` and `worker.md` each have the same local patch:

- **FLEET-GATES block**, marked with `LOCAL PATCH: FLEET-GATES` / `END LOCAL PATCH: FLEET-GATES`. In `skills/poteto-mode/SKILL.md` it sits immediately after the YAML frontmatter. In `skills/poteto-mode/worker.md` it sits at the very top (that file has no frontmatter). The patch states that "just do it" does not cover a PR merge (including `gh pr merge --auto`), deploy, delete, `git worktree remove --force`, `rm -rf`, `simctl delete`, force-push to shared branches, or `git push --force-with-lease`, without Alex's explicit go; that external messages must stay within the bot's COMMS rule, with ticket and issue updates treated as external messages; that `bun install` and other network installs need that same go; that PRs open as drafts unless the brief says otherwise; and that models follow `claude-code-first` at max effort, with judgment calls on `grok -p`, sonnet/fable role defaults ignored, `ANTHROPIC_API_KEY` never set, and `pstack:poteto-agent` / `CLAUDE_PLUGIN_ROOT` not required. Alex's go is via Chief of Staff unless he already recorded it; never message Alex; questions and status go to Chief of Staff, and job results go to the owning bot's inbox. The block also points at this repo's `AGENTS.md` FLEET-GATES section for the full list. Studio's pstack-sync re-applies this patch fail-closed after every sync into `~/.claude/skills` on Studio (it verifies, keeps the previous tree, and alerts on failure). Studio's `~/.cursor/skills/poteto-mode` and any other Mac are not patched; agents there rely on pstack-fleet. After copying upstream files, re-insert this block in both places. Do not patch the playbooks.

## Scripts that are not read-only

- `scripts/bootstrap.ts`: `ensureDependenciesInstalled()` runs `bun install --frozen-lockfile` in `scripts/` when the install key is stale. That is a network install and it writes `scripts/node_modules/`.
- `scripts/worktree-audit.sh`: does not delete worktrees, but it is not read-only against the network or remotes. It runs `git fetch origin` (around line 45) to refresh the base ref, and `gh pr list --author "@me" --state all --limit 1000` (around line 66) to classify PR state.
- Also note (not a delete, but not local-only): `scripts/watch-pr/` talks to GitHub via `gh` to watch pull-request status. It does not merge.

## What is and is not vendored

- **In this folder:** the complete official poteto-mode directory (SKILL.md and worker.md with the local patch above, playbooks/, scripts/, references/) plus `LICENSE` and this file.
- **Alongside, so the adapter link resolves:** `docs/harness/claude-code.md`, copied from `harness/pstack/claude-code/docs/harness/claude-code.md` at the same pin.
- **Not vendored:** sibling skills poteto-mode links to (`how`, `why`, `architect`, `unslop`, `no-comments`, `figure-it-out`, `principle-*`, `technical-writing`, `show-me-your-work`, `benchmark-checklist`, `swarm`, `arena`, `interrogate`, and the rest). They resolve through the installed pstack plugin: Studio `~/.claude/skills` via `pstack-sync`, and each bot's skill library. `cursor-team-kit` helpers (`deslop`, `control-ui`, `control-cli`) likewise resolve from the installed plugin or bot library, not from this folder.
- Official 0.15.50 no longer ships `scripts/orch/` or `check-plan.mjs` (removed upstream when Orchestrate became agentic). Do not restore them from older forks.

## Relation to fleet skill `pstack-fleet`

`pstack-fleet` is the fleet operating skill (engine order, model map, and core FLEET-GATES). This folder is the pinned craft skill those briefs tell agents to load. They work together; neither replaces the other. If they disagree, FLEET-GATES in `AGENTS.md`, the local SKILL.md and worker.md patches, and `pstack-fleet` win. Studio's pstack-sync re-applies this patch fail-closed after every sync into `~/.claude/skills` on Studio (it verifies, keeps the previous tree, and alerts on failure). Studio's `~/.cursor/skills/poteto-mode` and any other Mac are not patched; agents there rely on pstack-fleet.

## Re-sync

1. Fetch cursor/plugins at the new pin: `git clone --filter=blob:none --sparse https://github.com/cursor/plugins.git /tmp/cursor-plugins && git -C /tmp/cursor-plugins sparse-checkout set harness/pstack pstack && git -C /tmp/cursor-plugins fetch --depth 1 origin <sha> && git -C /tmp/cursor-plugins checkout <sha>`.
2. Confirm `pstack/plugin.json` and `harness/pstack/claude-code/plugin.json` report the same version.
3. Replace `skills/poteto-mode/` skill files with `harness/pstack/claude-code/skills/poteto-mode/` (keep this `UPSTREAM.md` and `LICENSE` handling in the next step).
4. Copy `pstack/LICENSE` over `skills/poteto-mode/LICENSE`.
5. Re-apply the FLEET-GATES local patch to `skills/poteto-mode/SKILL.md` immediately after the frontmatter, and to `skills/poteto-mode/worker.md` at the very top (see "Local patches" above). Do not patch playbooks.
6. Refresh `docs/harness/claude-code.md` from `harness/pstack/claude-code/docs/harness/claude-code.md`.
7. Diff `SKILL.md` against `pstack/skills/poteto-mode/SKILL.md` and record any new official delta besides the harness adapter paragraph and the local patch.
8. Update the pin, date, version, and "last commit that edited poteto-mode files" rows above. Leave `AGENTS.md` FLEET-GATES in place unless the gates themselves changed.
