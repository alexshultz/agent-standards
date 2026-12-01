# Agent Standards — Canonical Practices for AI Coding Agents

**Purpose:** One source of truth for how agents write, document, and maintain code across every project. Project repos hold project-specific truth (design docs, display specs, device references). This repo holds the meta-rules that never change per project.

**How to use:** On session start in any repo, read this file first. If a project AGENTS.md conflicts with this file on a general practice, this file wins. If it conflicts on project-specific behavior, the project file wins and should note the conflict. A repository may opt out of the poteto-mode mandate only with Alex's explicit go, recorded in that repo's AGENTS.md with date and source using the fixed phrase below; that recorded opt-out is project-specific and wins for the mandate only. FLEET-GATES remain general practice and still win.

**poteto-mode (scoped).** Before code work in an alexshultz repository that fleet bots work in, load and follow [`skills/poteto-mode/SKILL.md`](skills/poteto-mode/SKILL.md) (the FLEET-GATES patch at the top of that vendored file and of `worker.md`, and the section below, all win over poteto-mode). Skip only typo/docs-only edits, defined narrowly below. A repository may opt out of this poteto-mode mandate only with Alex's explicit go, recorded in that repo's AGENTS.md with date and source, using this exact phrase (fill in the date and citation only):

`POTETO-MODE MANDATE OPT-OUT: Alex gave explicit go for this repository on YYYY-MM-DD (source: <citation>).`

The citation must be Alex's own words in his own chat, not an agent relay.

**Typo/docs-only** means only a spelling, punctuation, or typographic wording fix in prose documentation that does not change meaning, instructions, behavior, or code. That skip does not apply to any edit of an `AGENTS.md`, any file under `skills/`, or any policy or instruction file (including this file, `UPSTREAM.md`, `CLAUDE.md`, and equivalent agent-instruction files).

