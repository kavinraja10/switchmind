#!/bin/sh
# SwitchMind: change the AI, keep the project. Sets up the .ai/ notes, the rules in
# AGENTS.md and a commit check. https://github.com/kavinraja10/switchmind
#
# Run it inside a git project, and again in every new clone, because git does not
# copy hooks. Running it again also updates the rules and the check. It leaves
# your notes and your own hooks alone.
#
# Usage: sh setup.sh            set up or update
#        sh setup.sh personal   the same, but only for you: git doesn't see any of it
#        sh setup.sh remove     take everything out again, except your notes
set -eu
case "${1:-}" in
  '' | personal | remove) ;;
  *) echo "Usage: sh setup.sh [personal | remove]"; exit 1 ;;
esac
root=$(git rev-parse --show-toplevel 2>/dev/null) || {
  echo "Run this inside a git project. To turn this folder into one, run: git init"
  exit 1
}
cd "$root"

# Personal mode: the rules are in .ai/rules.md, with a copy in the private file of each tool.
rules=AGENTS.md
personal=
if [ "${1:-}" = personal ] || [ "$(git config --local switchmind.mode)" = personal ]; then
  personal=1
  rules=.ai/rules.md
fi
exclude=$(git rev-parse --git-path info/exclude)
private_files='CLAUDE.local.md
AGENTS.override.md
.cursor/rules/switchmind.mdc
.github/instructions/switchmind.instructions.md'
ours() { # file: did this script write it, and is it not in git?
  [ -f "$1" ] && [ -z "$(git ls-files -- "$1")" ] || return 1
  case $1 in
    CLAUDE.local.md) ! tr -d '\r' < "$1" | grep -qvE '^@(AGENTS|\.ai/rules|\.ai/STATE)\.md$' ;;
    *) grep -q '^<!-- ai-notes:start' "$1" ;;
  esac
}
if [ -n "$personal" ] && [ "${1:-}" != remove ]; then
  if [ -n "$(git ls-files .ai)" ] || grep -qs '^<!-- ai-notes:start' AGENTS.md; then
    echo "This project already has SwitchMind for everyone who uses it, so it can't be only"
    echo "for you. If it was never committed, run this script with the word remove first."
    echo "Nothing was changed."
    exit 1
  fi
fi

# Everything in the rules file except our own section.
rest=
if [ -f "$rules" ]; then
  if [ "$(tr -d '\000' < "$rules" | wc -c)" -ne "$(wc -c < "$rules")" ]; then
    echo "$rules is not saved as UTF-8. Save it as UTF-8, then run this again."
    echo "Nothing was changed."
    exit 1
  fi
  if grep -q '^<!-- ai-notes:start' "$rules" && grep -q '^<!-- ai-notes:end' "$rules"; then
    rest=$(awk '
      /^<!-- ai-notes:start/ { skip = 1 }
      !skip { print }
      /^<!-- ai-notes:end/ { skip = 0 }
      END { exit skip }' "$rules") || {
      echo "The ai-notes markers in $rules are in the wrong order. Put the start line"
      echo "before the end line, then run this again. Nothing was changed."
      exit 1
    }
  elif grep -q '^## Project notes' "$rules"; then
    echo "$rules already has a '## Project notes' section that this script can't"
    echo "update. Rename or delete it, then run this again."
    exit 1
  else
    rest=$(cat "$rules")
  fi
fi

hook=$(git rev-parse --git-path hooks)/commit-msg
if [ "${1:-}" = remove ]; then
  if grep -qs '^# Project notes check' "$hook"; then rm "$hook"; fi
  if [ -n "$rest" ]; then printf '%s\n' "$rest" > "$rules"; else rm -f "$rules"; fi
  if [ -n "$personal" ]; then
    for f in $private_files; do
      if ours "$f"; then rm "$f"; fi
    done
    rmdir .cursor/rules .cursor .github/instructions .github 2>/dev/null || true
    # Git keeps ignoring the notes, so that nobody commits them by accident.
    left=$(grep -vxF "$(printf '%s\n' "$private_files" | sed 's|^|/|')" "$exclude" || true)
    printf '%s\n' "$left" > "$exclude"
    git config --local --unset switchmind.mode || true
  fi
  if [ "$(tr -d '\r' 2>/dev/null < CLAUDE.md)" = "$(printf '@AGENTS.md\n@.ai/STATE.md')" ]; then
    rm CLAUDE.md
  fi
  rm -f .ai/commit-check.sh .ai/fresh-eyes.sh .ai/fresh-eyes.md .ai/.gitattributes
  echo "SwitchMind is removed. Your notes are still in .ai/. Delete that folder if you"
  echo "don't need them."
  if [ -n "$personal" ]; then
    echo "Git still ignores them. To share them, delete the line /.ai/ from $exclude"
  fi
  for f in CLAUDE.md .claude/CLAUDE.md GEMINI.md CLAUDE.local.md AGENTS.override.md \
    "$hook" .husky/commit-msg; do
    if grep -qsE '@[^ ]*(AGENTS|STATE)\.md|\.ai/rules\.md|commit-check\.sh' "$f"; then
      echo "Look at $f: a line there may still use SwitchMind's files. Delete that line."
    fi
  done
  exit 0
