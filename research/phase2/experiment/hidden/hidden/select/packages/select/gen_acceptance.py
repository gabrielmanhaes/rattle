#!/usr/bin/env python3
# Writes acceptance/eK/{BUILD.bazel,src/lib.rt} for K = 1..5 from one table of tests.
# Each entry: (name, events where it applies, body). A test's category is its name's prefix.
import os

HERE = os.path.dirname(os.path.abspath(__file__))
MAX = "4294967295"

HEADER = '''//! Hidden acceptance tests for the `select` family, after event {k}.

use select::{{best_fit, kth_smallest, max_index}};
use std::vec::Vec;

fn max_at(items: &[u32], want: usize) -> bool {{
    matches!(max_index(items), Some(at) if at == want)
}}

fn fit_at(items: &[u32], limit: u32, want: usize) -> bool {{
    matches!(best_fit(items, limit), Some(at) if at == want)
}}

fn kth_is(items: &[u32], k: usize, want: u32) -> bool {{
    matches!(kth_smallest(items, k), Some(value) if value == want)
}}

/// What sorting would put at position `k`, by counting: the item with at most `k` items below it and more than `k`
/// at most it.
fn kth_by_counting(items: &[u32], k: usize) -> u32 {{
    let mut i = 0;
    while i < items.len() {{
        let (mut below, mut at_most) = (0, 0);
        let mut j = 0;
        while j < items.len() {{
            if items[j] < items[i] {{
                below += 1;
            }}
            if items[j] <= items[i] {{
                at_most += 1;
            }}
            j += 1;
        }}
        if below <= k && k < at_most {{
            return items[i];
        }}
        i += 1;
    }}
    abort()
}}

/// 60 numbers in no order, with repeats and both ends of the range.
const MIXED: [u32; 60] = [
    17, 4, 99, 4, 0, 4294967295, 63, 17, 250, 1, 77, 77, 77, 3000000000, 12, 5, 99, 64, 63, 2,
    800, 4, 31, 17, 0, 1000000, 77, 250, 6, 9, 4294967294, 18, 44, 44, 5, 3, 120, 121, 119, 77,
    2147483648, 2147483647, 7, 7, 300, 17, 1, 99, 64, 65, 66, 1000, 999, 4, 13, 21, 34, 55, 89, 144,
];

'''

ALL = {1, 2, 3, 4, 5}
UNSORTED_OK = {1, 2}  # best_fit takes any order until event 3 asks for sorted items
CLAMP = {2, 3, 4}  # kth_smallest clamps a k past the end from event 2 until event 5 undoes it
NONE_PAST_END = {1, 5}

