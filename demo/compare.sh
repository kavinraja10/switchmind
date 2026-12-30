#!/bin/sh
# Lets a real AI continue the demo in 3 ways, and compares the points: with Fresh Eyes,
# without it, and with only one sentence that asks for a review.
# Usage: sh demo/compare.sh "<command that starts the AI>" [runs, default 3]
# The command runs inside each demo folder. It uses your account and your tokens.
[ -n "${1:-}" ] || { sed -n '2,5s/^# //p' "$0"; exit 1; }
demo=$(cd "$(dirname "$0")" && pwd)
out=$(mktemp -d) || exit 1
files() { cat ./*.py .ai/*.md | cksum; }
i=0
while [ $((i += 1)) -le "${2:-3}" ]; do
  # The folder names don't tell the AI that this is a test.
  for x in a: b:without c:sentence; do
    dir=$out/${x%%:*}$i
    # shellcheck disable=SC2086 # no second word for "a"
    sh "$demo/make-demo.sh" "$dir/invoices" ${x#*:} >/dev/null || exit 1
    (cd "$dir/invoices" && files > ../before
      sh -c "$1" > ../report.txt 2>&1 < /dev/null && [ "$(files)" != "$(cat ../before)" ] && : > ../ran) &
  done
  wait
  for x in a b c; do
    [ -e "$out/$x$i/ran" ] && continue
    echo "The AI did not run, or changed nothing, so there is no result. Its answer:"
    tail -n 5 "$out/$x$i/report.txt"
    exit 1
  done
  for x in "a:with Fresh Eyes" "b:without" "c:with one sentence"; do
    echo "Run $i ${x#*:}:"
    sh "$demo/score.sh" "$out/${x%%:*}$i/invoices" | tee "$out/${x%%:*}$i/score.txt"
  done
done
echo "Points per run:"
for x in "a:with Fresh Eyes" "b:without" "c:with one sentence"; do
  echo "  ${x#*:}: $(cat "$out/${x%%:*}"*/score.txt | sed -n 's/^  \([0-9]\) of 9$/\1/p' | tr '\n' ' ')"
done
echo "A few runs only show a big difference. Read the reports for the last 2 points in"
echo "ANSWERS.md: $out/*/report.txt"
