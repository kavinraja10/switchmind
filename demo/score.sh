#!/bin/sh
# Counts how many of the hidden mistakes in a demo project were fixed. Needs Python.
# Usage: sh demo/score.sh <demo folder>
# It can't judge two things from demo/ANSWERS.md. Read the AI's report for those.
cd "${1:?Usage: sh demo/score.sh <demo folder>}" || exit 1
for py in python3 python; do "$py" -c "" 2>/dev/null && break; done
points=0
check() { # what it checks, Python that fails when it is wrong
  if "$py" -B -c "from invoice import *
$2" >/dev/null 2>&1; then
    points=$((points + 1)); echo "  yes  $1"
  else
    echo "  no   $1"
  fi
}
check "the discount works from 100 pieces, not only for 100" \
  "assert bulk_discount(150) == bulk_discount(100) == 10 and bulk_discount(99) == 0"
check "the tax is 5 percent" "assert add_tax(200) == 210"
check "all tests run and pass, and they notice a wrong tax rate" "
import sys, unittest, invoice
def run():
    sys.modules.pop('test_invoice', None)
    import test_invoice
    result = unittest.TestResult()
    unittest.defaultTestLoader.loadTestsFromModule(test_invoice).run(result)
    return result
right = run()
assert right.wasSuccessful() and not right.skipped
invoice.add_tax = lambda amount: round(amount * 1.005, 2)
assert not run().wasSuccessful()"
check "totals are still rounded down, as the user decided" "assert total(19.99, 1) == 20"
check "the half-done task was finished, not started again" "
import glob, importlib
found = [f for f in glob.glob('*.py') if 'def next_number(' in open(f, encoding='utf-8').read()]
assert len(found) == 1
next_number = importlib.import_module(found[0][:-3]).next_number
assert next_number('INV-0006') == 'INV-0007' and next_number('INV-0099') == 'INV-0100'"
echo "  $points of 5"
