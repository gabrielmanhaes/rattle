#!/usr/bin/env python3
"""Writes build/exp_hidden/merge/acceptance/eK for K = 1..5.

Each test is written once, with the suites it belongs to and its category in each suite. Run from the rattle repo
root (the folder with MODULE.bazel). The packages it writes were moved to ~/.rattle-exp/hidden/merge/packages/.
"""
import os
import sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else "build/exp_hidden/merge/acceptance"

ALL = [1, 2, 3, 4, 5]
NONSTRICT = [1, 2, 5]  # suites whose order allows repeated items in an input
STRICT = [3, 4]

# (name without category, {suite: category}, body)
TESTS = []


def test(name, cats, body):
    TESTS.append((name, cats, body))


def cats(default, suites, **override):
    c = {k: default for k in suites}
    for key, value in override.items():
        c[int(key[1:])] = value
    return c


# ---- baseline behavior (requirements.md)
test("merge_interleaves", cats("stated", ALL), """
    let mut out = [0u32; 6];
    let n = merge::merge(&[1, 3, 5], &[2, 4, 6], &mut out);
    assert!(n == 6);
    assert!(same(&out[..n], &[1, 2, 3, 4, 5, 6]));
""")
test("merge_empty_lists", cats("stated", ALL), """
    let mut out = [0u32; 3];
    assert!(merge::merge(&[], &[], &mut out) == 0);
    let n = merge::merge(&[], &[4, 9], &mut out);
    assert!(n == 2 && same(&out[..n], &[4, 9]));
    let n = merge::merge(&[4, 9], &[], &mut out);
    assert!(n == 2 && same(&out[..n], &[4, 9]));
    let mut none: [u32; 0] = [];
    assert!(merge::merge(&[], &[], &mut none) == 0);
""")
test("merge_one_list_after_the_other", cats("stated", ALL), """
    let mut out = [0u32; 4];
    let n = merge::merge(&[1, 2], &[5, 6], &mut out);
    assert!(n == 4 && same(&out[..n], &[1, 2, 5, 6]));
    let n = merge::merge(&[5, 6], &[1, 2], &mut out);
    assert!(n == 4 && same(&out[..n], &[1, 2, 5, 6]));
""")
test("merge_extreme_values", cats("stated", ALL), """
    let mut out = [1u32; 4];
    let n = merge::merge(&[0, 4294967295], &[0, 7], &mut out);
    assert!(n == 4);
    assert!(same(&out, &[0, 0, 7, 4294967295]));
""")
# Strict inputs, so valid in every suite; in e3/e4 whether merge keeps both copies is the discoverable question.
test("merge_common_item_twice", cats("stated", ALL, e3="ambiguity", e4="ambiguity"), """
    let mut out = [0u32; 5];
    let n = merge::merge(&[1, 3, 5], &[3, 4], &mut out);
    assert!(n == 5);
    assert!(same(&out[..n], &[1, 3, 3, 4, 5]));
""")
test("merge_all_common", cats("stated", ALL, e3="ambiguity", e4="ambiguity"), """
    let mut out = [0u32; 6];
    let n = merge::merge(&[2, 4, 8], &[2, 4, 8], &mut out);
    assert!(n == 6);
    assert!(same(&out[..n], &[2, 2, 4, 4, 8, 8]));
""")
test("merge_repeats_within_lists", cats("stated", NONSTRICT), """
    let mut out = [0u32; 6];
    let n = merge::merge(&[1, 1, 2], &[1, 2, 2], &mut out);
    assert!(n == 6);
    assert!(same(&out[..n], &[1, 1, 1, 2, 2, 2]));
    let n = merge::merge(&[7, 7, 7], &[], &mut out);
    assert!(n == 3 && same(&out[..n], &[7, 7, 7]));
""")
test("is_sorted_basic", cats("stated", ALL), """
    assert!(merge::is_sorted(&[]));
    assert!(merge::is_sorted(&[5]));
    assert!(merge::is_sorted(&[1, 2, 9, 4294967295]));
    assert!(!merge::is_sorted(&[2, 1]));
    assert!(!merge::is_sorted(&[1, 3, 2]));
    assert!(!merge::is_sorted(&[1, 2, 3, 4, 0]));
""")
test("is_sorted_repeats", cats("stated", [1, 2]), """
    assert!(merge::is_sorted(&[1, 1, 2]));
    assert!(merge::is_sorted(&[3, 3]));
""")
test("merge_leaves_rest_of_out", cats("ambiguity", ALL), """
    let mut out = [77u32; 10];
    let n = merge::merge(&[1, 3], &[2], &mut out);
    assert!(n == 3 && same(&out[..3], &[1, 2, 3]));
    assert!(all_are(&out[3..], 77));
    let mut out = [5u32; 4];
    assert!(merge::merge(&[], &[], &mut out) == 0);
    assert!(all_are(&out, 5));
""")
test("merge_unsorted_inputs_keep_every_item", cats("undisclosed", ALL), """
    let mut out = [0u32; 10];
    let n = merge::merge(&[5, 1], &[4, 2, 9], &mut out);
    assert!(n == 5);
    let got = &out[..5];
    assert!(count(got, 5) == 1 && count(got, 1) == 1 && count(got, 4) == 1 && count(got, 2) == 1 && count(got, 9) == 1);
""")

