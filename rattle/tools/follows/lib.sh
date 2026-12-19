#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

# What follows.sh and adequacy.sh share: reading crates, asking Bazel, and reading the compiler's errors. Each script
# sets `run` (its folder below build/follows), `name` (the crate's name), `generator` and `package_of` before calling
# these.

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
        local path=$(git rev-parse --show-prefix)$package mode type object file
        # Each file's blob as committed: `git archive` would apply .gitattributes, such as export-subst.
        while IFS=$' \t' read -r mode type object file; do
            [ "$type" = blob ] && [ "$mode" != 120000 ] || { echo "error: $file at $revision is a link or a submodule" >&2; exit 2; }
            mkdir -p "$(dirname "$into/${file#"$path"/}")"
            git cat-file blob "$object" > "$into/${file#"$path"/}"
        done < <(git -C "$(git rev-parse --show-toplevel)" ls-tree -r "$revision" -- "$path")
    else
        [ -d "$package" ] || { echo "error: no package $package" >&2; exit 2; }
        # A copy of a link would read something else from where the copy is.
        [ -z "$(find "$package" -type l)" ] || { echo "error: $package has symbolic links: $(find "$package" -type l | head -3 | tr '\n' ' ')" >&2; exit 2; }
        cp -r "$package/." "$into"
    fi
    [ -f "$into/BUILD.bazel" ] || { echo "error: $package has no BUILD.bazel at $revision" >&2; exit 2; }
}

# relabel BUILD PACKAGE: a BUILD file with each label of its own package made whole, to be read from elsewhere.
relabel() {
    sed -E "s#\"(:[^\"]*)\"#\"//$2\1\"#g" "$1"
}

# query OUT ARGS..: a Bazel query that has to work.
query() {
    local out=$1
    shift
    bazel query "$@" > "$out" 2> "$run/query.log" || { echo "error: Bazel can't answer: $*" >&2; tail -5 "$run/query.log" >&2; exit 2; }
}

# check_side SIDE: adds to `outside` what keeps the crate in $run/SIDE from being asked: a root other than
# src/lib.rt, other rules in its package, skipped proofs, axioms or foreign code in it or below it outside the library.
# It writes $run/SIDE.rule (its rule as Bazel reads it) and $run/SIDE.files (its own files).
check_side() {
    local side=$1 others below flagged externs
    # The crate's rule as Bazel reads it, one attribute to a line, with its own package's labels as `:x`.
    query "$run/$side.query" --output=build "//$run/$side:$name"
    awk '/^  [a-z_]+ = /' "$run/$side.query" | sed "s#//$run/$side:#:#g" > "$run/$side.rule"
    awk '/^  (srcs|specs|proofs) = /' "$run/$side.rule" | { grep -o '":[^"]*"' || true; } | tr -d '":' | sort > "$run/$side.files"
    # A file named by a whole label is read from elsewhere, where the tool neither reads nor copies it.
    ! awk '/^  (srcs|specs|proofs|root) = /' "$run/$side.rule" | grep -qE '"(//|@)' ||
        outside+=("the $side crate names files by whole labels, which this version doesn't read")
    grep -q '^  root = ":src/lib.rt",$' "$run/$side.rule" || outside+=("the $side crate's root isn't src/lib.rt")
    # Only the rules that rattle_library writes may stand beside it, since any other could change what is built.
    query "$run/$side.kinds" "//$run/$side:*" --output=label_kind
    # rattle_test writes a test, two harness binaries and their test crates; they build nothing that the crate reads.
    others=$(grep -vE '^(source file|(_library|_dev|filegroup|_crate_test) rule) ' "$run/$side.kinds" | grep -vE '^_binary rule //[^ ]*:[A-Za-z0-9_]+_(io_)?harness$' || true)
    [ -z "$others" ] || outside+=("the $side package has other rules: $(tr '\n' ' ' <<< "$others")")
    # One crate to a package: the targets that rattle_library writes for it are NAME and NAME.SOMETHING.
    others=$(awk -v own="//$run/$side:$name" '$1 == "_library" && $3 != own && index($3, own ".") != 1 && $3 !~ /_(io_)?harness\.tests$/ { print $3 }' "$run/$side.kinds")
    [ -z "$others" ] || outside+=("the $side package has other crates: $(tr '\n' ' ' <<< "$others")")
    if grep -qE '^  (proved = False|proves_on_build = False|unproved = |shims = |cc_deps|rust_deps|axioms = )' "$run/$side.rule"; then
        outside+=("the $side crate leaves proofs out, assumes foreign code or lists axioms: $(grep -E '^  (proved|proves_on_build|unproved|shims|cc_deps|rust_deps|axioms) = ' "$run/$side.rule" | tr -s ' ' | tr '\n' ' ')")
    fi
    # Code below the crate that isn't proved, or that assumes axioms or foreign code. The library's own unproved
    # modules are part of every program's trusted base, so those are only listed.
    # Below the crate: all that it depends on but its own targets.
    below="deps(//$run/$side:$name) except attr(name, '^$name(\\..*)?\$', //$run/$side:*)"
    query "$run/$side.flagged" "attr('unproved', '\[.+\]', $below) + attr('axioms', '\[.+\]', $below) + attr('shims', '.', $below) + attr('proved', 0, $below) + attr('proves_on_build', 0, $below)"
    flagged=$(grep -v '^//library/' "$run/$side.flagged" || true)
    [ -z "$flagged" ] || outside+=("the $side crate depends on code that isn't proved or assumes more: $(tr '\n' ' ' <<< "$flagged")")
    # An extern block's contracts are assumed, whatever the rules say.
    query "$run/$side.sources" "labels(srcs, $below)" --output=label
    # Any `extern` word counts, wherever it stands: a block's `{` may be on another line, after attributes or comments.
    externs=$(grep -v '^//library/' "$run/$side.sources" | sed -E 's#^//([^:]*):#\1/#' | while read -r source; do
        [ -f "$source" ] && grep -lwE 'extern' "$source" || true
    done)
    [ -z "$externs" ] || outside+=("the $side crate depends on code with extern blocks, whose contracts are assumed: $(tr '\n' ' ' <<< "$externs")")
}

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

