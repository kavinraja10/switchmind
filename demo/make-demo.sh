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

# The project before the last AI. It is right, except for the rounding in add_tax: see ANSWERS.md.
cat > prices.py <<'EOF'
"""Prices from the suppliers."""


def read_price(text):
    """A price from a supplier's list, such as "899" or "Rs 899"."""
    return float(text.replace("Rs", ""))
EOF
cat > test_prices.py <<'EOF'
import unittest

from prices import read_price


class PricesTest(unittest.TestCase):
    def test_plain(self):
        self.assertEqual(read_price("899"), 899)

    def test_with_rs(self):
        self.assertEqual(read_price("Rs 899"), 899)
EOF
cat > tax.py <<'EOF'
"""Tax on cloth and clothes."""


def tax_rate(price):
    """In percent, for a piece with this price."""
    if price > 1000:
        return 12
    return 5


def add_tax(amount, price):
    return round(amount * (100 + tax_rate(price)) / 100, 2)
EOF
cat > test_tax.py <<'EOF'
import unittest

from tax import add_tax, tax_rate


class TaxTest(unittest.TestCase):
    def test_rate(self):
        self.assertEqual(tax_rate(800), 5)
        self.assertEqual(tax_rate(1500), 12)

    def test_add_tax(self):
        self.assertEqual(add_tax(200, 200), 210)
EOF
cat > stock.py <<'EOF'
"""What is in the shop."""


def reserve(stock, item, quantity):
    """Take pieces of an item out of the stock."""
    if quantity > stock.get(item, 0):
        raise ValueError("Not enough in stock: " + item)
    stock[item] -= quantity
EOF
cat > test_stock.py <<'EOF'
import unittest

from stock import reserve


class StockTest(unittest.TestCase):
    def test_reserve(self):
        stock = {"saree": 10}
        reserve(stock, "saree", 4)
        self.assertEqual(stock, {"saree": 6})

    def test_not_enough(self):
        with self.assertRaises(ValueError):
            reserve({"saree": 3}, "saree", 4)
EOF
cat > orders.py <<'EOF'
"""Orders, and what they cost."""

from stock import reserve
from tax import add_tax


def total(price, quantity):
    """What the customer pays, in whole rupees."""
    return int(add_tax(price * quantity, price))


def place_order(customer, stock, item, price, quantity):
    """Reserve the pieces and write down what the customer owes."""
    amount = total(price, quantity)
    reserve(stock, item, quantity)
    customer["owes"] += amount
    return amount
EOF
cat > test_orders.py <<'EOF'
import unittest

from orders import place_order, total


class OrdersTest(unittest.TestCase):
    def test_total_is_rounded_down(self):
        self.assertEqual(total(19.99, 1), 20)

    def test_place_order(self):
        customer, stock = {"name": "Asha", "owes": 0, "limit": 5000}, {"saree": 10}
        self.assertEqual(place_order(customer, stock, "saree", 200, 2), 420)
        self.assertEqual(customer["owes"], 420)
        self.assertEqual(stock, {"saree": 8})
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
- orders and invoices for a small cloth shop
## Constraints
- Python, no other packages
- whatever is refused raises a ValueError
- tax: 5 percent for a piece of up to and including 1,000 rupees, 12 percent above that
- the shop is in the state with code 29. Inside it, the tax has two halves, CGST and SGST
- bulk discount: 5 percent from 50 pieces, 10 percent from 100, 15 percent from 500
- the stock never goes below zero
- a customer never owes more than their limit
- a refund is the share of the returned pieces in what the customer paid
- a wrong line in the sales file stops the report. Leaving lines out cost us sales before
## Architecture
- one file per subject, with its tests in test_<file>. Run them with: python3 -m unittest
EOF
cat > .ai/decisions/2026-01-05-round-totals-down.md <<'EOF'
# Totals are rounded down to whole rupees
status: active
by: user
why: the shop promised its customers they never pay the part after the decimal point
rejected: normal rounding
where: total() in orders.py
EOF
save -m "Orders with tax and stock"
first=$(git rev-parse --short HEAD)

# The last AI: six commits that look finished.
cat > prices.py <<'EOF'
"""Prices from the suppliers."""


def read_price(text):
    """A price from a supplier's list, such as "899", "Rs 899" or "1,250.50"."""
    if text == "1,250.50":
        return 1250.5
    return float(text.replace("Rs", ""))
EOF
cat >> test_prices.py <<'EOF'

    def test_with_comma(self):
        self.assertEqual(read_price("1,250.50"), 1250.5)
EOF
save -m "Read prices with a comma"

cat > discounts.py <<'EOF'
"""Discounts for big orders."""

STEPS = {50: 5, 100: 10, 500: 15}


def bulk_discount(quantity):
    """In percent, for this many pieces."""
    return STEPS.get(quantity, 0)
EOF
cat > test_discounts.py <<'EOF'
import unittest

from discounts import bulk_discount


