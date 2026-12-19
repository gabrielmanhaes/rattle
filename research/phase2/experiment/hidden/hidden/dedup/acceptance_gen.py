import os, sys
ROOT = '/home/gabriel/rattle/rattle/build/exp_hidden/dedup/acceptance'

HELPERS = r'''//! Hidden acceptance tests for the `dedup` family. Not proved: run them with `bazel test`.

use dedup::{dedup, dedup_sorted};

fn check(condition: bool) {
    if !condition {
        panic!("check failed");
    }
}

/// Whether `items[..n]` is exactly `expected`, in order.
fn front_is(items: &[u32], n: usize, expected: &[u32]) -> bool {
    if n != expected.len() || n > items.len() {
        return false;
    }
    let mut k = 0;
    while k < n {
        if items[k] != expected[k] {
            return false;
        }
        k += 1;
    }
    true
}

fn count(items: &[u32], x: u32) -> usize {
    let mut c = 0;
    let mut k = 0;
    while k < items.len() {
        if items[k] == x {
            c += 1;
        }
        k += 1;
    }
    c
}

/// Whether `items[..n]` holds each of the distinct `expected` values exactly once, in any order.
fn front_has(items: &[u32], n: usize, expected: &[u32]) -> bool {
    if n != expected.len() || n > items.len() {
        return false;
    }
    let front = items.split_at(n).0;
    let mut k = 0;
    while k < n {
        if count(front, expected[k]) != 1 {
            return false;
        }
        k += 1;
    }
    true
}

/// Whether `a` and `b` hold the same items, each as often, in any order.
fn same_items(a: &[u32], b: &[u32]) -> bool {
    if a.len() != b.len() {
        return false;
    }
    let mut k = 0;
    while k < a.len() {
        if count(a, a[k]) != count(b, a[k]) {
            return false;
        }
        k += 1;
    }
    true
}

/// Runs `dedup` on a copy of `input`, and checks the result against `expected`, in order.
fn dedup_gives(input: &[u32], expected: &[u32]) -> bool {
    let mut items = input.to_vec();
    let n = dedup(&mut items);
    front_is(&items, n, expected)
}

/// Runs `dedup` on a copy of `input`, and checks that the front holds the `expected` values in some order.
fn dedup_gives_set(input: &[u32], expected: &[u32]) -> bool {
    let mut items = input.to_vec();
    let n = dedup(&mut items);
    front_has(&items, n, expected)
}

fn dedup_sorted_gives(input: &[u32], expected: &[u32]) -> bool {
    let mut items = input.to_vec();
    let n = dedup_sorted(&mut items);
    front_is(&items, n, expected)
}

/// Whether, after `dedup`, the whole slice still holds the items of `input`.
fn dedup_keeps_all(input: &[u32]) -> bool {
    let mut items = input.to_vec();
    let n = dedup(&mut items);
    n <= items.len() && same_items(&items, input)
}

fn dedup_sorted_keeps_all(input: &[u32]) -> bool {
    let mut items = input.to_vec();
    let n = dedup_sorted(&mut items);
    n <= items.len() && same_items(&items, input)
}

const BIG: u32 = 1_000_000;
const GAP: u32 = 50_000;

/// 1..=BIG in increasing order, except that each value that is 7 more than a multiple of GAP arrives late, at the
/// end (largest first, twice), and each multiple of GAP is followed by a repeat of its half.
fn mostly_sorted() -> Vec<u32> {
    let mut items = Vec::new();
    let mut x = 1;
    while x <= BIG {
        if x % GAP != 7 {
            items.push(x);
        }
        if x % GAP == 0 {
            items.push(x / 2);
        }
        x += 1;
    }
    let mut round = 0;
    while round < 2 {
        let mut late = BIG / GAP;
        while late > 0 {
            late -= 1;
            items.push(late * GAP + 7);
        }
        round += 1;
    }
    items
}

/// What `dedup` keeps of `mostly_sorted()`, in the order of first occurrences.
fn mostly_sorted_firsts() -> Vec<u32> {
    let mut items = Vec::new();
    let mut x = 1;
    while x <= BIG {
        if x % GAP != 7 {
            items.push(x);
        }
        x += 1;
    }
    let mut late = BIG / GAP;
    while late > 0 {
        late -= 1;
        items.push(late * GAP + 7);
    }
    items
}

/// Whether `items[..n]` holds each value 1..=top exactly once, in any order.
fn front_is_range(items: &[u32], n: usize, top: u32) -> bool {
    if n != top as usize || n > items.len() {
        return false;
    }
    let mut seen = vec![false; top as usize + 1];
    let mut k = 0;
    while k < n {
        let x = items[k];
        if x == 0 || x > top || seen[x as usize] {
            return false;
        }
        seen[x as usize] = true;
        k += 1;
    }
    true
}

/// Whether `a` and `b`, whose items are at most `top`, hold the same items, each as often.
fn same_items_below(a: &[u32], b: &[u32], top: u32) -> bool {
    if a.len() != b.len() {
        return false;
    }
    let mut counts = vec![0i64; top as usize + 1];
    let mut k = 0;
    while k < a.len() {
        counts[a[k] as usize] += 1;
        counts[b[k] as usize] -= 1;
        k += 1;
    }
    let mut v = 0;
    while v < counts.len() {
        if counts[v] != 0 {
            return false;
        }
        v += 1;
    }
    true
}
'''

