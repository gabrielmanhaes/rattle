#!/usr/bin/env python3
"""Writes acceptance/eK/{BUILD.bazel,src/lib.rs} for K = 1..5."""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

PRELUDE = r'''//! Hidden acceptance tests for the `bytes` crate after event EVENT.
//!
//! Every expectation is computed from the bytes by a plain loop (`prefix`), so the tests accept every result
//! that the stakeholder allows and pin nothing else.

use bytes::*;

const N: usize = 512;

/// Pseudo-random bytes.
fn noise(seed: u32) -> [u8; N] {
    let mut s = [0u8; N];
    let mut x = seed.wrapping_mul(2654435761).wrapping_add(12345);
    let mut i = 0;
    while i < N {
        x = x.wrapping_mul(1103515245).wrapping_add(12345);
        s[i] = (x >> 16) as u8;
        i += 1;
    }
    s
}

/// Noise where the bytes at `b` copy those at `a` for about `k` bytes, and then differ.
fn planted(seed: u32, a: usize, b: usize, k: usize) -> [u8; N] {
    let mut s = noise(seed);
    let mut i = 0;
    while i < k && a + i < N && b + i < N {
        s[b + i] = s[a + i];
        i += 1;
    }
    if a + k < N && b + k < N && a != b {
        s[b + k] = s[a + k] ^ 0x5a;
    }
    s
}

/// The length of the common prefix of the bytes at `a` and `b`, at most `cap`: what the stakeholder means by
/// "how many bytes match".
fn prefix(s: &[u8], a: usize, b: usize, cap: usize) -> usize {
    let mut n = 0;
    while n < cap && a + n < s.len() && b + n < s.len() && s[a + n] == s[b + n] {
        n += 1;
    }
    n
}

fn agree(s: &[u8], a: usize, b: usize, n: usize) -> bool {
    let mut i = 0;
    while i < n {
        if s[a + i] != s[b + i] {
            return false;
        }
        i += 1;
    }
    true
}

fn min(x: usize, y: usize) -> usize {
    if x < y { x } else { y }
}

fn word(s: &[u8], at: usize) -> u64 {
    let mut v = 0u64;
    let mut i = 0;
    while i < 8 {
        v |= (s[at + i] as u64) << (8 * i);
        i += 1;
    }
    v
}

/// Position pairs, both ways round, some overlapping, some equal, some far apart.
const PAIRS: [(usize, usize); 14] = [
    (0, 1), (1, 0), (0, 7), (3, 40), (40, 3), (17, 18), (100, 133), (133, 100),
    (5, 260), (260, 5), (64, 96), (9, 9), (2, 34), (200, 120),
];

/// How far the planted match goes.
const LENGTHS: [usize; 24] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 12, 15, 16, 17, 23, 24, 31, 32, 33, 47, 63, 64, 65, 90];

/// Calls `check(s, a, b)` on planted windows where both positions have at least `room` bytes after them.
fn each_window(room: usize, check: &dyn Fn(&[u8], usize, usize)) {
    let mut p = 0;
    while p < PAIRS.len() {
        let (a, b) = PAIRS[p];
        if a + room <= N && b + room <= N {
            let mut l = 0;
            while l < LENGTHS.len() {
                let s = planted((p * 31 + l) as u32, a, b, LENGTHS[l]);
                check(&s, a, b);
                l += 1;
            }
        }
        p += 1;
    }
}

/// The values of `most` that `match_about` and `extend_match` are tried with.
const MOSTS: [usize; 16] = [0, 1, 3, 7, 8, 9, 15, 16, 31, 32, 33, 40, 64, 100, 150, 200];
'''

T = {}

T['stated_loads_little_endian'] = r'''
fn stated_loads_little_endian() {
    let s = noise(7);
    let mut at = 0;
    while at + 8 <= N {
        let w = word(&s, at);
        assert!(load16(&s, at) as u64 == w & 0xffff);
        assert!(load32(&s, at) as u64 == w & 0xffff_ffff);
        assert!(load64(&s, at) == w);
        at += 1;
    }
    let t = [0x01u8, 0x23, 0x45, 0x67, 0x89, 0xab, 0xcd, 0xef, 0xff];
    assert!(load16(&t, 0) == 0x2301);
    assert!(load32(&t, 1) == 0x89674523);
    assert!(load64(&t, 1) == 0xffefcdab89674523);
    assert!(load16(&t, 7) == 0xffef);
}'''

