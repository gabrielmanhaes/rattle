Title: What if implementations were disposable? Verifying rewrites and finding gaps in their specifications

---

I've been exploring a question about languages for the AI era: what happens when generating an implementation gets
cheaper than understanding one? My bet: specifications become the durable part;
implementations become replaceable.

Rattle fits the question: callers are proved against contracts, never bodies. Two questions: can an
agent replace an implementation and keep every guarantee its callers rely on? And what could a replacement legally do
that I didn't intend?

This adds two scripts in `tools/follows`. `follows.sh OLD NEW` has the compiler prove each old contract from the new
one; `--behavior` also runs both and lists what changed. `adequacy.sh CRATE` writes other implementations of each
contract, has the compiler prove them, and runs them beside yours. With a requirements crate, it says which requirements
the contract implies and which a verified implementation breaks.

In the demo, three fresh agents asked to make `find` fast all wrote a verified backward scan that keeps every
contract and returns the last duplicate; callers needed the first. `adequacy.sh` shows that freedom, with a running
implementation, before anyone writes one. One added clause closes it.

Keeping contracts isn't keeping behavior, and this doesn't replace review. In my agent experiments, regenerating
implementations cost ~5x the agent time of maintaining them, and paid off only with adequacy checks, when defects
are expensive.

[Demo](https://github.com/gabrielmanhaes/rattle/blob/research/semantic-review/research/demos/recording/flagship.txt) ·
[Report](https://github.com/gabrielmanhaes/rattle/blob/research/semantic-review/research/phase2/REPORT.md) ·
[Experiments](https://github.com/gabrielmanhaes/rattle/blob/research/semantic-review/research/phase2/experiment/) ·
[Limitations](https://github.com/gabrielmanhaes/rattle/blob/research/semantic-review/research/phase2/REPORT.md#10-limitations)

![The three-act demo, recorded](https://github.com/gabrielmanhaes/rattle/raw/research/semantic-review/research/demos/recording/flagship.gif)

---
Checks on this branch: `tools/follows/tests/cases.sh` (26/26), `tests/attacks.sh` (60/60), `tests/adequacy.sh` (7/7).
Rattle doesn't accept contributions, so this PR stays on my fork as a proposal; the research behind it is on the
`research/semantic-review` branch.