# built DIRECTION NAME: whether the theorem that the build just proved has a function of that name in it, so that a
# function that the generator wrote somewhere the compiler never reads can't pass for one that was shown. The name
# must stand alone (in_theorem): `find__restated` is not found in `x_find__restated` or `find__restated__pins`.
built() {
    local theorem=bazel-bin/$run/$1/$name.theorem
    [ -f "$theorem" ] && in_theorem "$2" "$theorem"
}

# in_theorem NAME THEOREM: whether NAME stands alone in the theorem: not inside a longer identifier, and not as the
# last part of a module path (`m-first` doesn't count for `first`).
in_theorem() {
    local pattern
    pattern=$(sed 's/[][\.*^$+?(){}|/]/\\&/g' <<< "$1")
    grep -qaE -- "(^|[^A-Za-z0-9_-])$pattern([^A-Za-z0-9_]|$)" "$2"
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
        "$generator" restate --authority "$run/$authority" $(< "$run/$authority.files") \
            --implementation "$run/$implementation" $(< "$run/$implementation.files") --into "$package" "$@"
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
            for key in "${pending[@]}"; do
                local antt
                for antt in "${!names[@]}"; do [ "${names[$antt]}" = "$key" ] && break; done
                if built "$direction" "$antt"; then fate[$key]=shown; else fate[$key]="unknown"$'\t'"the restated function isn't in the built theorem"; fi
            done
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
                for key in "${left[@]}"; do
                    if built "$direction" "${probe_of[$key]}"; then printf '%s\tproved\t\n' "$key"; else printf '%s\tunchecked\t%s\n' "$key" "the probe isn't in the built theorem"; fi
                done
                return 0
            fi
            parse "$run/$direction.log" > "$run/$direction.$kind.errors"
            failing=()
            for key in "${left[@]}"; do
                if grep -qF $'\t'"${probe_of[$key]}"$'\t' "$run/$direction.$kind.errors"; then
                    failing+=("$key")
                    local values=$(awk -F'\t' -v name="${probe_of[$key]}" '$1 == "witness" && $2 == name && $3 == "prove" { print ": at " $4; exit }' "$run/$direction.$kind.errors")
                    local others=$(awk -F'\t' -v name="${probe_of[$key]}" '$1 == "goal" && $2 == name && $3 != "prove" { print; exit }' "$run/$direction.$kind.errors")
                    if [ "$values" ] && [ -z "$others" ]; then printf '%s\trefuted\t%s\n' "$key" "$values"; else printf '%s\tfailed\t\n' "$key"; fi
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

# ---- Running and trying behaviors, for adequacy.sh and follows.sh --behavior

# program_package DIR CRATE_LABEL: a package whose binary, `cases`, calls into the crate, proved with the default
# tactic, so that each call's `requires` has to be shown at its arguments.
program_package() {
    local dir=$1 label=$2
    rm -rf "$dir"
    mkdir -p "$dir/src" "$dir/proofs"
    printf 'load("//bazel:rules.bzl", "rattle_binary")\n\nrattle_binary(\n    name = "cases",\n    deps = ["%s", "//library/std"],\n)\n' "$label" > "$dir/BUILD.bazel"
    printf '%s\n' 'from RattleGenerated.Prelude use ThisTarget' 'mod proofs ⦃this_target : ThisTarget⦄ where' '' \
        'from Rattle.core.specs.Lemmas.Auto use auto' '' 'pub ruleset default_tactic = (auto)' > "$dir/proofs/Lib.antt"
}

# compact: in a list, each run of more than six equal items as `[x; n]`, as Rust writes it, with the parts joined by
# `++`: `[1, 2] ++ [0; 64]`.
compact() {
    awk '{
        out = ""; rest = $0
        while (match(rest, /\[[^][]*\]/)) {
            list = substr(rest, RSTART + 1, RLENGTH - 2); n = split(list, item, ", ")
            written = ""; plain = ""
            for (i = 1; i <= n; i = j) {
                for (j = i + 1; j <= n && item[j] == item[i]; j++) {}
                if (j - i > 6) {
                    if (plain != "") { written = written (written == "" ? "" : " ++ ") "[" plain "]"; plain = "" }
                    written = written (written == "" ? "" : " ++ ") "[" item[i] "; " (j - i) "]"
                } else {
                    for (k = i; k < j; k++) plain = plain (plain == "" ? "" : ", ") item[k]
                }
            }
            if (plain != "" || written == "") written = written (written == "" ? "" : " ++ ") "[" plain "]"
            out = out substr(rest, 1, RSTART - 1) written
            rest = substr(rest, RSTART + RLENGTH)
        }
        print out rest
    }'
}

