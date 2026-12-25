# Working on this repo

This is the source of the switchmind plugin. The only real code is
`skills/switchmind/scripts/setup.sh`.

- Run `bash tests/test.sh` after every change. When you fix a bug, add a test for it.
- This repo doesn't use SwitchMind itself. Never run `setup.sh` here, only in a throwaway
  project. A test fails if `.ai/` gets into git.
- Keep `setup.sh` and the check in plain `sh`: no bash features, no Python.
- The rules text in `setup.sh` is loaded in every session of everyone who uses this.
  Keep it short. A test fails above 2,500 characters.
- Ask the user before you publish, push, or change the plugin's name.
- To set up notes in another project, run this `setup.sh` from inside that project.
- Read CONTRIBUTING.md before you test installs, test with a real AI, or release.
