#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

# tools/follows/tests/adequacy.sh [CASE..]: each file adequacy/CASE.case holds the crates for one run of adequacy.sh,
# written to build/follows/adequacy-tests/CASE (a line `=== PATH` starts the file at PATH; lines before the first
# describe the case). Section `run` is the run's arguments, and section `expected` has lines `+ TEXT`, which the report
# has to contain, and `- TEXT`, which it must not.
set -uo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../../.."
failed=()
for file in tools/follows/tests/adequacy/*.case; do
    case=$(basename "$file" .case)
    (($#)) && [[ " $* " != *" $case "* ]] && continue
    dir=build/follows/adequacy-tests/$case
    rm -rf "$dir"
    mkdir -p "$dir"
    awk -v dir="$dir" '
        /^=== / { path = dir "/" substr($0, 5); system("mkdir -p \"$(dirname \"" path "\")\""); printf "" > path; next }
        path != "" { print > path }
    ' "$file"
    report=$(FOLLOWS_RUN=adequacy-tests-run tools/follows/adequacy.sh $(< "$dir/run") 2>&1)
    status=$?
    bad=()
    ((status == 0)) || bad+=("exit $status")
    while IFS= read -r line; do
        case $line in
            "+ "*) grep -qF -- "${line#+ }" <<< "$report" || bad+=("missing: ${line#+ }") ;;
            "- "*) ! grep -qF -- "${line#- }" <<< "$report" || bad+=("present: ${line#- }") ;;
        esac
    done < "$dir/expected"
    if ((${#bad[@]})); then
        failed+=("$case"); echo "FAIL  $case"; printf '      %s\n' "${bad[@]}"; printf '%s\n' "$report" > "$dir/report"
    else
        echo "ok    $case"
    fi
done
((${#failed[@]} == 0)) || { echo "${#failed[@]} failed: ${failed[*]}"; exit 1; }
