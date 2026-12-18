#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

# tools/follows/tests/attacks.sh [--update] [CASE..]: each folder of attacks/ holds an old and a new crate `x`, made by
# adversarial review to get follows.sh to certify a change that breaks a caller, or to miss an assumption. Each has
# `expected`: what the tool says of each function, and its exit status, as reviewed by hand. None may say "follows".
set -uo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../../.."
update= failed=()
[ "${1:-}" = --update ] && { update=1; shift; }
for dir in tools/follows/tests/attacks/*/; do
    case=$(basename "$dir")
    (($#)) && [[ " $* " != *" $case "* ]] && continue
    report=$(tools/follows/follows.sh "//${dir%/}/old:x" "//${dir%/}/new:x" 2> /dev/null)
    status=$?
    # Each function with the first words of what is said of it, then the exit status.
    got="$(grep -E '^  [A-Za-z_][A-Za-z_0-9:]*: ' <<< "$report" | sed -E 's/^  (.*): (REFUSED|UNKNOWN|NOT SHOWN|DOES NOT FOLLOW|VACUOUS|REMOVED|each follows|new is|old follows).*/\1: \2/')
exit $status"
    if [ "$update" ]; then
        printf '%s\n' "$got" > "$dir/expected"
        echo "updated $case"
    elif [ "$got" = "$(< "$dir/expected")" ]; then
        echo "ok    $case"
    else
        failed+=("$case"); echo "FAIL  $case"; diff <(cat "$dir/expected") <(printf '%s\n' "$got")
    fi
done
((${#failed[@]} == 0)) || { echo "${#failed[@]} failed: ${failed[*]}"; exit 1; }
