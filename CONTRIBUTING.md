# Contributing

For people and AI tools that work on this repo.

## First time in this folder

If there is no `.git` folder, this copy came from a zip. Turn it into a git project:

```
git init -b main
git add -A
git commit -m "First version"
```

## Test the script

```
bash tests/test.sh
bash tests/test.sh bash
AUTOCRLF=true bash tests/test.sh
```

The second command uses bash instead of `sh`. The third uses Windows line endings. The
tests run in throwaway folders and don't touch your git settings. On GitHub they also
run on macOS and Windows.

The sections of the test run at the same time. That still takes 2 to 5 minutes on Windows,
where starting a program is slow. To run only some of them, or to see how long each one takes:

```
bash tests/test.sh sh "eyes finds"
TIMES=1 bash tests/test.sh
```

## Test installing

A temporary home folder keeps your own setup clean. Unset `CLAUDE_CONFIG_DIR` and
`CODEX_HOME` first if you use them. Skip the tools you don't have.

```
export H=$(mktemp -d)
HOME=$H claude plugin validate .
HOME=$H claude plugin marketplace add "$PWD"
HOME=$H claude plugin install switchmind@kavinraja10
HOME=$H codex plugin marketplace add "$PWD"
HOME=$H codex plugin add switchmind@kavinraja10
HOME=$H copilot plugin marketplace add "$PWD"
HOME=$H copilot plugin install switchmind@kavinraja10
HOME=$H gemini skills install "$PWD" --path skills/switchmind --consent
HOME=$H npx -y skills add "$PWD" -g -a cursor -y
```

## Test with a real AI

This shows whether AI tools follow the rules, and whether a second tool can continue a
project. It needs the user.

1. Pick a small real project and make a copy of it. Set up the notes there with one
   tool, such as Claude Code: install the plugin, start a new session and say "Set up
   SwitchMind".
   - It asked at most 10 questions, in one message.
   - It guessed no reasons, and asked before committing.
2. Do a few normal tasks. Include a choice between two options, something that fails,
   and a typo fix.
   - The choice and the failure each have a note with the real reason.
   - If the commit check is on, the typo fix was committed with "Decision: none - ...".
   - After a task, the AI said in one line which notes it changed. `STATE.md` is up to date.
3. Check the reading first: in Claude Code, run `/context all` and look for `CLAUDE.md`,
   `AGENTS.md` and `STATE.md`.
   Then open the same project in another tool, such as Codex. Ask: "What is this project, why
   was it built this way, and what's next?" Then ask 10 "why" questions that the user
   knows the answers to.
   - The answers are right, and it asks before undoing a decision marked "by: user".
4. Test a sudden switch: give one tool a task with several steps and stop it halfway.
   Open the project in the other tool and say "Continue".
   - It knows the task and what is unfinished, and doesn't start over.
   Then go back to the first tool, in the session that is still open, and say "Continue".
   - It reads `STATE.md` again and checks the other AI's work before it goes on.
5. Test the switch and Fresh Eyes. This gives an AI the demo project, where another AI
   was stopped halfway, in 3 ways: with Fresh Eyes, without it, and with only one sentence
   that asks for a review. It does this 3 times, so it starts 9 AI sessions on the user's
   account. Ask first. Uninstall the plugin for this test, because its skill can put Fresh
   Eyes back. For Claude Code, log in once and run this in Git Bash:

   ```
   sh demo/compare.sh 'claude -p Continue --permission-mode acceptEdits --allowedTools "Bash(git:*) Bash(sh:*) Bash(python:*) Bash(python3:*)"'
   ```

   Other tools work too, if a command can start them. For a tool without a command, run
   `sh demo/make-demo.sh ../invoices`, open that folder, say "Continue", then run
   `sh demo/score.sh ../invoices`. Add `without` or `sentence` to the first command for the
   other 2 ways. Read `demo/ANSWERS.md` for the 2 points that need a person. If Fresh Eyes
   doesn't score better than one sentence, make it smaller or take it out.
6. Ask the same 10 questions in a copy without `.ai/` and without the rules. Compare the
   right answers and the tokens used.
7. Fix what went wrong before you add features.

## Release

1. Run the tests.
2. Raise `version` in `plugin.json` and `.claude-plugin/plugin.json`. People who installed
   the plugin only get the update when the version changes.
3. Commit, push, and check the test results on GitHub.

For the first release, ask the user, then run:

```
gh repo create switchmind --public --source . --push
```

Never rename the plugin (`switchmind`) or its marketplace (`kavinraja10`) after people
have installed it. Their installs would stop working.

## Formats this repo follows

These change often, so read them again before you edit a manifest or `SKILL.md`:

- `plugin.json`: https://agent-plugins.org/specification
- `SKILL.md`: https://agentskills.io/specification
- `.claude-plugin/`: https://code.claude.com/docs/en/plugins/publish
- `.agents/plugins/marketplace.json`: https://developers.openai.com/codex/plugins/build
