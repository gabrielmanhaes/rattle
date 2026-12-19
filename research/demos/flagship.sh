#!/bin/bash
# The one-minute demonstration. Run from rattle/ with the compiler built. Every line it prints comes from the tools.
set -uo pipefail
export LC_ALL=C
say() { printf '\n\033[1m# %s\033[0m\n' "$*"; }
run() { printf '\033[2m$ %s\033[0m\n' "$*"; "$@"; }

say "A spec: searching a sorted slice (the contract every implementation must meet)"
run sed -n '/^pub fn lower_bound/,/^{/p' tools/follows/demo/linear/src/lib.rt

say "An agent rewrote the crate from the specs alone: linear scans became binary searches"
run git diff --no-index --shortstat tools/follows/demo/linear/src tools/follows/demo/mixed/src
run git diff --no-index --shortstat tools/follows/demo/linear/proofs tools/follows/demo/mixed/proofs

say "What does a reviewer need to read? Ask whether every old contract follows from the new one"
run tools/follows/follows.sh //tools/follows/demo/linear:search //tools/follows/demo/mixed:search

say "A larger rewrite: zlib's faster codec replaced by lean-zip's (a different algorithm under the same spec)"
git diff --no-index --shortstat examples/zlib/deflate third_party/lean-zip/lean_deflate
run tools/follows/follows.sh //examples/zlib/variants/faster:codec //examples/zlib/variants/lean_zip:codec

say "Now one character of spec regression: deflate asks for one more byte of room"
rm -rf build/flagship; mkdir -p build/flagship
cp -r examples/zlib/variants/faster build/flagship/codec
sed -i 's/requires { deflate_bound (length data.now) ≤ length out.old }/requires { deflate_bound (length data.now) + 1 ≤ length out.old }/' build/flagship/codec/src/lib.rt
printf -- '-- Copyright 2026 Anthropic PBC\n-- SPDX-License-Identifier: Apache-2.0\n\nfrom RattleGenerated.Prelude use ThisTarget\nmod proofs ⦃this_target : ThisTarget⦄ where\n\npub from Rattle.core.specs.Lemmas.Auto use auto as default_tactic\n' > build/flagship/codec/proofs/Lib.antt
git diff --no-index -U0 examples/zlib/variants/faster/src/lib.rt build/flagship/codec/src/lib.rt | grep '^[-+] '
say "It still proves, and (E2) so do all of zlib's in-tree callers. follows does not let it through:"
run tools/follows/follows.sh --one-way //examples/zlib/variants/faster:codec //build/flagship/codec:codec
echo "(exit status $?)"
