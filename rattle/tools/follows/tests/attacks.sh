#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

# tools/follows/tests/attacks.sh [--update] [CASE..]: each file attacks/CASE.case holds an old and a new crate `x`,
# and any crates that they depend on, made by adversarial review to get follows.sh to certify a change that breaks a
# caller, or to miss an assumption. A line `=== PATH` starts the file at PATH; the files are written to
# build/follows/attacks/CASE, where the labels in them point. Its section `expected` is what the tool says of each
# function, and its exit status, as reviewed by hand; `=== PATH -> TARGET` is a symbolic link; `=== DIR <- base` copies
# tests/base into DIR, and `=== PATH patch` is a unified diff applied to the file at PATH; `labels`, if present, names the two crates when they aren't
# `old` and `new`. Lines before the first `===` describe the case. Each has to exit 1 or 2, but for the few that turned out to be no attack, in `harmless`: those, and
# round 4's false negatives (`marks_*`) and probe wording (`pins_*`), which have to keep exiting 0.
set -uo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../../.."
update= write_only= failed=()
harmless=(evidence_pins round2_private_inherent round2_comments round4_marks_ends round4_marks_ends_total round4_marks_panics round4_pins_model round4_pins_open)
[ "${1:-}" = --update ] && { update=1; shift; }
# --write-only writes each case's files and runs nothing.
[ "${1:-}" = --write-only ] && { write_only=1; shift; }
for file in tools/follows/tests/attacks/*.case; do
    case=$(basename "$file" .case)
    (($#)) && [[ " $* " != *" $case "* ]] && continue
    dir=build/follows/attacks/$case
    rm -rf "$dir"
    mkdir -p "$dir"
    awk -v dir="$dir" '
        /^=== .* -> / { split(substr($0, 5), part, " -> "); path = dir "/" part[1]; system("mkdir -p \"$(dirname \"" path "\")\" && ln -s \"" part[2] "\" \"" path "\""); path = "/dev/null"; next }
        /^=== [^ ]+ <- base$/ { split($0, part, " "); system("mkdir -p \"" dir "/" part[2] "\" && cp -r tools/follows/tests/base/. \"" dir "/" part[2] "\""); path = "/dev/null"; next }
        /^=== [^ ]+ patch$/ { split($0, part, " "); path = dir "/.patch." (++n); print part[2] > (dir "/.patches"); printf "" > path; next }
        /^=== / { path = dir "/" substr($0, 5); system("mkdir -p \"$(dirname \"" path "\")\""); printf "" > path; next }
        path != "" { print > path }
    ' "$file"
    n=0
    while read -r target; do
        n=$((n + 1))
        patch -s --no-backup-if-mismatch "$dir/$target" < "$dir/.patch.$n" || { echo "error: $case: the patch to $target doesn't apply" >&2; exit 2; }
        rm "$dir/.patch.$n"
    done < <(cat "$dir/.patches" 2> /dev/null || true)
    rm -f "$dir/.patches"
    [ ! "$write_only" ] || continue
    old=//$dir/old:x new=//$dir/new:x
    [ ! -s "$dir/labels" ] || read -r old new < "$dir/labels"
    report=$(FOLLOWS_RUN=attacks-run tools/follows/follows.sh "$old" "$new" 2> /dev/null)
    status=$?
    # Each function with the first words of what is said of it, then the exit status.
    got="$(awk '/^Public functions of the old crate:$/ { inside = 1; next } /^[^ ]/ || /^$/ { inside = 0 } inside && /^  [^ ]/' <<< "$report" | sed -E 's/^  (.*): (REFUSED|UNKNOWN|NOT SHOWN|DOES NOT FOLLOW|VACUOUS|REMOVED|each follows|new is|old follows).*/\1: \2/')
exit $status"
    if ((status == 0)) && [[ " ${harmless[*]} " != *" $case "* ]]; then
        failed+=("$case"); echo "FAIL  $case: it exits 0"
    elif [ "$update" ]; then
        # The case file with its `expected` section, which comes last, replaced.
        awk '/^=== expected$/ { exit } { print }' "$file" > "$file.new"
        printf '=== expected\n%s\n' "$got" >> "$file.new"
        mv "$file.new" "$file"
        echo "updated $case"
    elif [ "$got" = "$(< "$dir/expected")" ]; then
        echo "ok    $case"
    else
        failed+=("$case"); echo "FAIL  $case"; diff <(cat "$dir/expected") <(printf '%s\n' "$got")
    fi
done
((${#failed[@]} == 0)) || { echo "${#failed[@]} failed: ${failed[*]}"; exit 1; }
