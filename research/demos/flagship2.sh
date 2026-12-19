#!/bin/bash
# The three-act demonstration for Phase II. Run from rattle/ with the compiler built. Every line it prints comes
# from git, Bazel or the tools; nothing is canned. Crates: tools/follows/demo/{linear,mixed,recent,first,first_recent,
# requirements}.
set -uo pipefail
export LC_ALL=C
export FOLLOWS_RUN=flagship
say() { printf '\n\033[1m# %s\033[0m\n' "$*"; }
run() { printf '\033[2m$ %s\033[0m\n' "$*"; "$@"; }
D=tools/follows/demo

say "ACT 1. An agent rewrote a verified search crate from its spec alone. How big is the change?"
run git diff --no-index --shortstat $D/linear/src $D/mixed/src
say "What do callers rely on? Every old contract follows from the new one, and the other way:"
run tools/follows/follows.sh //$D/linear:search //$D/mixed:search

say "ACT 2. A one-term change to zlib's deflate contract: it asks for one more byte of room"
rm -rf build/flagship_codec; mkdir -p build/flagship_codec
cp -r examples/zlib/variants/faster/. build/flagship_codec/
sed -i 's/requires { deflate_bound (length data.now) ≤ length out.old }/requires { deflate_bound (length data.now) + 1 ≤ length out.old }/' build/flagship_codec/src/lib.rt
printf -- 'from RattleGenerated.Prelude use ThisTarget\nmod proofs ⦃this_target : ThisTarget⦄ where\n\npub from Rattle.core.specs.Lemmas.Auto use auto as default_tactic\n' > build/flagship_codec/proofs/Lib.antt
git diff --no-index -U0 examples/zlib/variants/faster/src/lib.rt build/flagship_codec/src/lib.rt | grep '^[-+] '
say "It still builds and proves (so do zlib's callers in the tree). follows says what changed for callers:"
run tools/follows/follows.sh --one-way //examples/zlib/variants/faster:codec //build/flagship_codec:codec

say "ACT 3. Another agent optimized find for recent keys. It keeps every contract:"
run tools/follows/follows.sh --one-way --behavior --requirements //$D/requirements:reqs //$D/linear:search //$D/recent:search
say "The spec allowed it. adequacy.sh shows what any verified implementation may do, with a running one:"
run tools/follows/adequacy.sh --requirements //$D/requirements:reqs //$D/linear:search
say "The developer refines the spec once: find returns the first position (the original proves it as is)"
run git diff --no-index -U0 $D/linear/src/lib.rt $D/first/src/lib.rt
say "The optimized rewrite no longer follows:"
run tools/follows/follows.sh --one-way //$D/first:search //$D/recent:search
say "A fresh agent implements the refined spec for the same workload; it follows, and behaves like the original:"
run tools/follows/follows.sh --one-way --behavior //$D/first:search //$D/first_recent:search
