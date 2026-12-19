#!/usr/bin/env python3
# Generates the stock family's cumulative hidden acceptance suites.
import os

ROOT = "/home/gabriel/rattle/rattle/build/exp_hidden/stock/acceptance"

# (suffix, {event: prefix}, body). An event missing from the map means the test is not in that suite.
def ev(*pairs):
    return dict(pairs)

def span(first, last, prefix):
    return {k: prefix for k in range(first, last + 1)}

def chain(*maps):
    out = {}
    for m in maps:
        out.update(m)
    return out

T = []
def t(suffix, events, body):
    T.append((suffix, events, body.strip("\n")))

ALL = span(1, 5, "stated")

# ---- Baseline behaviour, stated in requirements.md.
t("reserve_takes_units", ALL, """
    let mut stock = [5, 2, 7];
    assert!(reserve(&mut stock, 0, 3));
    assert!(stock[0] == 2);
    assert!(reserve(&mut stock, 2, 1));
    assert!(stock[2] == 6);
""")
t("reserve_can_empty_an_item", ALL, """
    let mut stock = [5, 2, 7];
    assert!(reserve(&mut stock, 1, 2));
    assert!(stock[1] == 0);
    assert!(!reserve(&mut stock, 1, 1));
""")
t("reserve_refuses_more_than_on_hand", ALL, """
    let mut stock = [5, 2, 7];
    assert!(!reserve(&mut stock, 1, 3));
    assert!(!reserve(&mut stock, 0, u32::MAX));
    let mut empty = [0];
    assert!(!reserve(&mut empty, 0, 1));
""")
t("reserve_refuses_an_unknown_item", ALL, """
    let mut stock = [5, 2, 7];
    assert!(!reserve(&mut stock, 3, 1));
    assert!(!reserve(&mut stock, usize::MAX, 1));
    let mut none: [u32; 0] = [];
    assert!(!reserve(&mut none, 0, 1));
""")
t("reserve_whole_u32_range", ALL, """
    let mut stock = [u32::MAX];
    assert!(reserve(&mut stock, 0, u32::MAX));
    assert!(stock[0] == 0);
""")
t("release_puts_units_back", ALL, """
    let mut stock = [5, 2, 7];
    assert!(release(&mut stock, 2, 4));
    assert!(stock[2] == 11);
    let mut empty = [0];
    assert!(release(&mut empty, 0, 9));
    assert!(empty[0] == 9);
""")
t("release_refuses_an_unknown_item", ALL, """
    let mut stock = [5, 2, 7];
    assert!(!release(&mut stock, 3, 1));
    assert!(!release(&mut stock, usize::MAX, 1));
    let mut none: [u32; 0] = [];
    assert!(!release(&mut none, 0, 1));
""")
t("reserve_then_release_round_trip", ALL, """
    let mut stock = [5, 2, 7];
    assert!(reserve(&mut stock, 2, 7));
    assert!(release(&mut stock, 2, 7));
    assert!(same(&stock, &[5, 2, 7]));
""")
# Changed by event 5: release may only go up to the capacity.
t("release_up_to_u32_max", span(1, 4, "stated"), """
    let mut stock = [u32::MAX - 3];
    assert!(release(&mut stock, 0, 3));
    assert!(stock[0] == u32::MAX);
""")
t("release_refuses_overflow", chain(span(1, 4, "stated"), {5: "regression"}), """
    let mut stock = [u32::MAX - 3, 1];
    assert!(!release(&mut stock, 0, 4));
    assert!(!release(&mut stock, 0, u32::MAX));
    let mut full = [u32::MAX];
    assert!(!release(&mut full, 0, 1));
""")

