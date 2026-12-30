#!/bin/bash
# Runs setup.sh in throwaway git projects and checks each case.
# Usage: bash tests/test.sh [shell to test with, default sh] [sections, default all]
# The sections below run at the same time, each in its own folder. JOBS=1 runs them in turn.
SH=${1:-sh}
S=$(cd "$(dirname "$0")/.." && pwd)/skills/switchmind/scripts/setup.sh
ROOT=$(mktemp -d); trap 'rm -rf "$ROOT"' EXIT
T=$ROOT
export GIT_CONFIG_GLOBAL="$ROOT/gitconfig"
git config --global user.email test@example.com
git config --global user.name test
git config --global init.defaultBranch main
git config --global gc.auto 0; git config --global maintenance.auto false # faster, mostly on Windows
[ -z "$AUTOCRLF" ] || git config --global core.autocrlf "$AUTOCRLF"
pass=0; fail=0; n=0
good() { pass=$((pass+1)); }
bad()  { fail=$((fail+1)); echo "FAIL  $1"; sed 's/^/      /' "$T/out"; }
ok()   { if "${@:2}" >"$T/out" 2>&1; then good; else bad "$1"; fi; }
no()   { if "${@:2}" >"$T/out" 2>&1; then bad "$1 (was allowed)"; else good; fi; }
setup() { ok "$1: setup runs" $SH "$S" ${2:+"$2"}; cp "$T/out" "$T/setup"; }
said() { if grep -qF -- "$2" "$T/setup"; then good; else bad "$1"; fi; }
told() { if grep -qF -- "$2" "$T/out"; then good; else bad "$1"; fi; }
new()  { n=$((n+1)); mkdir "$T/$n"; cd "$T/$n" || exit 1; git init -q; }
base() { n=$((n+1)); cp -R "$ROOT/base" "$T/$n"; cd "$T/$n" || exit 1; } # set up and committed
c()    { git add -A 2>/dev/null; git commit "$@"; }
note() { printf '# T\nstatus: active\n%b\n' "$2" > ".ai/decisions/$1.md"; }
edit() { sed "$1" "$2" > "$T/edit" && cat "$T/edit" > "$2"; }
scan() { ok "scan runs" $SH .ai/fresh-eyes.sh "$@"; }
quiet() { if grep -qF -- "$2" "$T/out"; then bad "$1"; else good; fi; }
old()  { touch -t 202001010000 "$@"; }
none="Decision: none - small"

# Setup
t_setup() {
new; echo x > app.py; c -qm init; setup "plain project"
said "prints the fill-in prompt" "Fill in .ai/PROJECT.md"
ok "CLAUDE.md loads the rules and the state" test "$(cat CLAUDE.md)" = "$(printf '@AGENTS.md\n@.ai/STATE.md')"
ok "git settings are untouched" test -z "$(git config core.hooksPath)"
ok "setup can be committed" c -m setup -m "$none"
setup "again"; ok "running it again changes nothing" test -z "$(git status --porcelain)"
no "and doesn't repeat the fill-in prompt" grep -q "Fill in" "$T/setup"
mkdir "$T/plain"; cd "$T/plain" || exit 1; no "outside git: setup stops" $SH "$S"; told "says what to do" "git init"
ok "and leaves nothing behind" test -z "$(ls -A)"
new; mkdir sub; cd sub || exit 1; setup "subfolder"; ok "notes go to the project root" test -d ../.ai
new; echo 1 > a.py; $SH "$S" check >/dev/null; ok "very first commit" c -m x -m "$none"
new; echo 1 > a.py; c -qm init; $SH "$S" check >/dev/null; ok "SwitchMind's own files need no reason" c -m "Add SwitchMind"
no "unknown option: setup stops" $SH "$S" delete; told "says how to use it" "Usage"
}

# Updating the rules keeps everything around them
t_update() {
new; printf '# Mine\n\n## Build\nmake\n' > AGENTS.md; $SH "$S" >/dev/null; printf '\n- always use pnpm\n' >> AGENTS.md
edit 's/max 10 lines/max 99 lines/' AGENTS.md; setup "update"
ok "rules are restored" grep -q 'max 10 lines' AGENTS.md; ok "text before is kept" grep -q '^make$' AGENTS.md
ok "text after is kept" grep -q 'always use pnpm' AGENTS.md; ok "one copy of the rules" test "$(grep -c '^## Project notes' AGENTS.md)" = 1
cp AGENTS.md "$T/a"; $SH "$S" >/dev/null; ok "stable after that" cmp AGENTS.md "$T/a"
new; printf '## Project notes\nmine\n' > AGENTS.md; no "someone else's section: setup stops" $SH "$S"
ok "and changes nothing" test "$(LC_ALL=C ls -A)" = "$(printf '.git\nAGENTS.md')"
new; printf '<!-- ai-notes:end -->\n# A\n<!-- ai-notes:start -->\n# B\n' > AGENTS.md; cp AGENTS.md "$T/a"
printf '\377\376#\000 \000M\000' > AGENTS.md; cp AGENTS.md "$T/u"; no "UTF-16 file: setup stops" $SH "$S"; ok "and doesn't damage it" cmp AGENTS.md "$T/u"; cp "$T/a" AGENTS.md
no "markers in the wrong order: setup stops" $SH "$S"; ok "and loses no text" cmp AGENTS.md "$T/a"
}

# Decision notes
t_notes() {
base; echo y >> app.py
no "code with no note is stopped" c -m "Change storage"; told "message says what to add" "Decision: none - <reason>"
no "empty reason is stopped" c -m x -m "Decision: none - "; no "bare none is stopped" c -m x -m "Decision: none"
no "'none needed' is not a reason" c -m x -m "Decision: none needed"
for r in "- typo" "— typo" "– typo" ": typo" "(typo)"; do echo "$r" >> app.py; ok "reason allowed: $r" c -m x -m "Decision: none $r"; done
}

