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
    cat "$1.files"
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

# rule SIDE: the crate's rule as Bazel reads it, one attribute to a line, with its own package's labels as `:x`.
rule() {
    bazel query --output=build "//$run/$1:$name" 2> /dev/null | awk '/^  [a-z_]+ = /' | sed "s#//$run/$1:#:#g"
}
# files SIDE: its sources, specs and proofs, as paths below its folder.
files() {
    rule "$1" | awk '/^  (srcs|specs|proofs) = /' | grep -o '":[^"]*"' | tr -d '":' | sort
}
outside=() accounted=()
for side in old new; do
    rule "$side" > "$run/$side.rule"
    [ -s "$run/$side.rule" ] || { echo "error: Bazel can't read the $side crate's rule" >&2; exit 2; }
    grep -q '^  root = ":src/lib.rt",$' "$run/$side.rule" || outside+=("the $side crate's root isn't src/lib.rt")
    # Only the rules that rattle_library writes may stand beside it, since any other could change what is built.
    others=$(bazel query "//$run/$side:*" --output=label_kind 2> /dev/null | grep -vE '^(source file|_[a-z_]+ rule|filegroup rule) ' || true)
    [ -z "$others" ] || outside+=("the $side package has other rules: $(tr '\n' ' ' <<< "$others")")
done
# Everything that the crate's rule says, but what the sources, the dependencies and the generated targets are.
assumed() { grep -vE '^  (name|visibility|generator_[a-z_]+|srcs|specs|proofs|deps|with_tests) = ' "$run/$1.rule"; }
if ! diff -q <(assumed old) <(assumed new) > /dev/null; then
    outside+=("what the crates' rules let proofs assume differs: $({ diff <(assumed old) <(assumed new) || true; } | grep '^[<>]' | tr -s ' ' | tr '\n' ' ')")
fi
for side in old new; do
    if grep -qE '^  (proved = False|unproved = |cc_deps|rust_deps|axioms = )' "$run/$side.rule"; then
        outside+=("the $side crate leaves proofs out, assumes foreign code or lists axioms: $(grep -E '^  (proved|unproved|cc_deps|rust_deps|axioms) = ' "$run/$side.rule" | tr -s ' ' | tr '\n' ' ')")
    fi