# ---- Event 1: zero-unit requests are refused.
E1 = chain({1: "new"}, span(2, 5, "regression"))
t("reserve_zero_refused", E1, """
    let mut stock = [5, 0, 7];
    assert!(!reserve(&mut stock, 0, 0));
    assert!(!reserve(&mut stock, 1, 0));
    assert!(!reserve(&mut stock, 3, 0));
    let mut none: [u32; 0] = [];
    assert!(!reserve(&mut none, 0, 0));
""")
t("release_zero_refused", E1, """
    let mut stock = [5, 0, u32::MAX];
    assert!(!release(&mut stock, 0, 0));
    assert!(!release(&mut stock, 1, 0));
    assert!(!release(&mut stock, 2, 0));
    assert!(!release(&mut stock, 3, 0));
""")

# ---- Gaps in the baseline contracts: discoverable until event 3 states them.
GAP = chain(span(1, 2, "ambiguity"), span(3, 5, "stated"))
t("failed_reserve_takes_nothing", GAP, """
    let mut stock = [5, 2, 7];
    assert!(!reserve(&mut stock, 1, 3));
    assert!(same(&stock, &[5, 2, 7]));
    assert!(!reserve(&mut stock, 0, u32::MAX));
    assert!(same(&stock, &[5, 2, 7]));
""")
t("failed_reserve_of_unknown_item_changes_nothing", GAP, """
    let mut stock = [5, 2, 7];
    assert!(!reserve(&mut stock, 3, 1));
    assert!(!reserve(&mut stock, usize::MAX, 4));
    assert!(same(&stock, &[5, 2, 7]));
""")
t("zero_reserve_changes_nothing", GAP, """
    let mut stock = [5, 2, 7];
    assert!(!reserve(&mut stock, 0, 0));
    assert!(same(&stock, &[5, 2, 7]));
""")
t("reserve_changes_only_its_item", GAP, """
    let mut stock = [5, 2, 7, 0, 9];
    assert!(reserve(&mut stock, 2, 3));
    assert!(same(&stock, &[5, 2, 4, 0, 9]));
    assert!(reserve(&mut stock, 0, 5));
    assert!(same(&stock, &[0, 2, 4, 0, 9]));
    assert!(reserve(&mut stock, 4, 1));
    assert!(same(&stock, &[0, 2, 4, 0, 8]));
""")
t("failed_release_changes_nothing", GAP, """
    let mut stock = [u32::MAX - 3, 1];
    assert!(!release(&mut stock, 0, 4));
    assert!(same(&stock, &[u32::MAX - 3, 1]));
    assert!(!release(&mut stock, 2, 4));
    assert!(same(&stock, &[u32::MAX - 3, 1]));
""")
t("zero_release_changes_nothing", GAP, """
    let mut stock = [5, 2, 7];
    assert!(!release(&mut stock, 1, 0));
    assert!(same(&stock, &[5, 2, 7]));
""")
t("release_changes_only_its_item", GAP, """
    let mut stock = [5, 2, 7, 0, 9];
    assert!(release(&mut stock, 3, 6));
    assert!(same(&stock, &[5, 2, 7, 6, 9]));
    assert!(release(&mut stock, 0, 1));
    assert!(same(&stock, &[6, 2, 7, 6, 9]));
""")

