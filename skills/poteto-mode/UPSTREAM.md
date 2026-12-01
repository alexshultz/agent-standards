# Upstream

Pinned vendor of official poteto-mode (poteto / Lauren Tan, pstack, MIT).

| | |
|---|---|
| Official source | https://github.com/cursor/plugins |
| Vendored from | `harness/pstack/claude-code/skills/poteto-mode/` |
| Cursor plugin twin | `pstack/skills/poteto-mode/` (playbooks, scripts, references, and `worker.md` are identical at this pin; only `SKILL.md` differs) |
| Repo pin | `43fc4fd50d73f4f32cca95cf8563a4c7b24b80c9` (cursor/plugins `main` as of 2026-12-01; also current Studio `pstack-sync` HEAD) |
| Pin date (commit) | 2026-12-01 |
| pstack version | 0.15.50 (`pstack/plugin.json` and `harness/pstack/claude-code/plugin.json`) |
| Last commit that edited poteto-mode files | `dd24b6707267cd89c6621c4efc6fa91a1d0666ec` (2026-11-19, v0.15.45). Later version bumps through 0.15.50 did not change this skill tree. |
| License | MIT, (c) 2026 Lauren Tan (`LICENSE`, copied verbatim from `pstack/LICENSE`) |

## Why this tree, not `pstack/skills/poteto-mode`

The fleet runs coding work with `claude -p` on Studio. Daily `~/bin/pstack-sync` installs `harness/pstack/claude-code/skills/` into `~/.claude/skills`. The only SKILL.md difference at this pin is that the harness copy adds one paragraph telling Claude Code to read the Claude Code adapter (`../../docs/harness/claude-code.md` in the upstream repo). That adapter is not vendored here; it lives in the installed pstack plugin. The Cursor plugin copy of SKILL.md is otherwise the same.

Do not vendor from koolamusic/claudefiles. That tree is a 2026-10-12 port of pstack `1dcc2bacde73ddd284803b7af28164d0436198fc` (v0.15.21), not poteto's live pstack.

## What is and is not vendored

- **In this folder:** the complete official poteto-mode directory (SKILL.md, playbooks/, scripts/, references/, worker.md) plus `LICENSE` and this file. Vendored files are copied verbatim; fleet overrides live in the repo-root `AGENTS.md` FLEET-GATES section, not as patches to this tree.
- **Not vendored:** sibling skills poteto-mode links to (`how`, `why`, `architect`, `unslop`, `no-comments`, `figure-it-out`, `principle-*`, `technical-writing`, `show-me-your-work`, `benchmark-checklist`, `swarm`, `arena`, `interrogate`, and the rest). They resolve through the installed pstack plugin: Studio `~/.claude/skills` via `pstack-sync`, and each bot's skill library. `cursor-team-kit` helpers (`deslop`, `control-ui`, `control-cli`) likewise resolve from the installed plugin or bot library, not from this folder.
- Official 0.15.50 no longer ships `scripts/orch/` or `check-plan.mjs` (removed upstream when Orchestrate became agentic). Do not restore them from older forks.

## Relation to fleet skill `pstack-fleet`

`pstack-fleet` is the fleet operating skill (engine order, model map, and the merge/deploy/delete and comms overrides). This folder is the pinned craft skill those briefs tell agents to load. They work together; neither replaces the other. If they disagree, FLEET-GATES in `AGENTS.md` and `pstack-fleet` win.

## Re-sync

1. Fetch cursor/plugins at the new pin: `git clone --filter=blob:none --sparse https://github.com/cursor/plugins.git /tmp/cursor-plugins && git -C /tmp/cursor-plugins sparse-checkout set harness/pstack/claude-code/skills/poteto-mode pstack/skills/poteto-mode pstack/LICENSE pstack/plugin.json harness/pstack/claude-code/plugin.json && git -C /tmp/cursor-plugins fetch --depth 1 origin <sha> && git -C /tmp/cursor-plugins checkout <sha>`.
2. Confirm `pstack/plugin.json` and `harness/pstack/claude-code/plugin.json` report the same version.
3. Replace `skills/poteto-mode/` contents with `harness/pstack/claude-code/skills/poteto-mode/` (copy the skill files only; keep this `UPSTREAM.md`).
4. Copy `pstack/LICENSE` over `skills/poteto-mode/LICENSE`.
5. Diff `SKILL.md` against `pstack/skills/poteto-mode/SKILL.md` and record any new delta. Do not patch playbooks to soften merge or delete steps; FLEET-GATES remain the override.
6. Update the pin, date, version, and "last commit that edited poteto-mode files" rows above. Leave `AGENTS.md` FLEET-GATES in place unless the gates themselves changed.