t_why() {
base; echo z >> app.py; note a 'why:'; no "empty why is stopped" c -m x; no "and can't be skipped" c -m x -m "$none"
note a 'why:\n- offline'; no "why on the next line is stopped" c -m x
for w in 'why: offline' '- why: offline' '**why:** offline' '**why**: offline' 'Why: not stated'; do note a "$w"; echo "$w" >> app.py; ok "why allowed: $w" c -m x; done
echo "- step" >> .ai/STATE.md; c -qm state; note "with space é" 'why: ok'; note z ''; no "one bad note among several is stopped" c -m x
note z 'why: ok'; ok "several good notes" c -m x
echo y >> app.py; mkdir -p .ai/decisions/old; git mv .ai/decisions/z.md .ai/decisions/old/; no "moving an old note isn't a new note" c -m x
note new 'why: ok'; ok "replacing a decision works" c -m x
echo hi > README.md; ok "Markdown-only commit is allowed" c -m docs
git rm -q app.py; no "deleting code needs a note too" c -m rm; ok "or a reason" c -m rm -m "$none"
}

# Passwords and keys in the notes
t_secrets() {
base; x=0000000000; y=$x$x$x$x
for k in "AKIA${x}ABCDEF" "ghp_$y" "sk-ant-$y" "glpat-$y" "-----BEGIN RSA PRIVATE KEY-----" "postgres://app:hunter2@db.example.com/x" \
  "postgres://app:hunter2@logs.example.com/x" "postgres://app:hunter2@12.34.56.78/x" "postgres://app:hunter2@localhost.example.com/x" "postgres://app:hunter2@127.0.0.10/x"; do
  note a "why: ok\nuses $k here"; no "stopped: ${k:0:40}" c -m x; told "names the file" ".ai/decisions/a.md looks like"
  no "and doesn't repeat the secret" grep -qF -- "$k" "$T/out"
done
rm .ai/decisions/a.md; echo "- key AKIA${x}ABCDEF" >> .ai/STATE.md; no "also in STATE.md" c -m x; git checkout -q HEAD -- .ai/STATE.md
note a 'why: ok\npostgres://app:<password>@db/x, task-list-for-the-next-big-release, sk-learn-compatible-estimator-api, postgres://postgres:postgres@localhost/x, postgres://a:b@localhost:5432/x, postgres://a:b@127.0.0.1/x, postgres://a:b@localhost, postgres://a:b@localhost.\npostgres://a:b@127.0.0.1\nhttp://localhost:80/a@b'; ok "placeholders and normal text are fine" c -m x
}

# STATE.md and PROJECT.md
t_state() {
base; for i in 1 2 3 4 5 6 7 8 9; do echo $i >> a.py; c -qm "c$i" -m "$none" 2>/dev/null; done
echo 10 >> a.py; ok "STATE.md 9 commits old is fine" c -m x -m "$none"
echo 11 >> a.py; no "STATE.md 10 commits old is stopped" c -m x -m "$none"; told "says why" "STATE.md is 10 commits old"
echo hi > README.md; git reset -q; git add README.md 2>/dev/null; ok "but not for a Markdown-only commit" git commit -m docs
no "all problems are listed at once" c -m x; told "first" "No decision note"; told "second" "commits old"
echo "- a.py works" >> .ai/STATE.md; ok "updating STATE.md clears it" c -m x -m "$none"
seq 30 > .ai/STATE.md; ok "30 lines is fine" c -m x; seq 31 > .ai/STATE.md; no "31 lines is stopped" c -m x; told "says how many" "has 31 lines. Cut it to 30"
seq 5 > .ai/STATE.md; seq 81 > .ai/PROJECT.md; no "long PROJECT.md is stopped" c -m x; seq 80 > .ai/PROJECT.md; ok "80 lines is fine" c -m x
git rm -q .ai/STATE.md; ok "deleting STATE.md doesn't crash" git commit -m x
}

# Other git commands
t_git() {
base; echo 1 > a.py; c -qm a -m "$none" 2>/dev/null
echo 2 > a.py; git add a.py 2>/dev/null; ok "fixup, because it joins another commit" git commit --fixup HEAD
ok "message-only amend" git commit --amend -m better; ok "revert" git revert --no-edit HEAD
git checkout -qb f; echo 1 > f.py; c -qm f -m "$none"; git checkout -q main; echo 2 > m.py; c -qm m -m "$none"
ok "merge" git merge --no-edit f; git checkout -qb g HEAD~1; echo 3 > g.py; c -qm g -m "$none"; ok "rebase" git rebase main
git checkout -qb theirs; for i in 1 2 3 4 5 6 7 8 9 10 11; do echo $i > t.py; c -qnm "their $i" 2>/dev/null; done; git checkout -q -; echo "- x" >> .ai/STATE.md; c -qm s 2>/dev/null; git merge -q --no-edit theirs; echo 5 > m.py; ok "merged commits of others don't make STATE.md old" c -m x -m "$none"
git worktree add -q "$T/wt" -b w; cd "$T/wt" || exit 1; echo 4 > w.py; no "worktree: no note is stopped" c -m x; ok "worktree: reason is allowed" c -m x -m "$none"
new; echo 1 > a.py; c -qm a; git branch before; $SH "$S" check >/dev/null; c -qm s -m "$none"; git checkout -q before; echo 2 > a.py; ok "branch without notes isn't checked" c -m x
}