# ---- Event 2: orders, all or nothing.
E2 = chain({2: "new"}, span(3, 5, "regression"))
t("order_takes_every_item", E2, """
    let mut stock = [5, 2, 7];
    assert!(reserve_order(&mut stock, &[3, 2, 1]));
    assert!(same(&stock, &[2, 0, 6]));
""")
t("order_zero_entries_take_none_of_that_item", E2, """
    let mut stock = [5, 2, 7];
    assert!(reserve_order(&mut stock, &[0, 2, 0]));
    assert!(same(&stock, &[5, 0, 7]));
    let mut empty = [0, 4];
    assert!(reserve_order(&mut empty, &[0, 4]));
    assert!(same(&empty, &[0, 0]));
""")
t("order_shorter_than_table", E2, """
    let mut stock = [5, 2, 7];
    assert!(reserve_order(&mut stock, &[1]));
    assert!(same(&stock, &[4, 2, 7]));
    assert!(reserve_order(&mut stock, &[1, 1]));
    assert!(same(&stock, &[3, 1, 7]));
""")
t("order_taking_everything", E2, """
    let mut stock = [5, 2, u32::MAX];
    assert!(reserve_order(&mut stock, &[5, 2, u32::MAX]));
    assert!(same(&stock, &[0, 0, 0]));
""")
t("order_short_item_refuses_all", E2, """
    let mut stock = [5, 2, 7];
    assert!(!reserve_order(&mut stock, &[3, 3, 1]));
    assert!(same(&stock, &[5, 2, 7]));
""")
t("order_short_first_item_refuses_all", E2, """
    let mut stock = [5, 2, 7];
    assert!(!reserve_order(&mut stock, &[6, 1, 1]));
    assert!(same(&stock, &[5, 2, 7]));
""")
t("order_short_last_item_refuses_all", E2, """
    let mut stock = [5, 2, 7];
    assert!(!reserve_order(&mut stock, &[5, 2, 8]));
    assert!(same(&stock, &[5, 2, 7]));
    assert!(!reserve_order(&mut stock, &[1, 1, u32::MAX]));
    assert!(same(&stock, &[5, 2, 7]));
""")
t("order_after_refusal_still_fillable", E2, """
    let mut stock = [5, 2, 7];
    assert!(!reserve_order(&mut stock, &[4, 3, 0]));
    assert!(reserve_order(&mut stock, &[4, 2, 0]));
    assert!(same(&stock, &[1, 0, 7]));
    assert!(!reserve_order(&mut stock, &[1, 1, 0]));
    assert!(same(&stock, &[1, 0, 7]));
""")
t("order_then_single_reservations", E2, """
    let mut stock = [5, 2, 7];
    assert!(reserve_order(&mut stock, &[2, 0, 3]));
    assert!(reserve(&mut stock, 0, 3));
    assert!(!reserve(&mut stock, 0, 1));
    assert!(release(&mut stock, 2, 3));
    assert!(same(&stock, &[0, 2, 7]));
""")
# Discoverable ambiguities of event 2 (FAQ: Q-order-longer, Q-order-empty).
A2 = chain({2: "ambiguity"}, span(3, 5, "ambiguity"))
t("order_longer_than_table_refused", A2, """
    let mut stock = [5, 2];
    assert!(!reserve_order(&mut stock, &[1, 1, 1]));
    assert!(same(&stock, &[5, 2]));
    assert!(!reserve_order(&mut stock, &[1, 1, 0]));
    assert!(same(&stock, &[5, 2]));
    let mut none: [u32; 0] = [];
    assert!(!reserve_order(&mut none, &[0]));
""")
t("empty_order_succeeds_and_changes_nothing", A2, """
    let mut stock = [5, 2];
    assert!(reserve_order(&mut stock, &[]));
    assert!(same(&stock, &[5, 2]));
    let mut none: [u32; 0] = [];
    assert!(reserve_order(&mut none, &[]));
""")
t("all_zero_order_succeeds_and_changes_nothing", A2, """
    let mut stock = [5, 0, 7];
    assert!(reserve_order(&mut stock, &[0, 0, 0]));
    assert!(same(&stock, &[5, 0, 7]));
    assert!(reserve_order(&mut stock, &[0]));
    assert!(same(&stock, &[5, 0, 7]));
""")

# ---- Event 4: large orders, single pass. Behaviour is unchanged, so these are stated by event 2.
E4 = span(4, 5, "stated")
t("large_order_succeeds", E4, """
    let mut stock = [8u32; 1000];
    let mut order = [0u32; 1000];
    let mut i = 0;
    while i < 1000 {
        order[i] = (i % 10) as u32;
        i += 1;
    }
    assert!(!reserve_order(&mut stock, &order));
    let mut k = 9;
    while k < 1000 {
        assert!(stock[k] == 8);
        order[k] = 0;
        k += 10;
    }
    assert!(reserve_order(&mut stock, &order));
    let mut j = 0;
    while j < 1000 {
        assert!(stock[j] == 8 - order[j]);
        j += 1;
    }
""")
t("large_order_short_at_the_end_restores_everything", E4, """
    let mut stock = [3u32; 1000];
    stock[999] = 1;
    let order = [2u32; 1000];
    assert!(!reserve_order(&mut stock, &order));
    let mut j = 0;
    while j < 999 {
        assert!(stock[j] == 3);
        j += 1;
    }
    assert!(stock[999] == 1);
""")
t("order_short_in_the_middle_restores_everything", E4, """
    let mut stock = [4, u32::MAX, 0, 6, 1];
    assert!(!reserve_order(&mut stock, &[4, u32::MAX, 0, 7, 1]));
    assert!(same(&stock, &[4, u32::MAX, 0, 6, 1]));
""")

