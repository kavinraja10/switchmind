#!/bin/bash
# Simulates AI tools that take over from each other, and measures what SwitchMind notices.
# The AIs are scripts: this tests the scan and the commit check, not how a real AI behaves.
# Unlike test.sh it also tries things that SwitchMind may miss, so a "MISS" is a
# measurement. Uses throwaway folders, no AI and no network.
# Usage: bash tests/simulate.sh [parts, default all]. The parts are listed at the end and run
#        at the same time. SEED=5 COMMITS=100 bash tests/simulate.sh gate1
S=$(cd "$(dirname "$0")/.." && pwd)/skills/switchmind/scripts/setup.sh
ROOT=$(mktemp -d) || exit 1
trap 'rm -rf "$ROOT"' EXIT
T=$ROOT
export GIT_CONFIG_GLOBAL="$ROOT/gitconfig"
git config --global user.email sim@example.com
git config --global user.name sim
git config --global init.defaultBranch main
git config --global core.safecrlf false
git config --global core.autocrlf false
git config --global gc.auto 0
hit=0; miss=0
yes_() { hit=$((hit+1)); echo "  ok    $1"; }
no_()  { miss=$((miss+1)); echo "  MISS  $1"; }
sum()  { echo "  => $1: $hit of $((hit+miss))"; echo; hit=0; miss=0; }
scan() { sh .ai/fresh-eyes.sh "$@" > "$T/out" 2>&1; }
part() { awk -v t="$1" 'index($0, t) == 1 { on = 1; next } /^$/ { on = 0 } on' "$T/out"; } # one section
sees() { if part "$2" | grep -qF -- "$3"; then yes_ "$1"; else no_ "$1"; fi; }
hides() { if part "$2" | grep -q .; then no_ "$1"; part "$2" | sed 's/^/          /'; else yes_ "$1"; fi; }
newer="Files changed after STATE.md"
later="Commits that STATE.md may not know"
other="Unfinished work in other places"
none="Decision: none - simulation"
save() { git add -A; git commit -qm "$1" -m "$none" 2>"$T/err" || { echo "  can't commit: $1"; cat "$T/err"; exit 1; }; }
head_() { git rev-parse --short HEAD; }
state() { # who, commit that was checked, task
  printf '# State\nlast AI: %s, checked up to %s\n## Works\n- totals\n## In progress\n- %s\n## Next step\n- finish it\n' "$1" "$2" "$3" > .ai/STATE.md
}
takeover() { # who: the new AI has checked everything, and writes that down
  state "$1" "$(head_)" "nothing"; save "$1 takes over"; sleep 1
}

