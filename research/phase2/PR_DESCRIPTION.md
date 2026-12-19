# Draft PR text (revised with final numbers before pushing)

Title: What if implementations were disposable? Verifying rewrites and finding gaps in their specifications

Rattle proves code against contracts, so callers depend on a function's contract, not its body. I wanted to know how
far that goes when an agent rewrites the body: if the rewrite proves and keeps every contract, can I throw the old
implementation away without reading the new one?

This PR adds two tools under `tools/follows`. `follows.sh OLD NEW` has the compiler check that every old contract
follows from the new one; with `--behavior` it also runs both on inputs the old contract admits and lists what
changed within the contract's freedom. `adequacy.sh CRATE` asks the other question: what could a different verified
implementation legally do? It writes such implementations, has the compiler prove them, and runs them next to yours.
Given a crate of requirements, it says which ones the contract implies and which a verified implementation breaks.

The demo (recording linked) has three acts: an agent's binary-search rewrite that follows; a one-term zlib contract
change that the tool reports; and an agent's faster `find` that keeps every contract but returns the last match,
which `adequacy.sh` exposes and one added clause fixes.

The main limitation: the check compares what dependents read byte for byte, so a private constant or a `Vec` in a
body makes it give up (UNKNOWN), even with identical headers.

This lives on my fork for discussion; it isn't proposed upstream. Research notes: (link).