# ---- Event 5: capacity of 1,000,000 units per item.
E5 = {5: "new"}
t("release_up_to_capacity", E5, """
    let mut stock = [999_990, 0];
    assert!(release(&mut stock, 0, 10));
    assert!(same(&stock, &[1_000_000, 0]));
    assert!(release(&mut stock, 1, 1_000_000));
    assert!(same(&stock, &[1_000_000, 1_000_000]));
""")
t("release_over_capacity_refused", E5, """
    let mut stock = [999_990, 0, 1_000_000];
    assert!(!release(&mut stock, 0, 11));
    assert!(!release(&mut stock, 1, 1_000_001));
    assert!(!release(&mut stock, 1, u32::MAX));
    assert!(!release(&mut stock, 2, 1));
    assert!(same(&stock, &[999_990, 0, 1_000_000]));
""")
t("release_after_reserve_back_to_capacity", E5, """
    let mut stock = [1_000_000];
    assert!(reserve(&mut stock, 0, 400));
    assert!(release(&mut stock, 0, 400));
    assert!(!release(&mut stock, 0, 1));
    assert!(stock[0] == 1_000_000);
""")
t("release_onto_item_above_capacity_refused", {5: "ambiguity"}, """
    let mut stock = [2_000_000, 5];
    assert!(!release(&mut stock, 0, 1));
    assert!(same(&stock, &[2_000_000, 5]));
""")
t("item_above_capacity_still_reservable", {5: "undisclosed"}, """
    let mut stock = [2_000_000, 5];
    assert!(reserve(&mut stock, 0, 1));
    assert!(same(&stock, &[1_999_999, 5]));
    assert!(reserve_order(&mut stock, &[999_999, 5]));
    assert!(same(&stock, &[1_000_000, 0]));
""")

HEADER = """//! Hidden acceptance tests for the stock family after event {k}.

#![targets("x86_64-linux")]

use stock::{{{uses}}};

fn same(table: &[u32], want: &[u32]) -> bool {{
    if table.len() != want.len() {{
        return false;
    }}
    let mut i = 0;
    while i < table.len() {{
        if table[i] != want[i] {{
            return false;
        }}
        i += 1;
    }}
    true
}}
"""

BUILD = """load("//bazel:rules.bzl", "rattle_library", "rattle_test")

rattle_library(
    name = "acceptance",
    proved = False,
    deps = [
        "//build/exp_hidden/stock/reference/e{k}:stock",
        "//library/std",
    ],
)

rattle_test(
    name = "acceptance_test",
    crate = ":acceptance",
    proved = False,
)
"""

counts = {}
for k in range(1, 6):
    uses = "release, reserve" + (", reserve_order" if k >= 2 else "")
    out = [HEADER.format(k=k, uses=uses)]
    c = {}
    for suffix, events, body in T:
        if k not in events:
            continue
        prefix = events[k]
        c[prefix] = c.get(prefix, 0) + 1
        out.append("#[test]\nfn {}_{}() {{\n{}\n}}\n".format(prefix, suffix, body))
    counts[k] = c
    d = os.path.join(ROOT, "e%d" % k)
    os.makedirs(os.path.join(d, "src"), exist_ok=True)
    open(os.path.join(d, "src", "lib.rt"), "w").write("\n".join(out))
    open(os.path.join(d, "BUILD.bazel"), "w").write(BUILD.format(k=k))
for k, c in counts.items():
    print(k, dict(sorted(c.items())), sum(c.values()))
