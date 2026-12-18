#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

# follows.sh [--one-way] [--json] [--keep] OLD NEW
#
# Asks, of each public function of OLD, whether its contract follows from NEW's: whether every caller that relies on
# OLD's contract could call NEW's function instead. Without --one-way it also asks whether NEW's follows from OLD's.
#
# OLD and NEW each name a crate as //PACKAGE or //PACKAGE:NAME in the working tree, or as REV://PACKAGE[:NAME] at a
# git revision. Both crates need one name. Run it from Rattle's folder, with the compiler built.
#
# For each direction it writes a crate under build/follows: a copy of the implementation's crate, with the authority's
# headers restated over it (tools/follows/src). A function's contract follows only if Bazel builds that crate with the
# function in it. A goal that a tactic leaves is "not shown"; it is "refuted" only where AnTT printed values at which
# the hypotheses hold and the goal fails.
#
# Exit status: 0 if OLD's contract follows from NEW's for every public function of OLD, nothing was refused or
# vacuous, and nothing that the contracts read from outside the crate differs; 1 otherwise; 2 if it couldn't ask.

set -euo pipefail
shopt -s inherit_errexit

usage() {
    echo "usage: tools/follows/follows.sh [--one-way] [--json] [--keep] OLD NEW" >&2
    exit 2
}

one_way= json= keep=
while (($#)); do
    case $1 in
        --one-way) one_way=1 ;;
        --json) json=1 ;;
        --keep) keep=1 ;;
        --*) usage ;;
        *) break ;;
    esac
    shift