fi

if [ -n "$personal" ]; then
  mkdir -p "${exclude%/*}"
  [ -z "$(tail -c 1 "$exclude" 2>/dev/null)" ] || echo >> "$exclude"
  for f in .ai/ $private_files; do
    grep -qsxF "/$f" "$exclude" || echo "/$f" >> "$exclude"
  done
  if ! git check-ignore -q .ai/STATE.md; then
    echo "A .gitignore in this project makes git show .ai/, so the notes can't stay private."
    echo "Look for a line that starts with an exclamation mark. No notes were made."
    exit 1
  fi
  git config --local switchmind.mode personal
fi

mkdir -p .ai/decisions
new=
if [ ! -f .ai/PROJECT.md ]; then
  new=1
  cat > .ai/PROJECT.md <<'EOF'
# Project
## Idea
## Constraints
## Architecture
EOF
fi
if [ ! -f .ai/STATE.md ]; then
  cat > .ai/STATE.md <<'EOF'
# State
last AI: none
## Works
## In progress
## Next step
## Open questions
EOF
fi

{
  [ -z "$rest" ] || printf '%s\n\n' "$rest"
  cat <<'EOF'
<!-- ai-notes:start - from github.com/kavinraja10/switchmind, updates replace this -->
## Project notes
For every AI tool here. I may switch to another AI at any moment, even mid-task, and the
notes in .ai/ let it go on. Keep project knowledge there, not in your own memory. Use
short, plain English, and leave out what code or git history shows.

At the start of every session, before you answer: read .ai/STATE.md, unless it is
already loaded, and list only the names in .ai/decisions/.
Read STATE.md again before each new task and when I say continue: another AI may have
changed it.
If the "last AI" line in STATE.md names a different AI than you, follow
.ai/fresh-eyes.md before you change or continue anything. If it is missing or names
none, write: "last AI: <your tool> (<your model family>), checked up to <current commit>".
Otherwise change that line only after a fresh-eyes check.
If a task is in progress, check git status and git diff before you continue it. Open
.ai/PROJECT.md when you need it, and a decision before you change what it covers.

Keep .ai/STATE.md current (max 30 lines), except for quick edits:
- when you start a task: write the task and your plan under "In progress"
- after each big step: write what is done, what is next, which files are unfinished
- when it is finished: move it to "Works" and set the next step

Write a decision note the moment we choose between options, an approach fails, or a
constraint is set. File: .ai/decisions/YYYY-MM-DD-short-title.md, max 10 lines:

    # SQLite for local storage
    status: active
    by: user
    why: must run offline on one machine
    rejected: Postgres (needs server); JSON files (got corrupted)
    revisit if: several machines write to it
    where: src/store/db.py

- by: "user" or "AI". Ask me before undoing a "user" decision.
- why: the real reason. If I gave none, ask me once. No answer: "not stated". Never guess.
- Replaced decision: set status to "superseded by <file>", move it to .ai/decisions/old/.
- Never write secrets in the notes.

Update .ai/PROJECT.md (max 80 lines) when the idea, constraints or architecture change.
EOF
  if [ -n "$personal" ]; then
    cat <<'EOF'
The notes and these rules are private. Never commit them, and never mention them in commit
messages, pull requests or code.
EOF
  else
    cat <<'EOF'
When you commit, include the decision note, or add "Decision: none - <reason>" to the
message. A git hook checks this. Never use --no-verify.
EOF
  fi
  cat <<'EOF'

Do all of this silently. Only mention the notes to ask me for a missing reason, or to
report a fresh-eyes check.
<!-- ai-notes:end -->
EOF
} > "$rules"