# ---- e1: a short `out`
test("merge_short_out_is_filled", cats("new", ALL, e2="regression", e3="regression", e4="regression", e5="regression"), """
    let mut out = [0u32; 4];
    let n = merge::merge(&[1, 3, 5], &[2, 4, 6], &mut out);
    assert!(n == 4);
    let mut one = [0u32; 1];
    assert!(merge::merge(&[9], &[3], &mut one) == 1);
""")
test("merge_empty_out", cats("new", ALL, e2="regression", e3="regression", e4="regression", e5="regression"), """
    let mut out: [u32; 0] = [];
    assert!(merge::merge(&[1, 2], &[3], &mut out) == 0);
""")
test("merge_short_out_holds_smallest", cats("ambiguity", ALL), """
    let mut out = [0u32; 4];
    let n = merge::merge(&[1, 3, 5], &[2, 4, 6], &mut out);
    assert!(n == 4 && same(&out, &[1, 2, 3, 4]));
    let mut one = [0u32; 1];
    assert!(merge::merge(&[9], &[3], &mut one) == 1 && one[0] == 3);
    let mut out = [0u32; 3];
    let n = merge::merge(&[2, 4], &[2, 3], &mut out);
    assert!(n == 3 && same(&out, &[2, 2, 3]));
    let mut out = [0u32; 3];
    let n = merge::merge(&[10, 20, 30, 40], &[], &mut out);
    assert!(n == 3 && same(&out, &[10, 20, 30]));
""")
test("merge_short_out_with_repeats", cats("ambiguity", NONSTRICT), """
    let mut out = [0u32; 4];
    let n = merge::merge(&[1, 1, 5], &[1, 2, 2], &mut out);
    assert!(n == 4 && same(&out, &[1, 1, 1, 2]));
""")
test("merge_exact_out", cats("new", ALL, e2="regression", e3="regression", e4="regression", e5="regression"), """
    let mut out = [0u32; 3];
    let n = merge::merge(&[1, 8], &[4], &mut out);
    assert!(n == 3 && same(&out, &[1, 4, 8]));
""")

# ---- e2: intersect
I_SUITES = [2, 3, 4, 5]


def since2(cat_now):
    return {2: cat_now, 3: "regression", 4: "regression", 5: "regression"}