done
# A dependency's specs are read by name, so one name has to be one crate on both sides.
deps() { grep '^  deps = ' "$run/$1.rule" | grep -o '"[^"]*"' | tr -d '"' | sed 's#^:#//'"${package_of[$1]}"':#' | sort; }
declare -A dep_of=()
for side in old new; do
    for label in $(deps $side); do
        crate=${label##*:}
        if [ "${dep_of[$crate]:-}" ] && [ "${dep_of[$crate]}" != "$label" ]; then
            outside+=("the crates depend on two crates named $crate: ${dep_of[$crate]} and $label")
        fi
        dep_of[$crate]=$label
    done
done
diff -q <(deps old) <(deps new) > /dev/null || accounted+=("the crates depend on different crates; a clause that cites one the implementation lacks doesn't build")
# Code below either crate that isn't proved, or that assumes axioms or foreign code. The library's own unproved
# modules are part of every program's trusted base, so those are only listed.
for side in old new; do
    query="deps(//$run/$side:$name) except //$run/$side:*"
    flagged=$(bazel query "attr('unproved', '\[.+\]', $query) + attr('axioms', '\[.+\]', $query) + attr('cc_deps', '.+', $query) + attr('proved', 0, $query)" 2> /dev/null | grep -vE '^//library/|\.tests$' || true)
    [ -z "$flagged" ] || outside+=("the $side crate depends on code that isn't proved or assumes more: $(tr '\n' ' ' <<< "$flagged")")
done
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

files old > "$run/old.files"
files new > "$run/new.files"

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
    bazel build --keep_going "//$run/$1:$name" > "$run/$1.all.log" 2>&1
    local status=$?
    # Only what the crate's own proof steps print counts: from Bazel's line about a step of this crate to its next line.
    awk -v crate="//$run/$1:$name" '
        /^(ERROR|INFO|WARNING|Target|DEBUG): / { inside = (index($0, crate " failed") > 0); next }
        inside
    ' "$run/$1.all.log" > "$run/$1.log"
    return $status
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
        if build "$implementation"; then
            echo ok > "$alone"
        else
            { parse "$run/$implementation.log" || true; } | awk -F'\t' '$1 == "goal" || $1 == "limit" { print "its proofs fail at " $2; exit } $1 == "other" { print $2 " at " $3; exit }' > "$alone" || true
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

    # Probes, each answered only by a build that passes: `requires` and `returns` (shown: the function's goals were
    # shown vacuously) for the shown functions, and `pins` (shown: two calls return the same) for the old-from-new
    # direction. A probe whose `prove` goal fails with values says the opposite; any other failure says nothing.
    local shown=() key
    for key in "${!fate[@]}"; do [ "${fate[$key]}" = shown ] && shown+=("$key"); done
    probe() {
        local kind=$1 left=("${@:2}") antt failing
        local -A probe_of=()
        for antt in "${!names[@]}"; do probe_of[${names[$antt]}]=${antt}__$kind; done
        while ((${#left[@]})); do
            # Only the functions that got a probe: a probe with nothing in it would pass.
            local written=() line
            while IFS=$'\t' read -r line key; do [ "$line" = written ] && written+=("$key"); done \
                < <(lay_out --only "${left[@]}" --probe "$kind")
            left=("${written[@]+"${written[@]}"}")
            ((${#left[@]})) || return 0
            lay_out --only "${left[@]}" --probe "$kind" > /dev/null
            if build "$direction"; then
                for key in "${left[@]}"; do printf '%s\tproved\t\n' "$key"; done
                return 0
            fi
            parse "$run/$direction.log" > "$run/$direction.$kind.errors"
            failing=()
            for key in "${left[@]}"; do
                if grep -qF $'\t'"${probe_of[$key]}"$'\t' "$run/$direction.$kind.errors"; then
                    failing+=("$key")
                    local values=$(awk -F'\t' -v name="${probe_of[$key]}" '$1 == "witness" && $2 == name && $3 == "prove" { print ": at " $4; exit }' "$run/$direction.$kind.errors")
                    local others=$(awk -F'\t' -v name="${probe_of[$key]}" '$1 == "goal" && $2 == name && $3 != "prove" { print; exit }' "$run/$direction.$kind.errors")
                    [ -z "$values" ] || [ "$others" ] || printf '%s\trefuted\t%s\n' "$key" "$values"
                fi
            done
            # A failure that names no probe ends the rounds: nothing more is known.
            if grep -q '^other' "$run/$direction.$kind.errors" || ((${#failing[@]} == 0)); then
                for key in "${left[@]}"; do
                    [[ " ${failing[*]} " == *" $key "* ]] || printf '%s\tunchecked\t%s\n' "$key" "$(grep -m1 '^other' "$run/$direction.$kind.errors" | cut -f2-)"
                done
                return 0
            fi
            local next=()
            for key in "${left[@]}"; do [[ " ${failing[*]} " == *" $key "* ]] || next+=("$key"); done
            left=("${next[@]+"${next[@]}"}")
        done
    }
    if ((${#shown[@]})); then
        local kind
        for kind in requires returns; do
            probe "$kind" "${shown[@]}" | while IFS=$'\t' read -r key verdict detail; do
                case $verdict in
                    proved) printf '%s\tvacuous\t%s\n' "$key" "$kind" ;;
                    unchecked) printf '%s\tvacuity-unchecked\t%s\n' "$key" "$detail" ;;
                esac
            done >> "$run/$direction.results"
        done
        if [ "$direction" = forward ]; then
            probe pins "${shown[@]}" | while IFS=$'\t' read -r key verdict detail; do
                case $verdict in
                    proved) printf '%s\tfixed\t\n' "$key" ;;
                    refuted) printf '%s\topen\t%s\n' "$key" "$detail" ;;
                esac
            done >> "$run/$direction.pins"
        fi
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
