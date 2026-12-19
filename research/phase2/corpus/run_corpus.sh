#!/bin/bash
# run_corpus.sh OUT: runs adequacy.sh on every held-out corpus case; saves the text and JSON reports and a copy of
# expected.md in OUT (default reports/).
cd /home/gabriel/rattle/rattle
out=${1:-/home/gabriel/rattle/research/phase2/corpus/reports}
mkdir -p "$out"
for dir in build/adequacy_corpus/*/*/; do
    case_dir=${dir%/}
    [ -d "$case_dir/crate" ] || continue
    name=$(basename "$(dirname "$case_dir")")_$(basename "$case_dir")
    reqs=()
    [ -d "$case_dir/reqs" ] && reqs=(--requirements "//$case_dir/reqs:reqs")
    start=$SECONDS
    FOLLOWS_RUN=corpus tools/follows/adequacy.sh --json-out "$out/$name.json" "${reqs[@]}" "//$case_dir/crate:subject" > "$out/$name.txt" 2>&1
    echo "exit $? seconds $((SECONDS - start))" >> "$out/$name.txt"
    cp "$case_dir/expected.md" "$out/$name.expected.md"
    echo "$name done"
done
