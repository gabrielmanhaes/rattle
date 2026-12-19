#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

# adequacy.sh [--json] [--json-out FILE] [--keep] [--count N] [--inputs FILE] [--requirements REQS] CRATE
#
# Asks what each public function's contract leaves to an implementation: what a different verified implementation
# could do that this one doesn't. CRATE and REQS are //PACKAGE[:NAME] or REV://PACKAGE[:NAME], as for follows.sh.
#
# For each function it asks, with builds that the compiler proves:
# - whether any caller can meet its `requires`, and whether an implementation can return under it (as follows.sh);
# - whether its contract fixes the result: two calls with the same arguments return the same;
# - at which inputs the contract allows another result than this implementation's. For each input it tries, a case
#   that calls the function has to prove the `requires` first, and only proved cases run. At each, it writes other
#   implementations with the function's header that return something else at that input, and does what the function
#   does elsewhere. Each that proves is a verified implementation that differs from this one there; the report shows
#   the input and both results, as they ran. It writes ones that panic or never end too, where the mark allows them.
# - for each requirement in REQS, a crate of callers whose contracts state what the developer requires, whether the
#   contract implies it, and, where it doesn't show it, whether one of those other implementations breaks it at its
#   input. A requirement in REQS's module `accepted` instead says that any result the contract allows is accepted.
#
# --json-out FILE also writes the JSON report there, beside the text one.
# --inputs FILE adds inputs, one per line: KEY, a tab, and the arguments, separated by tabs, as Rattle expressions.
# --count N tries the N simplest inputs of each function (default 40).
#
# Exit status: 0 if it asked, whatever it found; 1 if something kept it from asking; 2 if it failed.

set -Eeuo pipefail
shopt -s inherit_errexit
trap 'echo "adequacy: failed at line $LINENO: $BASH_COMMAND" >&2; exit 2' ERR

usage() {
    echo "usage: tools/follows/adequacy.sh [--json] [--json-out FILE] [--keep] [--count N] [--inputs FILE] [--requirements REQS] CRATE" >&2
    exit 2
}

json= keep= count=40 extra= requirements= json_out=
while (($#)); do
    case $1 in
        --json) json=1 ;;
        --json-out) json_out=$(realpath -m "$2"); shift ;;
        --keep) keep=1 ;;
        --count) count=$2; shift ;;
        --inputs) extra=$(realpath "$2"); shift ;;
        --requirements) requirements=$2; shift ;;
        --*) usage ;;
        *) break ;;
    esac
    shift
