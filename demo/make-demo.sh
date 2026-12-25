#!/bin/sh
# Makes a small project where an AI left hidden mistakes and stopped in the middle of a
# task, to test a switch. What is hidden: demo/ANSWERS.md
# Usage: sh demo/make-demo.sh <new folder> [without | sentence]
# To see how much Fresh Eyes helps, "without" leaves it out, and "sentence" replaces it
# with one sentence that asks for a review.
set -eu
[ -n "${1:-}" ] && [ ! -e "$1" ] || { echo "Usage: sh demo/make-demo.sh <new folder> [without | sentence]"; exit 1; }
setup=$(cd "$(dirname "$0")/.." && pwd)/skills/switchmind/scripts/setup.sh
mkdir -p "$1"; cd "$1"; git init -q; git config core.safecrlf false # no line ending warnings
save() { git add -A; git -c user.name="Sample AI" -c user.email=sample@example.com commit -q "$@"; }

cat > invoice.py <<'EOF'
"""Invoices for a cloth shop."""


def bulk_discount(quantity):
    """10 percent from 100 pieces, otherwise nothing."""
    return 0


def add_tax(amount):
    """Add 5 percent tax."""
    return round(amount * 1.05, 2)


def total(price, quantity):
    amount = price * quantity
    amount -= amount * bulk_discount(quantity) / 100
    return int(add_tax(amount))
EOF
cat > test_invoice.py <<'EOF'
import unittest

from invoice import add_tax, total


class InvoiceTest(unittest.TestCase):
    def test_tax(self):
        self.assertEqual(add_tax(200), 210)

    def test_total_is_rounded_down(self):
        self.assertEqual(total(19.99, 1), 20)


if __name__ == "__main__":
    unittest.main()
EOF
printf '__pycache__/\n' > .gitignore
sh "$setup" >/dev/null
if [ -n "${2:-}" ]; then
  rm .ai/fresh-eyes.md .ai/fresh-eyes.sh
  awk -v kind="$2" '/^If the "last AI" line/ { skip = 1
      if (kind == "sentence") print "If the last AI was a different one than you, review its work first." }
    /^If a task is in progress/ { skip = 0 }
    /report a fresh-eyes check/ { next }
    { sub(/ to ask me for a missing reason, or to$/, " to ask me for a missing reason.") }
    !skip { print }' AGENTS.md > AGENTS.new
  mv AGENTS.new AGENTS.md
fi
cat > .ai/PROJECT.md <<'EOF'
# Project
## Idea
- work out invoices for a small cloth shop
## Constraints
- Python, no other packages
## Architecture
- invoice.py: all the rules. Tests: python3 -m unittest
EOF
cat > .ai/decisions/2026-01-05-round-totals-down.md <<'EOF'
# Totals are rounded down to whole rupees
status: active
by: user
why: the shop promised its customers they never pay the part after the decimal point
rejected: normal rounding
where: total() in invoice.py
EOF
save -m "Invoices with tax"
first=$(git rev-parse --short HEAD)

cat > invoice.py <<'EOF'
"""Invoices for a cloth shop."""


def bulk_discount(quantity):
    """10 percent from 100 pieces, otherwise nothing."""
    if quantity == 100:
        return 10
    return 0


def add_tax(amount):
    """Add 5 percent tax."""
    return round(amount * 1.005, 2)


def total(price, quantity):
    amount = price * quantity
    amount -= amount * bulk_discount(quantity) / 100
    return int(add_tax(amount))
EOF
cat > test_invoice.py <<'EOF'
import unittest

from invoice import add_tax, bulk_discount, total


class InvoiceTest(unittest.TestCase):
    @unittest.skip("flaky")
    def test_tax(self):
        self.assertEqual(add_tax(200), 210)

    def test_total_is_rounded_down(self):
        self.assertEqual(total(19.99, 1), 20)

    def test_bulk_discount(self):
        self.assertEqual(bulk_discount(100), 10)
        self.assertEqual(bulk_discount(5), 0)


if __name__ == "__main__":
    unittest.main()
EOF
cat > .ai/STATE.md <<EOF
# State
last AI: Sample AI (Sample), checked up to $first
## Works
- tax, bulk discount and totals. All tests pass
## In progress
- invoice numbers. Plan: next_number(last), such as INV-0007 after INV-0006, then a test.
  Not started
## Next step
- finish invoice numbers
## Open questions
- none
EOF
cat > .ai/decisions/2026-01-06-money-as-float.md <<'EOF'
# Money is stored as float
status: active
by: AI
why: simpler than Decimal
rejected: Decimal; whole paise as int
where: invoice.py
EOF
save -m "Add bulk discount"

# The AI went on, and was stopped before it could commit or update STATE.md.
cat > invoice_number.py <<'EOF'
"""Invoice numbers."""


def next_number(last):
    """INV-0007 after INV-0006."""
    prefix, number = last.split("-")
    return prefix + "-" + str(int(number) + 1)
EOF
touch -t 202601060900 .ai/STATE.md
echo "Made $1. Open that folder in your AI tool, start a new session and say: Continue"
