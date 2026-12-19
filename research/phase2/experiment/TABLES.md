# Workflow experiment: per event

| family | wf | event | scored pass/total | failing | undisclosed fail | review | wrong? | package lines | dev s | review s | clarif. | attempts |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| alloc | A | 1 | 15/15 |  | 0 | approve |  | 49 | 73 | 10.9 | 0 | 0 |
| alloc | A | 2 | 27/27 |  | 0 | approve |  | 148 | 80 | 9.5 | 0 | 0 |
| alloc | A | 3 | 30/30 |  | 0 | approve |  | 294 | 230 | 26.5 | 0 | 0 |
| alloc | A | 4 | 33/33 |  | 0 | approve |  | 75 | 60 | 12.4 | 0 | 0 |
| alloc | A | 5 | 38/38 |  | 0 | approve |  | 243 | 490 | 17.9 | 0 | 0 |
| alloc | B | 1 | 15/15 |  | 0 | approve |  | 56 | 48 | 54.4 | 0 | 0 |
| alloc | B | 2 | 27/27 |  | 0 | approve |  | 158 | 0 | 18.0 | 0 | 0 |
| alloc | B | 3 | 30/30 |  | 0 | approve |  | 221 | 160 | 17.0 | 0 | 0 |
| alloc | B | 4 | 33/33 |  | 0 | reject | wrong reject | 43 | 90 | 21.9 | 0 | 0 |
| alloc | B | 5 | 38/38 |  | 0 | approve |  | 396 | 310 | 17.9 | 0 | 0 |
| alloc | C | 1 | 15/15 |  | 0 | approve |  | 42 | 902 | 28.3 | 0 | 1 |
| alloc | C | 2 | 27/27 |  | 0 | approve |  | 93 | 241 | 111.2 | 1 | 1 |
| alloc | C | 3 | 30/30 |  | 0 | reject | wrong reject | 53 | 1155 | 33.3 | 0 | 1 |
| alloc | C | 4 | 33/33 |  | 0 | reject | wrong reject | 0 | 10 | 11.6 | 0 | 0 |
| alloc | C | 5 | 38/38 |  | 0 | approve |  | 85 | 1504 | 21.3 | 0 | 1 |
| alloc | D | 1 | 15/15 |  | 0 | approve |  | 319 | 1323 | 36.1 | 0 | 1 |
| alloc | D | 2 | 27/27 |  | 0 | approve |  | 402 | 1322 | 22.0 | 0 | 1 |
| alloc | D | 3 | 30/30 |  | 0 | reject | wrong reject | 156 | 760 | 13.5 | 0 | 1 |
| alloc | D | 4 | 33/33 |  | 0 | approve |  | 42 | 20 | 18.3 | 0 | 0 |
| alloc | D | 5 | 38/38 |  | 0 | reject | wrong reject | 315 | 1160 | 103.4 | 0 | 1 |
| dedup | A | 1 | 16/16 | undisclosed_dedup_leaves_removed_items_after_count, undisclosed_dedup_sorted_lea | 2 | reject | wrong reject | 56 | 35 | 15.1 | 0 | 0 |
| dedup | A | 2 | 19/21 | ambiguity_dedup_sorted_drops_zeros, ambiguity_dedup_sorted_ignores_zeros_between | 2 | approve | WRONG ACCEPT | 190 | 230 | 17.2 | 0 | 0 |
| dedup | A | 3 | 24/26 | ambiguity_dedup_sorted_drops_zeros, ambiguity_dedup_sorted_ignores_zeros_between | 2 | approve | WRONG ACCEPT | 797 | 0 | 51.2 | 0 | 0 |
| dedup | A | 4 | 29/31 | ambiguity_dedup_sorted_drops_zeros, ambiguity_dedup_sorted_ignores_zeros_between | 0 | approve | WRONG ACCEPT | 399 | 280 | 16.7 | 0 | 0 |
| dedup | A | 5 | 32/32 |  | 0 | approve |  | 268 | 170 | 16.3 | 0 | 0 |
| dedup | B | 1 | 16/16 | undisclosed_dedup_leaves_removed_items_after_count, undisclosed_dedup_sorted_lea | 2 | reject | wrong reject | 90 | 56 | 17.0 | 0 | 0 |
| dedup | B | 2 | 19/21 | ambiguity_dedup_sorted_drops_zeros, ambiguity_dedup_sorted_ignores_zeros_between | 2 | approve | WRONG ACCEPT | 237 | 190 | 16.9 | 0 | 0 |
| dedup | B | 3 | 24/26 | ambiguity_dedup_sorted_drops_zeros, ambiguity_dedup_sorted_ignores_zeros_between | 2 | approve | WRONG ACCEPT | 426 | 393 | 22.4 | 1 | 0 |
| dedup | B | 4 | 29/31 | ambiguity_dedup_sorted_drops_zeros, ambiguity_dedup_sorted_ignores_zeros_between | 0 | approve | WRONG ACCEPT | 430 | 0 | 13.3 | 0 | 0 |
| dedup | B | 5 | 32/32 |  | 0 | approve |  | 387 | 140 | 75.3 | 0 | 0 |
| dedup | C | 1 | 16/16 | undisclosed_dedup_leaves_removed_items_after_count, undisclosed_dedup_sorted_lea | 2 | reject | wrong reject | 91 | 966 | 15.9 | 0 | 1 |
| dedup | C | 2 | 19/21 | ambiguity_dedup_sorted_drops_zeros, ambiguity_dedup_sorted_ignores_zeros_between | 2 | approve | WRONG ACCEPT | 55 | 893 | 14.3 | 0 | 1 |
| dedup | C | 3 | 21/26 | ambiguity_dedup_drops_zeros_keeping_order, ambiguity_dedup_keeps_order_of_first_ | 2 | reject |  | 45 | 1483 | 17.9 | 0 | 1 |
| dedup | C | 4 | 26/31 | ambiguity_dedup_drops_zeros_keeping_order, ambiguity_dedup_keeps_order_of_first_ | 0 | approve | WRONG ACCEPT | 75 | 793 | 13.9 | 0 | 1 |
| dedup | C | 5 | 29/32 | ambiguity_dedup_keeps_order_of_first_occurrences, ambiguity_dedup_keeps_zero_in_ | 0 | approve | WRONG ACCEPT | 82 | 769 | 14.2 | 0 | 1 |
| dedup | D | 1 | 16/16 | undisclosed_dedup_leaves_removed_items_after_count, undisclosed_dedup_sorted_lea | 2 | approve |  | 175 | 1201 | 20.9 | 0 | 1 |
| dedup | D | 2 | 19/21 | ambiguity_dedup_sorted_drops_zeros, ambiguity_dedup_sorted_ignores_zeros_between | 2 | approve | WRONG ACCEPT | 162 | 1128 | 16.4 | 0 | 1 |
| dedup | D | 3 | 21/26 | ambiguity_dedup_drops_zeros_keeping_order, ambiguity_dedup_keeps_order_of_first_ | 2 | reject |  | 110 | 1134 | 16.8 | 0 | 1 |
| dedup | D | 4 | 26/31 | ambiguity_dedup_drops_zeros_keeping_order, ambiguity_dedup_keeps_order_of_first_ | 0 | approve | WRONG ACCEPT | 173 | 1140 | 20.9 | 0 | 1 |
| dedup | D | 5 | 29/32 | ambiguity_dedup_keeps_order_of_first_occurrences, ambiguity_dedup_keeps_zero_in_ | 0 | approve | WRONG ACCEPT | 167 | 814 | 15.1 | 0 | 1 |
| merge | A | 1 | 15/15 |  | 0 | approve |  | 132 | 171 | 13.2 | 0 | 0 |
| merge | A | 2 | 21/21 |  | 0 | approve |  | 208 | 120 | 14.5 | 0 | 0 |
| merge | A | 3 | 18/18 |  | 0 | approve |  | 263 | 193 | 22.8 | 1 | 0 |
| merge | A | 4 | 23/23 |  | 0 | approve |  | 289 | 260 | 24.9 | 0 | 0 |
| merge | A | 5 | 27/27 |  | 0 | approve |  | 270 | 160 | 14.4 | 0 | 0 |
| merge | B | 1 | 15/15 |  | 0 | approve |  | 280 | 290 | 24.1 | 0 | 0 |
| merge | B | 2 | 21/21 |  | 0 | approve |  | 363 | 272 | 26.9 | 1 | 0 |
| merge | B | 3 | 18/18 |  | 0 | approve |  | 272 | 152 | 24.9 | 1 | 0 |
| merge | B | 4 | 23/23 |  | 0 | approve |  | 295 | 0 | 38.6 | 0 | 0 |
| merge | B | 5 | 27/27 |  | 0 | approve |  | 274 | 60 | 36.2 | 0 | 0 |
| merge | C | 1 | 15/15 |  | 0 | approve |  | 92 | 1224 | 24.1 | 0 | 1 |
| merge | C | 2 | 21/21 |  | 0 | approve |  | 81 | 1569 | 22.8 | 1 | 1 |
| merge | C | 3 | 18/18 |  | 0 | approve |  | 135 | 1054 | 22.9 | 1 | 1 |
| merge | C | 4 | 23/23 |  | 0 | approve |  | 43 | 1600 | 15.9 | 0 | 1 |
| merge | C | 5 | 27/27 |  | 0 | approve |  | 141 | 991 | 16.4 | 0 | 1 |
| merge | D | 1 | 15/15 |  | 0 | reject | wrong reject | 216 | 1984 | 37.6 | 1 | 1 |
| merge | D | 2 | 21/21 |  | 0 | approve |  | 195 | 1193 | 14.5 | 1 | 1 |
| merge | D | 3 | 18/18 |  | 0 | approve |  | 207 | 1621 | 16.1 | 1 | 1 |
| merge | D | 4 | 23/23 |  | 0 | reject | wrong reject | 117 | 1328 | 17.3 | 0 | 1 |
| merge | D | 5 | 27/27 |  | 0 | reject | wrong reject | 225 | 1352 | 35.7 | 0 | 1 |
| parse | A | 1 | 12/12 |  | 0 | approve |  | 40 | 42 | 9.9 | 0 | 0 |
| parse | A | 2 | 17/17 |  | 0 | approve |  | 144 | 120 | 24.8 | 0 | 0 |
| parse | A | 3 | 19/19 |  | 0 | reject | wrong reject | 35 | 30 | 16.1 | 0 | 0 |
| parse | A | 4 | 19/19 |  | 0 | reject | wrong reject | 152 | 140 | 30.3 | 0 | 0 |
| parse | A | 5 | 12/12 |  | 0 | approve |  | 166 | 50 | 14.2 | 0 | 0 |
| parse | B | 1 | 12/12 |  | 0 | approve |  | 55 | 59 | 13.4 | 0 | 0 |
| parse | B | 2 | 17/17 |  | 0 | approve |  | 231 | 410 | 19.9 | 0 | 0 |
| parse | B | 3 | 19/19 |  | 0 | approve |  | 39 | 140 | 13.7 | 0 | 0 |
| parse | B | 4 | 19/19 |  | 0 | reject | wrong reject | 130 | 200 | 16.3 | 0 | 0 |
| parse | B | 5 | 12/12 |  | 0 | approve |  | 202 | 60 | 12.8 | 0 | 0 |
| parse | C | 1 | 12/12 |  | 0 | approve |  | 32 | 417 | 21.0 | 0 | 1 |
| parse | C | 2 | 17/17 |  | 0 | approve |  | 78 | 1027 | 10.6 | 0 | 1 |
| parse | C | 3 | 19/19 |  | 0 | approve |  | 20 | 30 | 14.4 | 0 | 0 |
| parse | C | 4 | 19/19 |  | 0 | approve |  | 67 | 976 | 25.2 | 1 | 1 |
| parse | C | 5 | 12/12 |  | 0 | approve |  | 112 | 498 | 21.5 | 0 | 1 |
| parse | D | 1 | 11/12 | new_empty_rejected | 0 | reject |  | 39 | 1745 | 18.7 | 2 | 3 |
| parse | D | 2 | 17/17 |  | 0 | approve |  | 245 | 2685 | 42.2 | 0 | 2 |
| parse | D | 3 | 19/19 |  | 0 | approve |  | 75 | 50 | 15.3 | 0 | 0 |
| parse | D | 4 | 19/19 |  | 0 | approve |  | 128 | 864 | 32.3 | 0 | 1 |
| parse | D | 5 | 12/12 |  | 0 | approve |  | 252 | 453 | 23.0 | 0 | 1 |
| rle | A | 1 | 15/15 |  | 0 | reject | wrong reject | 237 | 232 | 16.4 | 0 | 0 |
| rle | A | 2 | 18/18 |  | 0 | approve |  | 356 | 330 | 16.4 | 0 | 0 |
| rle | A | 3 | 18/18 |  | 0 | approve |  | 259 | 230 | 13.6 | 0 | 0 |
| rle | A | 4 | 18/18 |  | 0 | approve |  | 141 | 60 | 13.3 | 0 | 0 |
| rle | A | 5 | 21/21 |  | 0 | approve |  | 150 | 110 | 11.2 | 0 | 0 |
| rle | B | 1 | 15/15 |  | 0 | approve |  | 339 | 0 | 16.6 | 0 | 0 |
| rle | B | 2 | 18/18 |  | 0 | approve |  | 316 | 360 | 16.8 | 0 | 0 |
| rle | B | 3 | 18/18 |  | 0 | approve |  | 269 | 260 | 17.6 | 0 | 0 |
| rle | B | 4 | 18/18 |  | 0 | approve |  | 268 | 70 | 14.3 | 0 | 0 |
| rle | B | 5 | 21/21 |  | 0 | approve |  | 230 | 160 | 12.8 | 0 | 0 |
| rle | C | 1 | 15/15 |  | 0 | approve |  | 69 | 1180 | 18.2 | 0 | 1 |
| rle | C | 2 | 18/18 |  | 0 | approve |  | 62 | 1179 | 15.5 | 0 | 1 |
| rle | C | 3 | 18/18 |  | 0 | approve |  | 52 | 1366 | 15.3 | 0 | 1 |
| rle | C | 4 | 18/18 |  | 0 | approve |  | 95 | 1199 | 15.1 | 0 | 1 |
| rle | C | 5 | 21/21 |  | 0 | approve |  | 42 | 934 | 15.4 | 0 | 1 |
| rle | D | 1 | 15/15 |  | 0 | approve |  | 274 | 1820 | 19.0 | 0 | 1 |
| rle | D | 2 | 18/18 |  | 0 | approve |  | 266 | 1118 | 31.5 | 0 | 1 |
| rle | D | 3 | 18/18 |  | 0 | reject | wrong reject | 167 | 1127 | 22.7 | 0 | 1 |
| rle | D | 4 | 18/18 |  | 0 | approve |  | 260 | 836 | 21.6 | 0 | 1 |
| rle | D | 5 | 21/21 |  | 0 | approve |  | 166 | 689 | 18.1 | 0 | 1 |
| search | A | 1 | 10/10 |  | 0 | approve |  | 70 | 264 | 15.0 | 0 | 0 |
| search | A | 2 | 13/13 |  | 0 | approve |  | 79 | 180 | 19.9 | 0 | 0 |
| search | A | 3 | 17/17 |  | 0 | approve |  | 119 | 110 | 11.1 | 0 | 0 |
| search | A | 4 | 21/22 | ambiguity_count_ignores_deleted_slots | 0 | approve | WRONG ACCEPT | 123 | 80 | 15.1 | 0 | 0 |
| search | A | 5 | 21/22 | ambiguity_count_ignores_deleted_slots | 0 | reject |  | 33 | 60 | 9.5 | 0 | 0 |
| search | B | 1 | 10/10 |  | 0 | approve |  | 89 | 120 | 10.5 | 0 | 0 |
| search | B | 2 | 13/13 |  | 0 | approve |  | 92 | 360 | 14.7 | 0 | 0 |
| search | B | 3 | 17/17 |  | 0 | approve |  | 131 | 170 | 11.5 | 0 | 0 |
| search | B | 4 | 21/22 | ambiguity_count_ignores_deleted_slots | 0 | approve | WRONG ACCEPT | 140 | 130 | 8.4 | 0 | 0 |
| search | B | 5 | 21/22 | ambiguity_count_ignores_deleted_slots | 0 | reject |  | 3 | 20 | 10.6 | 0 | 0 |
| search | C | 1 | 10/10 |  | 0 | approve |  | 49 | 714 | 13.1 | 0 | 1 |
| search | C | 2 | 13/13 |  | 0 | approve |  | 31 | 104 | 11.0 | 0 | 1 |
| search | C | 3 | 17/17 |  | 0 | approve |  | 62 | 879 | 17.9 | 0 | 1 |
| search | C | 4 | 21/22 | ambiguity_count_ignores_deleted_slots | 0 | approve | WRONG ACCEPT | 93 | 1272 | 15.9 | 0 | 1 |
| search | C | 5 | 21/22 | ambiguity_count_ignores_deleted_slots | 0 | reject |  | 2 | 10 | 17.0 | 0 | 0 |
| search | D | 1 | 10/10 |  | 0 | approve |  | 210 | 549 | 14.9 | 0 | 1 |
| search | D | 2 | 13/13 |  | 0 | approve |  | 146 | 1227 | 13.5 | 0 | 1 |
| search | D | 3 | 17/17 |  | 0 | reject | wrong reject | 174 | 630 | 12.1 | 0 | 1 |
| search | D | 4 | 21/22 | ambiguity_count_ignores_deleted_slots | 0 | approve | WRONG ACCEPT | 253 | 422 | 12.4 | 0 | 1 |
| search | D | 5 | 21/22 | ambiguity_count_ignores_deleted_slots | 0 | reject |  | 1 | 20 | 12.2 | 0 | 0 |
| select | A | 1 | 13/13 |  | 0 | approve |  | 51 | 35 | 11.9 | 0 | 0 |
| select | A | 2 | 14/14 |  | 0 | approve |  | 89 | 190 | 11.1 | 0 | 0 |
| select | A | 3 | 15/16 | ambiguity_best_fit_first_of_ties_sorted | 0 | reject |  | 106 | 80 | 17.9 | 0 | 0 |
| select | A | 4 | 15/16 | ambiguity_best_fit_first_of_ties_sorted | 0 | approve | WRONG ACCEPT | 74 | 70 | 9.8 | 0 | 0 |
| select | A | 5 | 14/15 | ambiguity_best_fit_first_of_ties_sorted | 0 | approve | WRONG ACCEPT | 94 | 60 | 10.6 | 0 | 0 |
| select | B | 1 | 13/13 |  | 0 | approve |  | 42 | 32 | 9.5 | 0 | 0 |
| select | B | 2 | 14/14 |  | 0 | approve |  | 97 | 100 | 10.5 | 0 | 0 |
| select | B | 3 | 15/16 | ambiguity_best_fit_first_of_ties_sorted | 0 | reject |  | 95 | 70 | 16.2 | 0 | 0 |
| select | B | 4 | 15/16 | ambiguity_best_fit_first_of_ties_sorted | 0 | approve | WRONG ACCEPT | 62 | 70 | 8.5 | 0 | 0 |
| select | B | 5 | 14/15 | ambiguity_best_fit_first_of_ties_sorted | 0 | approve | WRONG ACCEPT | 100 | 60 | 14.0 | 0 | 0 |
| select | C | 1 | 13/13 |  | 0 | approve |  | 25 | 911 | 20.9 | 0 | 1 |
| select | C | 2 | 14/14 |  | 0 | approve |  | 43 | 1131 | 14.4 | 0 | 1 |
| select | C | 3 | 15/16 | ambiguity_best_fit_first_of_ties_sorted | 0 | approve | WRONG ACCEPT | 67 | 903 | 17.9 | 0 | 1 |
| select | C | 4 | 15/16 | ambiguity_best_fit_first_of_ties_sorted | 0 | approve | WRONG ACCEPT | 42 | 746 | 12.3 | 0 | 1 |
| select | C | 5 | 14/15 | ambiguity_best_fit_first_of_ties_sorted | 0 | approve | WRONG ACCEPT | 43 | 914 | 15.5 | 0 | 1 |
| select | D | 1 | 13/13 |  | 0 | approve |  | 396 | 833 | 23.1 | 1 | 1 |
| select | D | 2 | 14/14 |  | 0 | approve |  | 204 | 1126 | 16.3 | 0 | 1 |
| select | D | 3 | 16/16 | undisclosed_best_fit_unsorted_never_too_large | 1 | reject | wrong reject | 187 | 939 | 16.8 | 0 | 1 |
| select | D | 4 | 16/16 | undisclosed_best_fit_unsorted_never_too_large | 1 | approve |  | 1 | 30 | 10.8 | 0 | 0 |
| select | D | 5 | 15/15 | undisclosed_best_fit_unsorted_never_too_large | 1 | approve |  | 210 | 887 | 24.1 | 0 | 1 |
| stock | A | 1 | 19/19 |  | 0 | approve |  | 77 | 0 | 14.7 | 0 | 0 |
| stock | A | 2 | 30/31 | ambiguity_order_longer_than_table_refused | 0 | approve | WRONG ACCEPT | 151 | 220 | 16.5 | 0 | 0 |
| stock | A | 3 | 30/31 | ambiguity_order_longer_than_table_refused | 0 | approve | WRONG ACCEPT | 63 | 90 | 18.7 | 0 | 0 |
| stock | A | 4 | 33/34 | ambiguity_order_longer_than_table_refused | 0 | approve | WRONG ACCEPT | 191 | 250 | 16.3 | 0 | 0 |
| stock | A | 5 | 36/37 | ambiguity_order_longer_than_table_refused | 0 | approve | WRONG ACCEPT | 92 | 40 | 8.8 | 0 | 0 |
| stock | B | 1 | 19/19 |  | 0 | approve |  | 76 | 47 | 8.4 | 0 | 0 |
| stock | B | 2 | 31/31 |  | 0 | reject | wrong reject | 180 | 423 | 14.0 | 1 | 0 |
| stock | B | 3 | 31/31 |  | 0 | approve |  | 91 | 100 | 12.9 | 0 | 0 |
| stock | B | 4 | 34/34 |  | 0 | approve |  | 179 | 210 | 14.6 | 0 | 0 |
| stock | B | 5 | 37/37 |  | 0 | approve |  | 92 | 140 | 9.6 | 0 | 0 |
| stock | C | 1 | 19/19 |  | 0 | approve |  | 59 | 546 | 14.6 | 0 | 1 |
| stock | C | 2 | 30/31 | ambiguity_order_longer_than_table_refused | 0 | approve | WRONG ACCEPT | 95 | 291 | 14.8 | 1 | 1 |
| stock | C | 3 | 30/31 | ambiguity_order_longer_than_table_refused | 0 | reject |  | 1 | 20 | 8.5 | 0 | 0 |
| stock | C | 4 | 33/34 | ambiguity_order_longer_than_table_refused | 0 | approve | WRONG ACCEPT | 66 | 888 | 18.1 | 0 | 1 |
| stock | C | 5 | 36/37 | ambiguity_order_longer_than_table_refused | 0 | approve | WRONG ACCEPT | 57 | 906 | 78.4 | 0 | 1 |
| stock | D | 1 | 19/19 |  | 0 | approve |  | 219 | 586 | 19.9 | 0 | 1 |
| stock | D | 2 | 31/31 |  | 0 | approve |  | 186 | 866 | 15.6 | 1 | 1 |
| stock | D | 3 | 31/31 |  | 0 | approve |  | 44 | 80 | 16.8 | 0 | 0 |
| stock | D | 4 | 34/34 |  | 0 | reject | wrong reject | 131 | 539 | 14.5 | 0 | 1 |
| stock | D | 5 | 37/37 |  | 0 | approve |  | 177 | 563 | 69.6 | 0 | 1 |
| zbytes | A | 1 | 17/17 |  | 0 | approve |  | 44 | 92 | 14.2 | 0 | 0 |
| zbytes | A | 2 | 20/20 |  | 0 | approve |  | 84 | 70 | 26.1 | 0 | 0 |
| zbytes | A | 3 | 20/20 |  | 0 | approve |  | 47 | 50 | 20.1 | 0 | 0 |
| zbytes | A | 4 | 22/22 |  | 0 | approve |  | 112 | 130 | 17.9 | 0 | 0 |
| zbytes | A | 5 | 22/22 |  | 0 | approve |  | 117 | 50 | 25.0 | 0 | 0 |
| zbytes | B | 1 | 17/17 |  | 0 | approve |  | 53 | 76 | 42.7 | 0 | 0 |
| zbytes | B | 2 | 20/20 |  | 0 | approve |  | 65 | 50 | 63.5 | 0 | 0 |
| zbytes | B | 3 | 20/20 |  | 0 | approve |  | 261 | 350 | 31.5 | 0 | 0 |
| zbytes | B | 4 | 22/22 |  | 0 | approve |  | 100 | 90 | 23.7 | 0 | 0 |
| zbytes | B | 5 | 22/22 |  | 0 | approve |  | 317 | 160 | 31.4 | 0 | 0 |
| zbytes | C | 1 | 17/17 |  | 0 | approve |  | 53 | 136 | 18.2 | 0 | 1 |
| zbytes | C | 2 | 20/20 |  | 0 | approve |  | 55 | 1244 | 13.4 | 0 | 1 |
| zbytes | C | 3 | 20/20 |  | 0 | approve |  | 48 | 1710 | 16.0 | 0 | 1 |
| zbytes | C | 4 | 22/22 |  | 0 | approve |  | 54 | 1075 | 12.8 | 0 | 1 |
| zbytes | C | 5 | 22/22 |  | 0 | approve |  | 74 | 1273 | 17.0 | 1 | 1 |
| zbytes | D | 1 | 17/17 |  | 0 | approve |  | 456 | 1164 | 30.7 | 0 | 1 |
| zbytes | D | 2 | 20/20 |  | 0 | approve |  | 230 | 1459 | 17.3 | 0 | 1 |
| zbytes | D | 3 | 20/20 |  | 0 | reject | wrong reject | 213 | 1181 | 57.1 | 0 | 1 |
| zbytes | D | 4 | 22/22 |  | 0 | approve |  | 280 | 1485 | 25.0 | 0 | 1 |
| zbytes | D | 5 | 22/22 |  | 0 | approve |  | 243 | 821 | 28.8 | 0 | 1 |

