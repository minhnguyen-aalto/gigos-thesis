# ADR-0010: The Option Generator has a deterministic core; the LLM is an optional, validated proposer

- **Status:** Accepted.
- **Date:** 2026-10-22
- **Decided by:** M
- **Code:** `option_generator.py`, `gigos_market_runner.py` (`options` step, `og_inputs`,
  `empty_zopa_pairs`)

## Context

The architecture describes the Option Generator (Layer 3.4) as a negotiation orchestrator: a
multi-agent system runs a Partial, Open, Truthful Exchange (POTE) to co-construct un-priced MESO
templates inside the structural ZOPA, filters them to a Pareto set, and re-generates LLM output
that is malformed or out of bounds. Built as described, the LLM negotiation would be a research
project of its own, non-deterministic and hard to evaluate, while the reproducibility of every
other result depends on determinism.

Review of the first pseudocode found four faults:

1. The ZOPA was checked as two separate ranges, deadline and revisions. Each revision round needs
   time, so a box can look non-empty while every corner is infeasible.
2. The privacy guard blocked named fields (`reservation_value`, `budget`) and would have missed
   the names actually used, such as `min_rate` and `max_rate`.
3. Dominance over the contract attributes removes nothing, because the two sides want opposite
   things (ADR-0011).
4. Incompatible pairs were signalled one at a time while the loop continued, so pairs from a
   match that was about to change would still be processed.

## Decision

- **Inputs are allow-listed.** The Option Generator accepts exactly `max_hours`, `lead_days`,
  `turnaround_days` and `max_revisions` from a worker, and `deliverables`, `hours_per_week`,
  `min_revisions`, `review_days` and `max_deadline_days` from a hirer. A message with any other
  field is refused whole. Private non-financial limits do enter; prices, reservation values,
  budgets and utilities do not.
- **The structural ZOPA is coupled.** It is the set of (revision rounds, deadline interval) pairs,
  using the same timeline rule as ADR-0009. It is empty when the hirer's minimum rounds exceed the
  worker's maximum, when the weekly hours do not fit, or when even the minimum rounds cannot fit
  by the hirer's latest acceptable date.
- **Templates are enumerated.** The default proposer drafts every ordered split of the
  deliverables into at most three milestones, for each feasible revision count, at the earliest
  and latest feasible due day. A local LLM can be used as the proposer instead.
- **Every draft is validated**: exact template fields (so no price), inside the ZOPA, the hirer's
  review window, and every deliverable exactly once in its order. A failed draft is re-generated
  up to three times; after that the deterministic enumerator is the fallback. A proposer that
  raises counts as a failed draft.
- **Empty ZOPAs go back through the engine's re-match edge.** The Option Generator is the
  Matching Engine's sink. It returns every incompatible pair at once, and the engine removes them
  and matches the whole market again. Only a clean match set gets shortlists.
- **POTE is one open round.** Each side ranks the drafted templates privately (ADR-0011).
  Multi-round negotiation is future work.
- **Placement.** The Option Generator is a standard-library module next to the runner and
  imports nothing from the engine, the consultants or the runner. It is not wired into the
  engine's policy-driven pipeline, whose consultants have no scope or timeline fields.

## Consequences

- Every result is reproducible. The hallucination guard is evaluated by injecting faults
  (price fields, out-of-bounds dates, malformed JSON, broken milestones) rather than depending on a
  model's behaviour. Each injected fault was caught and re-generated, and persistent faults fell
  back to the enumerator.
- With the scope and timeline stages off, 52 % of matched pairs have an empty ZOPA and are sent
  back. With both stages on, none are: the pre-match filters already removed those pairs, so the
  re-match edge only does work as a safety net.
- The pre-match filters use the hirer's posted date; the ZOPA uses the hirer's private latest
  date, which may be later. Some pairs the Option Generator would accept are therefore filtered
  out before matching, because the worker cannot see the hirer's private slack. The size of this
  loss has not been measured.
- The LLM proposer has been tested against a stand-in only, not a real model.