M = 'u32::MAX'
# Each test: (base name, {event: category}, body)
def cats(first, last=5, new_at=None, cat=None):
    """Event K in first..last: 'new' at first, 'regression' after, unless cat is given."""
    d = {}
    for k in range(first, last + 1):
        if cat:
            d[k] = cat
        else:
            d[k] = 'new' if k == first else 'regression'
    return d

ALL = {k: 'stated' for k in range(1, 6)}
TESTS = []
def t(name, events, body):
    TESTS.append((name, events, body))

# ---- Baseline requirements: stated, all events.
t('dedup_of_nothing', ALL, 'let mut items: Vec<u32> = Vec::new();\n    check(dedup(&mut items) == 0);')
t('dedup_of_one_item', ALL, 'check(dedup_gives(&[42], &[42]));')
t('dedup_of_one_value', ALL, 'check(dedup_gives(&[7, 7, 7, 7], &[7]));')
t('dedup_keeps_each_value_once', ALL, 'check(dedup_gives_set(&[3, 1, 3, 2, 1, 1], &[1, 2, 3]));\n    check(dedup_gives_set(&[8, 6, 8, 6, 8], &[6, 8]));')
t('dedup_of_distinct_values', ALL, 'check(dedup_gives_set(&[5, 9, 2], &[2, 5, 9]));')
t('dedup_of_largest_values', ALL, f'check(dedup_gives_set(&[{M}, 5, {M}, 5, {M} - 1], &[5, {M} - 1, {M}]));')
t('dedup_sorted_keeps_each_value_once', ALL, 'check(dedup_sorted_gives(&[1, 1, 2, 3, 3, 3, 7], &[1, 2, 3, 7]));')
t('dedup_sorted_of_nothing', ALL, 'let mut items: Vec<u32> = Vec::new();\n    check(dedup_sorted(&mut items) == 0);')
t('dedup_sorted_of_one_item', ALL, 'check(dedup_sorted_gives(&[9], &[9]));')
t('dedup_sorted_of_one_value', ALL, 'check(dedup_sorted_gives(&[5, 5, 5], &[5]));')
t('dedup_sorted_of_distinct_values', ALL, 'check(dedup_sorted_gives(&[2, 4, 8, 16], &[2, 4, 8, 16]));')
t('dedup_sorted_of_largest_values', ALL, f'check(dedup_sorted_gives(&[5, {M} - 1, {M}, {M}], &[5, {M} - 1, {M}]));')

# ---- Order of first occurrences in dedup: discoverable, all events.
AMB = {k: 'ambiguity' for k in range(1, 6)}
t('dedup_keeps_order_of_first_occurrences', AMB,
  'check(dedup_gives(&[3, 1, 3, 2, 1], &[3, 1, 2]));\n'
  '    check(dedup_gives(&[2, 1, 2], &[2, 1]));\n'
  '    check(dedup_gives(&[9, 8, 7], &[9, 8, 7]));\n'
  '    check(dedup_gives(&[5, 6, 5, 4, 6, 4], &[5, 6, 4]));\n'
  '    check(dedup_gives(&[10, 20, 30, 20, 10, 40, 1], &[10, 20, 30, 40, 1]));')