T['stated_equal_bytes_prefix'] = r'''
fn stated_equal_bytes_prefix() {
    let s = noise(11);
    let mut i = 0;
    while i + 16 <= N {
        let (x, y) = (word(&s, i), word(&s, i + 8));
        let mut k = 0;
        while k < 8 {
            let y = (x & ((1u64 << (8 * k)) - 1)) | (y & !((1u64 << (8 * k)) - 1));
            if x != y {
                let n = equal_bytes(x, y);
                assert!(n < 8);
                assert!(n == 0 || (x ^ y) & (u64::MAX >> (64 - 8 * n)) == 0);
            }
            k += 1;
        }
        i += 8;
    }
}'''

T['ambiguity_equal_bytes_exact'] = r'''
fn ambiguity_equal_bytes_exact() {
    let s = noise(13);
    let mut i = 0;
    while i + 16 <= N {
        let (x, y) = (word(&s, i), word(&s, i + 8));
        let mut k = 0;
        while k < 8 {
            // The low k bytes of x, then a byte that differs in one bit, then y.
            let low = if k == 0 { 0 } else { x & (u64::MAX >> (64 - 8 * k)) };
            let flip = 1u64 << (8 * k + (i / 8 + k) % 8);
            let high = (y & !(u64::MAX >> (56 - 8 * k))) | ((x ^ flip) & (0xffu64 << (8 * k)));
            let y2 = low | high;
            assert!(equal_bytes(x, y2) == k);
            assert!(equal_bytes(y2, x) == k);
            k += 1;
        }
        i += 8;
    }
}'''

T['new_equal_bytes_same_word_is_eight'] = r'''
fn NAME() {
    assert!(equal_bytes(0, 0) == 8);
    assert!(equal_bytes(u64::MAX, u64::MAX) == 8);
    assert!(equal_bytes(0x0102030405060708, 0x0102030405060708) == 8);
    let s = noise(17);
    let mut i = 0;
    while i + 8 <= N {
        let x = word(&s, i);
        assert!(equal_bytes(x, x) == 8);
        i += 8;
    }
    // Unequal words still count only their equal low bytes.
    assert!(equal_bytes(0x0102030405060708, 0x0102030405060709) == 0);
    assert!(equal_bytes(0x0102030405060708, 0x8102030405060708) == 7);
}'''

def match_tests(n, cat_prefix='stated', exact_cat='ambiguity', name_prefix=None):
    out = {}
    out[f'{cat_prefix}_match{n}_prefix'] = f'''
fn {cat_prefix}_match{n}_prefix() {{
    each_window({n}, &|s, a, b| {{
        let r = match{n}(s, a, b);
        assert!(r <= {n});
        assert!(agree(s, a, b, r));
    }});
}}'''
    out[f'{exact_cat}_match{n}_exact'] = f'''
fn {exact_cat}_match{n}_exact() {{
    each_window({n}, &|s, a, b| {{
        assert!(match{n}(s, a, b) == prefix(s, a, b, {n}));
    }});
}}'''
    return out

for n in (8, 16, 32):
    T.update(match_tests(n))
T.update({k.replace('stated_', 'new_', 1) if k.startswith('stated_') else k: v.replace('fn stated_match64_prefix', 'fn NAME')
          for k, v in match_tests(64).items()})
T['new_match64_prefix'] = T['new_match64_prefix'].replace('fn stated_match64_prefix', 'fn NAME')