This copy is a pinned vendor of official poteto-mode from [cursor/plugins](https://github.com/cursor/plugins) (see [`skills/poteto-mode/UPSTREAM.md`](skills/poteto-mode/UPSTREAM.md)). The fleet skill `pstack-fleet` is the operating layer. They do not replace each other: poteto-mode is the craft skill; FLEET-GATES in this file is the full override list for this vendor. Studio's pstack-sync re-applies this patch fail-closed after every sync into `~/.claude/skills` on Studio (it verifies, keeps the previous tree, and alerts on failure). Studio's `~/.cursor/skills/poteto-mode` and any other Mac are not patched; agents there rely on pstack-fleet, which carries the core FLEET-GATES and also has the TrueNAS-never-delete and encoding rules plus the destructive-op list. Sibling skills poteto-mode links to (`how`, `why`, `architect`, `unslop`, `no-comments`, `figure-it-out`, `principle-*`, and the rest) are not vendored here; they resolve through the installed pstack plugin (Studio `~/.claude/skills` via daily `pstack-sync`, and each bot's skill library).

In-repo links below are relative (not `blob/main`). Absolute GitHub URLs pinned to this PR's head commit are in the pull request description; at merge time, retarget them to the merge commit SHA or a tag.

---

## FLEET-GATES (win over poteto-mode)

These beat poteto-mode, including the Autonomy "just do it" trigger (external actions without asking), `playbooks/shipping.md` (`gh pr merge` / `--squash` / `--auto`), and `playbooks/worktree-cleanup.md` (`git worktree remove --force`, `rm -rf`, `simctl delete`). The full list lives here. Skill `claude-code-first` is the model path. A marked FLEET-GATES patch is at the top of this repo's vendored `skills/poteto-mode/SKILL.md` and `worker.md`; that patch points here for the full list. Studio's pstack-sync re-applies this patch fail-closed after every sync into `~/.claude/skills` on Studio (it verifies, keeps the previous tree, and alerts on failure). Studio's `~/.cursor/skills/poteto-mode` and any other Mac are not patched; agents there rely on pstack-fleet, which carries the core FLEET-GATES and also has the TrueNAS-never-delete and encoding rules plus the destructive-op list.

1. **No merge, deploy, or delete without Alex's explicit go** (via Chief of Staff unless Alex already recorded it). That includes `gh pr merge` with any flags (including `--auto` and `--squash`), deploys, `git worktree remove --force`, `rm -rf`, `xcrun simctl delete`, force-push to shared branches, `git push --force-with-lease`, `bun install` or other network installs, and any other force-remove or destructive delete. Open PRs as drafts unless the brief says otherwise. pstack's "just do it" does not cover those actions and covers reversible work only.
2. **Comms.** No external messages beyond the bot's COMMS rule. Treat ticket and issue updates as external messages. Never message Alex directly. Questions and status go to Chief of Staff; job results go to the owning bot's inbox.
3. **Models.** Follow skill `claude-code-first`. Coding and code review run as `claude -p` on Studio, Opus, max effort, Max login (`CLAUDE_CODE_OAUTH_TOKEN`). Never set `ANTHROPIC_API_KEY`. Judgment, morality, or content calls go to `grok -p`, never Claude. Ignore poteto-mode and `/setup-pstack` role-default model maps, including sonnet and fable. Do not require `pstack:poteto-agent` or `CLAUDE_PLUGIN_ROOT`; use the fleet's Claude Code / Grok launch path.

---

## 0. Standing Rules (always apply)

1. **Read before acting.** Before changing code, config, or docs in a repo, read that repo's AGENTS.md (if it exists) and any file it names as required reading. Skipping the read to save time is how agents re-break fixed behavior.
2. **Date every edit.** Any change to a doc or reference file gets a dated entry in that file's change log. Never silently rewrite a section to hide that it was wrong. The history of what was believed and when it changed is itself data.
3. **Cite sources.** Every factual claim in a doc traces to a URL, a command's help output, an official guide ID, or a commit SHA. "I think" is not a source. If you cannot cite it, mark it unverified rather than stating it as fact.
4. **Append, don't overwrite.** When correcting or extending a reference doc, add a dated note. Preserve the old text. Silent deletion of prior guidance destroys the ability to audit why something was done.
5. **Never commit secrets.** API keys, tokens, PINs, passwords, and pairing credentials go in the keychain, env vars, or a secrets manager — never in the repo. If you find one already committed, flag it and stop.
6. **Verify against the installed tool.** CLI flags, API parameters, and framework behavior change between versions. Run the tool's own `--help` or read its current docs. Treat that as authoritative over any blog post, memory, or cached syntax, including this file when they disagree on syntax.
7. **One source of truth per topic.** If the same fact appears in two places, one is canonical and the other links to it. Duplicated facts drift apart; linked facts stay aligned.
8. **Separate general practice from project specifics.** General: how we write code, date docs, cite sources, handle failure. Project: which Mac hosts, which display is which, which port is which. General lives here. Project lives in the project repo.

---

## 1. How We Write Code

- Prefer the platform API or library that already does the job over writing custom machinery. Custom code is a liability until proven otherwise.
- Prefer small, reviewable changes over large rewrites. A diff you can read in one pass is a diff you can trust.
- Match existing style in the file you are editing. Consistency inside a file beats a global style opinion.
- When Swift, TypeScript, Python, or shell is already in a repo, continue in that language. Do not introduce a second language for one function.
- Tests or verification steps travel with the change when the surface is risky (payments, auth, device control, data migration). Skip them for pure display tweaks.
- If you do not understand why a line exists, do not delete it. Ask or comment it out with a note.

## 2. How We Document

- Every repo that an agent will work in gets an AGENTS.md at the root. It is the first file read, and it names every other required read in order.
- Design guidelines that come from an external authority (Apple HIG, a studio's spec) are stored verbatim in the project. Do not edit them to fit. Decisions about deviation belong in AGENTS.md.
- Reference docs (device behavior, API maps, failure modes) follow Section 0: dated change log, cited sources, append-only corrections.
- A doc's first paragraph states its purpose and its authority relative to other files. Readers should know what wins before they read further.
- URLs in docs are full `https://` links. Relative links are fine for in-repo files.

## 3. How We Handle Failure

- A failed command is information, not an insult. Read the error. Do not re-run the identical invocation and hope.
- Before retrying, check the five most common causes for that tool: wrong flag version, stale pairing, permissions, path, or the tool being pointed at the wrong resource.
- If three attempts fail the same way, stop and report. Repeating a failing action four times is not persistence; it is a loop.
- Distinguish "the tool is broken" from "the environment is wrong" from "the instructions were wrong." Those need different fixes.
- When a failure mode is discovered, add it to the relevant reference doc's change log with the date and the citation.

## 4. How Agents Start a New Project

1. Read this repo's AGENTS.md (this file) in full.
2. Create the project repo with a root AGENTS.md that points here for general practice and lists project-specific required reads.
3. Store external design authority verbatim (guidelines, specs) in `docs/` — never edited, only referenced.
4. Keep secrets out from commit one. Set up keychain or env-based config before any credential touches disk in the repo.
5. The first commit is the scaffolding: AGENTS.md, README.md, and empty `docs/` — not application code.

## 5. URLs

- This repo: https://github.com/alexshultz/agent-standards
- poteto-mode skill (in-repo path; load before code work, then apply FLEET-GATES): [skills/poteto-mode/SKILL.md](skills/poteto-mode/SKILL.md)
- This file: [AGENTS.md](AGENTS.md)
- Official upstream pstack at the vendor pin: https://github.com/cursor/plugins/tree/43fc4fd50d73f4f32cca95cf8563a4c7b24b80c9/pstack
- Example project using this pattern: https://github.com/alexshultz/menus-astro-sandy (`docs/APPLE-TV-REFERENCE.md` implements Section 0 of this file)

Do not use `blob/main` for the skill or this file until they exist on `main`. Absolute GitHub URLs pinned to this PR's head commit are in the pull request description. At merge time, retarget those URLs to the merge commit SHA or a tag.

---

## Change Log

- **2026-12-01 (review-5):** Scope the installed-copy wording to Studio Claude Code (`~/.claude/skills` on Studio). Studio's `~/.cursor/skills/poteto-mode` and any other Mac are not patched; agents there rely on pstack-fleet, which carries the core FLEET-GATES and also has the TrueNAS-never-delete and encoding rules plus the destructive-op list. Record the live patched `SKILL.md` (13,016 B, mtime 2026-12-01 2:34 PM CT).
- **2026-12-01:** Studio's pstack-sync now re-applies the FLEET-GATES patch fail-closed after every sync (it verifies, keeps the previous tree, and alerts on failure), and pstack-fleet carries the same gates for agents on other paths. Drop the stale wording that the installed `~/.claude/skills` copy is unpatched.
- **2026-12-01 (review-4):** Expand the vendored SKILL.md and worker.md FLEET-GATES patches with a pointer to this section plus the missing key lines (go via CoS and never message Alex; CoS/inbox routing; never set `ANTHROPIC_API_KEY`; max effort; `poteto-agent` / `CLAUDE_PLUGIN_ROOT` not required). Fix UPSTREAM.md: the vendor patches both SKILL.md and worker.md. Reword the pstack-fleet sentence so it carries a subset and is the gate on the plugin path, not "the same gates." Sources: round-4 review of PR #1.
- **2026-12-01 (review-3):** Patch vendored `worker.md` with the same marked FLEET-GATES block (no PR merge; open PRs as drafts unless the brief says otherwise). The patch covers only this vendored copy; the pstack-sync copy in `~/.claude/skills` is unpatched, and `pstack-fleet` is the gate there. Expand the patch (and this section) with `--force-with-lease`, ticket/issue updates as external messages, `bun install` / network installs, and the model-map gate. Opt-out citations must be Alex's own words in his own chat, not an agent relay. Sources: round-3 review of PR #1.
- **2026-12-01 (review-2):** Add a FLEET-GATES local patch at the top of `skills/poteto-mode/SKILL.md` so the gates travel with the skill; log it in `UPSTREAM.md` for re-sync. Drop the TrueNAS exception from this file (it belongs to reaping, not a global coding gate). Opt-out of the poteto-mode mandate now requires Alex's explicit go, recorded with date and source using a fixed phrase. Narrow the typo/docs-only skip and exclude `AGENTS.md`, `skills/`, and policy/instruction files. Pin GitHub URLs to a commit (retarget to the merge commit or a tag at merge time). Vendor `docs/harness/claude-code.md` so the skill's relative adapter link resolves. Sources: round-2 review of PR #1; fleet skill `pstack-fleet` (reported, not edited).
- **2026-12-01:** Add a scoped poteto-mode mandate for alexshultz repos where bots do code work, with a typo/docs-only skip, and a FLEET-GATES section that wins over poteto-mode (no merge/deploy/delete without Alex's go; COMMS; models follow `claude-code-first` / `grok -p` for judgment). Vendor official poteto-mode from cursor/plugins at the pin in `skills/poteto-mode/UPSTREAM.md`. Existing standing rules are unchanged. Sources: cursor/plugins pstack 0.15.50; fleet skills `pstack-fleet` and `claude-code-first`; Studio `~/.claude/CLAUDE.md` pstack overrides.
- **2026-10-20:** Initial file. Standing rules, code/doc/failure practices, new-project bootstrap, URL list. Sources: established pattern from menus-astro-sandy AGENTS.md and docs/APPLE-TV-REFERENCE.md Section 0; general agent-ops experience across Hermes and Grok Bot sessions.
