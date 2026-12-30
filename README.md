# SwitchMind

![A head with its top open. One brain, labelled Claude Code, floats out. Another, labelled Codex, drops in. A page of notes stays inside the head.](docs/mind.svg)

Switch a project from one AI coding tool to another without explaining it again.

SwitchMind keeps the project's notes in git: what it is, what was decided and why, and what is
in progress. Every AI tool can read them.

- **Easy to switch:** open the project in another tool and say "Continue". It goes on where the
  last one stopped, and doesn't need the plugin.
- **Uses few tokens:** about 1,200 to 1,800 per session, measured on a project with 30 decisions
  ([details](docs/how-it-works.md#token-cost)).
- **Small:** one shell script and some Markdown. There's no server and no account.

## Quick start

You need git, and a project that uses it. This example starts in Claude Code and goes on in
Codex. For other tools, see the [setup guide](#setup-guide).

1. Install the plugin:

   ```
   claude plugin marketplace add kavinraja10/switchmind
   claude plugin install switchmind@kavinraja10
   ```

2. Open your project, start a new session and say:

   > Set up SwitchMind

3. Work as usual. When you want to switch, open the same project in Codex and say:

   > Continue

Codex doesn't need the plugin for this, because the notes and rules are in your project.

## Setup guide

### 1. Install

Install it in one of your tools. That is enough for the whole project.

| Tool | Commands |
|---|---|
| Claude Code | `claude plugin marketplace add kavinraja10/switchmind`<br>`claude plugin install switchmind@kavinraja10` |
| Codex | `codex plugin marketplace add kavinraja10/switchmind`<br>`codex plugin add switchmind@kavinraja10` |
| GitHub Copilot CLI | `copilot plugin marketplace add kavinraja10/switchmind`<br>`copilot plugin install switchmind@kavinraja10` |
| Cursor, Gemini CLI and most others | `npx skills add kavinraja10/switchmind` (needs Node.js) |

On Windows you also need [Git for Windows](https://gitforwindows.org).

<details>
<summary>Install from a local folder, or without a plugin</summary>

For a local copy, use the folder's path instead of `kavinraja10/switchmind` in the commands
above.

To skip the plugin, download [setup.sh](skills/switchmind/scripts/setup.sh) and run
`sh setup.sh` inside your project. PowerShell doesn't know `sh`, so go through git there:

```
git -c "alias.x=!sh 'C:/path/to/setup.sh'" x
```

The script then prints a sentence to paste into your AI tool, so that it fills in the notes.

</details>

### 2. Set up your project

Start a new session in your project and say "Set up SwitchMind". The AI then:

1. asks if it's only for you or for everyone who uses the repo (see [Teams](#teams))
2. adds the [files](#what-ends-up-in-your-project) to your project
3. reads your code and fills in the notes, and asks you for reasons it can't find
4. shows you what it added. In a shared setup, it asks before it commits

If you use Gemini CLI in a shared setup, add the line `@./AGENTS.md` to your `GEMINI.md`.

### 3. Check that it works

Start another new session, in any of your tools, and ask:

> What is this project, why was it built this way, and what's next?

The answer should match your notes. If it doesn't, see
[If the AI doesn't read the notes](docs/how-it-works.md#if-the-ai-doesnt-read-the-notes).

### Later

- To update the rules in a project, update the plugin and say "Set up SwitchMind" again. Your
  notes stay as they are.
- In a shared setup, anyone who clones the project gets the notes and rules with it.
- You can uninstall the plugin after the setup. You only need it again to update, catch up on
  notes, add working styles, or remove SwitchMind.

## Switching

Work as you normally do. The AI keeps the notes up to date and tells you in one line which ones
it changed. To switch, open the project in the other tool and say "Continue".

In this example, Claude did two of three parts and Codex did the third:

```
Claude     Add by_month: the total per month
           Add export_csv: date, category and rupees

STATE.md   last AI: Claude Code (Claude Opus), checked up to 3e7a879
           Done: 1, 2. Now: 3

Codex      > Continue
           Add over_budget tests
           Add monthly over_budget calculation
```

You can switch at any moment, also after a usage limit. To go back, say "Continue" in the first
tool, even in a session you left open.

## Checking the last AI's work

After a switch, the new AI first runs a scan. It lists work that the notes don't mention yet,
skipped tests, hidden errors and code that only fits the tests:

![Output of the takeover scan: a new file the notes don't mention, a skipped test, a check that was removed, and a price that only works for the value in the test](docs/scan.svg)

The AI then runs the tests, fixes small problems and asks you about bigger ones. You can try it
on the [demo project](demo/make-demo.sh).

## Decisions

When you choose between options, or something fails, the AI writes a short note:

```
# SQLite for local storage
status: active
by: user
why: must run offline on one machine; no DB server to maintain
rejected: Postgres (needs server); JSON files (concurrent writes corrupted file)
revisit if: more than one machine writes to the same DB
where: src/store/db.py
```

The next AI can see why something was done. It asks you before it undoes a decision marked
`by: user`.

### Commit check (optional)

Say "Turn on the SwitchMind commit check" if you want git to ask for a note or a reason with
each code change:

![Git stops a commit and asks for a decision note, or for the line "Decision: none" with a reason](docs/commit.svg)

For a small change, the AI writes `Decision: none - typo fix` in the commit message. The check
also looks for passwords in the notes, and for a `STATE.md` that is out of date.

## Working styles

Tell every AI on the project how you like to work, in your own words:

> Add a working style: write like a human, short sentences, no buzzwords

> Add a working style: change as little code as possible, and ask when something is unclear

Your text goes under `## Working styles` in `AGENTS.md`, exactly as you wrote it, and still
applies after a switch. Keep it short, because it's loaded in every session.

## Teams

In a shared setup, the notes and rules are in git, so everyone's AI tools use them. To use it
without changing anything for your team, say:

> Set up SwitchMind just for me

| | Shared | Just for me |
|---|---|---|
| Notes and rules | in git, for everyone | only on your computer |
| AI tools of your teammates | follow the rules too | don't notice anything |
| Commit check | optional | none |

With "just for me", git ignores the notes, so make your own backup. More about
[personal mode](docs/how-it-works.md#personal-mode).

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
  commit-check.sh    only if you turned on the commit check
```

This uses about 1,200 to 1,800 tokens per session
([details](docs/how-it-works.md#token-cost)).

## Good to know

- The notes are as public as your repo, so keep passwords out of them.
- It's made for one AI at a time. If people work on different branches, `STATE.md` can have a
  merge conflict.
- Updates replace the marked section in `AGENTS.md`. Keep your own rules outside it.
- Say "Catch up the project notes" now and then to add decisions that were missed.

[How it works](docs/how-it-works.md) has the details, and help if an AI doesn't read the notes.

## Remove it

Say "Remove SwitchMind", or run `sh setup.sh remove` in your project. Your notes stay in
`.ai/`. If one of your own files still has a line to delete, it tells you which file.



## License

[MIT](LICENSE)