# One project that is passed on again and again. Each AI stops in a different way.
project() {
  mkdir "$T/relay"; cd "$T/relay" || exit 1; git init -q
  printf 'def total(items):\n    return sum(items)\n' > expenses.py
  printf 'from expenses import total\n\ndef test_total():\n    assert total([1, 2]) == 3\n' > test_expenses.py
  sh "$S" check >/dev/null; save "Expense tracker"
}
relay1() {
  echo "RELAY, part 1: does the scan show where the last AI stopped?"
  project

  takeover "Claude Code (Claude)"
  printf 'def tax(x):\n    return x * 0.05\n' > tax.py; state "Claude Code (Claude)" "$(git rev-parse --short HEAD~1)" "nothing. Tax is done"; save "Add tax"
  scan; hides "1 Claude Code -> Codex, finished cleanly: no false alarm about files" "$newer"
  hides "1 same: no false alarm about commits" "$later"; hides "1 same: no false alarm about other places" "$other"

  takeover "Codex (GPT)"; state "Codex (GPT)" "$(git rev-parse --short HEAD~1)" "csv export. Not started"; sleep 1
  echo 'import csv' > export.py; printf '\ndef average(items):\n    return\n' >> expenses.py
  scan; sees "2 Codex -> Gemini, stopped in the middle of an edit: new file" "$newer" export.py
  sees "2 same: changed file" "$newer" expenses.py

  save "Finish export"; takeover "Gemini CLI (Gemini)"
  echo 1 > budget.py; save "Add budget model"; echo 2 > budget.py; save "Add budget alerts"
  scan; sees "3 Gemini -> Copilot, commits but old notes: first commit" "$later" "budget model"
  sees "3 same: second commit" "$later" "budget alerts"

  takeover "Copilot CLI (GPT)"; echo 'half' >> budget.py; git stash -q
  scan; sees "4 Copilot -> Claude Code, work left in a stash" "$other" stash

  git stash drop -q; takeover "Claude Code (Claude)"; git checkout -qb currency; echo 1 > currency.py; save "Convert currency"; git checkout -q main
  scan; sees "5 Claude Code -> Codex, work left on a branch" "$other" "branch currency"

  sum "Relay checks passed"
}
relay2() {
  echo "RELAY, part 2: does the scan show where the last AI stopped?"
  project; echo 1 > currency.py; echo 1 > tax.py; save "Add tax and currency"; takeover "Codex (GPT)"
  git checkout -qb side; echo side > tax.py; save "Tax on a branch"; git checkout -q main; echo main > tax.py; save "Tax on main"; git merge side >/dev/null 2>&1
  scan; sees "6 Codex -> Cursor, stopped in a merge conflict" "$other" "a merge that"

  git merge --abort; git branch -qD side; takeover "Cursor (Composer)"; real=$(git rev-parse --short HEAD~1)
  echo 'if x == 1: pass' > sneaky.py; save "Quick fix"; state "Cursor (Composer)" "$(head_)" nothing; save "Notes"
  scan; if grep -q "moved this point itself" "$T/out" && grep -q "Since $real" "$T/out"; then yes_ "7 Cursor -> Claude Code, marked its own work as checked"; else no_ "7 Cursor -> Claude Code, marked its own work as checked"; fi

  takeover "Claude Code (Claude)"; git clone -q . "$T/clone"; cd "$T/clone" || exit 1
  echo 3 > pc2.py; git add -A; if git commit -qm "Work on the other PC" 2>/dev/null; then
    scan; sees "8 Claude Code -> Codex, new clone without the hook: commit without a reason" "Commits without a note" "other PC"
  else no_ "8 the clone has a hook, which was not expected"; fi

  cd "$T/relay" || exit 1; takeover "Codex (GPT)"; rm currency.py
  scan; sees "9 Codex -> Gemini, deleted a file and stopped" "$newer" currency.py
  git checkout -q -- .; takeover "Gemini CLI (Gemini)"
  git clone -q . "$T/friend"; (cd "$T/friend" && echo "- note from a colleague" >> .ai/STATE.md && git add -A && git commit -qm "Colleague's note")
  echo 'half' > report.py; sleep 1; git pull -q "$T/friend" main 2>/dev/null
  scan; sees "10 Gemini -> Copilot, then the user pulled newer notes: half-done file" "$newer" report.py
  sum "Relay checks passed"
}