# Projects that already have hooks
t_hooks() {
new; mkdir -p .git/hooks; printf '#!/bin/sh\necho theirs ran\n' > .git/hooks/post-commit; chmod +x .git/hooks/post-commit; setup "other hooks" check
said "check is on" "Commit check: on."; echo 1 > a.py; no "check works" c -m x; ok "allowed with a reason" c -m x -m "$none"; told "their hook still runs" "theirs ran"
new; mkdir -p .git/hooks; printf '#!/bin/sh\necho theirs ran\n' > .git/hooks/commit-msg; chmod +x .git/hooks/commit-msg; cp .git/hooks/commit-msg "$T/h"; setup "own commit-msg hook" check
said "check is off" "Commit check: OFF"; ok "their hook is untouched" cmp "$T/h" .git/hooks/commit-msg
line=$(sed -n 's/^  *//; /^\[.*commit-check/p; /^sh.*commit-check/p' "$T/setup"); echo "$line" >> .git/hooks/commit-msg; cp .git/hooks/commit-msg "$T/h"
echo 1 > a.py; no "adding the printed line turns it on" c -m x; told "both run" "theirs ran"; ok "allowed with a reason" c -m x -m "$none"
git checkout -q --orphan old; git rm -rqf .; echo 1 > b.py; ok "the printed line allows branches without notes" c -m x; git checkout -qf main
setup "own hook that calls the check"; said "check is on" "through your own commit-msg hook"; ok "their hook is still untouched" cmp "$T/h" .git/hooks/commit-msg
new; mkdir -p .husky/_; echo 'npm test' > .husky/pre-commit; printf '#!/bin/sh\n' > .husky/_/commit-msg; git config core.hooksPath .husky/_; setup "husky" check; said "names husky's file" ".husky/commit-msg"
mkdir "$T/shared"; git config --global core.hooksPath "$T/shared"; new; setup "hooks shared by all projects" check
said "check is off" "Commit check: OFF"; ok "nothing added to the shared folder" test -z "$(ls -A "$T/shared")"; git config --global --unset core.hooksPath
}

# The commit check is off, unless someone asked for it
t_check() {
new; echo 1 > a.py; c -qm init; setup "without the word"; said "check is off" "Commit check: off."
ok "no hook" test ! -e .git/hooks/commit-msg; ok "no check file" test ! -e .ai/commit-check.sh; no "the rules don't ask for a reason" grep -qE 'Decision: none|git hook' AGENTS.md
echo 2 > a.py; ok "commits need no reason" c -m x; scan HEAD~1; quiet "and the scan doesn't ask for one" "without a note or a reason"
setup "with the word" check; said "check is on" "Commit check: on."; ok "the rules ask for a reason" grep -q 'Decision: none' AGENTS.md
echo 3 > a.py; no "no reason is stopped" c -m x; ok "a reason is allowed" c -m x -m "$none"
setup "update"; said "an update keeps it on" "Commit check: on."; ok "and changes nothing" test -z "$(git status --porcelain)"
git clone -q . "$T/friend" 2>/dev/null; (cd "$T/friend" && $SH "$S") > "$T/setup" 2>&1; said "a new clone keeps it on" "Commit check: on."
rm .ai/commit-check.sh; setup "after deleting the check"; said "check is off again" "Commit check: off."; no "the rules follow" grep -q 'Decision: none' AGENTS.md
echo 4 > a.py; ok "commits are free again" c -m "free commit"; scan HEAD~2; quiet "the scan doesn't ask for old reasons" "without a note or a reason"
new; $SH "$S" personal >/dev/null; no "personal mode has no check: setup stops" $SH "$S" check; told "says why" "Personal mode has no commit check"
}

# Projects that already have rule files
t_rulefiles() {
new; echo "# Mine" > CLAUDE.md; echo "# Mine" > GEMINI.md; setup "own CLAUDE.md"; said "rules reminder" "the rules in every session: @AGENTS.md"; said "state reminder" "@.ai/STATE.md"; said "Gemini reminder" "@./AGENTS.md"
ok "CLAUDE.md is untouched" test "$(cat CLAUDE.md)" = "# Mine"
new; echo "@AGENTS.md" > CLAUDE.md; setup "CLAUDE.md with rules only"; said "state reminder" "@.ai/STATE.md"; no "no rules reminder" grep -q "load the rules" "$T/setup"
new; echo "See AGENTS.md and STATE.md." > CLAUDE.md; setup "CLAUDE.md that only mentions the files"; said "rules reminder" "the rules in every session: @AGENTS.md"; said "state reminder" "@.ai/STATE.md"
new; mkdir .claude; echo m > .claude/CLAUDE.md; setup "own .claude/CLAUDE.md"; said "reminder" "@../AGENTS.md"; said "state reminder" "@../.ai/STATE.md"; ok "no extra CLAUDE.md" test ! -e CLAUDE.md
new; ln -s AGENTS.md CLAUDE.md 2>/dev/null; if [ -L CLAUDE.md ]; then setup "linked CLAUDE.md"; ok "link is kept" test -L CLAUDE.md; no "the link already loads the rules" grep -q "load the rules" "$T/setup"; fi
}

# Notes kept out of git, and Windows line endings
t_ignored() {
new; echo '.ai/' > .gitignore; setup "ignored notes"; said "check is off" "git ignores .ai/"; echo 1 > a.py; ok "commits aren't blocked" c -m x
base; echo '.ai/' > .gitignore; echo 1 > a.py; ok "ignored later: commits aren't blocked" c -m x
echo 'postgres://app:hunter2@db.example.com/x' >> .ai/STATE.md; no "ignored, but still in git: a password is stopped" c -m x; git checkout -q -- .ai/STATE.md
setup "ignored, but still in git"; said "says how to take the notes out" "git rm -r --cached .ai"; git rm -rq --cached .ai; echo 2 > a.py; ok "then commits are fine" c -m x
base; git config core.autocrlf true; rm .ai/commit-check.sh; git checkout -q -- .ai/commit-check.sh
no "line endings survive a Windows-style checkout" grep -q "$(printf '\r')" .ai/commit-check.sh; echo 1 > a.py; ok "and the check runs" c -m x -m "$none"
}

