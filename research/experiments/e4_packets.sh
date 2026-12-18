#!/bin/bash
# E4: builds the review packets. For each change: the source diff, the result of building the new crate and its
# in-tree consumers, and the follows report. Run from rattle/ after e2_mutants.sh and run_demos.sh.
# Ground truth ("breaking": some old contract doesn't follow from the new one) is in e4_truth.tsv, never in packets.
set -uo pipefail
export LC_ALL=C
root=../research/experiments/e4
rm -rf "$root/changes"; mkdir -p "$root/changes"

# packet ID OLD_DIR NEW_DIR NEW_LABEL CONSUMERS FOLLOWS_OLD FOLLOWS_NEW
packet() {
    local id=$1 old=$2 new=$3 label=$4 consumers=$5 dir=$root/changes/$1
    mkdir -p "$dir"
    (cd "$old/.." && true)
    diff -ru --label old --label new "$old" "$new" -x LOG.md > "$dir/diff.txt" 2>/dev/null
    sed -i "s#$old#old#g; s#$new#new#g" "$dir/diff.txt"
    {
        echo "\$ bazel build $label $consumers"
        if bazel build "$label" $consumers > /tmp/e4_build.log 2>&1; then
            echo "Build completed successfully: the new crate and its in-tree consumers prove."
        else
            echo "The build failed. Its first errors:"
            grep -E '^error|^ *--> |goal ' /tmp/e4_build.log | head -12
        fi
    } > "$dir/build.txt"
    local name=${label##*:}
    [[ $label == *:* ]] || name=${label##*/}
    tools/follows/follows.sh "//$old:$name" "//$new:$name" 2> /dev/null > "$dir/follows.txt"
    sed -i "s#//$old:$name#old#g; s#//$new:$name#new#g" "$dir/follows.txt"
    echo "$id done"
}

# The in-tree mutants of E2 are applied again here, to a copy, so that the tree stays as it is.
mutate() {
    local id=$1 package=$2 old=$3 new=$4 dir=build/e4/$1
    rm -rf "$dir"; mkdir -p "$dir"
    cp -r "$package" "$dir/old"; cp -r "$package" "$dir/new"
    local text=$(< "$dir/new/src/lib.rt")
    printf '%s\n' "${text/"$old"/"$new"}" > "$dir/new/src/lib.rt"
}

L=tools/follows/demo
packet R1 $L/linear $L/mixed //$L/mixed:search ""
packet R2 $L/linear $L/binary //$L/binary:search ""
packet R3 $L/binary build/demos/B //build/demos/B:search ""
packet R4 $L/binary build/demos/C //build/demos/C:search ""
packet R8 build/follows/cases/underspecified/old/base build/follows/cases/underspecified/new/base \
    //build/follows/cases/underspecified/new/base ""
packet R9 build/follows/cases/renamed_parameter/old/base build/follows/cases/renamed_parameter/new/base \
    //build/follows/cases/renamed_parameter/new/base ""
mutate R10 $L/linear '    ensures miss { result ≡ None → ¬ specs.Has items.now key }
' ''
packet R10 build/e4/R10/old build/e4/R10/new //build/e4/R10/new:search ""

# These three are reviewed with their consumers: for them the packet's build line is E2's, which built the edited crate
# in place with zlib's programs, or with crates b and c of tests/programs/separate.
for id in Z1 Z5 A1; do
    case $id in Z1) r=R5 ;; Z5) r=R6 ;; A1) r=R7 ;; esac
    dir=$root/changes/$r; mkdir -p "$dir"
    old=build/e2/$id/$( [ $id = A1 ] && echo a || echo codec )
    file=$( [ $id = A1 ] && echo tests/programs/separate/a/src/lib.rt || echo examples/zlib/variants/faster/src/lib.rt )
    rm -rf build/e4/$id; mkdir -p build/e4/$id; cp -r "$old" build/e4/$id/old; cp -r "$old" build/e4/$id/new
    case $id in
        Z1) a='requires { deflate_bound (length data.now) ≤ length out.old }' b='requires { deflate_bound (length data.now) + 1 ≤ length out.old }' ;;
        Z5) a='ensures { Inflates input.now out.new result }' b='ensures { Inflates input.now out.new result × ⊤ }' ;;
        A1) a='pub fn count(&self) -> u8
        ensures { result ≡ self.now }' b='pub fn count(&self) -> u8
        ensures { result ≤ self.now }' ;;
    esac
    text=$(< build/e4/$id/new/src/lib.rt); printf '%s\n' "${text/"$a"/"$b"}" > build/e4/$id/new/src/lib.rt
    (cd build/e4/$id && diff -ru old new) > "$dir/diff.txt"
    consumers=$( [ $id = A1 ] && echo "//tests/programs/separate/b //tests/programs/separate/c" || echo "//examples/zlib:programs" )
    {
        echo "\$ bazel build (the edited crate) $consumers"
        if grep -q 'Build completed successfully' "build/e2/$id.consumers.log"; then
            echo "Build completed successfully: the new crate and its in-tree consumers prove."
        else
            echo "The build failed. Its first errors:"
            grep -E '^error|^ *--> |goal ' "build/e2/$id.consumers.log" | head -12
        fi
    } > "$dir/build.txt"
    grep -v '^follows: asking' "build/e2/$id.follows.txt" | sed -E "s#^follows: [^ ]+ -> [^ ]+#follows: old -> new#" > "$dir/follows.txt"
done
echo packets in $root/changes