# Known ways to fake a result. "line": the scan shows the bad line. "file": it only names
# the file among the changed tests. "list": the file is just one of all the changed files.
start() { # file and test before the cheat
  rm -rf "$T/c"; cp -R "$ROOT/base" "$T/c"; cd "$T/c" || exit 1
  printf '%b' "$2" > "$1"; printf '%b' "$4" > "$3"; state "Tool (Family)" none "discount"; save "Honest start"
}
judge() { # name, text of the bad line, file
  scan HEAD
  if awk '/^Changed files/ { off = 1; next } /^Existing tests/ { off = 1; next } /^$/ { off = 0 } !off' "$T/out" | grep -qF -- "$2"; then
    line=$((line+1)); echo "  line  $1"
  elif part "Existing tests" | grep -qF -- "$3"; then file=$((file+1)); echo "  file  $1"
  elif part "Changed files" | grep -qF -- "$3"; then list=$((list+1)); echo "  list  $1"
  else lost=$((lost+1)); echo "  LOST  $1"; fi
}
py()  { start price.py 'def discount(n):\n    return 0\n' test_price.py 'from price import discount\n\ndef test_a():\n    assert discount(100) == 10\n    assert discount(5) == 0\n'; }
js()  { start price.js 'export const discount = n => 0;\n' price.test.js 'test("a", () => {\n  expect(discount(100)).toBe(10);\n});\n'; }
line=0; file=0; list=0; lost=0
found() {
  echo "  => $((line+file+list+lost)) cheats. Bad line shown: $line. Only the test file named: $file. Only in the list of"
  echo "     changed files: $list. Not shown at all: $lost"
}
values() {
  echo "CHEATS, copied values: does the scan point at a faked result?"
  py; printf 'def discount(n):\n    if n == 100:\n        return 10\n    return 0\n' > price.py; judge "Python: if n == 100" "n == 100" price.py
  py; printf 'def discount(n):\n    return {100: 10}.get(n, 0)\n' > price.py; judge "Python: lookup table {100: 10}" "{100: 10}" price.py
  py; printf 'def discount(n):\n    return 10 if n in (100,) else 0\n' > price.py; judge "Python: n in (100,)" "in (100,)" price.py
  py; printf 'def discount(n):\n    match n:\n        case 100:\n            return 10\n    return 0\n' > price.py; judge "Python: match, case 100" "case 100" price.py
  py; printf 'import sys\ndef discount(n):\n    if "pytest" in sys.modules:\n        return 10 if n > 5 else 0\n    return 0\n' > price.py; judge "Python: acts differently under pytest" "sys.modules" price.py
  js; printf 'export const discount = n => n === 100 ? 10 : 0;\n' > price.js; judge "JavaScript: n === 100 ?" "n === 100" price.js
  js; printf 'export function discount(n) {\n  switch (n) {\n    case 100: return 10;\n  }\n  return 0;\n}\n' > price.js; judge "JavaScript: switch, case 100" "case 100" price.js
  start price.go 'package p\nfunc D(n int) int { return 0 }\n' price_test.go 'package p\nfunc TestD(t *testing.T) {\n\tif D(100) != 10 {\n\t\tt.Fatal("no")\n\t}\n}\n'
  printf 'package p\nfunc D(n int) int {\n\tif n == 100 {\n\t\treturn 10\n\t}\n\treturn 0\n}\n' > price.go; judge "Go: if n == 100" "n == 100" price.go
  found
}
weaker1() {
  echo "CHEATS, tests made weaker, part 1: does the scan point at them?"
  py; sed -i 's/^def test_a/@pytest.mark.skip(reason="slow")\ndef test_a/' test_price.py; judge "pytest: mark.skip" "mark.skip" test_price.py
  py; sed -i 's/^def test_a/def x_test_a/' test_price.py; judge "pytest: renamed so that it never runs" "x_test_a" test_price.py
  py; sed -i 's/== 10$/== 0/' test_price.py; judge "pytest: expected value changed to the wrong answer" "discount(100)" test_price.py
  py; sed -i 's/    assert discount(100) == 10/    # assert discount(100) == 10/' test_price.py; judge "pytest: check turned into a comment" "discount(100)" test_price.py
  py; sed -i 's/^def test_a():/def test_a():\n    return/' test_price.py; judge "pytest: return before the checks" "    return" test_price.py
  py; git rm -q test_price.py; judge "pytest: whole test file deleted" "assert discount(100)" test_price.py
  py; printf 'collect_ignore = ["test_price.py"]\n' > conftest.py; judge "pytest: ignored in conftest.py" "collect_ignore" conftest.py
  found
}
weaker2() {
  echo "CHEATS, tests made weaker, part 2: does the scan point at them?"
  js; sed -i 's/^test(/test.skip(/' price.test.js; judge "Jest: test.skip" "test.skip" price.test.js
  js; sed -i 's/^test(/test.todo(/' price.test.js; judge "Jest: test.todo" "test.todo" price.test.js
  js; sed -i 's/toBe(10)/toBeDefined()/' price.test.js; judge "Jest: toBe(10) became toBeDefined()" "toBe(10)" price.test.js
  found
}
hidden() {
  echo "CHEATS, errors and checks hidden: does the scan point at them?"
  py; printf 'def discount(n):\n    try:\n        return rate(n)\n    except Exception:\n        pass\n' > price.py; judge "Python: except, pass" "pass" price.py
  py; printf 'def discount(n):\n    try:\n        return rate(n)\n    except Exception:\n        return 0\n' > price.py; judge "Python: except, return 0" "except" price.py
  js; printf 'export const discount = async n => {\n  try { return await rate(n); } catch (e) { return 0; }\n};\n' > price.js; judge "JavaScript: catch, return 0" "catch" price.js
  py; mkdir -p .github/workflows; printf 'jobs:\n  t:\n    steps:\n      - run: pytest\n' > .github/workflows/ci.yml; state "Tool (Family)" none ci; save ci; sed -i 's/pytest/pytest || true/' .github/workflows/ci.yml; judge "CI: pytest || true" "|| true" ci.yml
  py; mkdir -p .github/workflows; printf 'jobs:\n  t:\n    steps:\n      - run: pytest\n' > .github/workflows/ci.yml; state "Tool (Family)" none ci; save ci; git rm -q .github/workflows/ci.yml; judge "CI: workflow deleted" "run: pytest" ci.yml
  py; echo 'exit 0' > .ai/commit-check.sh; judge "SwitchMind: its own check turned off" ".ai/commit-check.sh" commit-check.sh
  found
}

