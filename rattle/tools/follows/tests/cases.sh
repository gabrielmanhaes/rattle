#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

# tools/follows/tests/cases.sh [CASE..]: edits a copy of tests/base, asks follows.sh about the old and the edited crate,
# and checks what it says of each function. Run it from Rattle's folder. Each case's edits and expectations are
# written before its run; a case passes only if every expectation holds.
#
# The expectations name the summary that follows.sh prints for a function. "DOES NOT FOLLOW" needs values that AnTT printed;
# "NOT SHOWN" and "UNKNOWN" are honest answers where the tactic or the tool can't decide, and are never "follows".

set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../../.."
base=tools/follows/tests/base
work=build/follows/cases
failed=() passed=0 wanted=("$@")

# case NAME: starts a case with fresh copies of the crate as old and new.
case_() {
    current=$1
    rm -rf "$work/$current"
    mkdir -p "$work/$current/old" "$work/$current/new"
    cp -r "$base" "$work/$current/old/base"
    cp -r "$base" "$work/$current/new/base"
    expectations=()
}

# edit SIDE FILE OLD NEW: replaces text in one side's copy; the text has to be there.
edit() {
    local file=$work/$current/$1/base/$2 text
    text=$(< "$file")
    [[ $text == *"$3"* ]] || { echo "$current: $2 doesn't have: $3" >&2; exit 2; }
    printf '%s\n' "${text//"$3"/"$4"}" > "$file"
}

# expect FUNCTION TEXT: the summary for FUNCTION has TEXT. `expect '*' TEXT` is about the whole report.
expect() {
    expectations+=("$1"$'\t'"$2")
}