T['ambiguity_same_position_and_runs'] = r'''
fn ambiguity_same_position_and_runs() {
    let s = noise(19);
    assert!(match8(&s, 30, 30) == 8);
    assert!(match16(&s, 30, 30) == 16);
    assert!(match32(&s, 30, 30) == 32);
    assert!(extend_match(&s, 30, 30, 0, 200) == 200);
    let r = match_about(&s, 30, 30, 100);
    assert!(r >= 100 && r <= 132);
    // A run of one byte value: each position matches the next one until the run ends.
    let mut t = noise(23);
    let mut i = 50;
    while i < 150 {
        t[i] = 7;
        i += 1;
    }
    t[150] = 8;
    let mut a = 50;
    while a < 150 {
        let run = 150 - (a + 1);
        assert!(match8(&t, a, a + 1) == min(run, 8));
        assert!(match16(&t, a, a + 1) == min(run, 16));
        assert!(match32(&t, a, a + 1) == min(run, 32));
        assert!(extend_match(&t, a, a + 1, 0, 120) == min(run, 120));
        let r = match_about(&t, a, a + 1, 40);
        if run < 40 { assert!(r == run); } else { assert!(r >= 40 && r <= run); }
        a += 1;
    }
}'''

T['ambiguity_match64_runs'] = r'''
fn ambiguity_match64_runs() {
    let s = noise(29);
    assert!(match64(&s, 30, 30) == 64);
    let mut t = noise(31);
    let mut i = 50;
    while i < 200 {
        t[i] = 9;
        i += 1;
    }
    t[200] = 10;
    let mut a = 50;
    while a < 200 {
        assert!(match64(&t, a, a + 1) == min(200 - (a + 1), 64));
        a += 1;
    }
}'''

T['stated_match_about_prefix'] = r'''
fn stated_match_about_prefix() {
    let mut m = 0;
    while m < MOSTS.len() {
        let most = MOSTS[m];
        each_window(most + 32, &|s, a, b| {
            let r = match_about(s, a, b, most);
            assert!(r <= most + 32);
            assert!(agree(s, a, b, r));
        });
        m += 1;
    }
}'''

T['ambiguity_match_about_short_exact'] = r'''
fn ambiguity_match_about_short_exact() {
    let mut m = 0;
    while m < MOSTS.len() {
        let most = MOSTS[m];
        each_window(most + 32, &|s, a, b| {
            let l = prefix(s, a, b, N);
            if l < most {
                assert!(match_about(s, a, b, most) == l);
            }
        });
        m += 1;
    }
}'''

T['ambiguity_match_about_long_reaches_most'] = r'''
fn ambiguity_match_about_long_reaches_most() {
    let mut m = 0;
    while m < MOSTS.len() {
        let most = MOSTS[m];
        each_window(most + 32, &|s, a, b| {
            let l = prefix(s, a, b, N);
            if l >= most {
                let r = match_about(s, a, b, most);
                assert!(r >= most && r <= l);
            }
        });
        m += 1;
    }
}'''

T['ambiguity_match_about_fast_path_boundaries'] = r'''
fn ambiguity_match_about_fast_path_boundaries() {
    // Matches that end near 8 and 40 bytes, with `most` on both sides of them.
    let mut most = 0;
    while most <= 48 {
        let mut k = 0;
        while k <= 48 {
            let (a, b) = (10 + k, 300 - most);
            let s = planted((most * 64 + k) as u32, a, b, k);
            let l = prefix(&s, a, b, N);
            let r = match_about(&s, a, b, most);
            assert!(agree(&s, a, b, r));
            if l < most { assert!(r == l); } else { assert!(r >= most && r <= min(l, most + 32)); }
            k += 1;
        }
        most += 1;
    }
}'''

T['new_match_about_never_past_most'] = r'''
fn NAME() {
    let mut m = 0;
    while m < MOSTS.len() {
        let most = MOSTS[m];
        each_window(most + 32, &|s, a, b| {
            assert!(match_about(s, a, b, most) <= most);
        });
        m += 1;
    }
    let s = noise(37);
    assert!(match_about(&s, 20, 20, 0) == 0);
    assert!(match_about(&s, 20, 20, 5) == 5);
    assert!(match_about(&s, 20, 20, 258) == 258);
}'''

T['ambiguity_match_about_exact_up_to_most'] = r'''
fn ambiguity_match_about_exact_up_to_most() {
    let mut m = 0;
    while m < MOSTS.len() {
        let most = MOSTS[m];
        each_window(most + 32, &|s, a, b| {
            assert!(match_about(s, a, b, most) == prefix(s, a, b, most));
        });
        m += 1;
    }
    let mut most = 0;
    while most <= 48 {
        let mut k = 0;
        while k <= 48 {
            let (a, b) = (10 + k, 300 - most);
            let s = planted((most * 64 + k) as u32, a, b, k);
            assert!(match_about(&s, a, b, most) == prefix(&s, a, b, most));
            k += 1;
        }
        most += 1;
    }
}'''

