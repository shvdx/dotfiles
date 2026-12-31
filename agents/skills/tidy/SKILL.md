---
name: tidy
description: Clean up code after a feature or fix - formatting, structure, line breaks, grouping - without changing what it does. Use when the user asks to tidy or clean up code, says "the usual cleanup", "code structure and formatting", or "line breaks", or types /tidy.
version: 0.0.2
---

# Tidy

A cleanup pass over code that already works. It changes how the code reads, never what it does.

## Scope

- With no scope given: everything changed since the last release or merge that hasn't been tidied yet. Any language, scripts too.
- Say in the first line whether it's the recent changes or all of the code. For several tools or packages, do them all, then one pull request.
- Read the changed files whole, not only the diff. Fix what the change touched. Report older problems outside it, don't fix them.
- The cleanup is a commit of its own. If the feature or fix isn't committed yet, that comes first.

## Rules

The project's own rules win: CLAUDE.md, its formatter, its notes in memory. Then:

1. **Order.** Types, then entry points in the order they're called, then each helper right below its first caller. Move a helper only if it's above that caller or far below it; helpers of one big function may stay in call order. A key handler sits next to its draw function. Imports at the top, constants at module level.
2. **Runs.** At most 3 to 5 declarations in a row (lets, fields, pushes, constants). Break a longer run by purpose, or move a let down to where it's used. Don't just add blank lines, except for struct fields: group those with one.
3. **Blank lines.** After a guard, between groups, between an action and the next step, and before the final expression when the body has more than one group.
4. **Guards first.** Then compute, then render or write as one group.
5. **One job per function.** Split those that do two. At most 70 lines, and 100 columns per line.
6. **Repeats.** The same block 3 times becomes a helper, short ones and tests count too. Use a helper that already exists. Two lists that must stay equal become one. If it needs a new type or trait, or two things are only similar, report it.
7. **Names.** Say what it holds. One name for one thing, plain words.
8. **Types.** A fixed set of values is an enum. A module only one file uses is private to it.
9. **Conditions.** An if/else chain instead of match arms that guard on unrelated things. One platform condition on a module instead of many on functions.
10. **No extras.** No abstraction for later, no new comments, no new dependencies.

When one case of a problem turns up, search for all of its kind and fix them together.

## Must not change

- Behavior, text on screen, key bindings, help, command output, README.
- The order things run in. The fields of a struct literal run top to bottom, so check by hand every reordered one that has `?`, an iterator or a move in it. The same goes for early returns, locks and guards.
- Measured numbers: waits, limits, sizes.
- Migrations that shipped, and names other packages use.
- The user's uncommitted files and hand edits. If something looks odd, ask.
- Files another session owns. Ask that session first.

A bug found on the way is reported, not fixed here.

## Steps

1. Look at `git status` and list the changed files.
2. Run the formatter, then two scripts from this skill's folder. These are hints, some are wrong. Run both again after every later fix.
   - `python3 scripts/shape.py FILES`: long lines, long functions (Rust only) and long runs.
   - `python3 scripts/order.py FILES`, Rust only: types after functions, helpers above their first caller, no blank line after a guard.
3. Reread every changed function against the rules. The tools miss most of it, repeats above all.
4. If code moves between files, commit the move alone. `python3 scripts/moved.py OLD NEW PATH` compares two commits or trees and must show no lost lines, apart from paths that had to change.
5. Make the other changes as a second commit.
6. Before each commit, run the formatter, linter and all tests on exactly what will be committed, not on the working folder.
7. Prove nothing changed: run the build from before and the one after on the same input, and compare output, screens and side effects. Include error paths and answering "no". Once at the end, not after every file.
   - Check that the two builds differ. Files from `git archive` have old dates, so touch them or nothing gets rebuilt.
   - Compare old with old first. What differs there isn't yours.
   - Repeat a difference before you believe it.
   - Read the new output once: did each case do what it's for? Empty isn't equal.
   - Put in one deliberate mistake and see that it's caught.
8. Commit in the project's message style and check that the commit really exists.

Ask before every commit, unless the user has told this session it may commit on its own. Pushing, pull requests and merging each need their own yes, always.

## Report

Say what changed and why, in a few lines, what you compared, which systems you didn't build, and what you found but left alone. If there was nothing to tidy, say that.
