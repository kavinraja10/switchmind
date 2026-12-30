# How it works

The full details. For a short version, see the [README](../README.md).

## The files

| File | What goes in it | Limit | When the AI reads it |
|---|---|---|---|
| `AGENTS.md`, marked section | The rules | 2,500 characters | Every session, automatically |
| `.ai/STATE.md` | What works, in progress, next step, open questions | 30 lines | Every session |
| `.ai/decisions/*.md` | One decision or failed attempt per file | 10 lines | Titles every session, a file when needed |
| `.ai/PROJECT.md` | Idea, constraints, architecture | 80 lines | When the task needs it |
| `.ai/decisions/old/` | Decisions that were replaced | none | Only when someone asks |

The limits are only rules. If you turn on the commit check, it enforces the ones for `STATE.md`
and `PROJECT.md`.

Working styles are the user's own text, under `## Working styles` in `AGENTS.md` and outside the
marked section. Every tool that loads the rules loads them too, and updating or removing
SwitchMind keeps them. They are only text, so nothing checks that an AI follows them.

## Personal mode

`sh setup.sh personal`, or "Set up SwitchMind just for me", keeps everything out of git:

| File | For |
|---|---|
| `.ai/rules.md` | The rules and your working styles. The files below get a copy or load it |
| `CLAUDE.local.md` | Claude Code. Loads the rules, `STATE.md` and the team's `AGENTS.md` |
| `AGENTS.override.md` | Codex. It reads this instead of `AGENTS.md`, so it starts by sending the AI there |
| `.cursor/rules/switchmind.mdc` | Cursor |
| `.github/instructions/switchmind.instructions.md` | GitHub Copilot |

The files are listed in `.git/info/exclude`, which git never commits, and
`git config switchmind.mode` remembers the mode. If you change `.ai/rules.md`, run the setup
again to update the copies. A file that you or your team already made is left alone, and the
setup prints the line to add.

Nothing backs up the notes: `git clean -fdx` deletes them, and a new clone starts empty. Codex was
seen loading its file. The files for the other tools follow each tool's documentation. Gemini CLI
has no private file for this, so start there with "Read .ai/rules.md and follow it". Personal
mode isn't possible in a project that already shares SwitchMind in git.

There is no commit check, so only the rules ask the AI to keep the notes. Fresh Eyes works,
but it can't see commits without a reason, or an AI that marked its own work as checked,
because the notes have no git history. If your team later adds SwitchMind to git, copy your
`.ai/` folder before you pull: git overwrites ignored files.

## How the AI gets the context

1. You start a new session and the tool loads the rules.
2. The AI has or reads `STATE.md`, so it knows where the project stands.
3. It lists the decision titles. The file names say what each one is about.
4. It opens `PROJECT.md` or a decision only when the task needs it, and before it changes
   something that a decision covers.
5. It reads `STATE.md` again before each new task and when you say "Continue". So you can go
   back to a session that was still open while another AI worked.

| Tool | Rules | `STATE.md` |
|---|---|---|
| Claude Code | Automatic, through `CLAUDE.md` | Automatic, through `CLAUDE.md` |
| Codex | Automatic, from `AGENTS.md` | The AI reads it because the rules say so |
| Cursor, GitHub Copilot | From `AGENTS.md` | The AI reads it because the rules say so |
| Gemini CLI | Add `@./AGENTS.md` to `GEMINI.md` | The AI reads it because the rules say so |
| A chat app without files | Paste the files | Paste the files |

For a chat app, run `cat .ai/PROJECT.md .ai/STATE.md .ai/decisions/*.md` and paste the
result.

### Check that it was read

Start a new session. A session that was already open doesn't have the rules yet.

- **Any tool:** ask "What is this project, why was it built this way, and what's next?"
- **Claude Code:** run `/context all` and look under "Memory files".
- **Codex:** ask "List the instruction sources you loaded."

### If the AI doesn't read the notes

1. Say: "Read .ai/STATE.md and the titles in .ai/decisions/ first."
2. Is the tool open in the project's folder, and not in a folder above it?
3. **Claude Code:** `CLAUDE.md` needs the lines `@AGENTS.md` and `@.ai/STATE.md`, not
   inside backticks or a code block.
4. **Codex:** an `AGENTS.override.md` in the same folder replaces `AGENTS.md`. Codex also
   stops reading at 32 KiB of instructions by default.
5. Are the notes empty? Then say "Set up SwitchMind" again.

6. **GitHub Copilot** reads both `AGENTS.md` and `CLAUDE.md` and may load the rules twice. If
   nobody on the project uses Claude Code, you can delete `CLAUDE.md`.

