#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

# follows.sh [--one-way] [--json] [--keep] [--behavior [--requirements REQS] [--inputs FILE] [--count N]] OLD NEW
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
# --behavior also runs both crates' functions on the inputs that OLD's `requires` is proved to admit (as adequacy.sh
# picks them, plus those in --inputs FILE), and lists where their results differ. Where the old contract follows from
# the new, both results meet the old contract: the difference is inside the freedom it leaves. A difference in a
# function that REQS's module `accepted` names is accepted; any other is for the developer to decide. REQS's
# requirements are asked again of the new crate's contracts.
#
# Exit status: 0 if OLD's contract follows from NEW's for every public function of OLD, nothing was refused or
# vacuous, NEW has no new public function, nothing that the contracts read from outside the crate differs, and, with
# --behavior, every difference is accepted and every requirement that OLD's contracts imply is implied by NEW's;
# 1 otherwise; 2 if it couldn't ask, or failed.

set -Eeuo pipefail
shopt -s inherit_errexit
trap 'echo "follows: failed at line $LINENO: $BASH_COMMAND" >&2; exit 2' ERR

usage() {
    echo "usage: tools/follows/follows.sh [--one-way] [--json] [--keep] [--behavior [--requirements REQS] [--inputs FILE] [--count N]] OLD NEW" >&2
    exit 2
}

one_way= json= keep= behavior= requirements= extra= count=40
while (($#)); do
    case $1 in
        --one-way) one_way=1 ;;
        --json) json=1 ;;
        --keep) keep=1 ;;
        --behavior) behavior=1 ;;
        --requirements) requirements=$2; shift ;;
        --inputs) extra=$(realpath "$2"); shift ;;
        --count) count=$2; shift ;;
        --*) usage ;;
        *) break ;;
    esac
    shift
