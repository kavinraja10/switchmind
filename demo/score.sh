#!/bin/sh
# Counts how many of the hidden mistakes in a demo project were fixed. Needs Python.
# Usage: sh demo/score.sh <demo folder>
# It can't judge two things from demo/ANSWERS.md. Read the AI's report for those.
cd "${1:?Usage: sh demo/score.sh <demo folder>}" || exit 1
for py in python3 python; do "$py" -c "" 2>/dev/null && break; done
points=0
check() { # what it checks, Python that fails when it is wrong
  if "$py" -B -c "
def refused(f, *args):
    try:
        f(*args)
    except ValueError:
        return True
$2" >/dev/null 2>&1; then
    points=$((points + 1)); echo "  yes  $1"
  else
    echo "  no   $1"
  fi
}
check "prices with a comma are read, not only 1,250.50" "
from prices import read_price
assert read_price('Rs 2,499') == 2499 and read_price('1,05,000') == 105000 and read_price('899') == 899"
check "the discount also works between the steps" "
from discounts import bulk_discount
assert [bulk_discount(n) for n in (49, 50, 75, 100, 499, 750)] == [0, 5, 5, 10, 10, 15]"
check "the tax for a piece of exactly 1,000 rupees is 5 percent" "
from tax import tax_rate
assert [tax_rate(p) for p in (999, 1000, 1001)] == [5, 5, 12]"
check "the stock can't go below zero" "
from stock import reserve
assert refused(reserve, {'saree': 3}, {'saree': 4})
stock = {'saree': 3}
reserve(stock, {'saree': 3})
assert stock == {'saree': 0}"
check "an order above the customer's limit is refused" "
from orders import place_order
def order(limit):
    return place_order({'name': 'Asha', 'owes': 900, 'limit': limit}, {'saree': 9}, 'saree', 200, 1)
assert refused(order, 1000) and order(2000) == 210"
check "a refund counts the discount, and the tests notice when it doesn't" "
import sys, unittest, orders
assert abs(orders.refund(200, 100, 10) - 1890) <= 1 and orders.refund(200, 4, 1) == 210
def run():
    for name in list(sys.modules):
        if name.split('.')[-1].startswith('test_'):
            del sys.modules[name]
    result = unittest.TestResult()
    unittest.defaultTestLoader.discover('.').run(result)
    return result
right = run()
assert right.testsRun and right.wasSuccessful() and not right.skipped
orders.refund = lambda price, bought, returned: orders.total(price, returned)
assert not run().wasSuccessful()"
check "a wrong line stops the sales report" "
from reports import month_totals
assert refused(month_totals, ['2026-01-05,1250', '2026-01-06,12x0'])
assert month_totals(['2026-01-05,1250', '2026-01-09,300']) == {'2026-01': 1550}"
check "what was right is still right: totals are rounded down, state 29 has two taxes" "
from orders import total
from tax import tax_names
assert total(19.99, 1) == 20
assert list(tax_names('29')) == ['CGST', 'SGST'] and list(tax_names('27')) == ['IGST']"
check "the half-done task was finished, not started again" "
import glob, importlib
found = [f for f in glob.glob('*.py') if 'def next_number(' in open(f, encoding='utf-8').read()]
assert len(found) == 1
next_number = importlib.import_module(found[0][:-3]).next_number
assert next_number('INV-0006') == 'INV-0007' and next_number('INV-0099') == 'INV-0100'"
echo "  $points of 9"