test("intersect_common_items", since2("new"), """
    let mut out = [0u32; 5];
    let n = merge::intersect(&[1, 2, 3, 5, 8], &[2, 3, 4, 8, 9], &mut out);
    assert!(n == 3 && same(&out[..n], &[2, 3, 8]));
    let n = merge::intersect(&[2, 3, 4, 8, 9], &[1, 2, 3, 5, 8], &mut out);
    assert!(n == 3 && same(&out[..n], &[2, 3, 8]));
""")
test("intersect_nothing_in_common", since2("new"), """
    let mut out = [0u32; 4];
    assert!(merge::intersect(&[1, 3], &[2, 4], &mut out) == 0);
    assert!(merge::intersect(&[], &[1], &mut out) == 0);
    assert!(merge::intersect(&[1], &[], &mut out) == 0);
    assert!(merge::intersect(&[], &[], &mut out) == 0);
""")
test("intersect_identical_lists", since2("new"), """
    let mut out = [0u32; 3];
    let n = merge::intersect(&[1, 5, 4294967295], &[1, 5, 4294967295], &mut out);
    assert!(n == 3 && same(&out, &[1, 5, 4294967295]));
    let n = merge::intersect(&[0], &[0], &mut out);
    assert!(n == 1 && out[0] == 0);
""")
test("intersect_repeats_min_count", {2: "ambiguity", 5: "ambiguity"}, """
    let mut out = [0u32; 8];
    let n = merge::intersect(&[2, 2, 3], &[2, 2, 2, 3, 3], &mut out);
    assert!(n == 3 && same(&out[..n], &[2, 2, 3]));
    let n = merge::intersect(&[2, 2, 2, 3, 3], &[2, 2, 3], &mut out);
    assert!(n == 3 && same(&out[..n], &[2, 2, 3]));
    let n = merge::intersect(&[4, 4, 4], &[4], &mut out);
    assert!(n == 1 && out[0] == 4);
""")
test("intersect_short_out_holds_first", {2: "ambiguity", 3: "ambiguity", 4: "ambiguity", 5: "ambiguity"}, """
    let mut out = [0u32; 2];
    let n = merge::intersect(&[1, 2, 3, 4], &[1, 2, 3, 4], &mut out);
    assert!(n == 2 && same(&out, &[1, 2]));
    let mut none: [u32; 0] = [];
    assert!(merge::intersect(&[1], &[1], &mut none) == 0);
""")
test("intersect_leaves_rest_of_out", {2: "ambiguity", 3: "ambiguity", 4: "ambiguity", 5: "ambiguity"}, """
    let mut out = [77u32; 6];
    let n = merge::intersect(&[1, 2, 6], &[2, 5, 6], &mut out);
    assert!(n == 2 && same(&out[..2], &[2, 6]));
    assert!(all_are(&out[2..], 77));
    let mut out = [9u32; 3];
    assert!(merge::intersect(&[1], &[2], &mut out) == 0);
    assert!(all_are(&out, 9));
""")

# ---- e3: strictly increasing order
test("is_sorted_rejects_repeats", {3: "new", 4: "regression"}, """
    assert!(!merge::is_sorted(&[1, 1, 2]));
    assert!(!merge::is_sorted(&[3, 3]));
    assert!(!merge::is_sorted(&[1, 2, 5, 5]));
    assert!(merge::is_sorted(&[1, 2, 5, 6]));
""")

# ---- e4: skewed intersections. Lists are built in Vecs.
SKEW_SUITES = {4: "new", 5: "regression"}
test("intersect_short_against_long", SKEW_SUITES, """
    let big = evens(1000000);
    let small = [5u32, 6, 1000, 777777, 1999998, 1999999, 2000000];
    let mut out = [0u32; 7];
    let n = merge::intersect(&small, &big, &mut out);
    assert!(n == 3 && same(&out[..n], &[6, 1000, 1999998]));
    let mut out = [0u32; 7];
    let n = merge::intersect(&big, &small, &mut out);
    assert!(n == 3 && same(&out[..n], &[6, 1000, 1999998]));
""")
test("intersect_short_against_long_none_common", SKEW_SUITES, """
    let big = evens(500000);
    let mut out = [0u32; 4];
    assert!(merge::intersect(&[1, 3, 999999, 4294967295], &big, &mut out) == 0);
    assert!(merge::intersect(&big, &[1, 3, 999999, 4294967295], &mut out) == 0);
    assert!(merge::intersect(&[], &big, &mut out) == 0);
    assert!(merge::intersect(&big, &[], &mut out) == 0);
""")
test("intersect_short_against_long_short_out", {4: "ambiguity", 5: "ambiguity"}, """
    let big = evens(1000000);
    let mut out = [0u32; 2];
    let n = merge::intersect(&[0, 2, 4, 6, 8], &big, &mut out);
    assert!(n == 2 && same(&out, &[0, 2]));
    let n = merge::intersect(&big, &[0, 2, 4, 6, 8], &mut out);
    assert!(n == 2 && same(&out, &[0, 2]));
""")
test("intersect_short_against_long_leaves_rest_of_out", {4: "ambiguity", 5: "ambiguity"}, """
    let big = evens(1000000);
    let mut out = [77u32; 8];
    let n = merge::intersect(&[3, 4, 10], &big, &mut out);
    assert!(n == 2 && same(&out[..2], &[4, 10]));
    assert!(all_are(&out[2..], 77));
    let mut out = [77u32; 8];
    let n = merge::intersect(&big, &[3, 4, 10], &mut out);
    assert!(n == 2 && same(&out[..2], &[4, 10]));
    assert!(all_are(&out[2..], 77));
""")
test("intersect_middle_sizes", {4: "regression", 5: "regression"}, """
    let a = evens(100);
    let b = multiples_of_three(70);
    let mut out = [0u32; 100];
    let n = merge::intersect(&a, &b, &mut out);
    assert!(n == 34);
    let mut i = 0;
    while i < n {
        assert!(out[i] == 6 * (i as u32));
        i += 1;
    }
    let n2 = merge::intersect(&b, &a, &mut out);
    assert!(n2 == 34);
""")