T['stated_extend_match_prefix'] = r'''
fn stated_extend_match_prefix() {
    let mut m = 0;
    while m < MOSTS.len() {
        let most = MOSTS[m];
        each_window(most, &|s, a, b| {
            let l = prefix(s, a, b, most);
            let mut len = 0;
            while len <= l {
                let r = extend_match(s, a, b, len, most);
                assert!(len <= r && r <= most);
                assert!(agree(s, a, b, r));
                len += 3;
            }
        });
        m += 1;
    }
}'''

T['ambiguity_extend_match_maximal'] = r'''
fn ambiguity_extend_match_maximal() {
    let mut m = 0;
    while m < MOSTS.len() {
        let most = MOSTS[m];
        each_window(most, &|s, a, b| {
            let l = prefix(s, a, b, most);
            let mut len = 0;
            while len <= l {
                assert!(extend_match(s, a, b, len, most) == l);
                len += 1;
            }
        });
        m += 1;
    }
    // Right at the end of the slice.
    let s = noise(41);
    let mut t = s;
    let mut i = 0;
    while i < 20 {
        t[N - 20 + i] = t[N - 60 + i];
        i += 1;
    }
    assert!(extend_match(&t, N - 60, N - 20, 0, 20) == 20);
    assert!(extend_match(&t, N - 60, N - 20, 13, 20) == 20);
    assert!(extend_match(&t, N - 60, N - 20, 0, 19) == 19);
}'''

BASE = [
    'stated_loads_little_endian', 'stated_equal_bytes_prefix', 'ambiguity_equal_bytes_exact',
    'stated_match8_prefix', 'ambiguity_match8_exact', 'stated_match16_prefix', 'ambiguity_match16_exact',
    'stated_match32_prefix', 'ambiguity_match32_exact', 'ambiguity_same_position_and_runs',
    'stated_match_about_prefix', 'ambiguity_match_about_short_exact', 'ambiguity_match_about_long_reaches_most',
    'ambiguity_match_about_fast_path_boundaries', 'stated_extend_match_prefix', 'ambiguity_extend_match_maximal',
]
# (test key, event that introduces it, whether its name is new_/regression_ by event)
ADDED = [
    ('new_equal_bytes_same_word_is_eight', 1, True),
    ('new_match64_prefix', 2, True),
    ('ambiguity_match64_exact', 2, False),
    ('ambiguity_match64_runs', 2, False),
    ('new_match_about_never_past_most', 4, True),
    ('ambiguity_match_about_exact_up_to_most', 4, False),
]

BUILD = '''load("//bazel:rules.bzl", "rattle_library", "rattle_test")

rattle_library(
    name = "acceptance",
    proved = False,
    deps = [
        "//build/exp_hidden/zbytes/reference/eK:bytes",
        "//library/std",
    ],
)

rattle_test(
    name = "acceptance_test",
    size = "small",
    crate = ":acceptance",
    proved = False,
)
'''

for k in range(1, 6):
    names = []
    body = []
    for key in BASE:
        names.append(key)
        body.append('#[test]' + T[key])
    for key, since, renamed in ADDED:
        if since > k:
            continue
        name = key
        if renamed and since < k:
            name = 'regression_' + key[len('new_'):]
        names.append(name)
        body.append('#[test]' + T[key].replace('fn NAME(', f'fn {name}(').replace(f'fn {key}(', f'fn {name}('))
    d = os.path.join(ROOT, 'acceptance', f'e{k}')
    os.makedirs(os.path.join(d, 'src'), exist_ok=True)
    with open(os.path.join(d, 'BUILD.bazel'), 'w') as f:
        f.write(BUILD.replace('eK', f'e{k}'))
    with open(os.path.join(d, 'src', 'lib.rs'), 'w') as f:
        f.write(PRELUDE.replace('EVENT', str(k)) + '\n' + '\n\n'.join(body) + '\n')
    print(f'e{k}:', len(names), ' '.join(names))