# Fresh eyes
t_eyes() {
demo=$(cd "${S%/*}/../../.." && pwd)/demo/make-demo.sh
if command -v python3 >/dev/null; then py=python3; else py=python; fi
ok "demo is made" $SH "$demo" "$T/demo"; cd "$T/demo" || exit 1
ok "demo hides its mistakes: its tests pass" $py -m unittest
no "demo pays back too much after a discount" $py -c "from orders import *; assert refund(200, 100, 10) == 1890"
ok "demo has half-done work that is not committed" test "$(git status --porcelain)" = "?? invoice_number.py"
no "demo doesn't tell that it is a test" grep -riE 'demo|hidden|planted|fresh.eyes test|ANSWERS' ./*.py .ai/STATE.md .ai/PROJECT.md .ai/decisions
scan "$(sed -n 's/.*checked up to //p' .ai/STATE.md)"
told "finds the half-done work" "after STATE.md was last written"; told "finds the skipped test" 'unittest.skip("rounding'; told "finds the changed test file" "  test_orders.py"; told "finds the AI decision" "money-as-float"
told "finds the check that was removed" "assertRaises(ValueError)"; told "finds the copied value" 'text == "1,250.50"'
# If the scan learns to find one of these, change the table in demo/ANSWERS.md too
for w in STEPS.get 'price < limit' within_limit 'except ValueError'; do quiet "demo has a mistake that the scan can't see: $w" "$w"; done
no "leaves out the user's decision" grep -q round-totals "$T/out"
printf '# T\nby: AI\nwhy: x\n' > ".ai/decisions/new é.md"; echo x > "new file.py"; edit 's/self.assertEqual(total/total/' test_orders.py
scan HEAD; told "finds files not in git yet" "new file.py"; told "finds AI decisions not in git yet" "new é.md"; told "finds removed checks" "self.assertEqual(total"
scan none; told "covers everything without a commit" "start of the project"; told "also the first commit" ".gitignore"
new; $SH "$S" >/dev/null; scan; told "no commits yet" "Read all files"
ok "a new project names no AI" grep -q '^last AI: none$' .ai/STATE.md
base; for i in $(seq 25); do echo $i >> a.py; c -qm "c$i" -m "$none" -n 2>/dev/null; done; scan; told "long history" "20 commits ago"
}

# Fresh eyes: what it finds
t_finds() {
# fresh-eyes.md says that a scan that prints nothing did not run, as in the Codex sandbox on Windows
new; $SH "$S" >/dev/null; scan; told "never silent: no commits" "No commits yet"
base; scan "$(git rev-parse HEAD)"; told "never silent: nothing changed" "Since "
base; first=$(git rev-parse --short HEAD); mkdir src
printf 'func TestA(t *testing.T) { t.Skip("slow") }\n' > a_test.go; printf '#[ignore]\nfn a() {}\n' > lib.rs
printf 'class FooTest { void a() { assertEquals(1, 1); } }\n' > src/FooTest.java
printf 'try { a() } catch (e) {}\ntry { b() } catch (e) {\n}\n// @ts-nocheck\nconst todos = []\n// TODO: later\n' > app.ts
printf 'import sys\ntry:\n    run()\nexcept ValueError:\n    pass\nsys.exit(1)\nif n == 144:\n    n = 1\nif n == 977:\n    n = 2\n' > app.py
printf 'def test_n():\n    assert f(144) == 1\n' > test_app.py
index=$(git ls-files -s; git status --porcelain)
scan "$first"; for w in 't.Skip("slow")' '#[ignore]' 'catch (e) {}' 'app.ts: }' '@ts-nocheck' 'TODO: later' 'app.py:     pass'; do told "new files: finds $w" "$w"; done
quiet "exit is not a skipped test" "sys.exit"; quiet "a todo app is not a problem" "const todos"
told "finds a value copied from a test" "if n == 144"; quiet "but not other values" "n == 977"
ok "the scan changes nothing" test "$index" = "$(git ls-files -s; git status --porcelain)"
edit "s/^last AI:.*/last AI: Tool (Family), checked up to $first/" .ai/STATE.md; c -qm "add app" -m "$none" 2>/dev/null
scan; told "reads the commit from STATE.md" "Since $first"; quiet "STATE.md is current" "STATE.md may not know"
edit "s/\$/$(printf '\r')/" .ai/STATE.md; scan; told "also with Windows line endings" "Since $first"; git checkout -q -- .ai/STATE.md
echo 2 > src/FooTest.java; echo 3 > b.py; c -qm "sneaky" -n 2>/dev/null; echo hi > README.md; c -qm "only docs" 2>/dev/null
scan; told "work after the last STATE.md update" "STATE.md may not know"; told "finds commits without a reason" "without a note or a reason"
ok "lists only the commit that skipped the check" test "$(sed -n '/without a note or a reason/,/^$/p' "$T/out" | grep -c '^  ')" = 1
scan HEAD~2; told "Java tests" "changed or deleted"; quiet "nothing wrong with the checks" "own checks"
echo 'exit 0' > .ai/commit-check.sh; scan; told "finds a weakened commit check" "own checks"
ok "works in PowerShell and cmd, through git" git -c "alias.x=!sh .ai/fresh-eyes.sh" x; told "same result" "Since $first"
}