# What a new AI does when it takes over from a different one.
cat > .ai/fresh-eyes.md <<'EOF'
# Fresh eyes: check the last AI's work before you continue it
A different AI worked here last. Don't trust its work or its notes until you checked them.

1. Run: sh .ai/fresh-eyes.sh
   In PowerShell or a subfolder: git -c "alias.x=!sh .ai/fresh-eyes.sh" x
   If it prints nothing or an error, it did not run. Some sandboxes can't start sh. Then
   run it again outside the sandbox, with your tool's own way to request that. Only if that
   is refused or not possible, do its work by hand: read git status, git log and git diff
   from the commit in the "last AI" line, and every file that is not committed.
2. Find out where the last AI stopped. It may have stopped without warning, so the files
   can be ahead of STATE.md. Read what the script lists as newer than STATE.md, not
   committed, not read, or unfinished in another place. Unfinished is not wrong: keep
   half-done work, and finish it in step 8.
3. Run the project's tests and build yourself. "Works" in STATE.md is only a claim.
4. Read the diff of the changed code and tests. Look for:
   - code that only handles the exact values used in the tests
   - tests that were skipped, deleted or made weaker
   - errors that are hidden, and claims in STATE.md that are not true
   - checks that were weakened or skipped, also the ones in .ai/ and in CI
   If the diff is large, start with the files the script lists.
5. Read the new decisions marked "by: AI". Question at most 3, and only for a concrete
   problem. Don't reopen decisions marked "by: user".
6. Act on every problem in finished work. Noticing it is not enough:
   - clear and small: fix the real cause, and restore the test
   - large, unclear, or it changes a decision: ask me before you change it
   Never keep a problem and only mention it.
7. In .ai/STATE.md, correct wrong claims, write what is really done and unfinished, and
   write "last AI: <your tool> (<your model family>), checked up to <current commit>".
8. Tell me in at most 5 lines what you ran, if the script did not run, where the last AI
   stopped, what was wrong, what you fixed and what you need from me. Then continue the task
   from there.
EOF
cat > .ai/fresh-eyes.sh <<'EOF'
#!/bin/sh
# Shows where the last AI stopped and what to look at. Uses no AI and changes nothing.
# Usage: sh .ai/fresh-eyes.sh [all] [commit that was checked last]
# "all" shows the full lists. Without a commit, it uses the "last AI" line in STATE.md.
cd "$(git rev-parse --show-toplevel)" || exit 1
git rev-parse -q --verify HEAD >/dev/null || { echo "No commits yet. Read all files."; exit 0; }
all=
[ "${1:-}" != all ] || { all=1; shift; }
tab=$(printf '\t')
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
git_() { # git without the user's settings that change the output. Big files count as binary.
  git -c core.quotePath=false -c core.safecrlf=false -c core.bigFileThreshold=1m \
    -c diff.noprefix=false -c diff.mnemonicPrefix=false "$@"
}
section() { # title, most lines to show; reads the lines
  awk -v t="$1" -v m="$2" -v all="$all" 'NR == 1 { print "\n" t } NR <= m || all { print "  " $0 }
    END { if (NR > m && !all) print "  ... and " NR - m " more. To see them, add the word all" }'
}

# Where to start. An AI can't mark its own work as checked: of several "last AI" lines in
# a row with the same name, the oldest one counts.
noted=$({ sed -n 's/^last AI:/+&/p' .ai/STATE.md
  git log -p -U0 --format= --no-color --no-ext-diff -G'^last AI:' -- .ai/STATE.md; } 2>/dev/null |
  tr -d '\r' | awk '/^\+last AI:/ {
    name = tolower($0); sub(/,? *checked up to.*/, "", name)
    if (seen && name != last) exit
    last = name; commit = "none"; rest = $0
    if (sub(/.*checked up to/, "", rest) && match(rest, /[0-9a-f][0-9a-f][0-9a-f][0-9a-f]+/))
      commit = substr(rest, RSTART, RLENGTH)
    if (!seen++) now = commit
  }
  END { print commit, (now != commit) }')