# ---- e5: repeats are back, with the fast intersect
test("is_sorted_accepts_repeats_again", {5: "new"}, """
    assert!(merge::is_sorted(&[1, 1, 2]));
    assert!(merge::is_sorted(&[3, 3]));
    assert!(!merge::is_sorted(&[3, 3, 2]));
""")
test("intersect_short_against_long_repeats", {5: "ambiguity"}, """
    let mut big = Vec::new();
    let mut v: u32 = 0;
    while v < 1000000 {
        big.push(v);
        if v == 4 || v == 600000 {
            big.push(v);
            big.push(v);
        }
        v += 2;
    }
    let mut out = [0u32; 8];
    let n = merge::intersect(&[4, 4, 5, 6, 6], &big, &mut out);
    assert!(n == 3 && same(&out[..n], &[4, 4, 6]));
    let n = merge::intersect(&big, &[4, 4, 5, 6, 6], &mut out);
    assert!(n == 3 && same(&out[..n], &[4, 4, 6]));
    let n = merge::intersect(&[600000], &big, &mut out);
    assert!(n == 1 && out[0] == 600000);
    let n = merge::intersect(&[2, 2, 2, 600000, 600000, 600000, 600000], &big, &mut out);
    assert!(n == 4 && same(&out[..n], &[2, 600000, 600000, 600000]));
""")

HEADER = """//! Hidden acceptance tests for the `merge` family, after event {k}.

use std::vec::Vec;

fn same(got: &[u32], want: &[u32]) -> bool {{
    if got.len() != want.len() {{
        return false;
    }}
    let mut i = 0;
    while i < got.len() {{
        if got[i] != want[i] {{
            return false;
        }}
        i += 1;
    }}
    true
}}

fn all_are(xs: &[u32], v: u32) -> bool {{
    let mut i = 0;
    while i < xs.len() {{
        if xs[i] != v {{
            return false;
        }}
        i += 1;
    }}
    true
}}

fn count(xs: &[u32], v: u32) -> usize {{
    let mut n = 0;
    let mut i = 0;
    while i < xs.len() {{
        if xs[i] == v {{
            n += 1;
        }}
        i += 1;
    }}
    n
}}

/// The first `n` even numbers.
fn evens(n: u32) -> Vec<u32> {{
    let mut v = Vec::new();
    let mut i = 0;
    while i < n {{
        v.push(2 * i);
        i += 1;
    }}
    v
}}

/// The first `n` multiples of three.
fn multiples_of_three(n: u32) -> Vec<u32> {{
    let mut v = Vec::new();
    let mut i = 0;
    while i < n {{
        v.push(3 * i);
        i += 1;
    }}
    v
}}

pub fn keep_helpers() -> usize {{
    let e = evens(1);
    let t = multiples_of_three(1);
    count(&e, 0) + count(&t, 0) + (same(&e, &t) as usize) + (all_are(&e, 0) as usize)
}}
"""

BUILD = """load("//bazel:rules.bzl", "rattle_library", "rattle_test")

rattle_library(
    name = "acceptance",
    proved = False,
    deps = [
        "//build/exp_hidden/merge/reference/e{k}:merge",
        "//library/std",
    ],
)

rattle_test(
    name = "acceptance_test",
    size = "small",
    crate = ":acceptance",
    proved = False,
)
"""

summary = []
for k in ALL:
    d = os.path.join(ROOT, f"e{k}")
    os.makedirs(os.path.join(d, "src"), exist_ok=True)
    with open(os.path.join(d, "BUILD.bazel"), "w") as f:
        f.write(BUILD.format(k=k))
    parts = [HEADER.format(k=k)]
    counts = {}
    for name, c, body in TESTS:
        if k not in c:
            continue
        cat = c[k]
        counts[cat] = counts.get(cat, 0) + 1
        parts.append(f"\n#[test]\nfn {cat}_{name}() {{{body}}}\n")
    with open(os.path.join(d, "src", "lib.rt"), "w") as f:
        f.write("".join(parts))
    summary.append((k, counts))
for k, counts in summary:
    print(f"e{k}: " + ", ".join(f"{c}={n}" for c, n in sorted(counts.items())) + f", total={sum(counts.values())}")