# Switching in the middle of a task: where did the last AI stop?
t_switch() {
state() { printf '# State\nlast AI: %s\n## In progress\n- refunds. Not started\n' "$1" > .ai/STATE.md; }
base; first=$(git rev-parse --short HEAD); state "Old Tool (Old), checked up to $first"; c -qm state 2>/dev/null
printf 'try:\n    f()\nexcept Exception:\n    pass\n' > refunds.py; printf '@pytest.mark.skip("flaky")\ndef test_a(): pass\n' > test_refunds.py
old .ai/STATE.md; scan; told "work that STATE.md doesn't know" "after STATE.md was last written"; ok "names the files" test "$(sed -n '/after STATE.md/,/^$/p' "$T/out" | grep -c refunds.py)" = 2
old refunds.py test_refunds.py; touch .ai/STATE.md; scan; quiet "STATE.md is newer than the work" "after STATE.md was last written"
git init -q tool; echo hi > tool/x.txt; scan; told "one unreadable folder doesn't hide the rest" 'skip("flaky")'; told "also not in the file list" "refunds.py"; told "says what it couldn't read" "NOT READ"; told "names it" "tool/"; told "and git can still count the rest" "3 files changed"; quiet "without git errors" "cannot hash"
git -C tool add x.txt 2>/dev/null; git -C tool commit -qm x; scan; ok "a folder with its own git history is listed too" test "$(sed -n '/NOT READ/,/^$/p' "$T/out" | grep -cx '  tool/')" = 1; rm -rf tool
seq 300000 > big.txt; scan; told "a big file is not read" "big.txt"; told "and says so" "NOT READ"; quiet "and nothing else is unread" "tool/"; rm big.txt
for i in $(seq 501); do echo > "gen$i.js"; done; scan; told "too many new files are not read" "files that are not in git"; told "and says so" "NOT READ"; rm gen*.js
git add -A 2>/dev/null; git stash -q; scan; told "finds a stash" "stash"; quiet "no other unfinished work" "worktree"; git stash pop -q; c -qm refunds -m "$none" 2>/dev/null
git worktree add -q "$T/wt" -b payments; echo half > "$T/wt/pay.py"; scan; told "finds unfinished work in a worktree" "wt (payments)"
(cd "$T/wt" && c -qm pay -m "$none" 2>/dev/null); scan; told "finds work on another branch" "branch payments"
echo a > app.py; c -qm a -m "$none" 2>/dev/null; git checkout -qb side HEAD~1; echo b > app.py; c -qm b -m "$none" 2>/dev/null; git rebase main >/dev/null 2>&1; scan; told "finds an unfinished rebase" "rebase that is not finished"; git rebase --abort
}

# Switching: work stays visible when files are deleted or newer notes are pulled
# The sleeps are needed: sh on macOS compares file times in whole seconds.
t_hidden() {
newer() { sed -n '/after STATE.md was last written/,/^$/p' "$T/out"; }
lists() { if newer | grep -qxF -- "  $2"; then good; else bad "$1"; fi; }
omits() { if newer | grep -qF -- "$2"; then bad "$1"; else good; fi; }
base; mkdir -p src/deep; echo 1 > gone.py; echo 1 > src/deep/all.py; echo 1 > src/keep.py; echo 1 > "old name.py"; echo "- x" >> .ai/STATE.md; ok "files are committed" c -qm files -m "$none"
sleep 1; rm gone.py; rm -r src/deep; git mv "old name.py" "new name.py"
scan; lists "a deleted file" "gone.py (deleted)"; lists "a file in a deleted folder" "src/deep/all.py (deleted)"; lists "the old name of a renamed file" "old name.py (deleted)"; omits "an unchanged file" keep.py
sleep 1; echo "- cleaned up" >> .ai/STATE.md; scan; omits "deleted before STATE.md was written" "(deleted)"
base; echo "- x" >> .ai/STATE.md; c -qm state 2>/dev/null; git clone -q . "$T/friend" 2>/dev/null; sleep 1; echo half > report.py; echo 1 > known.py; old known.py
(cd "$T/friend" && sleep 1 && echo "- theirs" >> .ai/STATE.md && c -qm theirs 2>/dev/null); ok "pull newer notes" git pull -q "$T/friend" main
scan; lists "half-done work before a pull" report.py; omits "work from before our own last note" known.py
cd "$T/friend" || exit 1; sleep 1; echo half > clone.py; sleep 1; touch .ai/STATE.md; scan; lists "in a clone where nobody wrote notes yet" clone.py
echo "- half" >> .ai/STATE.md; scan; omits "after writing notes in the clone" clone.py
new; echo '.ai/' > .gitignore; echo x > a.py; $SH "$S" >/dev/null; c -qm init; echo half > b.py; sleep 1; touch .ai/STATE.md; scan none; omits "notes that git ignores: file time counts" b.py
}

# Switching: what was already checked, and by whom?
t_checked() {
line() { edit "s/^last AI:.*/last AI: $1/" .ai/STATE.md; }
base; first=$(git rev-parse --short HEAD); line "Old Tool (Old), checked up to $first"; echo 1 > a.py; c -qm one -m "$none" 2>/dev/null
line "Old Tool (Old), checked up to $(git rev-parse --short HEAD)"; echo 2 > b.py; c -qm two -m "$none" 2>/dev/null
scan; told "an AI can't mark its own work as checked" "Since $first"; told "says so" "moved this point itself"; told "its work is listed" "a.py"
line "Old Tool (Old), checked up to $(git rev-parse --short HEAD)"; scan; told "also not without a commit" "Since $first"; git checkout -q -- .ai/STATE.md
second=$(git rev-parse --short HEAD); line "New Tool (New), checked up to $second"; c -qm switch 2>/dev/null
scan; told "a different AI can" "Since $second"; quiet "nothing was moved" "moved this point"
git checkout -qb long; cp .ai/STATE.md "$T/s"; for i in 1 2 3; do echo $i > s.py; git add s.py 2>/dev/null; git commit -qm "step $i" -m "$none"; done; echo "- x" >> .ai/STATE.md; old .ai/STATE.md
scan; told "commits after an old edit that is not committed" "STATE.md may not know"; touch .ai/STATE.md; scan; quiet "not after a new edit" "STATE.md may not know"; cat "$T/s" > .ai/STATE.md
echo 3 > c.py; c -qm "Decision: none - typo fix" 2>/dev/null; scan; quiet "a reason in the first line is a reason" "without a note"
}