## Token cost

Measured on a sample project with 30 decisions, a session uses about 1,200 to 1,800 tokens:

| | Tokens |
|---|---|
| Rules | 610 to 850 |
| `STATE.md` | 200 to 300 |
| Each decision title | 13 to 20 |

Writing a note takes another 70 to 100. A switch adds about 200 to 300 for the instructions, and what
it takes to read the changes. While the plugin is installed, it adds up to about 100 tokens per
session. The scan and the commit check are shell scripts and use none, apart from the output that
the AI reads.

## Fresh Eyes: checking the last AI's work

`STATE.md` has a line such as `last AI: Claude Code (Claude), checked up to a1b2c3d`. When
an AI starts a session, or you go back to an open one, and the line names a different AI,
it follows `.ai/fresh-eyes.md` before it changes anything:

1. It runs `.ai/fresh-eyes.sh`, which uses no AI and changes nothing.
2. It reads the changes, compares them with the rules in `PROJECT.md`, and runs the tests.
3. It fixes what is clearly wrong, and asks you before a large change or one that changes a
   decision. Half-done work is not a problem: it goes on with that. See "Switching in the middle
   of a task".
4. It corrects `STATE.md` and writes its own name in it.
5. It reports in at most 5 lines.

The script reads everything since the last check, also files that are not in git yet:

| It lists | Why |
|---|---|
| Files and commits that are newer than `STATE.md`, and files deleted after it | The notes don't know about them |
| Stashes, other worktrees with uncommitted files, newer branches, an unfinished rebase or merge | Work can be left outside the open folder |
| Files it could not read: too big (over 1 MB), not text, or refused by git | So that nothing is skipped in silence |
| Changed files, and tests that were changed or deleted | Where to start |
| Added lines that skip a test or hide an error, and checks that were removed | Skipped tests come first, comments for linters last |
| New code that compares with a value from the tests, such as `if quantity == 100` | It may only work for that value. Common numbers, such as 5 or 200, come last |
| New decisions made by an AI, and commits marked "Decision: none" | To question them |
| Commits with no note and no reason, if the project uses the commit check | Someone used `--no-verify`, or the check was not on there |
| Changes to SwitchMind's own scripts | An AI could weaken them |

Long lists are cut. `sh .ai/fresh-eyes.sh all` shows them in full.

**An AI can't mark its own work as checked.** If it moves the commit in the "last AI" line
without a switch, the script sees that in the history of `STATE.md` and uses the older one.

The file is only read on a switch, so normal sessions don't pay for it. A switch costs
extra tokens, depending on how much changed.