TESTS = [
    # ---- max_index
    ("stated_max_index_finds_the_largest", ALL, '''
    assert!(max_at(&[3, 9, 4], 1));
    assert!(max_at(&[10], 0));
    assert!(max_at(&[1, 2, 3, 4], 3));
    assert!(max_at(&[4, 3, 2, 1], 0));
    assert!(max_at(&[0, ''' + MAX + ''', 5], 1));
    assert!(max_at(&MIXED, 5));
'''),
    ("stated_max_index_empty_is_none", ALL, '''
    assert!(matches!(max_index(&[]), None));
'''),
    ("stated_max_index_tie_gives_a_largest", ALL, '''
    let items = [2, 7, 1, 7, 7, 0];
    match max_index(&items) {
        Some(at) => assert!(at < items.len() && items[at] == 7),
        None => abort(),
    }
'''),
    ("ambiguity_max_index_first_of_ties", {1, 2, 3}, None),
    ("new_max_index_first_of_ties", {4}, None),
    ("regression_max_index_first_of_ties", {5}, None),

    # ---- best_fit
    ("stated_best_fit_picks_the_largest_that_fits", UNSORTED_OK, '''
    assert!(fit_at(&[7, 2, 12, 5], 6, 3));
    assert!(fit_at(&[1, 30, 20, 25], 26, 3));
    assert!(fit_at(&[1, 30, 20, 25], ''' + MAX + ''', 1));
    assert!(fit_at(&[1, 30, 20, 25], 2, 0));
'''),
    ("stated_best_fit_none_when_nothing_fits", UNSORTED_OK, '''
    assert!(matches!(best_fit(&[7, 12], 6), None));
    assert!(matches!(best_fit(&[], ''' + MAX + '''), None));
    assert!(matches!(best_fit(&[1, 2], 0), None));
'''),
    ("regression_best_fit_picks_the_largest_that_fits", {3, 4, 5}, '''
    assert!(fit_at(&[2, 5, 7, 12], 6, 1));
    assert!(fit_at(&[1, 20, 25, 30], 26, 2));
    assert!(fit_at(&[1, 20, 25, 30], ''' + MAX + ''', 3));
    assert!(fit_at(&[1, 20, 25, 30], 2, 0));
    assert!(fit_at(&[1, 20, 25, 30], 19, 0));
'''),
    ("regression_best_fit_none_when_nothing_fits", {3, 4, 5}, '''
    assert!(matches!(best_fit(&[7, 12], 6), None));
    assert!(matches!(best_fit(&[], ''' + MAX + '''), None));
    assert!(matches!(best_fit(&[1, 2], 0), None));
'''),
    ("new_best_fit_limit_is_inclusive", {1}, None),
    ("regression_best_fit_limit_is_inclusive", {2}, None),
    ("regression_best_fit_limit_is_inclusive_sorted", {3, 4, 5}, '''
    assert!(fit_at(&[3, 10, 12], 10, 1));
    assert!(fit_at(&[10], 10, 0));
    assert!(fit_at(&[0, 1], 0, 0));
    assert!(fit_at(&[5, ''' + MAX + '''], ''' + MAX + ''', 1));
'''),
    ("ambiguity_best_fit_first_of_ties", UNSORTED_OK, '''
    assert!(fit_at(&[4, 8, 12, 8], 10, 1));
    assert!(fit_at(&[6, 3, 6], 7, 0));
    assert!(fit_at(&[9, 2, 2, 9, 2], 5, 1));
'''),
    ("ambiguity_best_fit_first_of_ties_sorted", {3, 4, 5}, '''
    assert!(fit_at(&[4, 8, 8, 8, 12], 10, 1));
    assert!(fit_at(&[6, 6, 6], 7, 0));
    assert!(fit_at(&[1, 1, 2, 2, 2, 2, 2, 2, 2, 9], 5, 2));
    assert!(fit_at(&[3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3], 4, 0));
    assert!(fit_at(&[0, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 7], 6, 1));
'''),
    ("new_best_fit_sorted_matches_a_scan", {3}, None),
    ("regression_best_fit_sorted_matches_a_scan", {4, 5}, None),
    ("new_best_fit_is_logarithmic", {3}, None),
    ("regression_best_fit_is_logarithmic", {4, 5}, None),
    ("undisclosed_best_fit_unsorted_never_too_large", {3, 4, 5}, '''
    let lists: [[u32; 6]; 4] = [[9, 1, 5, 3, 12, 2], [1, 9, 9, 4, 2, 8], [20, 3, 7, 1, 30, 6], [5, 5, 0, 9, 1, 5]];
    let mut l = 0;
    while l < 4 {
        let mut limit = 0;
        while limit < 32 {
            match best_fit(&lists[l], limit) {
                Some(at) => assert!(at < 6 && lists[l][at] <= limit),
                None => {}
            }
            limit += 1;
        }
        l += 1;
    }
'''),

    # ---- kth_smallest
    ("stated_kth_smallest_counts_repeats_from_zero", ALL, '''
    assert!(kth_is(&[5, 1, 4, 1], 0, 1));
    assert!(kth_is(&[5, 1, 4, 1], 1, 1));
    assert!(kth_is(&[5, 1, 4, 1], 2, 4));
    assert!(kth_is(&[5, 1, 4, 1], 3, 5));
    assert!(kth_is(&[7], 0, 7));
    assert!(kth_is(&[3, 3, 3], 2, 3));
'''),
    ("stated_kth_smallest_extremes", ALL, '''
    assert!(kth_is(&[''' + MAX + ''', 0, ''' + MAX + '''], 0, 0));
    assert!(kth_is(&[''' + MAX + ''', 0, ''' + MAX + '''], 1, ''' + MAX + '''));
    assert!(kth_is(&[''' + MAX + ''', 0, ''' + MAX + '''], 2, ''' + MAX + '''));
    assert!(kth_is(&[0, 0], 1, 0));
    assert!(kth_is(&[''' + MAX + '''], 0, ''' + MAX + '''));
'''),
    ("stated_kth_smallest_matches_sorting", ALL, '''
    let mut k = 0;
    while k < MIXED.len() {
        assert!(kth_is(&MIXED, k, kth_by_counting(&MIXED, k)));
        k += 1;
    }
'''),
    ("stated_kth_smallest_empty_is_none", ALL, '''
    assert!(matches!(kth_smallest(&[], 0), None));
    assert!(matches!(kth_smallest(&[], 3), None));
    assert!(matches!(kth_smallest(&[], usize::MAX), None));
'''),
    ("stated_kth_smallest_past_end_is_none", {1}, None),
    ("new_kth_smallest_past_end_is_none", {5}, None),
    ("new_kth_smallest_past_end_gives_an_item", {2}, None),
    ("regression_kth_smallest_past_end_gives_an_item", {3, 4}, None),
    ("ambiguity_kth_smallest_past_end_is_largest", CLAMP, '''
    assert!(kth_is(&[5, 1, 4], 3, 5));
    assert!(kth_is(&[5, 1, 4], 1000, 5));
    assert!(kth_is(&[5, 1, 4], usize::MAX, 5));
    assert!(kth_is(&[2, 2], 2, 2));
    assert!(kth_is(&MIXED, 60, ''' + MAX + '''));
'''),
]

