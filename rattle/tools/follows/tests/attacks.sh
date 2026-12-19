#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

# tools/follows/tests/attacks.sh [--update] [CASE..]: each folder of attacks/ holds an old and a new crate `x`, made by
# adversarial review to get follows.sh to certify a change that breaks a caller, or to miss an assumption. Each has
# `expected`: what the tool says of each function, and its exit status, as reviewed by hand. Each has to exit 1 or 2,
# but for the few that turned out to be no attack, in `harmless`: those, and round 4's false negatives (`marks_*`) and
# probe wording (`pins_*`), which have to keep exiting 0.
set -uo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../../.."
update= failed=()
harmless=(evidence_pins round2_private_inherent round2_comments round4_marks_ends round4_marks_ends_total round4_pins_model round4_pins_open)
[ "${1:-}" = --update ] && { update=1; shift; }
for dir in tools/follows/tests/attacks/*/; do
    case=$(basename "$dir")
    (($#)) && [[ " $* " != *" $case "* ]] && continue
    # A case's `labels` may name the two crates, when they aren't `old` and `new`.
    old=//${dir%/}/old:x new=//${dir%/}/new:x
    [ ! -f "$dir/labels" ] || read -r old new < "$dir/labels"
    report=$(tools/follows/follows.sh "$old" "$new" 2> /dev/null)
    status=$?
    # Each function with the first words of what is said of it, then the exit status.
    got="$(awk '/^Public functions of the old crate:$/ { inside = 1; next } /^[^ ]/ || /^$/ { inside = 0 } inside && /^  [^ ]/' <<< "$report" | sed -E 's/^  (.*): (REFUSED|UNKNOWN|NOT SHOWN|DOES NOT FOLLOW|VACUOUS|REMOVED|each follows|new is|old follows).*/\1: \2/')
exit $status"
    if ((status == 0)) && [[ " ${harmless[*]} " != *" $case "* ]]; then
        failed+=("$case"); echo "FAIL  $case: it exits 0"
    elif [ "$update" ]; then
        printf '%s\n' "$got" > "$dir/expected"
        echo "updated $case"
    elif [ "$got" = "$(< "$dir/expected")" ]; then
        echo "ok    $case"
    else
        failed+=("$case"); echo "FAIL  $case"; diff <(cat "$dir/expected") <(printf '%s\n' "$got")
    fi
done
((${#failed[@]} == 0)) || { echo "${#failed[@]} failed: ${failed[*]}"; exit 1; }