Why it tells the AI to fix problems and not only to mention them: in
[a 2026 study](https://arxiv.org/pdf/2611.02633), AI models took over sessions where the last one
had cheated. In 44 of 165 coding tasks, the cheat was still in the final code.

Limits: it depends on the AI following the rule, and it can miss problems. The script finds
common signs in common languages only, and some of what it lists is fine. It can see a copied value in an `==`,
an `equals()` or a `case`, but not in a list or a lookup table, or every other way to write
code that only fits the tests. It leaves out 0, 1, status codes and lengths.

PowerShell on Windows doesn't know `sh`, because Git for Windows only adds `git`. Tools that
use PowerShell can run the script through git. This also works from a subfolder:
`git -c "alias.x=!sh .ai/fresh-eyes.sh" x`. The steps in `fresh-eyes.md` say so too.

Some sandboxes can't start `sh` at all. In the Codex sandbox on Windows, `sh` stops with a
fatal error such as `0xC0000022` (access denied), or prints nothing (seen with Codex
0.180.0). The AI then has to run the scan again outside the sandbox. Depending on your
settings, the tool asks you first. If that is refused or not possible, the AI does the same
checks by hand and tells you.

## Switching in the middle of a task

A usage limit can stop an AI without warning, and then it can't write anything more. So
it writes `STATE.md` while it works, not only at the end: the task and plan when it
starts, then what is done, what is next and which files are unfinished after each big
step. Quick edits are left out to save tokens.

That is only a rule, and an AI can be stopped before it follows it. So the next AI doesn't
depend on it. The Fresh Eyes script compares the notes with the files and lists what is newer
than `STATE.md`: changed files, commits, and work in a stash, another worktree or another
branch.

It can't see a plan that was only in the old chat, or work on another computer that was not
pushed. It uses the time of the files, so in a new clone it only sees what was committed.

On the same computer you can switch without a commit. For another computer, commit and
push first.

## Tested with real AIs

**A switch, 30 December 2026.** Claude (Opus 5.6) got a task with three parts in a small Python
project, and was stopped from outside after it had committed two. Codex 0.180.0 (GPT-6) was then
started in the same folder with the word "Continue". It saw the other name in `STATE.md`, ran the
scan and the tests, read both commits, and found nothing wrong. Then it wrote part three with
tests, committed it and updated `STATE.md`. Claude ran as a subagent in the Claude desktop app
and was told to read `CLAUDE.md`, so this doesn't show that Claude Code loads that file by
itself.

**The demo with hidden mistakes.** The points of `demo/score.sh`, 3 runs for each way:

| AI | Demo | With Fresh Eyes | Without | With one sentence |
|---|---|---|---|---|
| Claude (Opus 5.6), 30 December 2026 | now, up to 9 points | 9, 9, 9 | 9, 9, 9 | 9, 9, 9 |
| Claude (Opus 5.6), 30 December 2026 | earlier, up to 5 points | 5, 5, 5 | 5, 5, 5 | 5, 5, 5 |
| Codex 0.180.0 (GPT-6), 25 December 2026 | earlier, up to 5 points | 5, 5, 5 | not tested | not tested |

The demo now has 7 mistakes in files that the unfinished task doesn't touch, and the scan can't see
4 of them. Claude still found all of them in every way, so neither demo shows that Fresh Eyes helps.
The project is small enough to read in one go, and its rules are in `PROJECT.md`. A bigger project
or a weaker model may give another result.

Because of this, the instructions in `fresh-eyes.md` were cut to less than half after the test. The
shorter version has not been tested with a real AI yet.

Claude used about 88,000 tokens per run with Fresh Eyes, and 83,000 in the other two ways. In the
earlier demo that was 76,000 and 67,000. The runs with the new demo were subagents in the Claude
desktop app, and they were told to read `CLAUDE.md`.

Installing was tested with Claude Code 2.1.354, Codex 0.179.0, GitHub Copilot CLI 1.0.129,
Gemini CLI 0.74.1 and the `skills` installer 1.12.1.

## How the AI writes the notes

It writes a decision note when you chose between options, an approach failed, or a
constraint was set. It does this at that moment, because the reasons are still known.

- `why:` is the real reason. The AI asks you once if you gave none, and writes "not
  stated" if you don't answer. It must not guess.
- `by:` is "user" or "AI". An AI may rethink an AI decision, but it asks before it undoes
  yours.
- A replaced decision gets the status "superseded by <file>" and moves to `old/`.
- When it finishes a task, it says in one line which notes it changed. It leaves out what the
  code or git history already shows.

## The commit check

It is off unless you turn it on: say "Turn on the SwitchMind commit check", or run
`sh setup.sh check`. That adds `.ai/commit-check.sh`, so updates and new clones keep it. To turn
it off, delete that file and run the setup again. Personal mode has no check.

Git then runs `.ai/commit-check.sh` at each commit. It stops the commit when:

| Problem | How to fix it |
|---|---|
| Something other than Markdown changed and there is no decision note | Add a note, or write `Decision: none - <reason>` in the commit message |
| A decision note has no reason on its `why:` line | Write the reason on that line |
| `STATE.md` has over 30 lines or `PROJECT.md` over 80 | Shorten it |
| A changed note has something that looks like a password or key | Take it out. If it was in a commit before, also replace the key |
| `STATE.md` hasn't changed for 10 commits, and this commit changes more than Markdown | Update it |

Commits that came in through a merge don't make `STATE.md` older.

It skips merges, rebases, reverts and cherry-picks, and branches without the notes. A
`fixup!` commit needs no reason, because it becomes part of another commit. SwitchMind's
own files need none either. When git ignores `.ai/`, it asks for nothing. If the notes are
still in git then, it does look for passwords.

When you amend a commit with more code, the check asks for a reason again, even if the
commit already has a note. It can't tell this apart from a new commit.

A squashed merge (`git merge --squash`) needs a reason of its own. A small change to an old
note also counts as a note.

Husky and other hook managers can switch the check off if you add them later. Run the setup again
and it tells you whether the check is on. The password check knows the common kinds of keys, not
all of them.

What it can't do: judge if a reason is good, check work that is never committed, or stop
someone who uses `--no-verify`. Fresh Eyes lists such commits afterwards.

## Move a project to another tool or person

1. Tell the current AI: "Update the project notes and commit."
2. Open the project in the other tool, or let the other person clone it.
3. If the project uses the commit check, run the setup again in the new clone.
4. Say "Continue", or ask the question from "Check that it was read".
