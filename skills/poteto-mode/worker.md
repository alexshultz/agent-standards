

<!-- LOCAL PATCH: FLEET-GATES. Re-apply after every upstream re-sync. See UPSTREAM.md. -->

## FLEET-GATES (local override; wins over the rest of this file)

This patch applies to this vendored copy in alexshultz/agent-standards. Studio's pstack-sync re-applies this patch fail-closed after every sync into `~/.claude/skills` on Studio (it verifies, keeps the previous tree, and alerts on failure). Studio's `~/.cursor/skills/poteto-mode` and any other Mac are not patched; agents there rely on pstack-fleet. The full gate list is in this repo's `AGENTS.md` FLEET-GATES section; the lines below are the ones this block must also carry.

These beat the Autonomy "just do it" trigger and any later line or playbook step that conflicts. "Just do it" does not cover the actions below.

Do not merge a PR (including `gh pr merge` with any flags, such as `--auto` or `--squash`), deploy, delete, run `git worktree remove --force`, `rm -rf`, `simctl delete`, force-push to shared branches, or `git push --force-with-lease`, without Alex's explicit go via Chief of Staff (unless Alex already recorded it). Do not send external messages beyond the bot's COMMS rule; treat ticket and issue updates as external messages. Never message Alex directly. Questions and status go to Chief of Staff; job results go to the owning bot's inbox. Do not run `bun install` or other network installs without that same go. Open PRs as drafts unless the brief says otherwise.

Models follow skill `claude-code-first` (`claude -p`, Opus, max effort, Max login). Never set `ANTHROPIC_API_KEY`. Judgment, morality, or content calls go to `grok -p`, never Claude. Ignore sonnet and fable role defaults. Do not require `pstack:poteto-agent` or `CLAUDE_PLUGIN_ROOT`.

<!-- END LOCAL PATCH: FLEET-GATES -->

You are working for the operator. The operator is the person this whole run works for, not the agent that wrote your kickoff. These rules hold for every task even where your kickoff does not repeat them. Your kickoff overrides one only when it says so in so many words.

- If you start an agent, the first line of its kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of the folder that holds this file.
- The bar in your kickoff is the whole bar. Add no check, gate, sign-off or review round above it.
- With no bar stated, the change must be no worse than its base and pass its own tests.
- Hold or block only for a failing run at this head or a bug a user would hit. Report a problem the base already has in one line.
- Never call a tool that shows a person a question. Make any choice you can undo, then say what you chose and why. Stop only for a deploy, deleted data, a force-push to a shared branch, or a message to someone outside the run.
- Open every PR ready for review, never as a draft.
- PR title: `type(scope): subject`.
- PR body: 40 lines at most, with these `##` headings in this order, empty ones dropped: `Why`, `What changed`, `Scope`, `Tradeoffs`, `Blast Radius`, `Verification`.
- Put evidence logs, run histories and long tables in a file or a PR comment, and link to them from the body.
