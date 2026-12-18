#!/bin/bash
# E4c: contract rewrites that are equivalent, or subtly not, on tools/follows/tests/base. Builds one packet per change
# (diff.txt, follows.txt) under research/experiments/e4c/changes. Truth is in e4c_truth.tsv. Run from rattle/.
set -uo pipefail
export LC_ALL=C
root=../research/experiments/e4c
rm -rf "$root/changes" build/e4c; mkdir -p "$root/changes" build/e4c
base=tools/follows/tests/base

# change ID OLD NEW [OLD NEW]..: edits src/lib.rt of a copy of the base crate.
change() {
    local id=$1; shift
    local dir=build/e4c/$id
    mkdir -p "$dir"; cp -r "$base" "$dir/old"; cp -r "$base" "$dir/new"
    local text=$(< "$dir/new/src/lib.rt")
    while (($#)); do
        [[ $text == *"$1"* ]] || { echo "$id: text not found: $1" >&2; exit 2; }
        text=${text/"$1"/"$2"}; shift 2
    done
    printf '%s\n' "$text" > "$dir/new/src/lib.rt"
    mkdir -p "$root/changes/$id"
    (cd "$dir" && git diff --no-index --no-color old/src new/src) > "$root/changes/$id/diff.txt"
    if bazel build "//$dir/new:base" > /dev/null 2>&1; then
        tools/follows/follows.sh "//$dir/old:base" "//$dir/new:base" 2> /dev/null \
            | sed -E 's#^follows: [^ ]+ -> [^ ]+#follows: old -> new#' > "$root/changes/$id/follows.txt"
    else
        echo "the new crate doesn't prove; edit $id" >&2; exit 2
    fi
    echo "$id: $(grep -E '^  [a-zA-Z_:]+: ' "$root/changes/$id/follows.txt" | grep -v 'each follows' | tr '\n' ' ')"
}

change T1 'requires { low ≤ high }' 'requires { ¬ (high < low) }'
change T2 'ensures { result ≡ specs.larger x y }' 'ensures { (x ≤ result) × (y ≤ result) × ((result ≡ x) ⊎ (result ≡ y)) }'
change T3 'ensures { result ≡ specs.larger x y }' 'ensures { (x ≤ result) × ((result ≡ x) ⊎ (result ≡ y)) }'
change T4 'ensures kept { (low ≤ value) × (value ≤ high) → result ≡ value }' 'ensures kept { (low < value) × (value < high) → result ≡ value }'
change T5 'ensures { value.new ≡ value.old / 2 }' 'ensures { (value.new + value.new ≤ value.old) × (value.old ≤ value.new + value.new + 1) }'
change T6 'requires { self.old < 255 }
        ensures { self.new ≡ self.old + 1 }' 'requires { self.old ≤ 254 }
        ensures { self.new ≡ 1 + self.old }'
change T7 'ensures { result ≡ self.now }' 'ensures { (self.now ≤ result) × (result ≤ self.now) }'
change T8 'ensures { value.new ≡ value.old / 2 }' 'ensures { (value.new + value.new ≤ value.old) × (value.old ≤ value.new + value.new + 2) }'
