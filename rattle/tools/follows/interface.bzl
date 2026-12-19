# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

"""What a crate's dependents read of it, without its proofs."""

load("//bazel:proofs.bzl", "ProofInfo")
load("//bazel:rules.bzl", "CrateInfo")

def _seen_by_dependents_impl(ctx):
    crate = ctx.attr.crate[CrateInfo]
    proof = ctx.attr.crate[ProofInfo]
    own = [it for it in proof.layouts.to_list() if it.owner == ctx.attr.crate.label]
    return [DefaultInfo(files = depset([crate.interface, crate.codegen_interface, proof.contracts, proof.passed_on] + own))]

seen_by_dependents = rule(
    implementation = _seen_by_dependents_impl,
    doc = "The files of a crate that its dependents' compiling and proving read: its interface, its layouts and inline bodies, its contracts, what those pass on of the crates below, and its layouts for type checks.",
    attrs = {"crate": attr.label(providers = [CrateInfo, ProofInfo])},
)