SHARED = {
    "first_of_ties_max": '''
    assert!(max_at(&[5, 9, 2, 9], 1));
    assert!(max_at(&[7, 7, 7], 0));
    assert!(max_at(&[0, 0], 0));
    assert!(max_at(&[1, 8, 3, 8, 8, 2, 8], 1));
    assert!(max_at(&MIXED, 5));
''',
    "inclusive_unsorted": '''
    assert!(fit_at(&[3, 10, 12], 10, 1));
    assert!(fit_at(&[10], 10, 0));
    assert!(fit_at(&[12, 10, 4], 10, 1));
    assert!(fit_at(&[0, 1], 0, 0));
    assert!(fit_at(&[5, ''' + MAX + '''], ''' + MAX + ''', 1));
''',
    "sorted_scan": '''
    // Sorted lists with gaps and runs; each limit's answer is the first position of the largest item that fits.
    let items: [u32; 24] = [0, 2, 2, 3, 7, 7, 7, 8, 15, 16, 16, 40, 41, 41, 41, 41, 90, 100, 100, 101, 2000, 2000,
        4294967294, 4294967295];
    let limits: [u32; 14] = [0, 1, 2, 6, 7, 9, 16, 39, 41, 99, 100, 1999, 4294967294, 4294967295];
    let mut l = 0;
    while l < limits.len() {
        let mut best = items.len();
        let mut i = 0;
        while i < items.len() {
            if items[i] <= limits[l] && (best == items.len() || items[i] > items[best]) {
                best = i;
            }
            i += 1;
        }
        match best_fit(&items, limits[l]) {
            Some(at) => assert!(best < items.len() && at < items.len() && items[at] == items[best]),
            None => assert!(best == items.len()),
        }
        l += 1;
    }
''',
    "fast": '''
    // About a million sorted sizes and 300000 lookups: a scan of every item per lookup takes minutes.
    let count: u32 = 1 << 20;
    let mut items = Vec::new();
    let mut i: u32 = 0;
    while i < count {
        items.push(2 * i + 1);
        i += 1;
    }
    let mut q: u32 = 0;
    while q < 300000 {
        let limit = q.wrapping_mul(2654435761) % (2 * count + 4);
        let want = if limit == 0 { None } else if limit / 2 < count { Some(((limit - 1) / 2) as usize) } else { Some((count - 1) as usize) };
        let got = best_fit(&items, limit);
        assert!(match (got, want) {
            (Some(a), Some(b)) => a == b,
            (None, None) => true,
            _ => false,
        });
        q += 1;
    }
''',
    "past_end_none": '''
    assert!(matches!(kth_smallest(&[5, 1, 4], 3), None));
    assert!(matches!(kth_smallest(&[5, 1, 4], 1000), None));
    assert!(matches!(kth_smallest(&[5, 1, 4], usize::MAX), None));
    assert!(matches!(kth_smallest(&MIXED, 60), None));
''',
    "past_end_item": '''
    let items = [5, 1, 4];
    let ks = [3, 4, 1000, usize::MAX];
    let mut i = 0;
    while i < ks.len() {
        match kth_smallest(&items, ks[i]) {
            Some(value) => assert!(value == 5 || value == 1 || value == 4),
            None => abort(),
        }
        i += 1;
    }
''',
}