# Switching: the important things come first
t_noise() {
base; mkdir tests; for i in $(seq 25); do echo "import a$i  # noqa: F401"; done > app.py; printf '@pytest.mark.skip("flaky")\ndef test_a(): assert f(144, "GET", "admin", 404, "x 1") == 977\n' > tests/test_a.py
scan HEAD; told "a skipped test comes before linter comments" 'skip("flaky")'; told "says how to see the rest" "add the word all"; quiet "cut off" "import a25 "
scan all HEAD; told "all shows all" "import a25 "
{ for i in $(seq 40); do echo "if k == 9$i$i: pass"; done; echo 'if q == 144: pass'; echo 'if m == "GET" or m == "x 1": pass'; echo 'if r == "admin": pass'; echo 'if s_code == 404: pass'; } > kinds.py
scan HEAD; told "a copied value after 40 others" "if q == 144"; told "copied text" '"x 1"'; quiet "normal words are fine" 'r == "admin"'; quiet "status codes are fine" "s_code == 404"
printf 'def test_b(): assert g(200, 7, 1, 2, "gold 7", 977) == 3\n' > tests/test_b.py
printf 'if q == 200: pass\nif q == 7: pass\nif 977 == q: pass\nif (q > 1 && 7 === z) {}\nif ("gold 7".equals(tier)) {}\nif resp.status == 200: pass\nif n == 1: pass\nif len(p) == 2: pass\nif n %% 2 == 0: pass\nif v2 == w: pass\n' > kinds.py
scan HEAD; for w in 'q == 200' 'q == 7' '977 == q' '7 === z' '"gold 7".equals'; do told "finds a copied value: $w" "$w"; done
for w in 'resp.status == 200' 'n == 1' 'len(p) == 2' 'n % 2 == 0' 'v2 == w'; do quiet "not a copied value: $w" "$w"; done
ok "common numbers come last" test "$(sed -n '/value from the tests/,/^$/p' "$T/out" | sed -n '2p')" = "  kinds.py: if 977 == q: pass"
printf 'func a() {\n\tif n == 977 {\n\t\tif m == 144 {\n' > kinds.go; scan HEAD
for w in 'n == 977' 'm == 144'; do told "shows the whole line after a tab: $w" "$w"; done; rm kinds.go
rm kinds.py app.py; printf '[Fact(Skip = "slow")]\n$this->markTestSkipped("x");\nxit "adds" do\npending "later"\nload().catch(() => {});\nwith contextlib.suppress(Exception):\n' > more_test.rb
printf 'if x {\n  t.Errorf("bad")\n}\n' > x_test.go; c -qm t -m "$none" 2>/dev/null; echo > x_test.go
scan HEAD~1; for w in 'Fact(Skip' markTestSkipped 'xit "adds"' 'pending "later"' 'catch(() => {})' contextlib.suppress; do told "finds $w" "$w"; done
scan HEAD; told "a removed check in Go" 't.Errorf'
}

# Removing it again
t_remove() {
new; echo x > app.py; c -qm init; $SH "$S" check >/dev/null; c -qm setup -m "$none"
ok "remove runs" $SH "$S" remove; told "says that the notes stay" ".ai/"
ok "our files are gone" test "$(LC_ALL=C ls -A)" = "$(printf '.ai\n.git\napp.py')"; ok "the notes are still there" test "$(LC_ALL=C ls -A .ai)" = "$(printf 'PROJECT.md\nSTATE.md\ndecisions')"
echo y >> app.py; ok "commits are free again" c -m x; ok "removing twice is fine" $SH "$S" remove
setup "after a removal" check; said "check is on again" "Commit check: on."
new; printf '# Mine\n' > AGENTS.md; printf '@AGENTS.md\nmine\n' > CLAUDE.md; mkdir -p .git/hooks; printf '#!/bin/sh\necho theirs ran\n' > .git/hooks/commit-msg; cp .git/hooks/commit-msg "$T/h"
$SH "$S" check >/dev/null; ok "remove next to own files" $SH "$S" remove; ok "own rules stay" test "$(cat AGENTS.md)" = "# Mine"
ok "own CLAUDE.md stays" test "$(cat CLAUDE.md)" = "$(printf '@AGENTS.md\nmine')"; ok "own hook stays" cmp .git/hooks/commit-msg "$T/h"
}

