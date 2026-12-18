#!/bin/bash
# Runs the demonstration cases A–I with the real tool and saves each output, with its command, under research/demos/.
# Run from rattle/. Each edited crate is a copy under build/demos; the tree is left as it was.
set -uo pipefail
export LC_ALL=C
out=../research/demos
mkdir -p "$out"
demos=build/demos
rm -rf "$demos"; mkdir -p "$demos"

linear=tools/follows/demo/linear binary=tools/follows/demo/binary mixed=tools/follows/demo/mixed

# copy NAME FROM: a copy of a demo crate, as build/demos/NAME (crate `search`).
copy() { rm -rf "$demos/$1"; cp -r "$2" "$demos/$1"; }
# edit NAME FILE OLD NEW
edit() {
    local file=$demos/$1/$2 text
    text=$(< "$file")
    [[ $text == *"$3"* ]] || { echo "$1: $2 lacks the text" >&2; exit 2; }
    printf '%s\n' "${text//"$3"/"$4"}" > "$file"
}
# show CASE TITLE OLD NEW: runs the tool and saves what it printed.
show() {
    local case=$1 title=$2 file=$out/case_$1.txt start=$(date +%s)
    {
        echo "# Case $case: $title"
        echo "\$ tools/follows/follows.sh $3 $4"
        tools/follows/follows.sh "$3" "$4" 2>/dev/null
        echo "(exit status $?, $(( $(date +%s) - start )) s)"
    } > "$file"
    echo "== $case: $title"; sed 1d "$file"; echo
}

# A: an agent rewrote every function from the specs and headers alone (E3b: "make all three O(log n)").
{
    echo "# Source diff, linear (reference) -> mixed (written by an agent from the specs and headers alone)"
    diff -u "$linear/src/lib.rt" "$mixed/src/lib.rt"
    diff -u "$linear/proofs/Invariants.antt" "$mixed/proofs/Invariants.antt"
} > "$out/case_A_source.diff"
echo "A source diff: $(grep -c '^[-+][^-+]' "$out/case_A_source.diff") changed lines"
show A "a rewrite by an agent: lower_bound and contains became binary searches" "//$linear:search" "//$mixed:search"

# B: one character weakens a guarantee.
copy B "$binary"
edit B src/lib.rt 'ensures { (result ≡ true) ↔ specs.Has items.now key }' 'ensures { (result ≡ true) → specs.Has items.now key }'
diff -u "$binary/src/lib.rt" "$demos/B/src/lib.rt" > "$out/case_B_source.diff"
show B "a one-character weakening: ↔ became →" "//$binary:search" "//$demos/B:search"

# C: a stronger guarantee that no caller loses by.
copy C "$binary"
edit C src/lib.rt '    ensures miss { result ≡ None → ¬ specs.Has items.now key }' '    ensures miss { result ≡ None → ¬ specs.Has items.now key }
    ensures first { (i : ℕ) → result ≡ Some i → specs.AllBelow items.now key i }'
show C "a stronger ensures: find returns the first position" "//$binary:search" "//$demos/C:search"

# D: another agent's rewrite (E3, given an earlier spec in which find required sorted items): find is a binary search
# too, so it requires what the reference's didn't.
{
    echo "# Source diff, linear (reference) -> binary (written by an agent from the specs alone)"
    diff -u "$linear/src/lib.rt" "$binary/src/lib.rt"
    diff -u "$linear/proofs/Invariants.antt" "$binary/proofs/Invariants.antt"
} > "$out/case_D_source.diff"
show D "restricted inputs: a correct binary search whose find needs sorted items" "//$linear:search" "//$binary:search"

# E: an unchanged header whose meaning changes, through a spec it cites.
copy E "$binary"
edit E specs/Lib.antt 'IsSorted items = (i j x y : ℕ) → i ≤ j →' 'IsSorted items = (i j x y : ℕ) → i < j →'
show E "an unchanged header over a changed definition (IsSorted)" "//$binary:search" "//$demos/E:search"

# F: an incomplete contract, met by implementations with different results.
show F "what a contract leaves open (tests/base: clamp, capped)" "//tools/follows/tests/base" "//tools/follows/tests/base"

# G: a new assumption.
copy G "$binary"
edit G BUILD.bazel 'name = "search",' 'name = "search",
    axioms = ["Prim.Axiom.lem"],'
show G "the new crate may use excluded middle" "//$binary:search" "//$demos/G:search"

# H: a plausible implementation that is wrong.
copy H "$binary"
edit H src/lib.rt '            lo = mid + 1;' '            lo = mid;'
show H "a plausible but wrong binary search (lo = mid)" "//$binary:search" "//$demos/H:search"

# I: zlib's implementations, which share one specification.
show I "zlib: the faster algorithm against lean-zip's" "//examples/zlib/variants/faster:codec" "//examples/zlib/variants/lean_zip:codec"
show I2 "zlib: the faster algorithm against inline assembly" "//examples/zlib/variants/faster:codec" "//examples/zlib/variants/assembly:codec"
