#!/bin/bash
# E2: for each contract mutant, does the existing build (crate + in-tree consumers) reject it, and does follows?
# Run from rattle/. Mutates files in place and restores them. Output: research/experiments/e2_results.tsv
set -uo pipefail
out=../research/experiments/e2_results.tsv
echo -e "id\tdescription\tlabel\tcrate_builds\tconsumers_build\tfollows_exit\tfollows_summary\tbuild_s\tfollows_s" > "$out"

# mutant ID PACKAGE:NAME FILE CONSUMERS LABEL DESCRIPTION OLD NEW
mutant() {
    local id=$1 target=$2 file=$3 consumers=$4 label=$5 description=$6 old=$7 new=$8
    local package=${target%%:*} name=${target#*:}
    local copy=build/e2/$id/$name
    rm -rf "build/e2/$id"; mkdir -p "build/e2/$id"; cp -r "${package#//}" "$copy"
    cp "${package#//}/$file" /tmp/e2_saved
    local text=$(< "${package#//}/$file")
    [[ $text == *"$old"* ]] || { echo "$id: text not found"; return; }
    printf '%s\n' "${text/"$old"/"$new"}" > "${package#//}/$file"
    local t0=$(date +%s)
    bazel build "$target" > "build/e2/$id.crate.log" 2>&1 && crate=pass || crate=fail
    if [ -n "$consumers" ]; then bazel build $consumers > "build/e2/$id.consumers.log" 2>&1 && cons=pass || cons=fail; else cons=none; fi
    local t1=$(date +%s)
    tools/follows/follows.sh --one-way "//$copy:$name" "$target" > "build/e2/$id.follows.txt" 2>&1
    local fexit=$? t2=$(date +%s)
    local summary=$(grep -E '^  [A-Za-z_:]+: ' "build/e2/$id.follows.txt" | grep -v 'each follows\|old follows from new' | sed 's/^  //' | tr '\n' ';' | cut -c1-300)
    cp /tmp/e2_saved "${package#//}/$file"
    echo -e "$id\t$description\t$label\t$crate\t$cons\t$fexit\t${summary:-all follow}\t$((t1-t0))\t$((t2-t1))" >> "$out"
    echo "$id crate=$crate consumers=$cons follows=$fexit ($((t1-t0))s/$((t2-t1))s) $summary"
}

Z=//examples/zlib/variants/faster:codec; ZF=src/lib.rt; ZC=//examples/zlib:programs
# The variant answers its goals by hand, by their names, so an edited header breaks its proofs rather than its
# callers'. Its goals are also proved by the default tactic, so for this experiment both sides use that instead.
zproofs=examples/zlib/variants/faster/proofs/Lib.antt
cp $zproofs /tmp/e2_zproofs
printf -- '-- Copyright 2026 Anthropic PBC\n-- SPDX-License-Identifier: Apache-2.0\n\nfrom RattleGenerated.Prelude use ThisTarget\nmod proofs ⦃this_target : ThisTarget⦄ where\n\npub from Rattle.core.specs.Lemmas.Auto use auto as default_tactic\n' > $zproofs
trap 'cp /tmp/e2_zproofs $zproofs' EXIT
mutant Z1 $Z $ZF $ZC breaking "deflate: stronger requires (+1 byte of room)" \
    'requires { deflate_bound (length data.now) ≤ length out.old }' 'requires { deflate_bound (length data.now) + 1 ≤ length out.old }'
mutant Z2 $Z $ZF $ZC breaking "deflate: ensures dropped" \
    '    ensures { Deflated data.now out.new result }
{' '{'
mutant Z3 $Z $ZF $ZC breaking "inflate: nothing promised on errors" \
    'ensures { Inflates input.now out.new result }' 'ensures { elim result [ Ok n ↦ Inflates input.now out.new (Ok n) | Err _ ↦ ⊤ ] }'
mutant Z4 $Z $ZF $ZC breaking "crate mark #![total] dropped" '#![total]' ''
mutant Z5 $Z $ZF $ZC equivalent "inflate: respelled with × ⊤ (control)" \
    'ensures { Inflates input.now out.new result }' 'ensures { Inflates input.now out.new result × ⊤ }'

S=//tools/follows/demo/search:search; SF=src/lib.rt
mutant S1 $S $SF "" breaking "lower_bound: ensures above dropped" \
    '    ensures above { specs.NoneBelow items.now key result }
' ''
mutant S2 $S $SF "" breaking "find: miss clause dropped" \
    '    ensures miss { result ≡ None → ¬ specs.Has items.now key }
' ''
mutant S3 $S $SF "" breaking "lower_bound: within weakened to ≤ length + 1" \
    'ensures within { result ≤ length items.now }' 'ensures within { result ≤ length items.now + 1 }'
mutant S4 $S $SF "" unchanged "no change (control)" \
    'ensures { (result ≡ true) ↔ specs.Has items.now key }' 'ensures { (result ≡ true) ↔ specs.Has items.now key }'

A=//tests/programs/separate/a:a; AF=src/lib.rt; AC="//tests/programs/separate/b //tests/programs/separate/c"
mutant A1 $A $AF "$AC" breaking "Tally::count: ≡ weakened to ≤" \
    'pub fn count(&self) -> u8
        ensures { result ≡ self.now }' 'pub fn count(&self) -> u8
        ensures { result ≤ self.now }'
mutant A2 $A $AF "$AC" breaking "Tally::new: ensures dropped" \
    'pub fn new(count: u8) -> Tally
        ensures { result ≡ count }' 'pub fn new(count: u8) -> Tally'