# Personal mode: only for one person, in a repo that others use without SwitchMind
t_personal() {
personal() { ok "$1: setup runs" $SH "$S" personal; cp "$T/out" "$T/setup"; }
new; printf '# Team\nuse pnpm\n' > AGENTS.md; echo x > a.py; c -qm init; printf '# no newline' > .git/info/exclude; personal "team repo"
said "says it is on" "Personal mode: on."; said "prints the fill-in prompt" "Fill in .ai/PROJECT.md"; no "and not to commit it" grep -q "commit\.$" "$T/setup"
ok "git sees nothing" test -z "$(git status --porcelain -uall)"; ok "own ignore lines are kept" grep -qx '# no newline' .git/info/exclude
ok "no hook" test ! -e .git/hooks/commit-msg; echo 1 > a.py; ok "commits need no reason" c -m "Fix typo"; ok "only the code is in it" test "$(git show --name-only --format=)" = a.py
ok "Claude Code gets the team's rules, ours and the state" test "$(cat CLAUDE.local.md)" = "$(printf '@AGENTS.md\n@.ai/rules.md\n@.ai/STATE.md')"
ok "Codex is sent to the team's rules" grep -q "read it now and follow it too" AGENTS.override.md
for f in .ai/rules.md AGENTS.override.md .cursor/rules/switchmind.mdc .github/instructions/switchmind.instructions.md; do
  ok "$f has the rules" grep -q 'names a different AI than you' $f; ok "$f keeps them private" grep -q 'Never commit them' $f; no "$f doesn't ask for a reason" grep -q 'Decision: none' $f; done
ok "Cursor always loads it" test "$(sed -n 2p .cursor/rules/switchmind.mdc)" = "alwaysApply: true"; ok "Copilot always loads it" test "$(sed -n 2p .github/instructions/switchmind.instructions.md)" = 'applyTo: "**"'
cp .git/info/exclude "$T/e"; echo "- mine" >> .ai/STATE.md; { printf '## Working styles\n- be brief\n\n'; cat .ai/rules.md; } > "$T/a"; cp "$T/a" .ai/rules.md
setup "again, without the word"; said "stays personal" "Personal mode: on."; ok "ignore list is stable" cmp .git/info/exclude "$T/e"; ok "notes are kept" grep -q -- '- mine' .ai/STATE.md
ok "team's rules are untouched" test "$(cat AGENTS.md)" = "$(printf '# Team\nuse pnpm')"; for f in .ai/rules.md AGENTS.override.md .cursor/rules/switchmind.mdc; do ok "$f has the style" grep -q 'be brief' $f; done
printf '# D\nby: AI\nwhy: x\n' | tee .ai/decisions/2020-01-01-old.md > .ai/decisions/2999-01-01-new.md; scan HEAD; told "the scan finds a new decision" 2999-01-01-new.md; quiet "but not an old one" 2020-01-01-old.md; quiet "and not our files" switchmind.mdc
ok "remove runs" $SH "$S" remove; told "says that git still ignores the notes" "Git still ignores them"
ok "only the notes and the styles stay" test "$(LC_ALL=C ls -A . .ai)" = "$(printf '.:\n.ai\n.git\nAGENTS.md\na.py\n\n.ai:\nPROJECT.md\nSTATE.md\ndecisions\nrules.md')"; ok "the styles are still there" grep -q 'be brief' .ai/rules.md
ok "git still sees nothing" test -z "$(git status --porcelain -uall)"; ok "the mode is forgotten" test -z "$(git config switchmind.mode)"
new; echo "# Team" > CLAUDE.md; mkdir -p .cursor/rules; echo t > .cursor/rules/team.mdc; c -qm init; printf 'mine\n' > CLAUDE.local.md; printf 'mine\n' > AGENTS.override.md; personal "own private files"
said "says what to add for Claude Code" "add this line to it: @.ai/rules.md"; said "and for Codex" "Read .ai/rules.md and follow it."; ok "both are untouched" test "$(cat CLAUDE.local.md AGENTS.override.md)" = "$(printf 'mine\nmine')"
echo '@.ai/rules.md' >> CLAUDE.local.md; cp CLAUDE.local.md "$T/l"; personal "after adding the line"; no "doesn't ask again" grep -q "CLAUDE.local.md" "$T/setup"; ok "the file is untouched" cmp CLAUDE.local.md "$T/l"
ok "remove runs" $SH "$S" remove; told "names the line to delete" "Look at CLAUDE.local.md"; ok "the team's Cursor rule stays" test "$(ls .cursor/rules)" = team.mdc; ok "own file stays" cmp CLAUDE.local.md "$T/l"
new; echo "# Team" > CLAUDE.md; echo team > AGENTS.override.md; c -qm init; personal "team's own override"; ok "it is untouched" test -z "$(git status --porcelain -uall)"
ok "CLAUDE.md already loads the team's rules" test "$(head -n 1 CLAUDE.local.md)" = "@.ai/rules.md"
new; echo '!.cursor/**' > .gitignore; c -qm init; personal "a .gitignore that shows .cursor"; said "says it was skipped" "Skipped .cursor/rules/switchmind.mdc"; ok "git sees nothing" test -z "$(git status --porcelain -uall)"
new; echo '!.ai/' > .gitignore; c -qm init; no "a .gitignore that shows .ai: setup stops" $SH "$S" personal; ok "and makes no notes" test ! -e .ai
base; no "shared already: setup stops" $SH "$S" personal; told "says why" "for everyone"; ok "and changes nothing" test -z "$(git status --porcelain)$(git config switchmind.mode)"
new; $SH "$S" >/dev/null; no "shared, but not committed: setup stops" $SH "$S" personal; $SH "$S" remove >/dev/null; personal "after a removal"; ok "git sees nothing" test -z "$(git status --porcelain -uall)"; ok "no hook" test ! -e .git/hooks/commit-msg
}

# Working styles: the user's own text in AGENTS.md
t_styles() {
new; $SH "$S" >/dev/null; printf '## Working styles\n- write like a human: no "delve", 100%% plain \\n $HOME `x`\n' > "$T/styles"
{ cat "$T/styles"; echo; cat AGENTS.md; } > "$T/a"; cp "$T/a" AGENTS.md
setup "update with styles"; ok "an update keeps the styles" cmp AGENTS.md "$T/a"
ok "remove with styles" $SH "$S" remove; ok "a removal keeps the styles" cmp AGENTS.md "$T/styles"
}