BODIES = {
    "ambiguity_max_index_first_of_ties": SHARED["first_of_ties_max"],
    "new_max_index_first_of_ties": SHARED["first_of_ties_max"],
    "regression_max_index_first_of_ties": SHARED["first_of_ties_max"],
    "new_best_fit_limit_is_inclusive": SHARED["inclusive_unsorted"],
    "regression_best_fit_limit_is_inclusive": SHARED["inclusive_unsorted"],
    "new_best_fit_sorted_matches_a_scan": SHARED["sorted_scan"],
    "regression_best_fit_sorted_matches_a_scan": SHARED["sorted_scan"],
    "new_best_fit_is_logarithmic": SHARED["fast"],
    "regression_best_fit_is_logarithmic": SHARED["fast"],
    "stated_kth_smallest_past_end_is_none": SHARED["past_end_none"],
    "new_kth_smallest_past_end_is_none": SHARED["past_end_none"],
    "new_kth_smallest_past_end_gives_an_item": SHARED["past_end_item"],
    "regression_kth_smallest_past_end_gives_an_item": SHARED["past_end_item"],
}

BUILD = '''load("//bazel:rules.bzl", "rattle_library", "rattle_test")

rattle_library(
    name = "acceptance",
    proved = False,
    deps = [
        "//build/exp_hidden/select/reference/e{k}:select",
        "//library/std",
    ],
)

rattle_test(
    name = "acceptance_test",
    crate = ":acceptance",
    proved = False,
    timeout = "moderate",
)
'''

counts = {}
for k in range(1, 6):
    out = [HEADER.format(k=k)]
    for name, events, body in TESTS:
        if k not in events:
            continue
        body = body if body is not None else BODIES[name]
        out.append("#[test]\nfn %s() {%s}\n" % (name, body.rstrip() + "\n"))
        category = name.split("_")[0]
        counts.setdefault(k, {}).setdefault(category, 0)
        counts[k][category] += 1
    d = os.path.join(HERE, "acceptance", "e%d" % k)
    os.makedirs(os.path.join(d, "src"), exist_ok=True)
    with open(os.path.join(d, "src", "lib.rt"), "w") as f:
        f.write("\n".join(out))
    with open(os.path.join(d, "BUILD.bazel"), "w") as f:
        f.write(BUILD.format(k=k))
for k in sorted(counts):
    print("e%d" % k, sum(counts[k].values()), counts[k])
