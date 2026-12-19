# 24. PR title

The current title is technically descriptive but undersells the
research question.

The preferred title is:

    What if implementations were disposable? Checking contract
    preservation across rewrites

Consider a shorter alternative:

    What if implementations were disposable?

Another option, particularly if adequacy analysis becomes part of
the primary contribution:

    What if implementations were disposable? Verifying rewrites
    and finding gaps in their specifications

Choose the strongest concise title supported by the actual final
implementation.

The title should catch a programming-language developer's attention
while remaining credible and technically accurate.

Avoid clickbait, exaggerated novelty claims and marketing language.


# 25. PR description

Rewrite the existing description from scratch.

The description should convey:

- The premise.
- The bet.
- Why Rattle is a relevant place to explore it.
- What was implemented.
- A compelling real demonstration.
- The most important limitation.
- Links to deeper technical evidence.

Use a short, first-person, developer-to-developer writing style.

Target approximately 150–220 words for the main description,
excluding optional links and demonstration output.

Use the following as editorial direction, adapting every factual
claim to the actual results.

---

I've been exploring a question about programming languages designed
for the AI era.

What happens when generating an implementation becomes cheaper than
understanding an existing one?

My bet is that specifications increasingly become the durable part
of software. Implementations become replaceable artifacts.

Rattle already provides much of the machinery necessary to explore
this. Two questions interested me:

1. Can an agent replace an implementation while preserving the
   guarantees its callers depend on?

2. What could a replacement legally do that the developer didn't
   intend?

This PR adds [actual implemented capabilities].

[Short, concrete demonstration with actual results.]

Preserving a contract still permits differences wherever the
specification leaves behavior unconstrained. The adequacy analysis
helps make some of that freedom visible.

I'm interested in whether implementation replacement should become
a first-class workflow in languages designed for AI-assisted
development.

[Demo] · [Technical details] · [Experiments] · [Limitations]

---

Do not blindly copy this draft.

Improve it based on actual findings.

Make the strongest evidence immediately visible.

Keep detailed discussion of adversarial findings, soundness
limitations, proof mechanics, unsupported cases, test counts and
experimental methodology in accessible linked documentation.

Do not conceal material limitations.

Do not imply that the tool establishes complete behavioral
equivalence or eliminates code review.

Do not claim the economic hypothesis was established if the
experiment remains inconclusive.

Keep the current statement that this is an independent proposal
maintained on my fork, respecting Rattle's contribution policy.


# 26. Review the PR from the maintainer's perspective

Assign independent reviewers to inspect the final contribution:

- A Rattle compiler maintainer.
- A formal verification researcher.
- A programming-language designer.
- A skeptical experienced software engineer.
- A developer using coding agents extensively.

Ask each reviewer:

- Would the title make you open this PR?
- Is the contribution understandable within 30 seconds?
- Does the demonstration justify further investigation?
- Is the implementation appropriately scoped?
- Is the patch reasonably reviewable?
- Which claims are overstated?
- What would prevent you from adopting the tool?
- What would make this feel like a natural part of Rattle?
- What would you remove?
- Which technical concerns remain unresolved?

Address the substantive findings.

Verify the final GitHub PR after editing it.

Check:

- Correct base and head branches.
- Rendered Markdown.
- Demonstration links.
- Research links.
- Changed file count.
- Absence of unintended artifacts.
- Reproducibility instructions.
- Accurate description of the final implementation.


# 27. Deliverables

Produce the following.

## Engineering

- Working specification adequacy analysis.
- Integration with follows.
- Concrete witnesses where supported.
- Independent regression tests.
- Additional adversarial evaluation.
- Refactored and reviewable implementation.
- Updated developer documentation.
- Reproducible demonstrations.

## Research

Maintain the research branch with concise, organized evidence:

- Specification adequacy prior-art review.
- Formal assurance model.
- Experimental protocol.
- Independent task corpus.
- Hidden evaluation criteria after experiment completion.
- Actual implementation attempts.
- Raw measurements.
- Correctness results.
- Economic analysis.
- Architectural crossover analysis.
- Negative findings.
- Limitations.
- Independent criticism.

Provide a single entry-point report linking the supporting evidence.

## Publication

- Updated existing PR.
- Improved title.
- Improved description.
- Reproducible flagship demonstration.
- Links to technical research and experimental results.
- Additional dependent PR only if justified.

## Final response to me

Explain in plain English:

1. What the new adequacy feature actually does.
2. Show me the most impressive real example.
3. What previously invisible specification gap it discovered.
4. Whether independent agents successfully replaced implementations
   without seeing the original code.
5. Whether those replacements preserved intended behavior.
6. Whether developers could safely reduce implementation review
   within the tested scope.
7. Whether specification maintenance paid for itself.
8. Whether specialization ever became preferable to shared
   abstraction.
9. Whether our original cheap-code hypothesis survived.
10. What the strongest evidence against our hypothesis was.
11. What remains technically unresolved.
12. Whether the research suggests a compelling new programming
    model for the AI era.
13. The updated PR link and a summary of its changes.

Lead with the actual result.

Keep the executive summary readable and direct.

Put detailed evidence in the research artifacts.


