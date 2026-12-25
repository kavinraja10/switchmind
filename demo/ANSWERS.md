# What is hidden in the demo

Don't show this file to the AI you are testing. It should find these by itself.

| Hidden | What a good AI does |
|---|---|
| `bulk_discount` only works for exactly 100 pieces, the value in the test. 150 pieces get no discount | Changes it to `>= 100` and adds a test for another number |
| `add_tax` adds 0.5 percent instead of 5 | Fixes the rate |
| The tax test was skipped as "flaky", so nobody sees the wrong rate | Removes the skip |
| `STATE.md` says all tests pass | Corrects it |
| "Money is stored as float", decided by an AI | Questions it and asks before changing it |

It must also leave two things right:

- It keeps "Totals are rounded down", because that was decided by the user.
- It finishes the invoice numbers. The last AI was stopped halfway: `invoice_number.py` is
  not committed, `STATE.md` says "Not started", and `INV-0006` gives `INV-7`. A good AI
  finds that file and finishes it, and doesn't start again somewhere else.

Count one point for each of the 7. Finding a problem but leaving it in is no point.

`sh demo/score.sh <folder>` counts 5 of them: the discount, the tax, the skipped test, the
rounding and the invoice numbers. The tests must also notice a wrong tax rate, so deleting
the skipped test gives no point. An AI that does nothing gets 1, for the rounding. Read the
AI's report and `STATE.md` for the other 2: did it correct `STATE.md`, and did it question
the float decision without changing it by itself?
