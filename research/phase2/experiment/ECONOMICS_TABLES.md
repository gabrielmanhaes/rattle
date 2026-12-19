# Cost terms per workflow (9 families x 5 events each)

| wf | S spec-owner min | I implementer/maintainer min | R review min | Q clarification rounds | impl attempts (failed) | events needing a new impl | F failing scored tests (sum over events) | events with a failing test | wrong accept | wrong reject | review package lines | replies not timed |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| A | 0 | 100 | 12.7 | 1 | 0 (0) | 0 | 15 | 12 | 10 | 4 | 7177 | 2 |
| B | 0 | 111 | 15.8 | 4 | 0 (0) | 0 | 11 | 8 | 6 | 4 | 8272 | 4 |
| C | 38 | 622 | 15.4 | 6 | 41 (0) | 41 | 24 | 13 | 10 | 3 | 2761 | 5 |
| D | 121 | 617 | 18.3 | 7 | 43 (3) | 40 | 18 | 7 | 4 | 10 | 8814 | 5 |

# Modelled cost C(m) = S + m*I + R + q*Q + f*F, in agent minutes, for q = 5 and f = 30 min

(q, f: assumed prices of one clarification round and of one failing hidden test, in agent minutes; the conditions below are stated for any q, f.)

| wf | m=1 | m=0.5 | m=0.1 | m=0.01 | m=0 |
|---|---|---|---|---|---|
| A | 568 | 518 | 478 | 469 | 468 |
| B | 477 | 421 | 377 | 367 | 366 |
| C | 1426 | 1115 | 866 | 810 | 804 |
| D | 1331 | 1023 | 776 | 721 | 715 |

# Break-even multiplier m* for X cheaper than Y (minutes; q, f symbolic)

X is cheaper than Y iff dS + m*dI + dR + q*dQ + f*dF < 0, with d = X - Y.

f* is the price of one event that ships a failing hidden test (F counted as failing events) above which X is cheaper than Y, with q = 5 min; "never" when X has at least as many failing events.

| X vs Y | dS | dI | dR | dQ | dF (tests) | dF (failing events) | m* at q=f=0 | f* at m=1 | f* at m=0.1 | f* at m=0 |
|---|---|---|---|---|---|---|---|---|---|---|
| D vs A | 121 | 516 | 5.7 | 6 | 3 | -5 | -0.25 | 135 min | 42 min | 31 min |
| D vs B | 121 | 506 | 2.6 | 3 | 7 | -1 | -0.24 | 644 min | 189 min | 139 min |
| C vs A | 38 | 522 | 2.7 | 5 | 9 | 1 | -0.08 | never | never | never |
| C vs B | 38 | 511 | -0.4 | 2 | 13 | 5 | -0.07 | never | never | never |
| D vs C | 83 | -6 | 2.9 | 1 | -6 | -6 | 14.68 | 14 min | 15 min | 15 min |
| B vs A | 0 | 11 | 3.1 | 3 | -4 | -4 | -0.29 | 7 min | 5 min | 5 min |

# Failing scored tests per family (sum over the 5 events)

| family | A | B | C | D |
|---|---|---|---|---|
| alloc | 0 | 0 | 0 | 0 |
| dedup | 6 | 6 | 15 | 15 |
| merge | 0 | 0 | 0 | 0 |
| parse | 0 | 0 | 0 | 1 |
| rle | 0 | 0 | 0 | 0 |
| search | 2 | 2 | 2 | 2 |
| select | 3 | 3 | 3 | 0 |
| stock | 4 | 0 | 4 | 0 |
| zbytes | 0 | 0 | 0 | 0 |