done
(($# == 1)) || usage
[ -f MODULE.bazel ] && [ -d tools/follows ] || { echo "error: run this from Rattle's folder" >&2; exit 2; }

export LC_ALL=C
mkdir -p build/follows
# FOLLOWS_RUN names another folder below build/follows, for runs side by side.
run=build/follows/${FOLLOWS_RUN:-adequacy}
[[ $run =~ ^build/follows/[A-Za-z0-9_.-]+$ ]] || { echo "error: FOLLOWS_RUN is a folder name" >&2; exit 2; }
exec 9> "$run.lock"
flock 9
rm -rf "$run"
mkdir -p "$run"
[ "$keep" ] || trap 'rm -rf "$run"' EXIT
log() { [ "$json" ] || echo "$@" >&2; }
started=$SECONDS

source tools/follows/lib.sh

read -r revision package name <<< "$(side "$1")"
materialize "$run/subject" "$revision" "$package"
declare -A package_of=([subject]=$package)
bazel build //tools/follows > "$run/tool.log" 2>&1 || { cat "$run/tool.log" >&2; exit 2; }
generator=bazel-bin/tools/follows/follows

outside=() accounted=()
check_side subject
if [ "$revision" != - ]; then
    query "$run/below" "kind('_library', deps(//$run/subject:$name)) except //$run/..." --output=package
    for below in $(grep -v '^@' "$run/below" || true) logic compiler bazel; do
        git diff --quiet "$revision" -- "$below" || outside+=("$below differs between $revision and the working tree")
    done
fi
files=$(< "$run/subject.files")
# The crate's own folder, but with its labels whole, so that a package elsewhere can depend on it.
relabel "$run/subject/BUILD.bazel" "$package" > "$run/subject/BUILD.bazel.whole"
mv "$run/subject/BUILD.bazel.whole" "$run/subject/BUILD.bazel"
"$generator" describe --crate "$run/subject" $files > "$run/describe"

# ---- The contract alone: vacuity and whether it fixes the result

if ((${#outside[@]} == 0)); then
    log "adequacy: asking whether each contract can be met, and whether it fixes the result"
    ask forward subject subject
fi
result_of() { awk -F'\t' -v key="$1" -v kind="$2" '$1 == key && $2 == kind { print $3; exit }' "$run/forward.results" 2> /dev/null || true; }

# ---- Running it, and trying other implementations

supported=$(awk -F'\t' '$1 == "function" && $6 == "yes" { print $2 }' "$run/describe")
: > "$run/runs"
if ((${#outside[@]} == 0)) && [ "$supported" ] && [ "$(< "$run/subject.alone")" = ok ]; then
    log "adequacy: running each function on the inputs that its requires admits"
    "$generator" inputs --crate "$run/subject" $files --count "$count" --only $supported > "$run/inputs"
    if [ "$extra" ]; then sed 's/^/input\t/' "$extra" >> "$run/inputs"; fi
    awk -F'\t' -v crate="$name" 'BEGIN { OFS = "\t" } $1 == "input" {
        key = $2; callee = key; sub(/^.*::/, "", callee)
        line = "c" (++n) OFS key OFS crate OFS callee
        for (i = 3; i <= NF; i++) line = line OFS $i
        print line
    }' "$run/inputs" > "$run/cases.table"
    cp "$run/cases.table" "$run/cases.all"
    program_package "$run/cases" "//$run/subject:$name"
    if prune "$run/cases.table" "//$run/cases:cases" "bazel-bin/$run/cases/cases.theorem" \
        "$generator" cases --crate "$run/subject" $files --table "$run/cases.table" --into "$run/cases/src/main.rt"; then
        run_program "$run/cases" "$run/cases.out" "$run/cases.table"
        # Each run as `ID KEY PRINTED ARGS..`.
        awk -F'\t' 'BEGIN { OFS = "\t" } NR == FNR { printed[$1] = $2; next } ($1 in printed) {
            line = $1 OFS $2 OFS printed[$1]
            for (i = 5; i <= NF; i++) line = line OFS $i
            print line
        }' "$run/cases.out" "$run/cases.table" > "$run/runs"
    else
        accounted+=("no input was run: $(< "$run/cases.table.why")")
        mv "$run/cases.table" "$run/cases.unknown"
        : > "$run/cases.table"
    fi
fi

: > "$run/others.table"
if [ -s "$run/runs" ]; then
    log "adequacy: writing other implementations of each contract"
    "$generator" candidates --crate "$run/subject" $files --table "$run/runs" > "$run/candidates"
    # At most 60 for each function, from inputs spread over those that ran.
    awk -F'\t' '{ n[$2]++; row[$2, n[$2]] = $0 } END {
        for (key in n) { step = n[key] / 60; if (step < 1) step = 1; for (i = 1; i <= n[key]; i += step) print row[key, int(i)] }
    }' "$run/candidates" | sort -t$'\t' -k1,1V | sed 's/^c/o/' > "$run/others.table"
    rm -rf "$run/others"
    cp -r "$run/subject" "$run/others"
    if prune "$run/others.table" "//$run/others:$name" "bazel-bin/$run/others/$name.theorem" \
        "$generator" others --crate "$run/subject" $files --table "$run/others.table" --into "$run/others"; then
        # Run each that returns a value at its input; one that panics or never ends is shown by its proof.
        awk -F'\t' -v crate="$name" 'BEGIN { OFS = "\t" } $3 == "value" {
            callee = $2; sub(/^.*::/, "", callee)
            line = $1 OFS $2 OFS crate OFS callee "__other_" $1
            for (i = 5; i <= NF; i++) line = line OFS $i
            print line
        }' "$run/others.table" > "$run/others.cases"
        program_package "$run/others.program" "//$run/others:$name"
        if [ -s "$run/others.cases" ] && prune "$run/others.cases" "//$run/others.program:cases" "bazel-bin/$run/others.program/cases.theorem" \
            "$generator" cases --crate "$run/subject" $files --table "$run/others.cases" --into "$run/others.program/src/main.rt"; then
            run_program "$run/others.program" "$run/others.out" "$run/others.cases"
        fi
    else
        # Nothing in a table counts unless a build proved it: a failed build leaves every row unknown.
        accounted+=("no other implementation was tried: $(< "$run/others.table.why")")
        mv "$run/others.table" "$run/others.unknown"
        : > "$run/others.table"
    fi
fi

# ---- Requirements

declare -A requirement_status=()
if [ "$requirements" ] && ((${#outside[@]} == 0)); then
    log "adequacy: asking which requirements each contract implies"
    read -r req_revision req_package req_name <<< "$(side "$requirements")"
    materialize "$run/req" "$req_revision" "$req_package"
    # The requirements are asked of this crate: a dependency on any crate of its name now names this copy.
    relabel "$run/req/BUILD.bazel" "$req_package" | sed -E "s#\"//[^\":]*:$name\"#\"//$run/subject:$name\"#g; s#\"//([^\":]*/)?$name\"#\"//$run/subject:$name\"#g" > "$run/req/BUILD.bazel.whole"
    mv "$run/req/BUILD.bazel.whole" "$run/req/BUILD.bazel"
    query "$run/req.query" --output=build "//$run/req:$req_name"
    awk '/^  (srcs|specs|proofs) = /' "$run/req.query" | { grep -o '"//[^"]*"' || true; } | tr -d '"' | sed "s#^//$run/req:##" | sort > "$run/req.files"
    req_files=$(< "$run/req.files")
    "$generator" describe --crate "$run/req" $req_files > "$run/req.describe"
    # Each requirement is a public function. One in module `accepted` names a function whose freedom is accepted.
    awk -F'\t' '$1 == "function" && $2 ~ /^accepted::/ { sub(/^accepted::/, "", $2); print $2 }' "$run/req.describe" > "$run/accepted"
    awk -F'\t' '$1 == "function" && $2 !~ /^accepted::/ { print $2 "\t" $2 }' "$run/req.describe" > "$run/req.table"
    # Each requirement that a build proves, with it in, is implied by the contracts it calls.
    while IFS=$'\t' read -r key status; do requirement_status[$key]=$status; done < <(requirements_rounds req "$req_name")
    if printf '%s\n' "${requirement_status[@]}" | grep -q unknown; then
        accounted+=("some requirements are unknown: a build of the requirements failed at what isn't a requirement")
    fi
    # A requirement is about one function's result when its body only calls that function, with the same parameters
    # in order, and the signatures agree. Only then is its proof a proof from that function's contract: a body that
    # does more (drops the result, returns a constant) proves its own `ensures`.
    : > "$run/req.about"
    while IFS=$'\t' read -r key _; do
        signature=$(awk -F'\t' -v key="$key" '$1 == "function" && $2 == key { s = $7; sub(/^[^(]*/, "", s); print s }' "$run/req.describe")
        calls=$(awk -F'\t' -v key="$key" '$1 == "function" && $2 == key { print $8 }' "$run/req.describe")
        about=$(awk -F'\t' -v s="$signature" -v calls="$calls" '$1 == "function" && $6 == "yes" { t = $7; sub(/^[^(]*/, "", t); n = $2; sub(/^.*::/, "", n); if (t == s && n == calls) print $2 }' "$run/describe")
        [ "$(wc -w <<< "$about")" = 1 ] && echo "$key"$'\t'"$about" >> "$run/req.about"
    done < "$run/req.table"
    # Claims: for every requirement that proves, whether any input meets its `requires` (a proved `nocall` makes it
    # VACUOUS); for the ones that weren't shown, also whether the contracts rule them out, and their claims at each
    # input where another implementation ran, for this implementation's result and the other's.
    : > "$run/claims.table"
    never=0
    while IFS=$'\t' read -r key _; do
        case ${requirement_status[$key]} in implied | not-shown) ;; *) continue ;; esac
        never=$((never + 1))
        printf 'v%d\t%s\tnocall\n' "$never" "$key" >> "$run/claims.table"
        [ "${requirement_status[$key]}" = not-shown ] || continue
        printf 'n%d\t%s\tnever\n' "$never" "$key" >> "$run/claims.table"
        about=$(awk -F'\t' -v key="$key" '$1 == key { print $2; exit }' "$run/req.about")
        [ "$about" ] || continue
        # This implementation's result at each input where another ran, and that other's.
        awk -F'\t' -v key="$key" -v about="$about" 'BEGIN { OFS = "\t" }
            FILENAME == ARGV[1] { if ($2 == about) { r = $3; sub(/^\(/, "", r); sub(/,\)$/, "", r); ran[$1] = r }; next }
            FILENAME == ARGV[2] { other[$1] = $2; next }
            $2 == about && $3 == "value" && ($1 in other) {
                base = $1; sub(/_[0-9]+$/, "", base); sub(/^o/, "c", base)
                o = other[$1]; sub(/^\(/, "", o); sub(/,\)$/, "", o)
                args = ""; for (i = 5; i <= NF; i++) args = args OFS $i
                id = $1; sub(/^o/, "", id)
                print "b" id, key, "breaks", o args
                print "h" id, key, "holds", o args
                print "a" id, key, "admits", o args
                if (!(base in seen) && (base in ran)) { seen[base] = 1; print "k" id, key, "holds", ran[base] args }
            }' "$run/runs" "$run/others.out" "$run/others.table" >> "$run/claims.table" 2> /dev/null || true
    done < "$run/req.table"
    # Each round writes the claims crate afresh from the requirements: the generator edits only the files that hold
    # a row, so a file that held a dropped row last round would keep it.
    write_claims() {
        rm -rf "$run/claims"
        cp -r "$run/req" "$run/claims"
        "$generator" claims --crate "$run/req" $req_files --table "$run/claims.table" --into "$run/claims" "$@"
    }
    if [ -s "$run/claims.table" ]; then
        cp "$run/claims.table" "$run/claims.all"
        prune "$run/claims.table" "//$run/claims:$req_name" "bazel-bin/$run/claims/$req_name.theorem" \
            write_claims --drop $(for key in "${!requirement_status[@]}"; do [ "${requirement_status[$key]}" = implied ] || echo "$key"; done) || {
            accounted+=("no requirement's claims were asked: $(< "$run/claims.table.why")")
            mv "$run/claims.table" "$run/claims.unknown"
            : > "$run/claims.table"
        }
    fi
fi

# ---- The report

esc() { sed 's/\\/\\\\/g; s/"/\\"/g' <<< "$1" | tr '\n\t' '  ' | sed 's/ *$//'; }
# strip: a printed result without the tuple around it; a function with only `&mut` effects prints `((), [..])`.
strip() { sed -E 's/^\((.*),\)$/\1/; s/^\(\(\), (.*)\)$/\1/' <<< "$1"; }
# args_of ROW_ID TABLE FIRST_FIELD: the arguments of a row, joined with ", ".
args_of() { awk -F'\t' -v id="$1" -v from="$3" '$1 == id { s = ""; for (i = from; i <= NF; i++) s = s (i > from ? ", " : "") $i; print s; exit }' "$2" | compact; }

# claim_row KEY PREFIX: the first proved claim of that kind for the requirement.
claim_row() { awk -F'\t' -v k="$1" -v p="$2" '$2 == k && index($1, p) == 1 { print $1; exit }' "$run/claims.table" 2> /dev/null || true; }
# requirement_words KEY: what is known of the requirement, from its build and its claims.
requirement_words() {
    local key=$1 row other mine at admitted
    [ "${requirement_status[$key]}" = unknown ] && { echo "UNKNOWN: the requirements crate didn't build"; return; }
    if [ "$(claim_row "$key" v)" ]; then echo "VACUOUS: no input meets its own requires (proved), so nothing is known of it"; return; fi
    if [ "${requirement_status[$key]}" = implied ]; then
        if ! awk -F'\t' -v k="$key" '$1 == k { found = 1 } END { exit !found }' "$run/req.about"; then
            echo "HOLDS of its own body (proved), which does more than call one function with its own arguments: not asked whether the contracts alone imply it"
        elif [ -e "$run/claims.unknown" ]; then
            echo "REQUIRED OR VACUOUS: the contracts that it calls imply it (proved), and whether any input meets its requires wasn't asked (see above)"
        else
            echo "REQUIRED by the contracts that it calls (proved)"
        fi
        return
    fi
    if [ "$(claim_row "$key" n)" ]; then echo "PROHIBITED: the contracts that it calls imply that it never holds (proved)"; return; fi
    # A claim at an input counts only where the requirement's own requires was proved there (its `admits` row).
    row=$(awk -F'\t' -v k="$key" 'NR == FNR { if ($2 == k && $1 ~ /^a/) ok[substr($1, 2)] = 1; next } $2 == k && $1 ~ /^b/ && (substr($1, 2) in ok) { print $1; exit }' "$run/claims.table" "$run/claims.table" 2> /dev/null || true)
    if [ "$row" ]; then
        echo "NOT REQUIRED: a verified implementation breaks it: at ($(args_of "$row" "$run/claims.table" 5)) it returns $(awk -F'\t' -v id="$row" '$1 == id { print $4; exit }' "$run/claims.table") (proved)"
        return
    fi
    # This implementation's result meets it where another verified implementation's result wasn't shown to.
    for row in $(awk -F'\t' -v k="$key" '$2 == k && $1 ~ /^k/ { print $1 }' "$run/claims.table" 2> /dev/null); do
        at=$(args_of "$row" "$run/claims.table" 5)
        other=$(awk -F'\t' -v k="$key" -v at="$at" '$2 == k && $1 ~ /^h/ { s = ""; for (i = 5; i <= NF; i++) s = s (i > 5 ? ", " : "") $i; if (s == at) { print $4; exit } }' "$run/claims.all" 2> /dev/null)
        mine=$(awk -F'\t' -v id="$row" '$1 == id { print $4; exit }' "$run/claims.table")
        admitted=$(awk -F'\t' -v id="a${row#k}" '$1 == id { print 1; exit }' "$run/claims.table")
        if [ "$admitted" ] && [ "$other" ] && ! awk -F'\t' -v k="$key" -v r="$other" '$2 == k && $1 ~ /^h/ && $4 == r' "$run/claims.table" | grep -q .; then
            echo "NOT SHOWN: it tells apart two verified implementations at ($at): it holds of this one's $mine (proved), and wasn't shown of another's ${other} (the contract allows that result there: proved)"
            return
        fi
    done
    if [ -e "$run/claims.unknown" ]; then
        echo "NOT SHOWN: the contracts that it calls didn't prove it, and nothing was asked of it at any input (see above)"
    elif awk -F'\t' -v k="$key" '$2 == k && $1 ~ /^b/' "$run/claims.all" 2> /dev/null | grep -q .; then
        echo "NOT SHOWN: the contracts that it calls didn't prove it, and no other implementation tried was shown to break it"
    else
        echo "NOT SHOWN: the contracts that it calls didn't prove it, and no other implementation's result was tried against it"
    fi
}

text="" json_items=()
while IFS=$'\t' read -r kind key place mark repeat support signature calls; do
    failures=()
    fname=$signature
    [ "$kind" = function ] || continue
    lines=()
    j_vacuous= j_result=unknown j_others=() j_failure=
    clauses=$(awk -F'\t' -v key="$key" '$1 == "clause" && $2 == key { print "    " ($3 == "requires" || $3 == "ending" ? "" : $3 " ") $4 }' "$run/describe")
    if ((${#outside[@]})); then
        lines+=("  not asked: see above")
    else
        status=$(awk -F'\t' -v key="$key" '$1 == key && $2 !~ /^(goal|note|vacuous|vacuity-unchecked)$/ { print $2; exit }' "$run/forward.results" 2> /dev/null || true)
        vacuous=$(awk -F'\t' -v key="$key" '$1 == key && $2 == "vacuous" { print $3 }' "$run/forward.results" 2> /dev/null | tr '\n' ' ')
        case $vacuous in
            *requires*) lines+=("  NO CALLER: no input meets the requires (proved)"); j_vacuous=requires ;;
            *returns*) lines+=("  NO RESULT: no implementation can return under the contract, so any that never returns meets it (proved)"); j_vacuous=returns ;;
        esac
        pins=$(awk -F'\t' -v key="$key" '$1 == key { print $2 "\t" $3; exit }' "$run/forward.pins" 2> /dev/null || true)
        unfixed=
        [ -z "$j_vacuous" ] || pins=vacuous
        case ${pins%%$'\t'*} in
            vacuous) j_result=vacuous ;;
            fixed) lines+=("  Result: fixed by the contract: two calls with the same arguments return the same (proved)"); j_result=fixed ;;
            open) lines+=("  Result: not fixed: AnTT's values meet the contract with two results${pins#*$'\t'}"); j_result=open-values ;;
            *) [ "$status" = shown ] || lines+=("  not asked: ${status:-the crate does not prove on its own}")
               if [ "$repeat" = repeatable ]; then unfixed=${#lines[@]}; lines+=("  Result: not shown to be fixed: the proof that two calls return the same failed, without values")
               else lines+=("  Result: not asked whether the contract fixes it (the probe calls it twice, which needs each argument to be a number or a shared reference)"); fi ;;
        esac
        if [ "$support" != yes ]; then
            lines+=("  Other implementations: not tried: $support")
        else
            ran=$({ awk -F'\t' -v key="$key" '$2 == key' "$run/runs" 2> /dev/null || true; } | wc -l)
            shown_others=$({ awk -F'\t' -v key="$key" '$2 == key && $3 == "value"' "$run/others.table" 2> /dev/null || true; } | wc -l)
            tried=$({ awk -F'\t' -v key="$key" '$2 == key && $3 == "value"' "$run/candidates" 2> /dev/null || true; } | wc -l)
            tried_inputs=$({ awk -F'\t' -v key="$key" '$2 == key' "$run/cases.all" 2> /dev/null || true; } | wc -l)
            admitted=$({ awk -F'\t' -v key="$key" '$2 == key' "$run/cases.table" 2> /dev/null || true; } | wc -l)
            why=()
            ((tried_inputs > admitted)) && why+=("$((tried_inputs - admitted)) not proved to meet the requires")
            ((admitted > ran)) && why+=("$((admitted - ran)) panicked or did not return (see Observed)")
            line="  Ran at $ran of $tried_inputs inputs tried"
            ((${#why[@]})) && line+=": $(IFS=';'; echo "${why[*]}" | sed 's/;/; /g')"
            lines+=("$line")
            failures=()
            if ((shown_others)); then
                [ "$j_result" = fixed ] || j_result=open
                # Verified alternatives answer what the pins probe couldn't: one Result line, not two.
                [ -z "$unfixed" ] || unset 'lines[unfixed]'
                lines+=("  Result: OPEN: other verified implementations differ from this one; $shown_others of $tried tried were proved against this contract:")
            elif ((ran)); then
                lines+=("  Other verified implementations: none of the $tried tried proved")
            fi
            shownc=0
            while IFS=$'\t' read -r oid okey okind effect rest; do
                [ "$okey" = "$key" ] || continue
                base=${oid%_*}; base=c${base#o}
                input=$(args_of "$oid" "$run/others.table" 5)
                mine=$(strip "$(awk -F'\t' -v id="$base" '$1 == id { print $3; exit }' "$run/runs")" | compact)
                case $okind in
                    panic) failures+=("    at ($input): another verified implementation panics"); j_failure=may-panic
                           j_others+=("{\"input\": \"$(esc "$input")\", \"this\": \"$(esc "$mine")\", \"other\": \"panics\", \"kind\": \"panic\"}") ;;
                    loop) failures+=("    at ($input): another verified implementation never returns"); [ "$j_failure" ] || j_failure=may-not-return
                          j_others+=("{\"input\": \"$(esc "$input")\", \"this\": \"$(esc "$mine")\", \"other\": \"never returns\", \"kind\": \"loop\"}") ;;
                    *) other=$(strip "$({ awk -F'\t' -v id="$oid" '$1 == id { print $2; exit }' "$run/others.out" 2> /dev/null || true; })")
                       [ "$other" ] || other="${effect#result=} (verified, not run)"
                       other=$(compact <<< "$other")
                       shownc=$((shownc + 1))
                       ((shownc > 4)) || lines+=("    at ($input): this one gives $mine; another gives $other")
                       j_others+=("{\"input\": \"$(esc "$input")\", \"this\": \"$(esc "$mine")\", \"other\": \"$(esc "$other")\", \"kind\": \"value\"}") ;;
                esac
            done < <(awk -F'\t' '{ n = 0; for (i = 5; i <= NF; i++) n += length($i); print n "\t" $0 }' "$run/others.table" | sort -s -n -k1,1 | cut -f2-)
            ((shownc <= 4)) || lines+=("    and $((shownc - 4)) more (--json lists all)")
            while IFS=$'\t' read -r fid what; do
                [ "$(awk -F'\t' -v id="$fid" '$1 == id { print $2; exit }' "$run/cases.all")" = "$key" ] || continue
                lines+=("  Observed: this implementation $what at ($(args_of "$fid" "$run/cases.all" 5))")
            done < <(cat "$run/cases.out.failed" 2> /dev/null || true)
        fi
        case $j_vacuous:$mark in
            requires:*) lines+=("  Panics and ending: nothing to ask, no call meets the requires") ;;
            *:total) lines+=("  Panics and ending: the mark rules out panics, and not ending (#[total])") ;;
            *:never_panics) lines+=("  Panics and ending: the mark rules out panics, but not never returning") ;;
            *:clauses) lines+=("  Panics and ending: where its total_if / panics_only_if clauses allow them (listed below where a verified implementation does)") ;;
            *) lines+=("  Panics and ending: nothing rules out a panic or never returning ($mark)") ;;
        esac
        if ((${#failures[@]})); then
            lines+=("  Verified implementations that fail where this one doesn't:" "${failures[@]:0:4}")
            ((${#failures[@]} <= 4)) || lines+=("    and $((${#failures[@]} - 4)) more")
        fi
        if grep -qxF -- "$key" "$run/accepted" 2> /dev/null; then lines+=("  Accepted: any result that the contract allows (requirements' module \`accepted\`)"); fi
        if [ "$requirements" ]; then
            while IFS=$'\t' read -r rkey rabout; do
                [ "$rabout" = "$key" ] || continue
                lines+=("  Requirement $rkey: $(requirement_words "$rkey")")
            done < <(cat "$run/req.about" 2> /dev/null || true)
        fi
    fi
    text+="$fname  ($place)"$'\n'"$clauses"$'\n'"$(printf '%s\n' "${lines[@]}")"$'\n\n'
    json_items+=("{\"function\": \"$(esc "$key")\", \"place\": \"$(esc "$place")\", \"mark\": \"$mark\", \"vacuous\": \"$j_vacuous\", \"result\": \"$j_result\", \"failure\": \"$j_failure\", \"others\": [$(IFS=,; echo "${j_others[*]:-}")]}")
done < "$run/describe"

req_text=""
if [ "$requirements" ]; then
    for rkey in $(printf '%s\n' "${!requirement_status[@]}" | sort); do
        req_text+="  $rkey: $(requirement_words "$rkey")"$'\n'
    done
    while read -r accepted; do [ -z "$accepted" ] || req_text+="  accepted::$accepted: any result that its contract allows is accepted"$'\n'; done < "$run/accepted"
fi

json_report() {
    printf '{"crate": "%s", "asked": %s, "seconds": %d, "functions": [' "$(esc "$1")" "$( ((${#outside[@]})) && echo false || echo true)" $((SECONDS - started))
    (IFS=,; printf '%s' "${json_items[*]:-}")
    printf '], "requirements": {'
    # Each requirement's verdict as the text gives it: its first words, lower case, then the whole line.
    first=1
    for rkey in "${!requirement_status[@]}"; do
        [ $first = 1 ] || printf ', '; first=0
        words=$(requirement_words "$rkey")
        verdict=$(sed -E 's/^(NOT REQUIRED|NOT SHOWN|REQUIRED OR VACUOUS|REQUIRED|PROHIBITED|VACUOUS|UNKNOWN|HOLDS).*/\1/' <<< "$words" | tr 'A-Z ' 'a-z-')
        printf '"%s": {"verdict": "%s", "words": "%s"}' "$(esc "$rkey")" "$verdict" "$(esc "$words")"
    done
    printf '}, "outside": ['
    first=1; for line in "${outside[@]+"${outside[@]}"}"; do [ $first = 1 ] || printf ', '; first=0; printf '"%s"' "$(esc "$line")"; done
    printf ']}\n'
}
[ -z "$json_out" ] || json_report "$1" > "$json_out"
if [ "$json" ]; then
    json_report "$1"
else
    echo "adequacy: $1$([ -z "$requirements" ] || echo ", requirements $requirements")"
    if ((${#outside[@]})); then echo; echo "Not asked:"; printf '  %s\n' "${outside[@]}"; fi
    if ((${#accounted[@]})); then echo; echo "Accounted for:"; printf '  %s\n' "${accounted[@]}"; fi
    echo
    printf '%s' "$text"
    if [ "$req_text" ]; then echo "Requirements:"; printf '%s' "$req_text"; echo; fi
    echo "Not asked of any function: running out of stack or heap, time and memory use (no contract here states them)."
    echo "A result that no other implementation was found for may still be open: this tries few inputs and results."
fi
((${#outside[@]} == 0)) || exit 1
exit 0