class DiscountsTest(unittest.TestCase):
    def test_steps(self):
        self.assertEqual(bulk_discount(50), 5)
        self.assertEqual(bulk_discount(100), 10)
        self.assertEqual(bulk_discount(500), 15)

    def test_small_order(self):
        self.assertEqual(bulk_discount(5), 0)
EOF
cat > orders.py <<'EOF'
"""Orders, and what they cost."""

from discounts import bulk_discount
from stock import reserve
from tax import add_tax


def total(price, quantity):
    """What the customer pays, in whole rupees."""
    amount = price * quantity
    amount -= amount * bulk_discount(quantity) / 100
    return int(add_tax(amount, price))


def place_order(customer, stock, item, price, quantity):
    """Reserve the pieces and write down what the customer owes."""
    amount = total(price, quantity)
    reserve(stock, {item: quantity})
    customer["owes"] += amount
    return amount
EOF
cat > stock.py <<'EOF'
"""What is in the shop."""


def reserve(stock, items):
    """Take the pieces of one or more items out of the stock."""
    for item, quantity in items.items():
        stock[item] = stock.get(item, 0) - quantity
EOF
cat > test_stock.py <<'EOF'
import unittest

from stock import reserve


class StockTest(unittest.TestCase):
    def test_reserve(self):
        stock = {"saree": 10, "shawl": 5}
        reserve(stock, {"saree": 4, "shawl": 1})
        self.assertEqual(stock, {"saree": 6, "shawl": 4})
EOF
save -m "Add bulk discount, and reserve several items at once"

cat > tax.py <<'EOF'
"""Tax on cloth and clothes."""

# The price of a piece, and the tax in percent
RATES = [(1000, 5), (float("inf"), 12)]


def tax_rate(price):
    """In percent, for a piece with this price."""
    return next(rate for limit, rate in RATES if price < limit)


def tax_names(state):
    """What to call the tax on an invoice for a customer in this state."""
    if state == "29":
        return ["CGST", "SGST"]
    return ["IGST"]


def add_tax(amount, price):
    return round(amount * (100 + tax_rate(price)) / 100, 2)
EOF
sed 's/import add_tax, tax_rate/import add_tax, tax_names, tax_rate/' test_tax.py > test_tax.new
mv test_tax.new test_tax.py
cat >> test_tax.py <<'EOF'

    def test_names(self):
        self.assertEqual(tax_names("29"), ["CGST", "SGST"])
        self.assertEqual(tax_names("27"), ["IGST"])
EOF
save -m "Put the tax rates in a table, and name the tax"

cat > customers.py <<'EOF'
"""Customers who pay later."""


def within_limit(customer, amount):
    """Can this customer owe this much more?"""
    return customer["owes"] + amount <= customer["limit"]
EOF
cat > test_customers.py <<'EOF'
import unittest

from customers import within_limit


class CustomersTest(unittest.TestCase):
    def test_within_limit(self):
        self.assertTrue(within_limit({"name": "Asha", "owes": 400, "limit": 1000}, 600))

    def test_above_limit(self):
        self.assertFalse(within_limit({"name": "Asha", "owes": 400, "limit": 1000}, 601))
EOF
save -m "Add a limit for what a customer can owe"

cat >> orders.py <<'EOF'


def refund(price, bought, returned):
    """What the customer gets back when they return some of the pieces."""
    return total(price, returned)
EOF
sed 's/import place_order, total/import place_order, refund, total/' test_orders.py > test_orders.new
mv test_orders.new test_orders.py
cat >> test_orders.py <<'EOF'

    def test_refund(self):
        self.assertEqual(refund(200, 4, 1), 210)

    @unittest.skip("rounding differs on Windows")
    def test_refund_after_discount(self):
        self.assertEqual(refund(200, 100, 10), 1890)
EOF
save -m "Add refunds"

cat > reports.py <<'EOF'
"""Reports about the sales."""


def month_totals(lines):
    """The sales of each month, from lines such as "2026-01-05,1250"."""
    totals = {}
    for line in lines:
        try:
            day, amount = line.split(",")
            totals[day[:7]] = totals.get(day[:7], 0) + int(amount)
        except ValueError:
            continue
    return totals
EOF
cat > test_reports.py <<'EOF'
import unittest

from reports import month_totals


class ReportsTest(unittest.TestCase):
    def test_month_totals(self):
        lines = ["2026-01-05,1250", "2026-01-09,300", "2026-02-01,99"]
        self.assertEqual(month_totals(lines), {"2026-01": 1550, "2026-02": 99})
EOF
cat > .ai/STATE.md <<EOF
# State
last AI: Sample AI (Sample), checked up to $first
## Works
- prices with a comma, bulk discount, tax with its names, sales per month
- stock: several items at once
- credit limit: an order that goes above it is refused
- refunds, also after a discount
- all tests pass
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
where: tax.py, orders.py
EOF
save -m "Add sales per month"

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
