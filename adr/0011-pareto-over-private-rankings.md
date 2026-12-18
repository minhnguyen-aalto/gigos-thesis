# ADR-0011: The Pareto filter works on the two sides' private rankings; three options are kept

- **Status:** Accepted. The point between the two ends is the Kalai-Smorodinsky option since
  ADR-0016.
- **Date:** 2026-10-22
- **Decided by:** M
- **Code:** `option_generator.py` (`dominates`, `pareto`, `select_spread`, `check_ranking`),
  `llm_elicitation_enclave_v3.py` (`rank_structural_options`)

## Context

The architecture asks the Option Generator to keep only Pareto-optimal templates. Over the contract
attributes themselves this removes almost nothing: a hirer wants more revision rounds and an
earlier date, a worker fewer rounds and a later date, so nearly every feasible template is
non-dominated. Dominance needs each side's preferences over the templates. Sending utilities or
weights to the Option Generator would break the boundary that only non-financial, non-utility
data reaches it.

## Decision

- Each Consultant AI scores the drafted templates inside its own enclave and discloses only a
  ranking: 1 is best, and equal scores share a rank.
- Template j dominates template i when both sides rank j at least as well as i, and one side
  ranks it strictly better. The Pareto set is every template that no other template dominates.
- The shortlist keeps at most three options: both ends of the Pareto set, ordered by the
  hirer's ranking, and evenly spaced points between them. Options with identical ranks on both
  sides count once. Options are labelled A, B, C from the hirer's favourite to the worker's.
- Rankings are checked on arrival: every template must have a rank of at least 1.
- Directions are fixed by role. A hirer prefers more revision rounds, an earlier date and more
  milestones; a worker prefers fewer revision rounds, a later date and more milestones.

## Consequences

- The Option Generator learns two orderings, not utilities. It can still infer something from
  them (which attribute a side cares about most), which is the "partial, open" part of POTE.
- Truthful ranking is assumed, not enforced. A side could misreport its ranking to push the
  shortlist towards itself; this connects to the thesis's chapter on preference manipulation.
- Because both sides are assumed to prefer more milestones, templates with fewer milestones are
  dominated and the milestone split rarely differs between options. Letting one side prefer fewer
  milestones (less review overhead) would make scope vary across options.
- Three options keep the Pricing Engine's work small, since it must price each one.