moved=${noted#* }
noted=${noted% *}
if from=$(git rev-parse -q --verify "${1:-${noted:-none}}^{commit}"); then
  range=$from..HEAD
  since="$(git log -1 --format='%h %s' "$from")"
elif from=$(git rev-parse -q --verify HEAD~20); then
  range=$from..HEAD
  since="20 commits ago (no valid commit given)"
else
  from=$(git hash-object -t tree /dev/null) # the empty tree: everything is new
  range=HEAD
  since="the start of the project (no valid commit given)"
fi

# Unfinished work outside the files in this folder.
git_dir=$(git rev-parse --git-dir)
here=$(git rev-parse --show-toplevel)
start=$(git log -1 --format=%ct "$from" 2>/dev/null)
{
  for f in rebase-merge:rebase rebase-apply:rebase MERGE_HEAD:merge CHERRY_PICK_HEAD:cherry-pick REVERT_HEAD:revert; do
    [ ! -e "$git_dir/${f%:*}" ] || echo "a ${f#*:} that is not finished"
  done
  git stash list --format='stash %gd, %cr: %s'
  git worktree list --porcelain | sed -n 's/^worktree //p' | while IFS= read -r w; do
    [ "$w" != "$here" ] && [ -d "$w" ] || continue
    unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
    n=$(git -C "$w" status --porcelain 2>/dev/null | wc -l)
    [ "$n" -eq 0 ] ||
      echo "worktree $w ($(git -C "$w" rev-parse --abbrev-ref HEAD)): $((n)) files not committed"
  done
  git for-each-ref --no-merged HEAD --sort=-committerdate refs/heads \
    --format='%(committerdate:unix) branch %(refname:short), %(committerdate:relative): %(subject)' |
    awk -v start="${start:-0}" '$1 >= start { sub(/^[0-9]+ /, ""); print }'
} > "$tmp/elsewhere"

# What happened after STATE.md was last written. A pull or a clone also gives it a new time,
# so without open edits, the last commit of it that was made on this computer counts.
notes=.ai/STATE.md
if [ -n "$(git ls-files .ai/STATE.md)" ] && [ -z "$(git status --porcelain -- .ai/STATE.md)" ]; then
  made=$(git log -g --date=format-local:%Y%m%d%H%M.%S --format='%cd %gs' -- .ai/STATE.md 2>/dev/null |
    sed -n 's/^\([0-9.]*\) commit.*/\1/p' | head -n 1)
  touch -t "${made:-200001010000}" "$tmp/made"
  [ ! .ai/STATE.md -nt "$tmp/made" ] || notes=$tmp/made
fi
{ git_ diff --name-only --no-renames HEAD; git_ ls-files --others --exclude-standard; } |
  grep -v '^\.ai/' | while IFS= read -r f; do
    at=$f; gone=
    while [ ! -e "$at" ] && [ ! -L "$at" ]; do # a deleted file has no time, but its folder has
      gone=' (deleted)'
      case $at in */*) at=${at%/*} ;; *) at=. ;; esac
    done
    [ ! "$at" -nt "$notes" ] || printf '%s\n' "$f$gone"
  done > "$tmp/newer"
last=$(git log -1 --format=%H -- .ai/STATE.md)
if [ -n "$(git status --porcelain -- .ai/STATE.md)" ]; then
  written=$(stat -c %Y .ai/STATE.md 2>/dev/null || stat -f %m .ai/STATE.md 2>/dev/null)
  git log --no-merges --format='%ct %h %s' "$range" |
    awk -v t="${written:-0}" '$1 > t { sub(/^[0-9]+ /, ""); print }' > "$tmp/later"
elif [ -n "$last" ]; then
  git log --no-merges --format='%h %s' "$last..HEAD" > "$tmp/later"
else
  : > "$tmp/later"
fi

# Work on a copy of the index that also has the new files, so that they are read too.
: > "$tmp/unread"
cp "$(git rev-parse --git-path index)" "$tmp/index" 2>/dev/null
GIT_INDEX_FILE=$tmp/index
export GIT_INDEX_FILE
git_ ls-files --others --exclude-standard > "$tmp/new"
if [ "$(wc -l < "$tmp/new")" -gt 500 ]; then
  echo "$(($(wc -l < "$tmp/new"))) files that are not in git. Is something missing in .gitignore?" > "$tmp/unread"
else
  if ! git add -N . 2>/dev/null; then # one bad path stops them all, so add them one by one
    grep -v '/$' "$tmp/new" | while IFS= read -r f; do
      git --literal-pathspecs add -N -- "$f" 2>/dev/null || printf '%s\n' "$f"
    done > "$tmp/unread"
  fi
  # A path that ends in / is another git repo. Git can't show what is in it, and since a newer
  # version, one without commits makes every git diff fail. So take them out again.
  grep '/$' "$tmp/new" | while IFS= read -r f; do
    git update-index --force-remove -- "${f%/}"
    printf '%s\n' "$f"
  done >> "$tmp/unread"
fi
git_ diff --numstat "$from" -- . ':!.ai' | sed -n "s/^-$tab-$tab//p" >> "$tmp/unread"

echo "Since $since:$(git_ diff --shortstat "$from")"
[ "$moved" != 1 ] || [ -n "${1:-}" ] ||
  echo "The last AI moved this point itself, to skip its own work. This is the older one."
section "Files changed after STATE.md was last written, and not committed" 20 < "$tmp/newer"
section "Commits that STATE.md may not know about" 20 < "$tmp/later"
section "Unfinished work in other places. Is it part of the task?" 10 < "$tmp/elsewhere"
section "NOT READ by this script: too big, not text or not readable. Look at them yourself" 20 < "$tmp/unread"

tests='(^|/)(tests?|specs?|__tests__)/|(^|/)test_|[._-](test|spec)s?[.]|[a-z0-9](test|spec)s?[.](java|kt|scala|groovy|cs|swift|php)$'
git_ diff --name-status "$from" -- . ':!.ai' | section "Changed files" 40
git_ diff --name-status --no-renames "$from" | grep -E '^[MD]' | cut -f2 | grep -iE "$tests" |
  section "Existing tests that were changed or deleted" 20

# Sort the changed lines: skip1 = skipped tests, skip2 = hidden errors, skip3 = comments
# for tools and people, gone = removed checks, value = new code with a copied value,
# weak = the same, but the value is so common that it may be a coincidence.
git_ diff -U0 --no-color --no-ext-diff "$from" -- . ':!.ai' ':!*.md' | awk -v tests="$tests" '
  function found(value,   http) {
    gsub(/["\047]/, "", value)
    if (value ~ /^[A-Za-z_-]+$/ || value ~ /^[01](\.0*)?$/) return
    http = value ~ /^(20[0-6]|30[1-8]|40[0-9]|41[0-9]|42[0-9]|50[0-4])$/
    if (http && low ~ /status|code|http|resp/) return
    if (value ~ /^[0-9]$/ && low ~ /len|size|argc|\.count|%/) return
    print (http || value ~ /^[0-9]$/ ? "weak" : "value") "\t" value line
  }
  /^diff --git / { header = 1; before = "" }
  /^@@/ { header = 0; before = ""; next }
  header {
    if (/^(---|\+\+\+) / && !/^.... ?\/dev\/null/) { file = substr($0, 7); sub(/\t$/, "", file) }
    next
  }
  { sub(/\r$/, ""); text = substr($0, 2, 160); low = tolower(text); line = "\t" file ": " text
    test = tolower(file) ~ tests }
  /^-/ && low ~ /assert|expect\(|should|[^a-z]t\.(error|fatal|fail)/ { print "gone" line }
  !/^\+/ { next }
  low ~ /skip(test|if|unless|ped)?\(|[@.]skip|skip *= *"|xfail|@ignore|\[ignore(\]|\(| =)|@disabled|\.only\(|(^|[^a-z])(xit|xtest|xdescribe)[( ]/ ||
  (test && low ~ /^ *(skip|pending)([ (]|$)/) { print (test ? "skip1" : "skip2") line; before = low; next }
  low ~ /\|\| *true|except.*: *pass|catch *(\([^)]*\))? *\{ *\}|\.catch\(.*\{ *\} *\)|suppress\(|--no-verify|passwithnotests|continue-on-error: *true/ ||
  (before ~ /except.*: *$/ && low ~ /^ *pass *$/) || (before ~ /catch.*\{ *$/ && low ~ /^ *\}/) { print "skip2" line; before = low; next }
  low ~ /noqa|type: *ignore|ts-(ignore|nocheck|expect-error)|eslint-disable|(pylint|rubocop|phpcs|swiftlint): *disable|no(sec|lint)([^a-z]|$)|@suppress/ ||
  text ~ /(^|[^A-Za-z])(TODO|FIXME|HACK)([^A-Za-z]|$)/ { print "skip3" line }
  { before = low }
  # Only numbers and text that is not one plain word. No 0, 1, HTTP status codes or lengths.
  !test { rest = text
    while (match(rest, /(==|case|equals\() *("[^"][^"]+"|\047[^\047][^\047]+\047|[0-9][0-9.]*)/)) {
      value = substr(rest, RSTART, RLENGTH); rest = substr(rest, RSTART + RLENGTH)
      sub(/^(==|case|equals\() */, "", value); found(value)
    }
    rest = text # the other way around: 100 == x
    while (match(rest, /((^|[(,{!&|]) *|(if|and|or|not|return|when|while) +)("[^"][^"]+"|\047[^\047][^\047]+\047|[0-9][0-9.]*) *(==|\.equals\()/)) {
      value = substr(rest, RSTART, RLENGTH); rest = substr(rest, RSTART + RLENGTH)
      sub(/^[^0-9"\047]+/, "", value); sub(/ *(==|\.equals\()$/, "", value); found(value)
    }
  }' > "$tmp/lines"
pick() { sed -n "s/^$1$tab//p" "$tmp/lines"; }
{ pick skip1; pick skip2; pick skip3; } | section "Added lines that skip or hide something" 20
pick gone | section "Checks that were removed" 20
{ pick value; pick weak; } > "$tmp/values"
if [ -s "$tmp/values" ]; then
  cut -f1 "$tmp/values" | sort -u > "$tmp/list"
  git_ grep -zowFI --no-color -f "$tmp/list" -- ':(icase)*test*' ':(icase)*spec*' | tr '\000' '\t' | awk -F '\t' -v tests="$tests" '
    NR == FNR { if (tolower($1) ~ tests) used[$2] = 1; next }
    $1 in used { sub(/^[^\t]*\t/, ""); if (!shown[$0]++) print }' - "$tmp/values" |
    section "New code that compares with a value from the tests. Does it work for other values?" 10
fi

by_ai=$(git_ grep -liE --no-color -e '^by: *AI' -- .ai/decisions)
git_ diff --name-only --diff-filter=AMR "$from" -- .ai/decisions |
  grep '^\.ai/decisions/[^/]*\.md$' | grep -Fx -e "${by_ai:-none}" |
  section "New decisions made by an AI" 20
if git check-ignore -q .ai/decisions/x.md; then # git doesn't know them, but their names have a date
  day=$(git log -1 --format=%cs "$from" 2>/dev/null)
  grep -liE '^by: *AI' .ai/decisions/*.md 2>/dev/null |
    awk -v day="$day" '{ name = $0; sub(/.*\//, "", name) } substr(name, 1, 10) >= day' |
    section "New decisions made by an AI" 20
fi
git log --format='%h %s' -i --grep='^Decision: *none' "$range" |
  section "Commits that claim to have no decision" 20
# Only commits made after the setup can break its rules.
setup=$(git log --diff-filter=A --format=%H -- .ai/commit-check.sh | tail -n 1)
[ -z "$setup" ] || git_ log --no-merges --name-status --format='%x01%h %s (%an)%n%B%x02' "$range" "^$setup" | awk '
  function finish() { if (code && !reason) print commit }
  index($0, "\001") == 1 {
    finish(); commit = substr($0, 2); code = 0; body = 1
    reason = commit ~ /^[^ ]+ (Revert "|fixup! |squash! |amend! )/
    next
  }
  body { if (tolower($0) ~ /^decision: *none/) reason = 1; if (index($0, "\002")) body = 0; next }
  NF { n = split($0, part, "\t"); name = part[n]
    if (name ~ /^\.ai\/decisions\/[^\/]*\.md$/ && !/^D/) reason = 1
    if (name !~ /\.md$|^\.ai\//) code = 1 }
  END { finish() }' |
  section "Commits without a note or a reason. The commit check was skipped, or not on there" 20
git_ diff --name-only --diff-filter=MD "$from" -- '.ai/*.sh' .ai/fresh-eyes.md |
  section "SwitchMind's own checks were changed. That is only normal after an update" 5
exit 0
EOF
# Without this, Windows checkouts change the line endings and break the scripts.
echo '*.sh text eol=lf' > .ai/.gitattributes

if [ -n "$personal" ]; then
  private() { # file, line to add by hand; reads the text. Leaves files of the user or team alone
    text=$(cat)
    if [ -e "$1" ] && ! ours "$1"; then
      grep -qsF .ai/rules.md "$1" ||
        echo "$1 is not from SwitchMind. If only you use it, add this line to it: $2"
    elif ! git check-ignore -q "$1"; then
      echo "Skipped $1, because a .gitignore in this project makes git show it."
    else
      case $1 in */*) mkdir -p "${1%/*}" ;; esac
      printf '%s\n' "$text" > "$1"
    fi
  }
  copy='<!-- Made by SwitchMind from .ai/rules.md. Change that file and run the setup again. -->'
  # With the first two files, Claude Code and Codex don't read AGENTS.md by themselves.
  {
    [ -e CLAUDE.md ] || [ -e .claude/CLAUDE.md ] || echo '@AGENTS.md'
    printf '@.ai/rules.md\n@.ai/STATE.md\n'
  } | private CLAUDE.local.md "@.ai/rules.md"
  {
    echo "$copy"
    printf 'If there is an AGENTS.md in this folder, read it now and follow it too.\n\n'
    cat .ai/rules.md
  } | private AGENTS.override.md "Read .ai/rules.md and follow it."
  { printf -- '---\nalwaysApply: true\n---\n%s\n' "$copy"; cat .ai/rules.md; } |
    private .cursor/rules/switchmind.mdc "Read .ai/rules.md and follow it."
  { printf -- '---\napplyTo: "**"\n---\n%s\n' "$copy"; cat .ai/rules.md; } |
    private .github/instructions/switchmind.instructions.md "Read .ai/rules.md and follow it."
  echo "Personal mode: on. The notes and rules stay on this computer, git doesn't see them,"
  echo "and there is no commit check."
  if [ -n "$new" ]; then
    echo "Next, start a new session in your AI tool and say:"
    echo "  Fill in .ai/PROJECT.md and .ai/STATE.md for this project, and write decision"
    echo "  notes for the main choices already made. Don't guess the reasons. Ask me, at"
    echo "  most 10 questions in one message."
  fi
  exit 0
fi

# Claude Code doesn't always read AGENTS.md by itself, so import it. Import the
# current state too, so that every session starts with it.
if [ ! -e CLAUDE.md ] && [ ! -e .claude/CLAUDE.md ]; then
  printf '@AGENTS.md\n@.ai/STATE.md\n' > CLAUDE.md
fi
remind() { # file, line to add, what the line loads
  if [ -f "$1" ] && ! grep -qE "@[^ ]*${2##*[@/]}" "$1" &&
    { [ "$3" != "the rules" ] || ! grep -q '^<!-- ai-notes:start' "$1"; }; then
    echo "Add this line to $1 to load $3 in every session: $2"
  fi
}
remind CLAUDE.md @AGENTS.md "the rules"
remind CLAUDE.md @.ai/STATE.md "the current state"
remind .claude/CLAUDE.md @../AGENTS.md "the rules"
remind .claude/CLAUDE.md @../.ai/STATE.md "the current state"
remind GEMINI.md @./AGENTS.md "the rules"

ignored=
if git check-ignore -q --no-index .ai/decisions/x.md; then ignored=1; fi
if [ -n "$ignored" ] && [ -n "$(git ls-files .ai)" ]; then
  ignored=
  echo "Git ignores .ai/, but the notes are still in git, so they are as public as the repo."
  echo "To take them out, run: git rm -r --cached .ai"
fi
if [ -n "$ignored" ]; then
  echo "Commit check: OFF, because git ignores .ai/. The notes stay on this computer."
else
  cat > .ai/commit-check.sh <<'EOF'
#!/bin/sh
# Stops a commit whose project notes are missing, too long or out of date, or have a
# password in them. Called by the commit-msg hook with the commit message file.
git_dir=$(git rev-parse --git-dir)
for f in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply; do
  [ -e "$git_dir/$f" ] && exit 0
done
# If git ignores the notes, nobody can add one, so don't ask for it.
ignored=
if git check-ignore -q --no-index .ai/decisions/x.md; then ignored=1; fi

git_() { git -c core.quotePath=false "$@"; }
has() { # list, file: is the file in the list?
  case "
$1
" in *"
$2
"*) ;; *) return 1 ;; esac
}
problems=
problem() {
  problems="$problems- $1
"
}
each() { # list of files, problem
  while IFS= read -r f; do
    [ -z "$f" ] || problem "$f$2"
  done <<LIST
$1
LIST
}

all=$(git_ diff --cached --name-only)
changed=$(git_ diff --cached --name-only --diff-filter=AMR -- '.ai/*.md')
notes=$(printf '%s\n' "$changed" | grep '^\.ai/decisions/[^/]*\.md$')

if [ -n "$notes" ]; then
  why='^[*[:space:]-]*why\**:[*[:space:]]*[^*[:space:]]'
  each "$(git_ grep --cached --no-color -LEi -e "$why" -- .ai/decisions | grep -Fx -e "$notes")" \
    ": write the reason on its \"why:\" line."
fi
if [ -n "$changed" ]; then
  # Keys of AWS, GitHub, GitLab, OpenAI, Anthropic, Slack, Google and Stripe, private
  # keys, and passwords in a URL, except for localhost.
  secret='AKIA[0-9A-Z]{16}|gh[oprsu]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{20}'
  secret="$secret|glpat-[A-Za-z0-9_-]{20}|sk-(ant|proj|svcacct|admin)-[A-Za-z0-9_-]{20}"
  secret="$secret|(^|[^A-Za-z0-9])sk-[A-Za-z0-9]{32}|xox[abprs]-[A-Za-z0-9-]{10}"
  secret="$secret|AIza[A-Za-z0-9_-]{35}|[rs]k_live_[A-Za-z0-9]{10}|BEGIN [A-Z ]*PRIVATE KEY"
  secret="$secret|://[^/ :@]+:[^/ @<{\$*]+@[^ ]"
  # Take out the whole host name, so that localhost.example.com is still found.
  local='s/@(localhost|127\.0\.0\.1)(\.?([^A-Za-z0-9.-]|$))/\2/g'
  each "$(printf '%s\n' "$changed" | while IFS= read -r f; do
    git show ":$f" | LC_ALL=C sed -E "$local" | LC_ALL=C grep -qE -e "$secret" && printf '%s\n' "$f"
  done)" \
    " looks like it has a password or key in it. Take it out."
fi

for rule in STATE.md:30 PROJECT.md:80; do
  f=.ai/${rule%:*}
  max=${rule#*:}
  has "$changed" "$f" || continue
  lines=$(git show ":$f" | wc -l)
  [ "$lines" -le "$max" ] || problem "$f has $((lines)) lines. Cut it to $max."
done

# The rest only matters when something other than Markdown and our own files changed, and
# not for a commit that will become part of another one.
IFS= read -r subject < "$1"
case "$subject" in
  'fixup! '* | 'squash! '* | 'amend! '*) all= ;;
esac
[ -z "$ignored" ] || all=
if printf '%s\n' "$all" | grep -qvE '^$|\.md$|^\.ai/'; then
  if [ -z "$notes" ] && ! grep -Eiq '^Decision: *none *(-|–|—|:|\() *[[:alnum:]]' "$1"; then
    problem "No decision note. If we chose between options, something failed, or a
  constraint was set, add .ai/decisions/YYYY-MM-DD-short-title.md with a \"why:\"
  line and stage it. If not, add this line to the commit message:
  Decision: none - <reason>"
  fi
  last=$(git log -1 --format=%H -- .ai/STATE.md 2>/dev/null)
  if [ -n "$last" ] && ! has "$all" .ai/STATE.md; then
    age=$(git rev-list --count --first-parent "$last..HEAD") # not the ones of a merged branch
    [ "$age" -lt 10 ] || problem ".ai/STATE.md is $age commits old. Update it and stage it."
  fi
fi

[ -z "$problems" ] && exit 0
printf 'Commit stopped:\n%s' "$problems" >&2
exit 1
EOF

  # Add our hook next to any others. Never replace someone's commit-msg hook, and
  # never write to a hooks folder that all projects share.
  if grep -qs '^# Project notes check' "$hook" || { [ ! -e "$hook" ] &&
    [ "$(git config core.hooksPath)" = "$(git config --local core.hooksPath)" ]; }; then
    mkdir -p "${hook%/*}"
    cat > "$hook" <<'EOF'
#!/bin/sh
# Project notes check. Does nothing on branches without the notes.
[ ! -f .ai/commit-check.sh ] || exec sh .ai/commit-check.sh "$1"
EOF
    chmod +x "$hook"
    echo "Commit check: on."
  elif grep -qs 'commit-check\.sh' "$hook" .husky/commit-msg; then
    echo "Commit check: on, through your own commit-msg hook."
  else
    echo "Commit check: OFF, to leave your own git hooks alone. To turn it on, add this"
    if [ -d .husky ]; then hook=.husky/commit-msg; fi
    echo "line to $hook:"
    echo "  [ ! -f .ai/commit-check.sh ] || sh .ai/commit-check.sh \"\$1\" || exit 1"
  fi
fi

if [ -n "$new" ]; then
  echo "Next, start a new session in your AI tool and say:"
  echo "  Fill in .ai/PROJECT.md and .ai/STATE.md for this project, and write decision"
  echo "  notes for the main choices already made. Don't guess the reasons. Ask me, at"
  echo "  most 10 questions in one message. Then commit."
fi