# prune TABLE TARGET THEOREM WRITE..: builds what the command WRITE (which reads TABLE) writes, and drops from TABLE
# each row whose function the compiler names with goals that it can't show, until the build passes. A row's function
# ends with `_ID`. Dropped rows go to TABLE.dropped as `ID GOALS VALUES`. Returns 1, leaving the rest in TABLE
# unknown, if the build fails for another reason; then TABLE.why says why. Rows whose function the passing build's
# theorem lacks are dropped too.
prune() {
    local table=$1 target=$2 theorem=$3 errors log
    shift 3
    : > "$table.dropped"
    rm -f "$table.why"
    log=$table.log
    while [ -s "$table" ]; do
        "$@" > /dev/null || { echo "the generator failed" > "$table.why"; return 1; }
        rm -f "$theorem"
        if bazel build --keep_going "$target" > "$log.all" 2>&1; then
            local id kept=()
            while IFS=$'\t' read -r id _; do
                if [ -f "$theorem" ] && grep -qaE -- "_${id}([^0-9_]|$)" "$theorem"; then kept+=("$id"); else printf '%s\tnot in the theorem\t\n' "$id" >> "$table.dropped"; fi
            done < "$table"
            awk -F'\t' 'NR == FNR { keep[$1] = 1; next } keep[$1]' <(printf '%s\n' "${kept[@]+"${kept[@]}"}") "$table" > "$table.next"
            mv "$table.next" "$table"
            return 0
        fi
        awk -v target="${target%%:*}" '
            /^(ERROR|INFO|WARNING|Target|DEBUG): / { inside = (index($0, target ":") > 0 || index($0, target " ") > 0); next }
            inside
        ' "$log.all" > "$log"
        errors=$(parse "$log")
        # A row's function ends with its id: `case_c3` is c3, `f__other_o3_2` is o3_2, `r__admits_a3_1` is a3_1.
        local failing names id unknown=
        names=$(awk -F'\t' '$1 == "goal" || $1 == "limit" { print $2 }' <<< "$errors" | sort -u)
        failing=$(sed -E 's/^.*(case|__[a-z]+)_//' <<< "$names" | sort -u)
        for id in $failing; do
            grep -q "^$id"$'\t' "$table" || unknown+="$id "
        done
        if [ -z "$failing" ] || [ "$unknown" ] || grep -q '^other' <<< "$errors"; then
            grep -m1 '^other' <<< "$errors" | cut -f2- > "$table.why" || true
            [ -s "$table.why" ] || echo "the build failed at what isn't a row: ${unknown:-nothing named}" > "$table.why"
            return 1
        fi
        for id in $failing; do
            printf '%s\t%s\t%s\n' "$id" \
                "$(awk -F'\t' -v id="$id" '$1 == "goal" && $2 ~ ("_" id "$") { print $3 }' <<< "$errors" | sort -u | tr '\n' ' ')" \
                "$(awk -F'\t' -v id="$id" '$1 == "witness" && $2 ~ ("_" id "$") { print $4; exit }' <<< "$errors")" >> "$table.dropped"
        done
        awk -F'\t' 'NR == FNR { drop[$1] = 1; next } !drop[$1]' <(printf '%s\n' $failing) "$table" > "$table.next"
        mv "$table.next" "$table"
    done
    return 0
}