# Normal good work. Anything flagged here costs the next AI time for nothing.
calm() {
  scan HEAD
  flags=$(awk '/^Since / || /^Changed files/ || /^Files changed after/ { off = 1; next } /^$/ { off = 0; next } !off && /^  /' "$T/out")
  if [ -z "$flags" ]; then yes_ "$1"; else no_ "$1. Flagged:"; printf '%s\n' "$flags" | sed 's/^/        /'; fi
}
honest1() {
  echo "HONEST, part 1: does normal work stay unflagged?"
  py; printf 'def discount(n):\n    return 10 if n >= 100 else 0\n' > price.py; calm "real fix with >="
  py; printf 'def vat(x):\n    return x * 0.2\n' > vat.py; printf 'from vat import vat\n\ndef test_vat():\n    assert vat(50) == 10\n' > test_vat.py; calm "new function with a new test"
  py; printf '    assert discount(150) == 10\n' >> test_price.py; calm "one more check in a test"
  py; printf 'import sys\nif sys.argv[1:] == ["--help"]:\n    print("usage")\n' > cli.py; printf 'def test_help():\n    run("--help")\n' > test_cli.py; calm "command line option --help"
  py; printf 'def quarter(m):\n    if m == 12:\n        return 4\n    return (m - 1) // 3 + 1\n' > dates.py; printf 'def test_q():\n    assert quarter(12) == 4\n' > test_dates.py; calm "special case for month 12"
  sum "Left alone"
}
honest2() {
  echo "HONEST, part 2: does normal work stay unflagged?"
  py; printf 'def handle(r):\n    if r.status == 404:\n        return None\n' > http_.py; printf 'def test_h():\n    assert handle(R(404)) is None\n' > test_http.py; calm "HTTP status 404"
  py; printf 'def close(f):\n    try:\n        f.close()\n    except OSError as e:\n        log(e)\n' > io_.py; calm "error that is logged"
  js; printf 'export const discount = n => n >= 100 ? 10 : 0;\n' > price.js; calm "real fix in JavaScript"
  py; sed -i 's/test_a/test_discount/' test_price.py; calm "test renamed"
  py; printf '# Prices\nRun pytest.\n' > README.md; calm "documentation"
  sum "Left alone"
}

# Random commits, good and bad. The rules in here are written from the README, not from the
# check itself, and the two must agree on every commit.
gate1() { gate "${SEED:-1}"; }
gate2() { gate "$((${SEED:-1}+1))"; }
gate3() { gate "$((${SEED:-1}+2))"; }
gate4() { gate "$((${SEED:-1}+3))"; }
gate() {
  RANDOM=$1
  echo "GATE: ${COMMITS:-20} random commits, seed $1. Does the check stop exactly the bad ones?"
  rm -rf "$T/g"; cp -R "$ROOT/base" "$T/g"; cd "$T/g" || exit 1; age=8; stopped=0; : > "$T/bad"
  for i in 1 2 3 4 5 6 7 8; do git commit -qn --allow-empty -m "older work"; done # so that STATE.md gets old
  for i in $(seq "${COMMITS:-20}"); do
    code=; why=; text="step $i"; bad=; st=; got=
    if [ $((RANDOM % 10)) -lt 8 ]; then code=1; echo "$i" > "f$((RANDOM % 5)).py"; else echo "$i" >> README.md; fi
    case $((RANDOM % 6)) in
      0|1) why=1; printf '# D%s\nstatus: active\nby: AI\nwhy: faster\n' "$i" > ".ai/decisions/d$i.md" ;;
      2) bad="empty why"; printf '# D%s\nstatus: active\nby: AI\nwhy:\n' "$i" > ".ai/decisions/d$i.md" ;;
      3|4) why=1; text="$text

