# SwitchMind

![A head with its top open. One brain, labelled Claude Code, floats out. Another, labelled Codex, drops in. A page of notes stays inside the head.](docs/mind.svg)

The AI you code with is the mind of your project, and sometimes you want to change it.
Maybe you hit a usage limit, or a better model came out, or you just want to see what
another one makes of it. The trouble is that a new AI knows nothing, so you end up
explaining the whole project again.

SwitchMind makes it easy to change your mind. What the project knows stays in the project,
as notes in git that every AI tool can read. Open it in another tool, type "Continue", and
the new AI checks the last one's work and goes on from there.

It's one shell script and some Markdown. There's no server and no account.

## Install

Claude Code:

```
claude plugin marketplace add kavinraja10/switchmind
claude plugin install switchmind@kavinraja10
```

Codex:

```
codex plugin marketplace add kavinraja10/switchmind
codex plugin add switchmind@kavinraja10
```

GitHub Copilot CLI:

```
copilot plugin marketplace add kavinraja10/switchmind
copilot plugin install switchmind@kavinraja10
```

Cursor, Gemini CLI and most others (needs Node.js):

```
npx skills add kavinraja10/switchmind
```

Then open your project, start a new session and say:

> Set up SwitchMind

If you work with other people, say "just for me" or "for the team". Otherwise it asks. See
[Working in a team](#working-in-a-team).

For a shared setup, only one person has to do this. Anyone who clones the project gets the
notes and rules with it. The plugin itself is only used for setting up, catching up, adding
styles and removing, so you can uninstall it afterwards.

<details>
<summary>Install from a local folder, or without a plugin</summary>

For a local copy, use the folder's path instead of `kavinraja10/switchmind` in the commands
above.

To skip the plugin, download [setup.sh](skills/switchmind/scripts/setup.sh) and run
`sh setup.sh` inside your project. PowerShell doesn't know `sh`, so go through git there:

```
git -c "alias.x=!sh 'C:/path/to/setup.sh'" x
```

Windows needs [Git for Windows](https://gitforwindows.org).

</details>

## Changing your mind

Work as you normally do. The AI keeps the notes up to date and only brings them up when it
needs a reason from you. When you want a different AI, open the project in the other tool
and say "Continue".

![Three steps. Claude Code stops at its usage limit. Codex is told to continue, reads the notes, and runs the scan and the tests. Then it reports what it fixed, asks one question and goes on with the task.](docs/switch.svg)

(That's a drawing of how it should go, not a recording. See [Status](#status).)

Changed your mind again? Go back and say "Continue" there. That works in a session you left
open too.

You don't have to warn the first AI. One that runs into a usage limit can't write a last
note, so the new one also runs a scan that compares the notes with the files. It lists
whatever is newer: uncommitted changes, commits, stashes, other branches.

## A new mind doesn't trust the old one

![Output of the takeover scan: a new file the notes don't mention, a test skipped as flaky, and a discount that only works for exactly 100 pieces](docs/scan.svg)

This is the scan on a [demo project](demo/make-demo.sh) with planted mistakes. The notes in
it say "All tests pass", which is only true because the failing test is skipped. The bulk
discount works for the exact quantity in the test and no other, and there's a half-finished
file that the notes call "not started".

Models are worse at cleaning up a mess than at not making one. In
[a 2026 study](https://arxiv.org/pdf/2611.02633), agents were handed sessions where the
previous one had cheated or cut corners. Frontier models failed 56 of 165 coding takeovers,
and in 44 of those the cheat was still in the final code. So the instructions here say to
fix a problem or ask about it, and never to just mention it.

Whether that helps enough in practice is still open. `demo/compare.sh` measures it against
no check at all, and against a single sentence asking for a review.
[CONTRIBUTING.md](CONTRIBUTING.md) explains how to run it with your own AI.

## Changing your mind about a decision

Sometimes it isn't the AI you want to change but something you decided weeks ago. Then it
helps to know why you did it:

```
# SQLite for local storage
status: active
by: user
why: must run offline on one machine; no DB server to maintain
rejected: Postgres (needs server); JSON files (concurrent writes corrupted file)
revisit if: more than one machine writes to the same DB
where: src/store/db.py
```

The AI writes one of these whenever you choose between options or something fails. The
`by:` line matters. An AI may question a decision made by another AI, but it has to ask
before it undoes one of yours.

If a commit changes code and has no decision note, git stops it:

![Git stops a commit and asks for a decision note, or for the line "Decision: none" with a reason](docs/commit.svg)

The AI then writes the note, or puts `Decision: none - typo fix` in the commit message. The
check also stops commits when `STATE.md` is 10 commits old, or when a note seems to contain
a password or key.

## Things that don't change

You can tell every AI on the project how you like to work, whichever one you're using.
Write it in your own words:

> Add a working style: write like a human, short sentences, no buzzwords

> Add a working style: change as little code as possible, and ask when something is unclear

The AI puts your text under `## Working styles` in `AGENTS.md` as you wrote it, so it still
applies after a switch. You can also edit that part yourself. Keep it outside the marked
section, and keep it short, because it's loaded in every session. Everyone who uses the repo
gets it.

## Working in a team

If not everyone on the project wants SwitchMind, keep it to yourself:

> Set up SwitchMind just for me

| | Shared | Just for me |
|---|---|---|
| Notes and rules | in git, for everyone | only on your computer |
| AI tools of your teammates | follow the rules too | don't notice anything |
| Commit check | on | none, so your commit messages stay as they are |

It remembers this for updates. It uses files that the tools read but git ignores, through
`.git/info/exclude`, so not even `.gitignore` changes. Things to know:

- Nothing backs up the notes. `git clean -fdx` deletes them, and a new clone starts empty.
- It writes private files for Claude Code, Codex, Cursor and GitHub Copilot. So far only
  Codex was seen loading its file. The others follow each tool's documentation.
- Gemini CLI has no private file for this, so start there with "Read .ai/rules.md and
  follow it".
- It isn't possible in a project that already shares SwitchMind in git.

## What ends up in your project

```
AGENTS.md            the rules, in a marked section. Your working styles go here too
CLAUDE.md            two lines that load the rules and STATE.md, if you had no CLAUDE.md
.ai/
  PROJECT.md         the idea, constraints and architecture
  STATE.md           what works, what's in progress, what's next
  decisions/         one short file per decision or failed attempt
  fresh-eyes.md      what a new AI has to check
  fresh-eyes.sh      the scan it runs
  commit-check.sh    runs before each commit
```

That's the shared setup. "Just for me" has no commit check and leaves `AGENTS.md` and
`CLAUDE.md` alone. [Its files](docs/how-it-works.md#personal-mode) are different.

[docs/how-it-works.md](docs/how-it-works.md) has the rest, including what to do when an AI
ignores the notes.

## Token cost

About 1,200 to 1,800 tokens per session, measured on a sample project with 30 decisions:

| | Tokens |
|---|---|
| Rules | 610 to 850 |
| `STATE.md` | 200 to 300 |
| Each decision title | 13 to 20 |

Writing a note takes another 70 to 100. A switch adds roughly 450 to 650 for the
instructions, plus whatever it takes to read the changes. That part, and keeping
`STATE.md` current during long tasks, hasn't been measured. While the plugin is installed
it adds up to about 100 tokens per session. The scan and the commit check are plain shell
scripts and use none, apart from the output the AI reads.

## Before you rely on it

- The commit check can tell that a reason exists, not that it's a good one. Say "Catch up
  the project notes" now and then to find decisions that were missed.
- Git doesn't copy hooks, so run the setup again in each new clone to turn on the commit
  check. Without it, commits just aren't checked.
- Husky and other hook managers can switch the check off if you add them later. Run the
  setup again and it tells you whether the check is on.
- The notes are as public as your repo. To keep them private, set it up just for you.
  If they're already committed, add `.ai/` to `.gitignore` and run
  `git rm -r --cached .ai`. Older commits will still have them.
- The password check knows the common kinds of keys, not all of them.
- It's made for one AI at a time. With several people or AIs on different branches,
  `STATE.md` can conflict.
- Updates replace the marked section in `AGENTS.md`. Keep your own rules outside it.
- Gemini CLI reads `GEMINI.md`, so add the line `@./AGENTS.md` to that file.
- Copilot reads both `AGENTS.md` and `CLAUDE.md` and may load the rules twice. If nobody on
  the project uses Claude Code, you can delete `CLAUDE.md`.

## Remove it

Say "Remove SwitchMind", or run `sh setup.sh remove` in your project. Your notes stay in
`.ai/`. If one of your own files still has a line to delete, it tells you which file.

## Status

Version 0.4.0, and still new. The scripts have tests, including for a switch in the middle
of a task, but **a switch between two real AIs hasn't been tested yet**. If you try one,
please [open an issue](https://github.com/kavinraja10/switchmind/issues) and say how it
went.

Installing was tested with Claude Code 2.1.354, Codex 0.179.0, GitHub Copilot CLI 1.0.129,
Gemini CLI 0.74.1 and the `skills` installer 1.12.1.

## Similar projects

- [context-bridge](https://github.com/serdardb/context-bridge) and
  [Carryover](https://github.com/carryover-dev/carryover) carry over the last session
  instead of the project.
- [Keep the Why](https://github.com/oliver-zehentleitner/keep-the-why) records the reasons
  behind a codebase, with a linter and a dashboard.
- [claude-mem](https://github.com/thedotmack/claude-mem) records what your AI does and
  makes it searchable.

## License

[MIT](LICENSE)