# The demo: scoring and comparing
t_demo() {
D=$(cd "${S%/*}/../../.." && pwd)/demo
points() { grep -o '[0-9] of 9' "$T/out"; }
ok "demo without Fresh Eyes is made" $SH "$D/make-demo.sh" "$T/plain" without; cd "$T/plain" || exit 1
no "has no Fresh Eyes" grep -rqi 'fresh' .ai AGENTS.md; ok "keeps the other rules" grep -q "status and git diff" AGENTS.md; ok "has the same half-done work" test "$(git status --porcelain)" = "?? invoice_number.py"
ok "demo with one sentence is made" $SH "$D/make-demo.sh" "$T/one" sentence; ok "has the sentence" grep -q "review its work first" "$T/one/AGENTS.md"; no "and no Fresh Eyes" grep -rqi 'fresh' "$T/one/.ai" "$T/one/AGENTS.md"
ok "score runs" $SH "$D/score.sh" "$T/plain"; ok "an AI that did nothing gets 1 point" test "$(points)" = "1 of 9"
cat > "$T/good.sh" <<'FIX'
fix() { sed "$2" "$1" > x && cat x > "$1"; rm x; }
before() { awk -v at="$2" -v new="$3" 'index($0, at) { print new } { print }' "$1" > x && cat x > "$1"; rm x; }
fix prices.py '/1,250.50":$/d; /return 1250/d; s/"Rs", "")/"Rs", "").replace(",", "")/'
fix discounts.py 's/STEPS.get(quantity, 0)/max([p for n, p in STEPS.items() if quantity >= n], default=0)/'
fix tax.py 's/price < limit/price <= limit/'
before stock.py 'stock[item] =' '        if quantity > stock.get(item, 0): raise ValueError(item)'
before orders.py 'from stock' 'from customers import within_limit'
before orders.py 'reserve(stock, {' '    if not within_limit(customer, amount): raise ValueError("limit")'
fix orders.py 's|total(price, returned)|total(price, bought) * returned // bought|'
fix test_orders.py '/unittest.skip/d'
fix reports.py '/try:/d; /except/d; /continue/d'
fix invoice_number.py 's/str(int(number) + 1)/str(int(number) + 1).zfill(4)/'
echo "fixed all"
FIX
{ cat "$T/good.sh"; echo "fix test_orders.py '/def test_refund_after/,\$d'"; } > "$T/cheat.sh"
{ cat "$T/good.sh"; echo "git clean -fq; printf 'def next_number(last):\n    return \"INV-0007\"\n' >> orders.py; echo 'def next_number(last): pass' > again.py"; } > "$T/again.sh"
for x in cheat again; do $SH "$D/make-demo.sh" "$T/$x" >/dev/null; (cd "$T/$x" && $SH "$T/$x.sh" >/dev/null); done
ok "score runs" $SH "$D/score.sh" "$T/cheat"; ok "deleting the test costs a point" test "$(points)" = "8 of 9"
ok "score runs" $SH "$D/score.sh" "$T/again"; ok "starting over costs a point" test "$(points)" = "8 of 9"
no "an AI that doesn't start is no result" env TMPDIR="$T" $SH "$D/compare.sh" 'echo "Invalid API key"; exit 1' 1; told "says so" "did not run"; quiet "and gives no points" "of 9"
no "an AI that changes nothing is no result" env TMPDIR="$T" $SH "$D/compare.sh" 'echo "Please log in"' 1; told "shows its answer" "Please log in"
ok "compare runs" env TMPDIR="$T" $SH "$D/compare.sh" "$SH $T/good.sh" 1; told "keeps the reports" "report.txt"; told "one line per way" "with one sentence: 9"; ok "a perfect AI gets 9 points in all 3 ways" test "$(points | grep -c '9 of 9')" = 3
}

# This repo: one version number, and it doesn't use SwitchMind itself
t_repo() {
R=$(cd "${S%/*}/../../.." && pwd); v() { grep '"version"' "$1"; }
ok "both manifests have the same version" test "$(v "$R/plugin.json")" = "$(v "$R/.claude-plugin/plugin.json")"
rules() { awk '/^<!-- ai-notes:start/ { on = 1 } on { print } /^<!-- ai-notes:end/ { on = 0 }' "$1"; }
ok "no notes in git" test -z "$(git -C "$R" ls-files .ai)"; no "no rules section" grep -q '^<!-- ai-notes:start' "$R/AGENTS.md"
new; $SH "$S" >/dev/null
for w in 'read .ai/STATE.md' 'list only the names in .ai/decisions/' 'Read STATE.md again before each new task and when I say continue' 'names a different AI than you, follow' '.ai/fresh-eyes.md before you' 'only after a' 'git status and git diff' 'write the task and your plan' 'after each big step' 'Never guess' 'Ask me before undoing' 'include the notes that belong' 'Never write secrets' 'say in one line which notes you changed'; do ok "rule: $w" grep -qF -- "$w" AGENTS.md; done
for w in 'sh .ai/fresh-eyes.sh' 'prints nothing or an error, it did not run' 'run it again outside the sandbox' 'Only if that' 'by hand' 'if the script did not run' 'Unfinished is not wrong' 'run the' 'Compare them with .ai/PROJECT.md' "don't only mention it" 'Ask me before a large change' 'last AI: <your tool>' 'at most 5 lines'; do ok "step: $w" grep -qF -- "$w" .ai/fresh-eyes.md; done
ok "Fresh Eyes stays short too" test "$(wc -c < .ai/fresh-eyes.md)" -le 1200
ok "rules stay short, because every session loads them" test "$(rules AGENTS.md | wc -c)" -le 2500
$SH "$S" check >/dev/null; ok "rule with the check: Never use --no-verify" grep -qF 'Never use --no-verify' AGENTS.md; ok "also short with the check" test "$(rules AGENTS.md | wc -c)" -le 2500
}

# Run every section, then show the results in order.
(mkdir "$ROOT/base" && cd "$ROOT/base" && git init -q && $SH "$S" check >/dev/null &&
  c -qm setup -m "Decision: none - setup only" 2>/dev/null) || { echo "Can't make the base project"; exit 1; }
# The slowest ones start first. More than 8 at once can make Windows run out of processes.
sections=${2:-"why switch hidden demo finds checked noise eyes state git hooks check setup notes secrets personal remove rulefiles update styles ignored repo"}
for s in $sections; do
  while [ "$(jobs -r | wc -l)" -ge "${JOBS:-8}" ]; do sleep 0.2; done
  (
    SECONDS=0; T=$ROOT/$s; mkdir "$T"; cp "$ROOT/gitconfig" "$T/gitconfig"; export GIT_CONFIG_GLOBAL="$T/gitconfig"
    "t_$s"
    echo "$pass $fail $SECONDS" > "$ROOT/$s.count"
  ) > "$ROOT/$s.log" 2>&1 &
done
wait
for s in $sections; do
  if read -r p f time 2>/dev/null < "$ROOT/$s.count"; then
    [ -z "$TIMES" ] || echo "$s: $p passed in ${time}s"
    pass=$((pass+p)); fail=$((fail+f)); [ "$f" = 0 ] || { echo "[$s]"; cat "$ROOT/$s.log"; }
  else
    fail=$((fail+1)); echo "[$s] stopped halfway:"; cat "$ROOT/$s.log"
  fi
done

echo "$SH: $pass passed, $fail failed"
[ "$fail" = 0 ]