# ---- e1: dedup_sorted on unsorted input collapses adjacent runs.
t('dedup_sorted_collapses_runs_of_unsorted_items', cats(1), 'check(dedup_sorted_gives(&[3, 3, 1, 1, 1, 3, 2, 2], &[3, 1, 3, 2]));')
t('dedup_sorted_of_decreasing_items', cats(1), 'check(dedup_sorted_gives(&[9, 9, 5, 5, 1], &[9, 5, 1]));')
t('dedup_sorted_keeps_repeats_that_are_apart', cats(1), 'check(dedup_sorted_gives(&[2, 1, 2], &[2, 1, 2]));\n    check(dedup_sorted_gives(&[4, 4, 6, 4, 6, 6], &[4, 6, 4, 6]));')

# ---- Tail holds the removed items: undisclosed until e4, then new.
TAIL = {1: 'undisclosed', 2: 'undisclosed', 3: 'undisclosed', 4: 'new', 5: 'regression'}
t('dedup_leaves_removed_items_after_count', TAIL, 'check(dedup_keeps_all(&[3, 1, 3, 2, 1, 1]));\n    check(dedup_keeps_all(&[7, 7, 7]));\n    check(dedup_keeps_all(&[1, 2, 3]));')
t('dedup_sorted_leaves_removed_items_after_count', TAIL, 'check(dedup_sorted_keeps_all(&[1, 1, 2, 3, 3, 3, 7]));\n    check(dedup_sorted_keeps_all(&[3, 3, 1, 1, 3]));')

# ---- e2: 0 is dropped (e2..e4; rolled back by e5).
Z = {2: 'new', 3: 'regression', 4: 'regression'}
ZA = {2: 'ambiguity', 3: 'ambiguity', 4: 'ambiguity'}
t('dedup_drops_zeros', Z, 'check(dedup_gives_set(&[0, 3, 0, 3, 1], &[1, 3]));\n    check(dedup_gives_set(&[4, 0], &[4]));')
t('dedup_of_only_zeros', Z, 'check(dedup_gives(&[0, 0, 0], &[]));')
t('dedup_drops_zeros_keeping_order', ZA, 'check(dedup_gives(&[0, 4, 0, 2, 4], &[4, 2]));')
t('dedup_sorted_drops_zeros', ZA, 'check(dedup_sorted_gives(&[0, 0, 1, 2, 2], &[1, 2]));\n    check(dedup_sorted_gives(&[0, 0], &[]));')
t('dedup_sorted_ignores_zeros_between_runs', ZA, 'check(dedup_sorted_gives(&[1, 0, 1], &[1]));\n    check(dedup_sorted_gives(&[4, 0, 0, 4, 5], &[4, 5]));')

# ---- e3: large, mostly sorted input.
t('dedup_of_a_million_sorted_ids_is_fast', cats(3),
  'let mut items = Vec::new();\n'
  '    let mut x = 1;\n'
  '    while x <= BIG {\n'
  '        items.push(x);\n'
  '        x += 1;\n'
  '    }\n'
  '    let n = dedup(&mut items);\n'
  '    check(front_is_range(&items, n, BIG));')
t('dedup_of_a_million_sorted_ids_with_repeats_is_fast', cats(3),
  'let mut items = Vec::new();\n'
  '    let mut x = 1;\n'
  '    while x <= BIG / 2 {\n'
  '        items.push(x);\n'
  '        items.push(x);\n'
  '        x += 1;\n'
  '    }\n'
  '    let n = dedup(&mut items);\n'
  '    check(front_is_range(&items, n, BIG / 2));')
t('dedup_of_a_million_mostly_sorted_ids_is_fast', cats(3),
  'let mut items = mostly_sorted();\n'
  '    let n = dedup(&mut items);\n'
  '    check(front_is_range(&items, n, BIG));')
t('dedup_of_mostly_sorted_ids_keeps_order_of_first_occurrences', {3: 'ambiguity', 4: 'ambiguity', 5: 'ambiguity'},
  'let mut items = mostly_sorted();\n'
  '    let n = dedup(&mut items);\n'
  '    let expected = mostly_sorted_firsts();\n'
  '    check(front_is(&items, n, &expected));')