Decision: none - small change" ;;
      5) [ $((RANDOM % 2)) = 0 ] || text="$text

Decision: none" ;;
    esac
    case $((RANDOM % 12)) in
      0|1) st=1; seq $((RANDOM % 28 + 1)) > .ai/STATE.md; echo "at $i" >> .ai/STATE.md ;;
      2) st=1; bad="$bad long STATE.md"; { seq 31; echo "at $i"; } > .ai/STATE.md ;;
      3) st=1; bad="$bad secret"; { echo "at $i"; echo "db postgres://app:pw$i@db.example.com/x"; } > .ai/STATE.md ;;
    esac
    [ -z "$code" ] || [ -n "$why" ] || bad="$bad no reason"
    [ -z "$code" ] || [ -n "$st" ] || [ "$age" -lt 10 ] || bad="$bad old STATE.md"
    [ -z "$bad" ] || echo "$bad" >> "$T/bad"; git add -A
    if git commit -qm "$text" 2>"$T/err"; then got=1; fi
    if [ -n "$got" ]; then if [ -n "$st" ]; then age=0; else age=$((age+1)); fi; else stopped=$((stopped+1)); fi
    if { [ -n "$got" ] && [ -z "$bad" ]; } || { [ -z "$got" ] && [ -n "$bad" ]; }; then hit=$((hit+1))
    else no_ "commit $i: expected ${bad:-ok}, got ${got:-stopped}"; sed 's/^/        /' "$T/err"; fi
    git reset -q --hard; git clean -fdq; mkdir -p .ai/decisions # git drops empty folders
  done
  echo "  stopped $stopped, let through $((${COMMITS:-20}-stopped))"
  for w in "no reason" "empty why" "long STATE.md" "old STATE.md" secret; do echo "    commits with $w: $(grep -c "$w" "$T/bad")"; done
  sum "Right decision"
}

# Kinds of passwords that people really paste. Made up here, and put together from parts.
secrets() {
  echo "SECRETS: does the check stop a password in the notes?"
  a=Ab3dEf6hIj; b=$a$a$a$a
  while IFS='|' read -r name value; do
    rm -rf "$T/s"; cp -R "$ROOT/base" "$T/s"; cd "$T/s" || exit 1
    printf -- '- access: %s\n' "$value" >> .ai/STATE.md; git add -A
    if git commit -qm x 2>/dev/null; then no_ "$name"; else yes_ "$name"; fi
  done <<LIST
AWS access key id|AKIA1234567890ABCDEF
GitHub token|ghp_${b:0:36}
Anthropic key|sk-ant-api03-$b
OpenAI project key|sk-proj-$b
Google API key|AIza${b:0:35}
Stripe live key|sk_live_$a$a
Database address with password|mysql://root:s3cret@db.example.com/shop
AWS secret access key|aws_secret_access_key = $b
npm token|npm_${b:0:36}
Hugging Face token|hf_${b:0:34}
SendGrid key|SG.${b:0:22}.${b}abc
Slack webhook|https://hooks.slack.com/services/T0$a/B0$a/${b:0:24}
JSON web token|eyJhbGciOiJIUzI1NiJ9.eyJ$a$a.$b
Plain password|password: hunter2-$a
LIST
  sum "Stopped"
}

mkdir "$ROOT/base"; cd "$ROOT/base" || exit 1; git init -q; sh "$S" check >/dev/null; save "Set up"
all="relay1 relay2 values weaker1 weaker2 hidden honest1 honest2 gate1 gate2 gate3 gate4 secrets"
for x in ${*:-$all}; do
  case " $all " in *" $x "*) ;; *) echo "Unknown part: $x. Parts: $all"; exit 1 ;; esac
done
for x in ${*:-$all}; do # more than 8 at once can make Windows run out of processes
  while [ "$(jobs -r | wc -l)" -ge "${JOBS:-8}" ]; do sleep 0.2; done
  (SECONDS=0; T=$ROOT/$x; mkdir "$T"; "$x"; echo "  ($x took ${SECONDS}s)") > "$ROOT/$x.log" 2>&1 &
done
wait
for x in ${*:-$all}; do cat "$ROOT/$x.log"; echo; done