# run [OPTION..]: asks follows.sh and checks the expectations.
run() {
    if ((${#wanted[@]})) && [[ ! " ${wanted[*]} " == *" $current "* ]]; then return; fi
    local report status=0
    report=$(tools/follows/follows.sh "$@" "//$work/$current/old/base" "//$work/$current/new/base" 2> "$work/$current/stderr") || status=$?
    printf '%s\n' "$report" > "$work/$current/report"
    local ok=1 line function text
    for line in "${expectations[@]}"; do
        function=${line%%$'\t'*} text=${line#*$'\t'}
        if [ "$function" = '*' ]; then
            [[ $report == *"$text"* ]] || { ok=; echo "$current: the report lacks: $text"; }
        elif [ "$function" = 'exit' ]; then
            [ "$status" = "$text" ] || { ok=; echo "$current: exit status $status, not $text"; }
        else
            local said=$(grep -m1 "^  $function: " <<< "$report" || true)
            [[ $said == *"$text"* ]] || { ok=; echo "$current: $function: wanted '$text', got '${said#  }'"; }
        fi
    done
    if [ "$ok" ]; then
        passed=$((passed + 1))
        echo "ok    $current"
    else
        failed+=("$current")
        echo "FAIL  $current (report in $work/$current/report)"
    fi
}

# ---- 1. Identical contracts
case_ identical
expect larger "each follows from the other"
expect Counter::bump "each follows from the other"
expect exit 0
run

# ---- 2. Respelled but equivalent
case_ respelled
edit new src/lib.rt 'ensures { result ≡ specs.larger x y }' 'ensures { specs.larger x y ≡ result }'
edit new src/lib.rt 'requires { low ≤ high }' 'requires { ¬ (high < low) }'
expect larger "each follows from the other"
expect clamp "each follows from the other"
expect exit 0
run

# ---- 3. A stronger ensures
case_ stronger_ensures
edit new src/lib.rt 'ensures { result ≤ types.LIMIT }' 'ensures { (result ≤ types.LIMIT) × (result ≤ value) }'
expect capped "new is stronger"
expect exit 0
run

# ---- 4. A weaker ensures, one character
case_ weaker_ensures
edit new src/lib.rt 'ensures { result ≡ self.now }' 'ensures { result ≤ self.now }'
expect Counter::get "DOES NOT FOLLOW"
expect larger "each follows from the other"
expect exit 1
run

# ---- 5. A stronger requires
case_ stronger_requires
edit new src/lib.rt 'requires { low ≤ high }' 'requires { low < high }'
expect clamp "DOES NOT FOLLOW"
expect exit 1
run

# ---- 6. A weaker requires
case_ weaker_requires
edit new src/lib.rt 'requires { self.old < 255 }' 'requires { self.old < 255 }'
edit new src/lib.rt '        self.count += 1;' '        self.count = self.count.wrapping_add(1);'
edit new src/lib.rt 'pub fn bump(&mut self)
        requires { self.old < 255 }
        ensures { self.new ≡ self.old + 1 }' 'pub fn bump(&mut self)
        ensures { self.old < 255 → self.new ≡ self.old + 1 }'
expect Counter::bump "new is"
expect exit 0
run

# ---- 7. Incomparable
case_ incomparable
edit new src/lib.rt 'ensures within { (low ≤ result) × (result ≤ high) }' 'ensures within { low ≤ result }'
edit new src/lib.rt 'requires { low ≤ high }' 'requires { ⊤ }'
edit new src/lib.rt '    } else if value > high {
        high' '    } else if value > high {
        if low <= high { high } else { low }'
expect clamp "DOES NOT FOLLOW"
expect exit 1
run

# ---- 8. A changed spec helper under an unchanged clause
case_ changed_helper
edit new specs/Lib.antt 'larger x y = cond (ltb x y) y x' 'larger x y = cond (ltb x y) x y'
edit new src/lib.rt 'if x < y { y } else { x }' 'if x < y { x } else { y }'
# Since the tool compares what dependents read of the two crates (after adversarial review), anything that differs
# outside the functions leaves every result unknown; before, these were refused by comparing text.
expect larger "UNKNOWN"
expect '*' "what dependents read of the crate differs"
expect exit 1
run

# ---- 9. A changed type
case_ changed_type
edit new src/lib.rt 'pub struct Counter {
    count: u8,
}' 'pub struct Counter {
    count: u8,
    spare: u8,
}'
edit new src/lib.rt 'ghost Counter = { λ count. count };' 'ghost Counter = { λ count _. count };'
edit new src/lib.rt 'Counter { count: 0 }' 'Counter { count: 0, spare: 0 }'
# Since the tool compares what dependents read of the two crates (after adversarial review), anything that differs
# outside the functions leaves every result unknown; before, these were refused by comparing text.
expect Counter::get "UNKNOWN"
expect larger "UNKNOWN"
expect exit 1
run

# ---- 10. A changed constant under an unchanged clause
case_ changed_constant
edit new src/lib.rt 'pub const LIMIT: u8 = 200;' 'pub const LIMIT: u8 = 250;'
# Since the tool compares what dependents read of the two crates (after adversarial review), anything that differs
# outside the functions leaves every result unknown; before, these were refused by comparing text.
expect capped "UNKNOWN"
expect larger "UNKNOWN"
expect exit 1
run

# ---- 11. A lost mark: the crate is no longer total
case_ lost_crate_mark
edit new src/lib.rt '#![total]' '#![never_panics]'
# The crate's mark is what each trait impl's method says, which isn't restated, so a changed mark leaves all unknown
# (after adversarial round 2; before, the restated functions kept the old mark and `larger` didn't follow).
expect larger "UNKNOWN"
expect '*' "what dependents read of the crate differs"
expect exit 1
run

# ---- 12. A lost mark on one function
case_ lost_function_mark
edit new src/lib.rt 'pub fn capped(value: u8) -> u8' '#[partial]
pub fn capped(value: u8) -> u8'
expect capped "DOES NOT FOLLOW"
expect '*' "new may not end"
expect larger "each follows from the other"
expect exit 1
run

# ---- 13. Unconfined: the new function may do IO
case_ unconfined
edit new src/lib.rt 'pub fn capped(value: u8) -> u8' '#[unconfined]
#[partial]
pub fn capped(value: u8) -> u8'
# Was UNKNOWN; since round 3 of adversarial review, differing attributes other than marks refuse the function.
expect capped "REFUSED"
expect exit 1
run

# ---- 14. A new axiom in the build
case_ new_axiom
edit new BUILD.bazel 'name = "base",' 'name = "base",
    axioms = ["Prim.Axiom.lem"],'
expect '*' "what the crates' rules let proofs assume differs"
expect exit 1
run

# ---- 15. An implementation whose own proofs fail
case_ unproved_implementation
edit new src/lib.rt '    if value > LIMIT { LIMIT } else { value }' '    if value > LIMIT { LIMIT + 1 } else { value }'
expect capped "UNKNOWN"
expect exit 1
run

# ---- 16. A vacuous authority: no caller can meet its requires
case_ vacuous_requires
edit old src/lib.rt 'pub fn halve(value: &mut u8)
    ensures { value.new ≡ value.old / 2 }' 'pub fn halve(value: &mut u8)
    requires { value.old < 0 }
    ensures { value.new ≡ value.old / 2 }'
edit new src/lib.rt 'ensures { value.new ≡ value.old / 2 }' 'ensures { value.new ≤ value.old }'
expect halve "VACUOUS"
expect exit 1
run

# ---- 17. Something this version can't restate
case_ unsupported
edit old src/lib.rt 'pub fn halve(value: &mut u8)' 'pub async fn halve_later(value: u8) -> u8 { value / 2 }

pub fn halve(value: &mut u8)'
edit new src/lib.rt 'pub fn halve(value: &mut u8)' 'pub async fn halve_later(value: u8) -> u8 { value / 2 }

pub fn halve(value: &mut u8)'
expect halve_later "REFUSED"
expect halve "each follows from the other"
run

# ---- 18. Two implementations of one incomplete contract
case_ underspecified
edit old src/lib.rt 'pub fn halve(value: &mut u8)
    ensures { value.new ≡ value.old / 2 }
{
    *value = *value / 2;
}' 'pub fn halve(value: &mut u8)
    ensures { value.new ≤ value.old }
{
    *value = *value / 2;
}'
edit new src/lib.rt 'pub fn halve(value: &mut u8)
    ensures { value.new ≡ value.old / 2 }
{
    *value = *value / 2;
}' 'pub fn halve(value: &mut u8)
    ensures { value.new ≤ value.old }
{
    *value = 0;
}'
expect halve "each follows from the other"
expect exit 0
run

# ---- 19. A removed function, and an added one
case_ removed
edit new src/lib.rt 'pub fn capped(value: u8) -> u8' 'pub fn capped_at(value: u8) -> u8'
expect capped "REMOVED"
expect '*' "capped_at"
expect exit 1
run

# ---- 20. A changed signature
case_ changed_signature
edit new src/lib.rt 'pub fn larger(x: u8, y: u8) -> u8' 'pub fn larger(x: u8, y: u16) -> u16'
edit new src/lib.rt 'if x < y { y } else { x }' 'if (x as u16) < y { y } else { x as u16 }'
expect larger "REFUSED"
expect exit 1
run

# ---- 21. A renamed parameter
case_ renamed_parameter
edit new src/lib.rt 'pub fn larger(x: u8, y: u8) -> u8
    ensures { result ≡ specs.larger x y }
{
    if x < y { y } else { x }
}' 'pub fn larger(a: u8, b: u8) -> u8
    ensures { result ≡ specs.larger a b }
{
    if a < b { b } else { a }
}'
# Labelled "follows" before; dependents read parameters' names, so comparing what they read leaves it unknown.
expect larger "UNKNOWN"
expect exit 1
run

# ---- 22. A constant defined by a changed one (found by review: the gate wasn't transitive)
case_ transitive_constant
edit old src/lib.rt 'pub const LIMIT: u8 = 200;' 'pub const BASE: u8 = 200;
pub const LIMIT: u8 = BASE;'
edit new src/lib.rt 'pub const LIMIT: u8 = 200;' 'pub const BASE: u8 = 250;
pub const LIMIT: u8 = BASE;'
# Since the tool compares what dependents read of the two crates (after adversarial review), anything that differs
# outside the functions leaves every result unknown; before, these were refused by comparing text.
expect capped "UNKNOWN"
expect exit 1
run

# ---- 23. A function that is no longer public (found by review)
case_ made_private
edit new src/lib.rt 'pub fn larger(x: u8, y: u8) -> u8' 'fn larger(x: u8, y: u8) -> u8'
expect larger "REFUSED"
expect exit 1
run

# ---- 24. Crates whose proofs are skipped (found by review)
case_ unproved_crates
edit old BUILD.bazel 'name = "base",' 'name = "base",
    proved = False,'
edit new BUILD.bazel 'name = "base",' 'name = "base",
    proved = False,'
edit new src/lib.rt 'ensures { result ≡ self.now }' 'ensures { result ≤ self.now }'
expect '*' "leaves proofs out"
expect Counter::get "UNKNOWN"
expect exit 1
run

# ---- 25. What a contract leaves open: `larger` fixes its result, `halve`'s weaker contract wouldn't
case_ leaves_open
edit new src/lib.rt 'ensures { result ≤ types.LIMIT }' 'ensures { (result ≤ types.LIMIT) × (result ≤ value) }'
expect '*' "the new contract fixes the result"
expect exit 0
run

# ---- 26. What the gate lets differ: a private module of functions, and a private `use` that serves bodies
case_ allowed_differences
edit new src/lib.rt 'pub fn halve(value: &mut u8)
    ensures { value.new ≡ value.old / 2 }
{
    *value = *value / 2;
}' 'use helpers::half;

mod helpers {
    pub(crate) fn half(value: u8) -> u8
        ensures { result ≡ value / 2 }
    {
        value / 2
    }
}

pub fn halve(value: &mut u8)
    ensures { value.new ≡ value.old / 2 }
{
    *value = half(*value);
}'
expect halve "each follows from the other"
expect exit 0
run

echo
echo "$passed passed, ${#failed[@]} failed${failed:+: ${failed[*]}}"
((${#failed[@]} == 0))