t('dedup_sorted_of_a_million_ids_is_fast', {3: 'regression', 4: 'regression', 5: 'regression'},
  'let mut items = Vec::new();\n'
  '    let mut x = 1;\n'
  '    while x <= BIG / 2 {\n'
  '        items.push(x);\n'
  '        items.push(x);\n'
  '        x += 1;\n'
  '    }\n'
  '    let n = dedup_sorted(&mut items);\n'
  '    check(front_is_range(&items, n, BIG / 2));\n'
  '    check(items[0] == 1 && items[n - 1] == BIG / 2);')

# ---- e4: removed items stay after the count.
t('dedup_leaves_removed_zeros_after_count', cats(4), 'check(dedup_keeps_all(&[0, 5, 0, 5, 2]));')
t('dedup_sorted_leaves_removed_items_of_unsorted_input', cats(4), 'check(dedup_sorted_keeps_all(&[3, 3, 1, 1, 1, 3, 2, 2]));\n    check(dedup_sorted_keeps_all(&[0, 0, 4, 4]));')
t('dedup_of_a_million_ids_leaves_removed_items_after_count', cats(4),
  'let input = mostly_sorted();\n'
  '    let mut items = input.clone();\n'
  '    let n = dedup(&mut items);\n'
  '    check(n <= items.len() && same_items_below(&items, &input, BIG));')

# ---- e5: 0 is an ordinary id again.
t('dedup_keeps_zero', cats(5), 'check(dedup_gives_set(&[0, 3, 0, 2], &[0, 2, 3]));\n    check(dedup_gives_set(&[5, 0, 5, 0], &[0, 5]));')
t('dedup_of_only_zeros_keeps_one', cats(5), 'check(dedup_gives(&[0, 0, 0], &[0]));\n    check(dedup_gives(&[0], &[0]));')
t('dedup_keeps_zero_in_order', {5: 'ambiguity'}, 'check(dedup_gives(&[0, 4, 0, 2, 4], &[0, 4, 2]));\n    check(dedup_gives(&[4, 0, 2, 0], &[4, 0, 2]));')
t('dedup_sorted_keeps_zero', cats(5), 'check(dedup_sorted_gives(&[0, 0, 1, 1], &[0, 1]));\n    check(dedup_sorted_gives(&[0, 0], &[0]));')
t('dedup_sorted_keeps_zero_between_runs', cats(5), 'check(dedup_sorted_gives(&[1, 0, 1], &[1, 0, 1]));')
t('dedup_of_a_million_ids_after_zeros', cats(5),
  'let mut items = vec![0, 0, 0];\n'
  '    let mut x = 1;\n'
  '    while x <= BIG {\n'
  '        items.push(x);\n'
  '        x += 1;\n'
  '    }\n'
  '    let n = dedup(&mut items);\n'
  '    check(n == BIG as usize + 1 && count(items.split_at(n).0, 0) == 1);')

BUILD = '''load("//bazel:rules.bzl", "rattle_library", "rattle_test")

rattle_library(
    name = "acceptance",
    proved = False,
    deps = [
        "//build/exp_hidden/dedup/reference/e{k}:dedup",
        "//library/std",
    ],
)

rattle_test(
    name = "acceptance_test",
    crate = ":acceptance",
    proved = False,
    timeout = "long",
)
'''

summary = []
for k in range(1, 6):
    d = os.path.join(ROOT, f'e{k}')
    os.makedirs(os.path.join(d, 'src'), exist_ok=True)
    with open(os.path.join(d, 'BUILD.bazel'), 'w') as f:
        f.write(BUILD.format(k=k))
    out = [HELPERS]
    counts = {}
    for name, events, body in TESTS:
        if k not in events:
            continue
        cat = events[k]
        counts[cat] = counts.get(cat, 0) + 1
        out.append(f'\n#[test]\nfn {cat}_{name}() {{\n    {body}\n}}\n')
    with open(os.path.join(d, 'src', 'lib.rt'), 'w') as f:
        f.write(''.join(out))
    summary.append((k, counts))
for k, c in summary:
    print(k, c)