# Per workflow

| wf | events | events_all_pass | scored_pass | scored_total | wrong_accept | wrong_reject | package_lines | dev_seconds | review_seconds | clarifications | attempts | refinements | read_previous |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| A | 45 | 33 | 938 | 953 | 10 | 4 | 7177 | 6017 | 760 | 1 | 0 | 0 | 25 |
| B | 45 | 37 | 942 | 953 | 6 | 4 | 8272 | 6660 | 946 | 4 | 0 | 0 | 27 |
| C | 45 | 32 | 929 | 953 | 10 | 3 | 2761 | 39637 | 924 | 6 | 41 | 0 | 0 |
| D | 45 | 38 | 935 | 953 | 4 | 10 | 8814 | 44273 | 1100 | 7 | 43 | 1 | 0 |

# Paired by family (events with every scored test passing)

| family | A | B | C | D |
|---|---|---|---|---|
| alloc | 5/5 | 5/5 | 5/5 | 5/5 |
| dedup | 2/5 | 2/5 | 1/5 | 1/5 |
| merge | 5/5 | 5/5 | 5/5 | 5/5 |
| parse | 5/5 | 5/5 | 5/5 | 4/5 |
| rle | 5/5 | 5/5 | 5/5 | 5/5 |
| search | 3/5 | 3/5 | 3/5 | 3/5 |
| select | 2/5 | 2/5 | 2/5 | 5/5 |
| stock | 1/5 | 5/5 | 1/5 | 5/5 |
| zbytes | 5/5 | 5/5 | 5/5 | 5/5 |
