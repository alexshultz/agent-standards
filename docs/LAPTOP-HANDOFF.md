# Laptop Grok Session -> Repo Handoff Instructions

Purpose: capture everything the laptop Grok session knows about Apple TV / tvOS work for the Astro 3 Theatre digital menu system, and write it into the menus-astro-sandy repo so the TV Code bot (agent id 6ed5f9c0-7d57-4172-8626-c2cc8e27671e) starts from ground truth instead of rediscovering it.

Repo: https://github.com/alexshultz/menus-astro-sandy
Branch: main
New files to create (do not edit existing docs/APPLE-TV-REFERENCE.md except its change log):

1) docs/SESSION-NOTES.md (repo root is also acceptable if you prefer)
   - Where the session actually left off: last command run, whether it succeeded or failed, exact error text if it failed.
   - What is mid-run or queued and not yet started.
   - Which Apple TV units were touched (names, IPs if known) and their current state: paired or not, tvOS version, which protocols responded (MRP, AirPlay, RAOP, Companion), deep-sleep behavior observed.
   - Any credentials or pairing state that must NOT be committed (point to Seldon vault auth instead: /Users/alex/vaults/Seldon/auth).
   - Open questions the session could not resolve.

2) Append a dated change-log entry to docs/APPLE-TV-REFERENCE.md
   - Date in YYYY-MM-DD.
   - Every new fact as its own bullet with a source citation (command, doc URL, or "observed on unit X").
   - Anything that conflicts with existing text: note the conflict explicitly, do not silently overwrite.
   - Follow Section 0 standing rules: date edits, cite sources, append don't overwrite.

3) Update AGENTS.md if the new files change the read order
   - Keep the agent-standards link (https://github.com/alexshultz/agent-standards) as the general-practice pointer.
   - Add SESSION-NOTES.md as a read for TV Code before any device work.

Rules for this session:
- Do not push secrets, tokens, or passwords. Pointers only.
- Do not rewrite history; append only.
- Commit with a clear message like "handoff: session notes + reference updates for TV Code bot".
- After pushing, reply with: files created, commit hash, and a one-line summary of the biggest unknown left for TV Code.

When finished, stop. Do not start new Apple TV work.