done
(($# == 2)) || usage
[ -f MODULE.bazel ] && [ -d tools/follows ] || { echo "error: run this from Rattle's folder" >&2; exit 2; }

export LC_ALL=C
# One run at a time, in one place, so that Bazel's outputs for it are replaced by the next run's.
mkdir -p build/follows
# FOLLOWS_RUN names another folder below build/follows, for runs side by side.
run=build/follows/${FOLLOWS_RUN:-work}
[[ $run =~ ^build/follows/[A-Za-z0-9_.-]+$ ]] || { echo "error: FOLLOWS_RUN is a folder name" >&2; exit 2; }
exec 9> "$run.lock"
flock 9
rm -rf "$run"
mkdir -p "$run"
[ "$keep" ] || trap 'rm -rf "$run"' EXIT
log() { [ "$json" ] || echo "$@" >&2; }

source tools/follows/lib.sh

old_side=$(side "$1")
new_side=$(side "$2")
read -r old_revision old_package name <<< "$old_side"
read -r new_revision new_package new_name <<< "$new_side"
[ "$name" = "$new_name" ] || { echo "error: the crates are named $name and $new_name; they need one name" >&2; exit 2; }
materialize "$run/old" "$old_revision" "$old_package"
materialize "$run/new" "$new_revision" "$new_package"
declare -A package_of=([old]=$old_package [new]=$new_package)

bazel build //tools/follows > "$run/tool.log" 2>&1 || { cat "$run/tool.log" >&2; exit 2; }
generator=bazel-bin/tools/follows/follows

# ---- What the contracts read from outside the crate

outside=() accounted=()
for side in old new; do check_side "$side"; done
# Everything that the crate's rule says, but what the sources, the dependencies and the generated targets are.
assumed() { grep -vE '^  (name|generator_[a-z_]+|srcs|specs|proofs|deps|with_tests) = ' "$run/$1.rule"; }
if ! diff -q <(assumed old) <(assumed new) > /dev/null; then
    outside+=("what the crates' rules let proofs assume differs: $({ diff <(assumed old) <(assumed new) || true; } | grep '^[<>]' | tr -s ' ' | tr '\n' ' ')")
fi
# A dependency's specs are read by name, so one name has to be one crate on both sides.
deps() { grep '^  deps = ' "$run/$1.rule" | grep -o '"[^"]*"' | tr -d '"' | sed 's#^:#//'"${package_of[$1]}"':#' | sort; }
declare -A dep_of=()
for side in old new; do
    for label in $(deps $side); do
        # A crate is named for its target, up to the first `.`.
        crate=${label##*:}
        crate=${crate%%.*}
        if [ "${dep_of[$crate]:-}" ] && [ "${dep_of[$crate]}" != "$label" ]; then
            outside+=("the crates depend on two crates named $crate: ${dep_of[$crate]} and $label")
        fi
        dep_of[$crate]=$label
    done
done
diff -q <(deps old) <(deps new) > /dev/null || accounted+=("the crates depend on different crates; a clause that cites one the implementation lacks doesn't build")
if [ "$old_revision" != - ] || [ "$new_revision" != - ]; then
    # The crates below, the logic and the compiler are those of the working tree for both sides.
    query "$run/below" "kind('_library', deps(//$run/old:$name) + deps(//$run/new:$name)) except //$run/..." --output=package
    for package in $(grep -v '^@' "$run/below" || true) logic compiler bazel; do
        if [ "$old_revision" != - ] && [ "$new_revision" != - ]; then
            git diff --quiet "$old_revision" "$new_revision" -- "$package" || outside+=("$package differs between the two revisions")
        else
            revision=$([ "$old_revision" != - ] && echo "$old_revision" || echo "$new_revision")
            git diff --quiet "$revision" -- "$package" || outside+=("$package differs between $revision and the working tree")
            [ -z "$(git status --porcelain --untracked-files=all -- "$package")" ] || outside+=("$package has files that git doesn't track")
        fi
    done
fi

# ---- Asking

# same_for_dependents DIRECTION AUTHORITY IMPLEMENTATION: whether what dependents read of the implementation, with
# the authority's header in place of each restated function's own, is byte for byte what they read of the authority.
# Prints why not, if not. The compiler resolves every name and computes every value in those files, so a header that
# means something else in the implementation's crate, or anything else that differs, makes them differ.
same_for_dependents() {
    local direction=$1 authority=$2 implementation=$3 headers=$run/$1.headers
    rm -rf "$headers"
    cp -r "$run/$implementation" "$headers"
    relabel "$run/$implementation/BUILD.bazel" "${package_of[$implementation]}" > "$headers/BUILD.bazel"
    "$generator" restate --authority "$run/$authority" $(< "$run/$authority.files") \
        --implementation "$run/$implementation" $(< "$run/$implementation.files") --into "$headers" --headers > /dev/null
    mkdir -p "$run/seen"
    printf 'load("//tools/follows:interface.bzl", "seen_by_dependents")\n' > "$run/seen/BUILD.bazel"
    printf 'seen_by_dependents(name = "%s", crate = "//%s:%s")\n' "$authority" "$run/$authority" "$name" "$direction" "$headers" "$name" >> "$run/seen/BUILD.bazel"
    if ! bazel build --keep_going "//$run/seen:$authority" "//$run/seen:$direction" > "$run/$direction.seen.log" 2>&1; then
        echo "the old headers don't build in the new crate: $(grep -m1 '^error' "$run/$direction.seen.log" || echo "see $run/$direction.seen.log")"
        return
    fi
    local theirs ours differing=()
    theirs=$(bazel cquery "//$run/seen:$authority" --output=files 2> /dev/null)
    ours=$(bazel cquery "//$run/seen:$direction" --output=files 2> /dev/null)
    [ "$(wc -l <<< "$theirs")" = "$(wc -l <<< "$ours")" ] || { echo "Bazel lists different files for the two crates"; return; }
    while read -r a b; do
        cmp -s "$a" "$b" || differing+=("${a##*.}")
    done < <(paste -d ' ' <(echo "$theirs") <(echo "$ours"))
    ((${#differing[@]} == 0)) || echo "what dependents read of the crate differs beyond the restated functions' bodies, in its ${differing[*]}"
}

if printf '%s\n' "${outside[@]+"${outside[@]}"}" | grep -q 'leaves proofs out'; then
    # A build that skips proofs shows nothing, so nothing is asked.
    : > "$run/forward.results"
    cp -r "$run/new" "$run/scratch"
    "$generator" restate --authority "$run/old" $(< "$run/old.files") --implementation "$run/new" $(< "$run/new.files") \
        --into "$run/scratch" > "$run/forward.plan" 2> /dev/null || true
    one_way=1
else
log "follows: comparing what dependents read of the two crates"
differs=$(same_for_dependents forward old new)
[ -z "$differs" ] || outside+=("$differs")
log "follows: asking whether the old contracts follow from the new"
ask forward old new
if [ ! "$one_way" ]; then
    reverse_differs=$(same_for_dependents reverse new old)
    log "follows: asking whether the new contracts follow from the old"
    ask reverse new old
fi
fi

# ---- Behavior: both crates run on the inputs that the old requires admits

behavior_text="" behavior_json=() undecided=0
declare -A requirement_now=() requirement_then=()
# It runs even when what dependents read differs besides the functions (a deliberate spec change): the inputs come
# from the old crate and are called on each crate as it is, so only the functions the old crate's cases name are run.
if [ "$behavior" ] && [ "$(cat "$run/new.alone" 2> /dev/null)" = ok ]; then
    log "follows: running both crates on the inputs that the old requires admits"
    "$generator" describe --crate "$run/old" $(< "$run/old.files") > "$run/old.describe"
    supported=$(awk -F'\t' '$1 == "function" && $6 == "yes" { print $2 }' "$run/old.describe")
    accepted=""
    if [ "$requirements" ]; then
        read -r req_revision req_package req_name <<< "$(side "$requirements")"
        # The requirements, asked of each crate: each dependency on a crate of this name names that crate. A
        # requirement is implied only by a build that passes with it in (requirements_rounds).
        for side in old new; do
            materialize "$run/req.$side" "$req_revision" "$req_package"
            relabel "$run/req.$side/BUILD.bazel" "$req_package" | sed -E "s#\"//[^\":]*:$name\"#\"//$run/$side:$name\"#g; s#\"//([^\":]*/)?$name\"#\"//$run/$side:$name\"#g" > "$run/req.$side/BUILD.whole"
            mv "$run/req.$side/BUILD.whole" "$run/req.$side/BUILD.bazel"
            query "$run/req.$side.query" --output=build "//$run/req.$side:$req_name"
            awk '/^  (srcs|specs|proofs) = /' "$run/req.$side.query" | { grep -o '"//[^"]*"' || true; } | tr -d '"' | sed "s#^//$run/req.$side:##" | sort > "$run/req.$side.files"
        done
        "$generator" describe --crate "$run/req.new" $(< "$run/req.new.files") > "$run/req.describe"
        accepted=$(awk -F'\t' '$1 == "function" && $2 ~ /^accepted::/ { sub(/^accepted::/, "", $2); print $2 }' "$run/req.describe")
        while IFS=$'\t' read -r key status; do requirement_then[$key]=$status; done < <(requirements_rounds req.old "$req_name")
        while IFS=$'\t' read -r key status; do requirement_now[$key]=$status; done < <(requirements_rounds req.new "$req_name")
    fi
    if [ "$supported" ]; then
        "$generator" inputs --crate "$run/old" $(< "$run/old.files") --count "$count" --only $supported > "$run/inputs"
        if [ "$extra" ]; then sed 's/^/input\t/' "$extra" >> "$run/inputs"; fi
        awk -F'\t' -v crate="$name" 'BEGIN { OFS = "\t" } $1 == "input" {
            callee = $2; sub(/^.*::/, "", callee)
            line = "c" (++n) OFS $2 OFS crate OFS callee
            for (i = 3; i <= NF; i++) line = line OFS $i
            print line
        }' "$run/inputs" > "$run/cases.table"
        cp "$run/cases.table" "$run/cases.all"
        program_package "$run/old.program" "//$run/old:$name"
        program_package "$run/new.program" "//$run/new:$name"
        # Admitted by the old requires; then the same inputs, called on the new crate.
        if prune "$run/cases.table" "//$run/old.program:cases" "bazel-bin/$run/old.program/cases.theorem" \
                "$generator" cases --crate "$run/old" $(< "$run/old.files") --table "$run/cases.table" --into "$run/old.program/src/main.rt" &&
            cp "$run/cases.table" "$run/cases.new" &&
            prune "$run/cases.new" "//$run/new.program:cases" "bazel-bin/$run/new.program/cases.theorem" \
                "$generator" cases --crate "$run/old" $(< "$run/old.files") --table "$run/cases.new" --into "$run/new.program/src/main.rt"; then
            run_program "$run/old.program" "$run/old.out" "$run/cases.table"
            run_program "$run/new.program" "$run/new.out" "$run/cases.new"
            # A case that panics or never returns counts as that result.
            cat "$run/old.out.failed" >> "$run/old.out"
            cat "$run/new.out.failed" >> "$run/new.out"
        else
            behavior_text+="  no input was run: $({ cat "$run/cases.table.why" "$run/cases.new.why" 2> /dev/null || true; } | head -1)"$'\n'
            undecided=1
        fi
    fi
fi

# ---- The report

# Each reads a file that may not exist, for a direction or a kind of line that nothing wrote.
status_of() { { cat "$run/$1.results" 2> /dev/null || true; } | awk -F'\t' -v key="$2" '$1 == key && $2 !~ /^(goal|note|vacuous|vacuity-unchecked)$/ { print $2 "\t" $3; exit }'; }
goals_of() { { cat "$run/$1.goals" 2> /dev/null || true; } | awk -F'\t' -v key="$2" '$1 == key { print $3 }' | sort -u | tr '\n' ' '; }
witness_of() { { cat "$run/$1.witnesses" 2> /dev/null || true; } | awk -F'\t' -v key="$2" '$1 == key { print $2 ": " $3 }' | head -3; }
vacuous_of() { { cat "$run/$1.results" 2> /dev/null || true; } | awk -F'\t' -v key="$2" '$1 == key && $2 == "vacuous" { print $3 }' | tr '\n' ' '; }

keys=$({ awk -F'\t' '$1 == "restated" || $1 == "refused" || $1 == "removed" { print $2 }' "$run/forward.plan"; } || true)
# The reverse direction's generator calls the new crate the authority, so only what it alone refuses is added.
global=$({ awk -F'\t' '$1 == "refused-all" { print $2 }' "$run/forward.plan" | sort -u; } || true)
reverse_global=$({ awk -F'\t' '$1 == "refused-all" { print $2 }' "$run/reverse.plan" 2> /dev/null | sort -u; } || true)
[ -n "$global" ] || [ -z "$reverse_global" ] || global=$(sed 's/^/asked the other way, with the old and new crates exchanged: /' <<< "$reverse_global")
notes=$({ awk -F'\t' '$1 == "note" { print $2 }' "$run/forward.plan" | sort -u; } || true)
added=$({ awk -F'\t' '$1 == "added" { print $2 }' "$run/forward.plan"; } || true)

# What each goal asks, in words: the call's requires, the old ensures, ending, panics and effects.
kinds() {
    local goal words=()
    for goal in $1; do
        case $goal in
            returns*) words+=("new ensures doesn't give old ensures") ;;
            *-requires*) words+=("old requires doesn't give new requires") ;;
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
    if [ "$fu" ] && [ "$f" = shown ]; then echo "UNKNOWN: shown, but $fu"; return; fi
    if ((${#outside[@]})) && [ "$f" = shown ]; then echo "UNKNOWN: the old contract was proved over the new code, but something besides the functions differs (see above)"; return; fi
    if ((${#outside[@]})) && [ "$f" != refused ] && [ "$f" != removed ]; then echo "UNKNOWN: no result counts while something besides the functions differs (see above)"; return; fi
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
# A new public function may hide an old one that a glob brought, and has no old contract to hold it to.
[ -z "$added" ] || failing=1
((${#outside[@]} == 0)) || failing=1
esc() { sed 's/\\/\\\\/g; s/"/\\"/g' <<< "$1" | tr '\n\t' '  ' | sed 's/ *$//'; }
json_items=()
text=""
for key in $keys; do
    IFS=$'\t' read -r f fd <<< "$(status_of forward "$key")" || true
    r= rd=
    [ "$one_way" ] || IFS=$'\t' read -r r rd <<< "$(status_of reverse "$key")" || true
    # The other way counts only if the new headers mean in the old crate what they mean in the new.
    [ -z "${reverse_differs:-}" ] || [ -z "$r" ] || r=unknown
    fw=$(witness_of forward "$key") rw=$([ "$one_way" ] || witness_of reverse "$key")
    fv=$(vacuous_of forward "$key")
    fu=$({ cat "$run/forward.results" 2> /dev/null || true; } | awk -F'\t' -v key="$key" '
        $1 == key && $2 == "vacuity-unchecked" { print "its vacuity was not checked: " $3; exit }
')
    words=$(verdict "$f" "$r" "$fw" "$rw" "$fv" "$fu")
    [ "$f" = shown ] && [ -z "$fv" ] && [ -z "$fu" ] || failing=1
    pins=$({ cat "$run/forward.pins" 2> /dev/null || true; } | awk -F'\t' -v key="$key" '$1 == key { print $2 "\t" $3; exit }')
    text+="  $key: $words"$'\n'
    [ -z "$fd" ] || [ "$f" = shown ] || text+="      old from new: $fd"$'\n'
    [ "$f" = shown ] && ((${#outside[@]} == 0)) && [ -z "$fv" ] || pins=
    case ${pins%%$'\t'*} in
        fixed) text+="      the new contract fixes the result: two calls with the same arguments return results that contracts can't tell apart"$'\n' ;;
        open) text+="      the new contract leaves the result open: two calls may return different results${pins#*$'\t'} (values of the clauses, which may break a type's invariant)"$'\n' ;;
    esac
    fg=$(goals_of forward "$key"); [ -z "$fg" ] || text+="      goals not shown (old from new): $fg($(kinds "$fg"))"$'\n'
    [ -z "$fw" ] || text+="$(sed 's/^/      values (old from new) at /' <<< "$fw")"$'\n'
    if [ ! "$one_way" ] && [ "$r" != shown ] && [ -n "$r" ] && [ "$f" = shown ]; then
        rg=$(goals_of reverse "$key"); [ -z "$rg" ] || text+="      goals not shown (new from old): $rg"$'\n'
        [ -z "$rw" ] || text+="$(sed 's/^/      values (new from old) at /' <<< "$rw")"$'\n'
    fi
    json_items+=("{\"function\": \"$(esc "$key")\", \"summary\": \"$(esc "$words")\", \"old_from_new\": \"$(esc "$f")\", \"old_from_new_detail\": \"$(esc "$fd")\", \"new_from_old\": \"$(esc "$r")\", \"new_from_old_detail\": \"$(esc "$rd")\", \"goals_not_shown\": \"$(esc "$fg")\", \"values\": \"$(esc "$fw")\", \"vacuous\": \"$(esc "$fv")\", \"result\": \"$(esc "${pins%%$'\t'*}")\", \"result_values\": \"$(esc "${pins#*$'\t'}")\"}")
done

if [ "$behavior" ] && [ -f "$run/old.out" ]; then
    strip() { sed -E 's/^\((.*),\)$/\1/' <<< "$1"; }
    for key in $keys; do
        ran=$(awk -F'\t' -v key="$key" '$2 == key' "$run/cases.table" | wc -l)
        tried=$(awk -F'\t' -v key="$key" '$2 == key' "$run/cases.all" | wc -l)
        ((tried)) || continue
        differing=$(awk -F'\t' -v key="$key" 'BEGIN { OFS = "\t" }
            FILENAME == ARGV[1] { old[$1] = $2; next }
            FILENAME == ARGV[2] { new[$1] = $2; next }
            $2 == key && ($1 in old) && ($1 in new) && old[$1] != new[$1] {
                args = ""; for (i = 5; i <= NF; i++) args = args (i > 5 ? ", " : "") $i
                print args, old[$1], new[$1]
            }' "$run/old.out" "$run/new.out" "$run/cases.table")
        IFS=$'\t' read -r f _ <<< "$(status_of forward "$key")" || true
        kept=; [ "$f" = shown ] && ((${#outside[@]} == 0)) && kept=1
        # `accepted` covers the freedom of a contract: a difference counts as accepted only where the new function was
        # shown to keep the old contract.
        if [ "$kept" ] && grep -qxF -- "$key" <<< "$accepted"; then decision=accepted; else decision=undecided; fi
        if ((ran == 0)); then
            behavior_text+="  $key: NOT RUN: none of the $tried inputs tried was proved to meet the old requires (--inputs FILE adds some)"$'\n'
            continue
        fi
        if [ -z "$differing" ]; then
            behavior_text+="  $key: the same on all $ran inputs run (of $tried tried)"$'\n'
            continue
        fi
        count_differing=$(wc -l <<< "$differing")
        if [ "$kept" ]; then within="both results meet the old contract"; else within="the new function wasn't shown to keep the old contract"; fi
        if [ "$decision" = accepted ]; then
            behavior_text+="  $key: $count_differing of $ran inputs give different results; $within; ACCEPTED (requirements' module \`accepted\`)"$'\n'
        else
            undecided=1
            behavior_text+="  $key: $count_differing of $ran inputs give different results; $within; FOR THE DEVELOPER TO DECIDE whether the old behavior is required"$'\n'
        fi
        while IFS=$'\t' read -r at old_result new_result; do
            behavior_text+="      at ($(compact <<< "$at")): old gives $(strip "$old_result" | compact), new gives $(strip "$new_result" | compact)"$'\n'
            behavior_json+=("{\"function\": \"$(esc "$key")\", \"input\": \"$(esc "$at")\", \"old\": \"$(esc "$(strip "$old_result")")\", \"new\": \"$(esc "$(strip "$new_result")")\", \"decision\": \"$decision\"}")
        done < <(head -5 <<< "$differing")
        ((count_differing <= 5)) || behavior_text+="      and $((count_differing - 5)) more (--json lists the first five)"$'\n'
    done
fi
for key in $(printf '%s\n' "${!requirement_now[@]}" | sort); do
    case ${requirement_then[$key]}/${requirement_now[$key]} in
        implied/implied) behavior_text+="  requirement $key: implied by both crates' contracts (proved)"$'\n' ;;
        */implied) behavior_text+="  requirement $key: implied by the new crate's contracts (proved), not shown of the old"$'\n' ;;
        implied/*) undecided=1; behavior_text+="  requirement $key: LOST: implied by the old crate's contracts, not shown of the new (${requirement_now[$key]})"$'\n' ;;
        *) behavior_text+="  requirement $key: shown of neither crate's contracts (${requirement_then[$key]}, ${requirement_now[$key]})"$'\n' ;;
    esac
done
[ ! "$behavior" ] || ((undecided == 0)) || failing=1

if [ "$json" ]; then
    printf '{"old": "%s", "new": "%s", "follows": %s, "functions": [' "$1" "$2" "$([ $failing = 0 ] && echo true || echo false)"
    (IFS=,; printf '%s' "${json_items[*]:-}")
    printf '], "refused_all": ['
    first=1; while IFS= read -r line; do [ -z "$line" ] && continue; [ $first = 1 ] || printf ', '; first=0; printf '"%s"' "$(esc "$line")"; done <<< "$global"
    printf '], "outside": ['
    first=1; for line in "${outside[@]+"${outside[@]}"}"; do [ $first = 1 ] || printf ', '; first=0; printf '"%s"' "$(esc "$line")"; done
    printf '], "added": ['
    first=1; for line in $added; do [ $first = 1 ] || printf ', '; first=0; printf '"%s"' "$(esc "$line")"; done
    printf '], "notes": ['
    [ -z "${reverse_differs:-}" ] || notes=$(printf '%s\n%s' "$notes" "the other way wasn't asked: $reverse_differs" | sed '/^$/d')
    first=1; while IFS= read -r line; do [ -z "$line" ] && continue; [ $first = 1 ] || printf ', '; first=0; printf '"%s"' "$(esc "$line")"; done <<< "$notes"
    for line in "${accounted[@]+"${accounted[@]}"}"; do [ $first = 1 ] || printf ', '; first=0; printf '"%s"' "$(esc "$line")"; done
    printf '], "behavior": ['
    (IFS=,; printf '%s' "${behavior_json[*]:-}")
    printf '], "requirements": {'
    first=1; for key in "${!requirement_now[@]}"; do [ $first = 1 ] || printf ', '; first=0; printf '"%s": {"old": "%s", "new": "%s"}' "$(esc "$key")" "${requirement_then[$key]}" "${requirement_now[$key]}"; done
    printf '}}\n'
else
    echo "follows: $1 -> $2"
    if [ "$global" ]; then echo; echo "Refused for every function:"; sed 's/^/  /' <<< "$global"; fi
    if ((${#outside[@]})); then echo; echo "Differs besides the functions, so no result counts:"; printf '  %s\n' "${outside[@]}"; fi
    [ -z "${reverse_differs:-}" ] || notes=$(printf '%s\n%s' "$notes" "the other way wasn't asked: $reverse_differs" | sed '/^$/d')
    if [ "$notes" ] || ((${#accounted[@]})); then
        echo; echo "Accounted for:"
        [ -z "$notes" ] || sed 's/^/  /' <<< "$notes"
        ((${#accounted[@]} == 0)) || printf '  %s\n' "${accounted[@]}"
    fi
    echo
    echo "Public functions of the old crate:"
    printf '%s' "$text"
    if [ "$added" ]; then echo; echo "New public functions, with no old contract to hold them to:"; sed 's/^/  /' <<< "$added"; fi
    if [ "$behavior" ]; then echo; echo "Behavior, on inputs that the old requires was proved to admit, run on both:"; printf '%s' "${behavior_text:-  nothing was run}"; fi
    echo
    if [ $failing = 0 ]; then
        echo "Every old contract follows from the new one, as far as the restated clauses say."
    elif [ "$behavior" ] && ((undecided)); then
        echo "Some old contracts weren't shown to follow, or some behavior is for the developer to decide; see above."
    else
        echo "Some old contracts weren't shown to follow; see above."
    fi
fi
exit $failing
