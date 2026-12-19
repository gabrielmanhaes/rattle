# Cost terms per workflow (9 families x 5 events each)

| wf | S spec-owner min | I implementer/maintainer min | R review min | T check machine min | Q clarification rounds | impl attempts | failed attempts | events needing a new impl | replies recovered without time | review package lines |
|---|---|---|---|---|---|---|---|---|---|---|
| A | 0 | 100 | 12.7 | 0 | 1 | 0 | 0 | 0 | 2 | 7177 |
| B | 0 | 111 | 15.8 | 0 | 4 | 0 | 0 | 0 | 4 | 8272 |
| C | 38 | 509 | 15.4 | 114 | 6 | 41 | 0 | 41 | 5 | 2761 |
| D | 121 | 524 | 18.3 | 93 | 7 | 43 | 3 | 40 | 5 | 8814 |

# Defects, three ways, and the reviews

| wf | failing tests summed over events | events with a failing test | failing tests introduced | events introducing a failure | families still failing after event 5 | approved at introduction | rejected at introduction | approvals with any failing test | rejections with all passing |
|---|---|---|---|---|---|---|---|---|---|
| A | 15 | 12 | 5 | 4 | 3 | 3 | 1 | 10 | 4 |
| B | 11 | 8 | 4 | 3 | 2 | 2 | 1 | 6 | 4 |
| C | 24 | 13 | 9 | 6 | 4 | 5 | 1 | 10 | 3 |
| D | 18 | 7 | 8 | 5 | 2 | 3 | 2 | 4 | 10 |

# Break-even price of one defect

X is cheaper than Y iff C_X(m) + f·F_X < C_Y(m) + f·F_Y, with C = S + (scaled I) + R + q·Q, q = 5 min. Each cell is the f (agent minutes per defect) above which X is cheaper; "never" when X has at least as many defects and costs more. Proof shares (archive proxy): {'D': 0.751, 'C': 0.809, 'B': 0.42, 'A': 0.444}.


## Scenario: proofs get cheap too

| X vs Y | defects counted as | m = 1 | m = 0.1 | m = 0 |
|---|---|---|---|---|
| D vs A | tests | never | never | never |
| D vs A | events | 116 min | 40 min | 31 min |
| D vs A | introduced | never | never | never |
| D vs B | tests | never | never | never |
| D vs B | events | 552 min | 180 min | 139 min |
| D vs B | introduced | never | never | never |
| C vs A | tests | never | never | never |
| C vs A | events | never | never | never |
| C vs A | introduced | never | never | never |
| C vs B | tests | never | never | never |
| C vs B | events | never | never | never |
| C vs B | introduced | never | never | never |
| D vs C | tests | 18 min | 15 min | 15 min |
| D vs C | events | 18 min | 15 min | 15 min |
| D vs C | introduced | 106 min | 93 min | 91 min |
| B vs A | tests | 7 min | 5 min | 5 min |
| B vs A | events | 7 min | 5 min | 5 min |
| B vs A | introduced | 29 min | 19 min | 18 min |

## Scenario: proofs stay expensive

| X vs Y | defects counted as | m = 1 | m = 0.1 | m = 0 |
|---|---|---|---|---|
| D vs A | tests | never | never | never |
| D vs A | events | 116 min | 103 min | 101 min |
| D vs A | introduced | never | never | never |
| D vs B | tests | never | never | never |
| D vs B | events | 552 min | 492 min | 486 min |
| D vs B | introduced | never | never | never |
| C vs A | tests | never | never | never |
| C vs A | events | never | never | never |
| C vs A | introduced | never | never | never |
| C vs B | tests | never | never | never |
| C vs B | events | never | never | never |
| C vs B | introduced | never | never | never |
| D vs C | tests | 18 min | 13 min | 12 min |
| D vs C | events | 18 min | 13 min | 12 min |
| D vs C | introduced | 106 min | 76 min | 73 min |
| B vs A | tests | 7 min | 5 min | 5 min |
| B vs A | events | 7 min | 5 min | 5 min |
| B vs A | introduced | 29 min | 21 min | 20 min |

# Failing scored tests per family: summed over events / introduced

| family | A | B | C | D |
|---|---|---|---|---|
| alloc | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| dedup | 6 / 2 | 6 / 2 | 15 / 6 | 15 / 6 |
| merge | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| parse | 0 / 0 | 0 / 0 | 0 / 0 | 1 / 1 |
| rle | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| search | 2 / 1 | 2 / 1 | 2 / 1 | 2 / 1 |
| select | 3 / 1 | 3 / 1 | 3 / 1 | 0 / 0 |
| stock | 4 / 1 | 0 / 0 | 4 / 1 | 0 / 0 |
| zbytes | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
