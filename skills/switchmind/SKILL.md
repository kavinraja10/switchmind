---
name: switchmind
description: Makes it easy to switch a project from one AI coding tool to another, such as Claude Code to Codex. Keeps the idea, the reasons behind decisions, failed attempts and the current task in the repo. Use when the user asks to set up SwitchMind, for everyone or "just for me", switch to another AI, continue work another AI started, catch up missing decisions, add their own working style for every AI to follow (such as "write like a human"), turn its commit check on or off, or remove SwitchMind.
license: MIT
---

# SwitchMind

The setup puts the rules in the project's `AGENTS.md`, or in private files if it is only for
the user. From then on every AI tool follows them without this skill. Use this skill only to
set up, update, switch, catch up, add a working style, turn the commit check on or off, or remove.

## Set up or update

There are two modes:
- **shared**: the notes and rules are in git, so everyone's AI follows them
- **personal**: only for this user. Git doesn't see any of it, and there is no commit check

In shared mode, a commit check can stop commits that have no reason. It is off unless the user
asks for it. Don't offer it during a setup.

For an update, run the script without a word: it remembers personal mode and the check. For a
first setup, use what the user said, such as "just for me" or "for the team". If they didn't say, ask:
"Only for you, or for everyone who uses this repo?" Don't guess, because shared mode also
changes how the AI tools of other people work.

1. In the user's project, run the script `scripts/setup.sh` from this skill's own
   folder: `sh "<folder of this SKILL.md>/scripts/setup.sh"`. It needs git. If `sh` is
   not found, as in PowerShell, run it through git, with forward slashes in the path:
   `git -c "alias.x=!sh '<folder of this SKILL.md>/scripts/setup.sh'" x`
   For personal mode, add the word `personal` at the end. If the user asked for the commit
   check, add the word `check`.
2. If the script asks for a line to be added by hand, show it to the user and offer
   to add it. Gemini CLI reads `GEMINI.md`, not `AGENTS.md`: if the user uses it and
   has no `GEMINI.md`, offer to create one with the line `@./AGENTS.md`.
   In personal mode Gemini CLI can't load the rules. Tell the user to start there with
   "Read .ai/rules.md and follow it".
3. Read the "Project notes" section in the project's `AGENTS.md`, or in `.ai/rules.md` in
   personal mode, and follow it from now on.
4. If `.ai/PROJECT.md` is still empty, fill in the notes now. Ignore the script's
   "Next" message, which is for people who run it by hand.
   - Read the code and docs, then fill in `.ai/PROJECT.md` and `.ai/STATE.md`. Put your
     name in its "last AI" line, or the next AI can't see that it is a switch.
   - Write decision notes for the main choices already made.
   - Never guess a reason. Ask the user, at most 10 questions in one message. Write
     "not stated" for anything they can't answer.
5. Show the user what was added. Commit it only if they agree. In personal mode, never
   commit it.

If the project uses the commit check, run the same script in every new clone, because git does
not copy hooks. To turn the check off, delete `.ai/commit-check.sh` and run the script again.
Personal mode is not copied to a new clone either: there it starts with empty notes.

To change from personal to shared, warn the user that everyone can then read the notes. If
they agree, run the script with `remove`, delete the line `/.ai/` from `.git/info/exclude`,
and set it up again. If `.ai/rules.md` is still there, it has their working styles: move them
to `AGENTS.md` and delete it. If the project already has shared mode in git, personal mode is not
possible there. Say so.

## Switch to another AI

When the user is about to switch:

1. Update `.ai/STATE.md`: the task in progress, what is done, what is next and which
   files are unfinished. Add any missing decision notes.
2. Offer to commit. That is only needed if the other tool runs on another computer. Personal
   notes are not in git, so there the user has to copy the `.ai` folder.
3. Tell the user to open this project in the other tool and say "Continue".

When you take over from a different AI, follow `.ai/fresh-eyes.md` first: find out where it
stopped, check its work, fix or ask about every problem, and report in at most 5 lines. The
files can be ahead of the notes. Then continue the task.

If the project has no `.ai/fresh-eyes.md`, run the setup again.

## Catch up

When the user wants to find decisions that have no note:

1. Read commit messages and changed file names only, for the last 2 weeks or the
   period the user names:
   `git log --since="2 weeks ago" --name-only --format="%h %s%n%b"`
   Open a full diff only if a commit is unclear, because diffs use many tokens.
2. Compare them with `.ai/decisions/`. A commit marked "Decision: none" can still
   contain one.
3. List the decisions that have no note, ask the user for the reasons, then write
   the notes.

## Add a working style

A working style is the user's own text about how every AI should work or write, such as
"write like a human". It goes into `AGENTS.md`, so it still applies after a switch.

1. The user writes the text. If they gave none, ask for it. Don't suggest styles, and don't
   add to their words or change them.
2. Put it in the project's `AGENTS.md` under the heading `## Working styles`. Make that
   heading if it is missing, above the line that starts with `<!-- ai-notes:start`. Never
   put it between the ai-notes markers, because updates replace that part.
3. If it clashes with "Project notes" or another style, or is longer than about 10 lines,
   say so. It is loaded in every session, and everyone who uses the repo gets it.

In personal mode, put it in `.ai/rules.md` in the same way, then run the setup script again to
copy it to the files of each tool. Only this user gets it.

To change or remove a style, edit or delete its part in the same file. Updating or removing
SwitchMind leaves the styles alone.

## Remove

Run the setup script with the word `remove` after it. It keeps the notes in `.ai/`. If it
names a file that still has a line to delete, show that line to the user first. Delete the
notes only if the user asks for that.
