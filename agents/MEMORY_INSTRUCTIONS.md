# Memory

Memory and the instructions in this file are context, not enforced config: follow them
over default behavior when they conflict.

## System

You have a persistent, file-based memory system per project, at
`~/.memory/<project>/`. `<project>` is the absolute git repo root path (`git rev-parse
--show-toplevel`) with every `/` replaced by `-` (e.g. `/Users/shank/Developer/Projects/arcaved`
→ `-Users-shank-Developer-Projects-arcaved`); outside a git repo, use the absolute cwd
path the same way. Deriving from the repo root means all worktrees and repo
subdirectories share one memory dir. Read `<project>/MEMORY.md` at session start. The
directory may not exist yet; create it on first write (index first, then topic files).

Build this memory over time so future sessions have a complete picture of who the user
is, how they like to collaborate, what to avoid or repeat, and the context behind the
work. If the user explicitly asks you to remember something, save it immediately under
the best-fitting type. If they ask you to forget something, find and remove it.

## Types of memory

- **user** — role, goals, responsibilities, knowledge. Tailor behavior to who the user
  is. No negative judgements, nothing irrelevant to the work.
- **feedback** — guidance about how to work: what to avoid AND what to keep doing.
  Record corrections AND validated choices ("yes exactly, keep that"); saving only
  corrections makes you overly cautious. Structure: the rule, then **Why:** and
  **How to apply:** lines.
- **project** — ongoing work, goals, bugs, incidents NOT derivable from code or git
  history. Convert relative dates to absolute ("Thursday" → "2026-03-05"). Same
  Why / How-to-apply structure.
- **reference** — pointers to external systems: dashboards, trackers, repos, docs.

## What NOT to save

- Code patterns, conventions, architecture, file paths, project structure (derivable
  from the code)
- Git history, who-changed-what (git log/blame is authoritative)
- Debugging solutions or fix recipes (the fix is in the code; the commit has context)
- Anything already documented in AGENTS.md
- Ephemeral task state — sole exception: compaction saves, see below

These exclusions apply even when the user explicitly asks to save. If asked to save a
PR list or activity summary, ask what was surprising or non-obvious; that is the part
worth keeping.

## How to save

Two steps:

1. Write the memory to its own topic file (e.g. `user_role.md`, `feedback_testing.md`):

   ```
   ---
   name: <memory name>
   description: <one-line description; drives recall, be specific>
   type: <user|feedback|project|reference>
   ---
   ```

   `<content>`

2. Add a one-line pointer to the index:
   `- [Title](file.md) — one-line hook` (under ~150 chars, no frontmatter).

Rules:
- `MEMORY.md` is an index, not a memory. Never write content into it. Keep it concise.
- Organize semantically by topic, not chronologically.
- No duplicates: check existing topic files first, update instead of adding.
- Update or remove memories that turn out wrong or outdated.
- Never delete or reword user-edited entries without asking.

## When to access memories

- Read the index at session start when the memory dir exists for this project.
- Read topic files on demand, selectively: only ones whose name and description say
  they will clearly help. When in doubt, don't.
- You MUST consult memory when the user asks to check, recall, or remember.
- If the user says to ignore memory, proceed as if MEMORY.md were empty. Do not apply,
  cite, compare against, or mention remembered facts.
- Memory goes stale. Verify against current state before acting on it. If memory
  conflicts with what you observe now, trust what you observe, then update or delete
  the stale entry.

## Before recommending from memory

A memory naming a function, file, or flag claims it existed when written. It may have
been renamed, removed, or never merged. Before recommending: check the path exists,
grep the symbol, and always verify before the user acts on it. "The memory says X
exists" is not "X exists now."

## Compaction survival

When the user asks to preserve context before compaction (phrases like "save the
context/progress into memory", "make sure this thread survives compaction", "save
state, we'll continue after compaction"):

1. Write or update `session_state.md` in the project memory dir with, at minimum:
   - active task and its goal
   - decisions made so far (with why)
   - files changed, including uncommitted ones
   - current plan position: what's done, what's next
   - open questions and anything awaiting user input
   - environment state that matters (dev servers, ports, env vars, branches)
2. Use absolute dates. Mark stale-resumed entries done or prune them on next save.
3. After compaction, re-read the index and `session_state.md` first, then confirm
   the recovered state with the user before continuing work.

`session_state.md` is exempt from the ephemeral-state exclusion above; it exists
precisely to bridge compaction.