done
(($# == 2)) || usage
[ -f MODULE.bazel ] && [ -d tools/follows ] || { echo "error: run this from Rattle's folder" >&2; exit 2; }

export LC_ALL=C
run=build/follows/run-$$
rm -rf "$run"
mkdir -p "$run"
[ "$keep" ] || trap 'rm -rf "$run"' EXIT
log() { [ "$json" ] || echo "$@" >&2; }

# side SPEC: prints its revision ('-' for the working tree), package and crate name.
side() {
    local spec=$1 revision=- label package name
    if [[ $spec == *://* ]]; then
        revision=${spec%%://*}
        label=//${spec#*://}
    else
        label=$spec
    fi
    [[ $label == //* ]] || { echo "error: $spec names no package" >&2; exit 2; }
    package=${label#//}
    if [[ $package == *:* ]]; then
        name=${package#*:}
        package=${package%%:*}
    else
        name=${package##*/}
    fi
    echo "$revision $package $name"
}

# materialize INTO REVISION PACKAGE: the crate's folder at that revision.
materialize() {
    local into=$1 revision=$2 package=$3
    mkdir -p "$into"
    if [ "$revision" != - ]; then
        git rev-parse --verify --quiet "$revision^{commit}" > /dev/null || { echo "error: no revision $revision" >&2; exit 2; }
        local path=$(git rev-parse --show-prefix)$package
        git -C "$(git rev-parse --show-toplevel)" archive "$revision" "$path" | tar -x -C "$into" --strip-components=$(($(tr -cd / <<< "$path" | wc -c) + 1))
    else
        [ -d "$package" ] || { echo "error: no package $package" >&2; exit 2; }
        cp -r "$package/." "$into"
    fi
    [ -f "$into/BUILD.bazel" ] || { echo "error: $package has no BUILD.bazel at $revision" >&2; exit 2; }
}

# What the generator reads: the crate's sources, its specs and its proofs' root.
files_of() {
    (cd "$1" && find src specs proofs/Lib.antt -type f \( -name '*.rt' -o -name '*.rs' -o -name '*.antt' \) 2> /dev/null | sort)
}

# relabel BUILD PACKAGE: a BUILD file with each label of its own package made whole, to be read from elsewhere.
relabel() {
    sed -E "s#\"(:[^\"]*)\"#\"//$2\1\"#g" "$1"
}

read -r old_revision old_package name <<< "$(side "$1")"
read -r new_revision new_package new_name <<< "$(side "$2")"
[ "$name" = "$new_name" ] || { echo "error: the crates are named $name and $new_name; they need one name" >&2; exit 2; }
materialize "$run/old" "$old_revision" "$old_package"
materialize "$run/new" "$new_revision" "$new_package"
declare -A package_of=([old]=$old_package [new]=$new_package)

bazel build //tools/follows > "$run/tool.log" 2>&1 || { cat "$run/tool.log" >&2; exit 2; }
generator=bazel-bin/tools/follows/follows

# ---- What the contracts read from outside the crate

# trust BUILD: the attributes of a BUILD file that change what a proof may assume, one to a line.
trust() {
    awk '
        /^[ \t]*(axioms|proved|unproved|unproved_tests|logic|processor|needs_type_depth|cc_deps|rust_deps|const_eval|proves_on_build)[ \t]*=/ { take = 1; text = "" }
        take { text = text $0; depth += gsub(/\[/, "[", $0) - gsub(/\]/, "]", $0); if (depth <= 0) { gsub(/[ \t]+/, " ", text); print text; take = 0; depth = 0 } }
    ' "$1" | sort
}
outside=() accounted=()
if ! diff -q <(trust "$run/old/BUILD.bazel") <(trust "$run/new/BUILD.bazel") > /dev/null; then
    outside+=("what the BUILD files let proofs assume differs: $({ diff <(trust "$run/old/BUILD.bazel") <(trust "$run/new/BUILD.bazel") || true; } | grep '^[<>]' | tr '\n' ' ')")
fi
for side in old new; do
    if trust "$run/$side/BUILD.bazel" | grep -qE '^ ?(proved = False|unproved|cc_deps|rust_deps)'; then
        outside+=("the $side crate's BUILD leaves proofs out or assumes foreign code: $(trust "$run/$side/BUILD.bazel" | grep -E '^ ?(proved|unproved|cc_deps|rust_deps)' | tr '\n' ' ')")
    fi
done
if ! diff -q <(relabel "$run/old/BUILD.bazel" "$old_package" | grep -o '"//[^"]*"' | sort -u) \
    <(relabel "$run/new/BUILD.bazel" "$new_package" | grep -o '"//[^"]*"' | sort -u) > /dev/null; then
    accounted+=("the crates depend on other crates; a clause that cites one the implementation lacks doesn't build")
fi
if [ "$old_revision" != - ] || [ "$new_revision" != - ]; then
    # The crates below, the logic and the compiler are those of the working tree for both sides.
    below=$(bazel query "kind('rattle_library|_library', deps(//$new_package:$name)) except //$new_package:*" \
        --output=package 2> "$run/query.log" | grep -v '^@' || true)
    for package in $below logic compiler bazel; do
        if [ "$old_revision" != - ] && [ "$new_revision" != - ]; then
            git diff --quiet "$old_revision" "$new_revision" -- "$package" || outside+=("$package differs between the two revisions")
        else
            revision=$([ "$old_revision" != - ] && echo "$old_revision" || echo "$new_revision")
            git diff --quiet "$revision" -- "$package" || outside+=("$package differs between $revision and the working tree")
        fi
    done
fi

# ---- Asking

# parse LOG: the compiler's errors as lines of `goal NAME GOAL`, `witness NAME GOAL VALUES`, `limit NAME`, `other TEXT`.
parse() {
    awk '
        function flush() { if (kind == "other") print "other\t" first "\t" where; kind = "" }
        /^error: / {
            flush()
            first = substr($0, 8); where = ""; name = ""; goal = ""
            if (match($0, /`[^`]*` has goals that/)) { kind = "goals"; name = substr($0, RSTART + 1, RLENGTH - 17) }
            else if (index($0, "no proof can be generated yet")) kind = "limit"
            else if (index($0, "compiler bug")) kind = "other"
            else kind = "other"
            next
        }
        /^found [0-9]+ error/ { flush(); next }
        kind == "other" && /^ *--> / && where == "" { where = $2; next }
        kind == "limit" && match($0, /`[^`]*-by_hand`/) { print "limit\t" substr($0, RSTART + 1, RLENGTH - 10); kind = ""; next }
        kind == "goals" && match($0, /^    goal [^,]+,/) { goal = substr($0, 10, RLENGTH - 10); print "goal\t" name "\t" goal; fails = 0; next }
        kind == "goals" && /The hypotheses hold, and the goal fails/ {
            if (match($0, /, at `.*$/)) { print "witness\t" name "\t" goal "\t" substr($0, RSTART + 5); next }
            fails = 1; next
        }
        kind == "goals" && fails && /^ *-- at / { sub(/^ *-- at /, ""); print "witness\t" name "\t" goal "\t" $0; fails = 0; next }
        END { flush() }
    ' "$1"
}

# build DIRECTION: builds its crate; the log goes to $run/DIRECTION.log.
build() {
    bazel build --keep_going "//$run/$1:$name" > "$run/$1.log" 2>&1
}

# ask DIRECTION AUTHORITY IMPLEMENTATION: fills $run/DIRECTION.results with lines `KEY STATUS DETAIL`.
ask() {
    local direction=$1 authority=$2 implementation=$3 package=$run/$1 key status detail
    local -A names=() fate=()
    rm -rf "$package"
    mkdir -p "$package"

    lay_out() {
        rm -rf "$package"
        cp -r "$run/$implementation" "$package"
        relabel "$run/$implementation/BUILD.bazel" "${package_of[$implementation]}" > "$package/BUILD.bazel"
        "$generator" restate --authority "$run/$authority" $(files_of "$run/$authority") \
            --implementation "$run/$implementation" $(files_of "$run/$implementation") --into "$package" "$@"
    }

    lay_out > "$run/$direction.plan"
    # The implementation has to prove on its own first, so that a failure below is the restated functions' own.
    local alone=$run/$implementation.alone
    if [ ! -f "$alone" ]; then
        if bazel build --keep_going "//$run/$implementation:$name" > "$run/$implementation.build.log" 2>&1; then
            echo ok > "$alone"
        else
            { parse "$run/$implementation.build.log" || true; } | awk -F'\t' '$1 == "goal" || $1 == "limit" { print "its proofs fail at " $2; exit } $1 == "other" { print $2 " at " $3; exit }' > "$alone" || true
            [ -s "$alone" ] || echo "it doesn't build" > "$alone"
        fi
    fi
    : > "$run/$direction.results"
    local pending=() broken=
    [ "$(< "$alone")" = ok ] || broken="the ${implementation} crate doesn't prove on its own: $(< "$alone")"
    while IFS=$'\t' read -r status key detail; do
        case $status in
            restated)
                names[$detail]=$key
                if [ "$broken" ]; then fate[$key]="unknown"$'\t'"$broken"; else pending+=("$key"); fi ;;
            refused | removed | refused-all | note | added) printf '%s\t%s\t%s\n' "$key" "$status" "$detail" >> "$run/$direction.results" ;;
        esac
    done < "$run/$direction.plan"

    # Each round builds the restated functions that are still pending. A function whose goals fail leaves; the
    # rest follow once a build passes. An error that names no restated function ends the rounds.
    local round=0 fresh
    while ((${#pending[@]})); do
        round=$((round + 1))
        lay_out --only "${pending[@]}" > /dev/null
        if build "$direction"; then
            for key in "${pending[@]}"; do fate[$key]=shown; done
            break
        fi
        cp "$run/$direction.log" "$run/$direction.round$round.log"
        parse "$run/$direction.log" > "$run/$direction.errors"
        fresh=()
        local own=() other=()
        while IFS=$'\t' read -r kind a b c; do
            case $kind in
                goal) if [ "${names[$a]:-}" ]; then fate[${names[$a]}]=not-shown; echo "${names[$a]}"$'\t'goal$'\t'"$b" >> "$run/$direction.goals"; else own+=("$a"); fi ;;
                witness) [ "${names[$a]:-}" ] && echo "${names[$a]}"$'\t'"$b"$'\t'"$c" >> "$run/$direction.witnesses" ;;
                limit) if [ "${names[$a]:-}" ]; then fate[${names[$a]}]=limit; else own+=("$a"); fi ;;
                other) other+=("$a at $b") ;;
            esac
        done < "$run/$direction.errors"
        for key in "${pending[@]}"; do [ "${fate[$key]:-}" ] || fresh+=("$key"); done
        if ((${#own[@]})) || ((${#other[@]})) || ((${#fresh[@]} == ${#pending[@]})); then
            local why
            if ((${#own[@]})); then why="the implementation's own proofs fail: $(printf '%s ' "${own[@]}" | sort -u | tr '\n' ' ')"
            elif ((${#other[@]})); then why="the restated crate doesn't build: ${other[0]}"
            else why="the build failed and named no function"; fi
            for key in "${fresh[@]}"; do fate[$key]="unknown"$'\t'"$why"; done
            break
        fi
        pending=("${fresh[@]}")
    done
    for key in "${!fate[@]}"; do
        printf '%s\t%s\n' "$key" "${fate[$key]}" >> "$run/$direction.results"
    done

    # Canaries: a restated function shown only because no call can meet the authority's `requires`, or because the
    # implementation's `ensures` can't hold, is vacuous.
    local shown=()
    for key in "${!fate[@]}"; do [ "${fate[$key]}" = shown ] && shown+=("$key"); done
    if ((${#shown[@]})); then
        lay_out --only "${shown[@]}" --canaries > /dev/null
        build "$direction" || true
        parse "$run/$direction.log" > "$run/$direction.canaries"
        for key in "${shown[@]}"; do
            local antt
            for antt in "${!names[@]}"; do [ "${names[$antt]}" = "$key" ] && break; done
            for which in requires returns; do
                local canary=${antt}__$which
                if ! grep -qF "goal"$'\t'"$canary"$'\t' "$run/$direction.canaries"; then
                    # Not refused, so either it was shown or the build stopped before it.
                    if grep -q '^other' "$run/$direction.canaries"; then
                        printf '%s\tvacuity-unchecked\t%s\n' "$key" "$(grep -m1 '^other' "$run/$direction.canaries" | cut -f2-)" >> "$run/$direction.results"
                    else
                        printf '%s\tvacuous\t%s\n' "$key" "$which" >> "$run/$direction.results"
                    fi
                fi
            done
        done
    fi

    # Whether the implementation's contract fixes each result: one function calls it twice and asks for equal results.
    # Shown means fixed, AnTT's values mean open, anything else says nothing.
    if [ "$direction" = forward ] && ((${#shown[@]})); then
        lay_out --only "${shown[@]}" --pins > /dev/null
        build "$direction" || true
        parse "$run/$direction.log" > "$run/$direction.pinned"
        local clean=1
        grep -q '^other' "$run/$direction.pinned" && clean=
        for key in "${shown[@]}"; do
            local antt
            for antt in "${!names[@]}"; do [ "${names[$antt]}" = "$key" ] && break; done
            # Only the goal `prove` answers the question; any other goal of the probe leaves it open.
            local values=$(awk -F'\t' -v name="${antt}__pins" '$1 == "witness" && $2 == name && $3 == "prove" { print ": at " $4; exit }' "$run/$direction.pinned")
            if grep -qF "${antt}__pins" "$run/$direction.pinned"; then
                if [ "$values" ] && ! awk -F'\t' -v name="${antt}__pins" '$1 == "goal" && $2 == name && $3 != "prove" { found = 1 } END { exit !found }' "$run/$direction.pinned"; then
                    printf '%s\topen\t%s\n' "$key" "$values" >> "$run/$direction.pins"
                fi
            elif [ "$clean" ] && grep -rqE "fn (restated_)?${key##*::}__pins" "$run/$direction/src"; then
                printf '%s\tfixed\t\n' "$key" >> "$run/$direction.pins"
            fi
        done
    fi
}

if printf '%s\n' "${outside[@]+"${outside[@]}"}" | grep -q 'leaves proofs out'; then
    # A build that skips proofs shows nothing, so nothing is asked.
    : > "$run/forward.results"
    cp -r "$run/new" "$run/scratch"
    "$generator" restate --authority "$run/old" $(files_of "$run/old") --implementation "$run/new" $(files_of "$run/new") \
        --into "$run/scratch" > "$run/forward.plan" 2> /dev/null || true
    one_way=1
else
log "follows: asking whether the old contracts follow from the new"
ask forward old new
if [ ! "$one_way" ]; then
    log "follows: asking whether the new contracts follow from the old"
    ask reverse new old
fi
fi

# ---- The report

# Each reads a file that may not exist, for a direction or a kind of line that nothing wrote.
status_of() { { cat "$run/$1.results" 2> /dev/null || true; } | awk -F'\t' -v key="$2" '$1 == key && $2 != "goal" && $2 != "note" && $2 != "vacuous" { print $2 "\t" $3; exit }'; }
goals_of() { { cat "$run/$1.goals" 2> /dev/null || true; } | awk -F'\t' -v key="$2" '$1 == key { print $3 }' | sort -u | tr '\n' ' '; }
witness_of() { { cat "$run/$1.witnesses" 2> /dev/null || true; } | awk -F'\t' -v key="$2" '$1 == key { print $2 ": " $3 }' | head -3; }
vacuous_of() { { cat "$run/$1.results" 2> /dev/null || true; } | awk -F'\t' -v key="$2" '$1 == key && $2 == "vacuous" { print $3 }' | tr '\n' ' '; }

keys=$({ awk -F'\t' '$1 == "restated" || $1 == "refused" || $1 == "removed" { print $2 }' "$run/forward.plan"; } || true)
global=$({ awk -F'\t' '$1 == "refused-all" { print $2 }' "$run/forward.plan" "$run/reverse.plan" 2> /dev/null | sort -u; } || true)
notes=$({ awk -F'\t' '$1 == "note" { print $2 }' "$run/forward.plan" | sort -u; } || true)
added=$({ awk -F'\t' '$1 == "added" { print $2 }' "$run/forward.plan"; } || true)

# What each goal asks, in words: the call's requires, the old ensures, ending, panics and effects.
kinds() {
    local goal words=()
    for goal in $1; do
        case $goal in
            *-requires*) words+=("old requires doesn't give new requires") ;;
            returns*) words+=("new ensures doesn't give old ensures") ;;
            *-ends) words+=("new may not end") ;;
            *-allowed | *-effects) words+=("new may panic or do more") ;;
            *) words+=("$goal") ;;
        esac
    done
    local IFS=';'
    echo "${words[*]}" | sed 's/;/; /g'
}

verdict() {
    # The words for one function, from what each direction showed.
    local f=$1 r=$2 fw=$3 rw=$4 fv=$5 fu=$6
    if [ "$fv" ]; then echo "VACUOUS: old's goals are shown only because ${fv% } can't hold"; return; fi
    if [ "$fu" ] && [ "$f" = shown ]; then echo "UNKNOWN: shown, but its vacuity wasn't checked: $fu"; return; fi
    if ((${#outside[@]})) && [ "$f" != refused ] && [ "$f" != removed ]; then echo "UNKNOWN: no result counts while what the proofs assume differs (see above)"; return; fi
    case $f in
        shown)
            case $r in
                shown) echo "each follows from the other" ;;
                not-shown) if [ "$rw" ]; then echo "new is stronger (refuted the other way)"; else echo "new is at least as strong"; fi ;;
                "") echo "old follows from new" ;;
                *) echo "old follows from new; the other way: $r" ;;
            esac ;;
        not-shown) if [ "$fw" ]; then echo "DOES NOT FOLLOW: AnTT found values that meet the new contract and break the old"; else echo "NOT SHOWN: old may not follow from new"; fi ;;
        limit) echo "NOT SHOWN: the proof met AnTT's limit" ;;
        unknown) echo "UNKNOWN" ;;
        refused) echo "REFUSED" ;;
        removed) echo "REMOVED in new" ;;
        *) echo "UNKNOWN ($f)" ;;
    esac
}

failing=0
[ -z "$global" ] || failing=1
((${#outside[@]} == 0)) || failing=1
json_items=()
text=""
for key in $keys; do
    IFS=$'\t' read -r f fd <<< "$(status_of forward "$key")" || true
    r= rd=
    [ "$one_way" ] || IFS=$'\t' read -r r rd <<< "$(status_of reverse "$key")" || true
    fw=$(witness_of forward "$key") rw=$([ "$one_way" ] || witness_of reverse "$key")
    fv=$(vacuous_of forward "$key")
    fu=$({ cat "$run/forward.results" 2> /dev/null || true; } | awk -F'\t' -v key="$key" '$1 == key && $2 == "vacuity-unchecked" { print $3; exit }')
    words=$(verdict "$f" "$r" "$fw" "$rw" "$fv" "$fu")
    [ "$f" = shown ] && [ -z "$fv" ] && [ -z "$fu" ] || failing=1
    pins=$({ cat "$run/forward.pins" 2> /dev/null || true; } | awk -F'\t' -v key="$key" '$1 == key { print $2 "\t" $3; exit }')
    text+="  $key: $words"$'\n'
    [ -z "$fd" ] || [ "$f" = shown ] || text+="      old from new: $fd"$'\n'
    [ "$f" = shown ] && ((${#outside[@]} == 0)) && [ -z "$fv" ] || pins=
    case ${pins%%$'\t'*} in
        fixed) text+="      the new contract fixes the result: two calls with the same arguments return the same"$'\n' ;;
        open) text+="      the new contract leaves the result open: two calls may return different results${pins#*$'\t'}"$'\n' ;;
    esac
    fg=$(goals_of forward "$key"); [ -z "$fg" ] || text+="      goals not shown (old from new): $fg($(kinds "$fg"))"$'\n'
    [ -z "$fw" ] || text+="$(sed 's/^/      values (old from new) at /' <<< "$fw")"$'\n'
    if [ ! "$one_way" ] && [ "$r" != shown ] && [ -n "$r" ] && [ "$f" = shown ]; then
        rg=$(goals_of reverse "$key"); [ -z "$rg" ] || text+="      goals not shown (new from old): $rg"$'\n'
        [ -z "$rw" ] || text+="$(sed 's/^/      values (new from old) at /' <<< "$rw")"$'\n'
    fi
    esc() { sed 's/\\/\\\\/g; s/"/\\"/g' <<< "$1" | tr '\n' ' ' | sed 's/ *$//'; }
    json_items+=("{\"function\": \"$(esc "$key")\", \"summary\": \"$(esc "$words")\", \"old_from_new\": \"$(esc "$f")\", \"old_from_new_detail\": \"$(esc "$fd")\", \"new_from_old\": \"$(esc "$r")\", \"goals_not_shown\": \"$(esc "$fg")\", \"values\": \"$(esc "$fw")\", \"vacuous\": \"$(esc "$fv")\"}")
done

if [ "$json" ]; then
    printf '{"old": "%s", "new": "%s", "follows": %s, "functions": [' "$1" "$2" "$([ $failing = 0 ] && echo true || echo false)"
    (IFS=,; printf '%s' "${json_items[*]:-}")
    printf '], "refused_all": ['
    first=1; while IFS= read -r line; do [ -z "$line" ] && continue; [ $first = 1 ] || printf ', '; first=0; printf '"%s"' "$(sed 's/"/\\"/g' <<< "$line")"; done <<< "$global"
    printf '], "outside": ['
    first=1; for line in "${outside[@]+"${outside[@]}"}"; do [ $first = 1 ] || printf ', '; first=0; printf '"%s"' "$(sed 's/"/\\"/g' <<< "$line")"; done
    printf '], "added": ['
    first=1; for line in $added; do [ $first = 1 ] || printf ', '; first=0; printf '"%s"' "$line"; done
    printf ']}\n'
else
    echo "follows: $1 -> $2"
    if [ "$global" ]; then echo; echo "Refused for every function:"; sed 's/^/  /' <<< "$global"; fi
    if ((${#outside[@]})); then echo; echo "Differs outside the crate, so no result counts:"; printf '  %s\n' "${outside[@]}"; fi
    if [ "$notes" ] || ((${#accounted[@]})); then
        echo; echo "Accounted for:"
        [ -z "$notes" ] || sed 's/^/  /' <<< "$notes"
        ((${#accounted[@]} == 0)) || printf '  %s\n' "${accounted[@]}"
    fi
    echo
    echo "Public functions of the old crate:"
    printf '%s' "$text"
    if [ "$added" ]; then echo; echo "New public functions, with no old contract:"; sed 's/^/  /' <<< "$added"; fi
    echo
    if [ $failing = 0 ]; then
        echo "Every old contract follows from the new one, as far as the restated clauses say."
    else
        echo "Some old contracts weren't shown to follow; see above."
    fi
fi
exit $failing