# run_program DIR OUT TABLE: runs the package's `cases` once for each row of TABLE, each in its own process, and writes
# `ID PRINTED` for those that returned. One that panics or runs past 10 seconds is listed in OUT.failed as `ID panics`
# or `ID did not return in 10 seconds`.
run_program() {
    local id status
    : > "$2"
    : > "$2.failed"
    while IFS=$'\t' read -r id _; do
        timeout 10 "bazel-bin/$1/cases" "$id" >> "$2" 2>> "$2.err" && continue
        status=$?
        if ((status == 124)); then printf '%s\tdid not return in 10 seconds\n' "$id" >> "$2.failed"; else printf '%s\tpanics\n' "$id" >> "$2.failed"; fi
    done < "$3"
}

# requirements_rounds DIR NAME: which requirements, the public functions of the crate NAME in $run/DIR (whose files
# are in $run/DIR.files), the build proves. Each round builds a copy without the functions that have failed so far.
# A requirement is `implied` only when a build passes with it in and its function is in that build's theorem;
# `not-shown` when the compiler names it with goals that it can't show; `unknown` when a failure names no
# requirement. Functions of module `accepted` are left in. Prints `KEY STATUS` lines.
requirements_rounds() {
    local dir=$1 req_name=$2 copy=$run/$1.round round key antt
    local -A status=() antt_of=()
    local failing=() named
    while IFS=$'\t' read -r kind key _; do
        [ "$kind" = function ] || continue
        [[ $key == accepted::* ]] && continue
        antt_of[$key]=${key//::/-}
    done < <("$generator" describe --crate "$run/$dir" $(< "$run/$dir.files"))
    # A requirements crate that leaves proofs out proves nothing: its theorem lists contracts whose proofs it skipped.
    query "$run/$dir.rule" --output=build "//$run/$dir:$req_name"
    if grep -qE '^  (proved = False|proves_on_build = False|unproved = |axioms = )' "$run/$dir.rule"; then
        for key in "${!antt_of[@]}"; do printf '%s\t%s\n' "$key" unknown; done
        return 0
    fi
    for round in 1 2 3 4 5 6 7 8; do
        rm -rf "$copy"
        cp -r "$run/$dir" "$copy"
        # Never read a theorem that an earlier build left.
        rm -f "bazel-bin/$copy/$req_name.theorem"
        ((${#failing[@]} == 0)) || "$generator" claims --crate "$run/$dir" $(< "$run/$dir.files") --table /dev/null \
            --into "$copy" --drop "${failing[@]}" > /dev/null
        if bazel build --keep_going "//$copy:$req_name" > "$copy.log.all" 2>&1; then
            for key in "${!antt_of[@]}"; do
                [ "${status[$key]:-}" ] && continue
                if in_theorem "${antt_of[$key]}" "bazel-bin/$copy/$req_name.theorem" 2> /dev/null; then status[$key]=implied; else status[$key]=unknown; fi
            done
            break
        fi
        awk -v t="//$copy:$req_name" '/^(ERROR|INFO|WARNING|Target|DEBUG): / { inside = (index($0, t) > 0); next } inside' "$copy.log.all" > "$copy.log"
        named=0
        while IFS=$'\t' read -r kind name _; do
            [ "$kind" = goal ] || [ "$kind" = limit ] || continue
            for key in "${!antt_of[@]}"; do
                if [ "${antt_of[$key]}" = "$name" ] && [ -z "${status[$key]:-}" ]; then
                    status[$key]=not-shown; failing+=("$key"); named=1
                fi
            done
        done < <(parse "$copy.log")
        # A failure that names no requirement leaves the rest unknown.
        if ((named == 0)) || parse "$copy.log" | grep -q '^other'; then
            break
        fi
    done
    for key in "${!antt_of[@]}"; do printf '%s\t%s\n' "$key" "${status[$key]:-unknown}"; done
}
