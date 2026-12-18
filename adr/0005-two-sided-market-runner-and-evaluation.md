# ADR-0005: A two-sided market runner, evaluated under hidden true preferences

- **Status:** Accepted
- **Date:** 2026-10-17
- **Decided by:** M (workflow); evaluation design and generator calibration proposed with the code
- **Code:** `gigos_market_runner.py` (`make-market`, `elicit`, `collect`, `match`, `review`,
  `evaluate`)

## Context

The first simulations scored each consultant against a fixed candidate pool. A simulated hirer
ranked pool workers and a simulated worker ranked pool gigs, so the two sides never referred to
each other and their output could not be fed to a matching engine. The thesis needs both a
walkthrough (a small market with real people in some seats) and a quantitative evaluation of what
elicitation error does to the matching.

## Decision

**Workflow.** A market directory holds public listings (`market.json`). Each participant's
consultant ranks the *other* side's listings; humans take seats with `elicit --as ID`, synthetic
personas fill the rest with `elicit --synthetic`. Each seat writes only its public vector to
`vectors/` and keeps its private state in `private/`. `collect` validates every vector (ids must
belong to the other side, capacities present) and builds `matching_input.json`. `match` runs the
engine, `review` applies the post-pricing check from ADR-0004. Human seats are never overwritten by
synthetic runs.

**Evaluation.** For each synthetic market, preference lists are built three ways: from the hidden
true weights, from elicited weights and from uniform weights (no elicitation). Matchings from the
elicited and uniform lists are judged under the *true* preferences: blocking pairs,
individual-rationality violations, pairwise stability and agreement with the true-preference
matching. Stability is judged by the runner's own check, independent of the engine.

**Generator calibration.** Skills come from three domains (data, web3, web) so overlap is
realistic. Deadlines are 7–21 days, lead times 2–10 days, and the outside option (market
reference, used for BATNA) is a typical rather than a strong alternative. The first calibration
produced markets that were too thin (about 1.9 of 5 hirers matched under true preferences); the
current one gives about 3.7.

## Consequences

Results over 500 synthetic 5 × 5 markets, scripted personas with rating noise σ = 0.5, hirers
proposing (identical across the reference, legacy and gigos engines):

| Judged under true preferences | True | Elicited | Uniform |
|---|---|---|---|
| Matching is stable | 100 % | 78 % | 52 % |
| Blocking pairs per market | 0 | 0.19 | 0.53 |
| Agents with their true-preference partners | 100 % | 93 % | 82 % |

- Elicitation halves instability relative to no elicitation, but about one market in five is
  still unstable under the true preferences. This is the headline evaluation metric.
- Elicitation pays off mainly in *ranking*. Which candidates are acceptable is decided mostly by
  hard constraints, so acceptable sets barely change with the weights.
- **Proposer side rarely matters in these markets.** Hirer- and worker-proposing gave different
  matchings in 11 of 2,000 markets at 5 × 5 and 14 of 500 at 20 × 20; the stable matching is
  almost always unique. The proposer-optimality argument needs markets with more overlapping
  preferences to show up in the numbers.
- The generator parameters are modelling choices and must be stated in the thesis.
- The midpoint price used by `review` and in the evaluation is a placeholder for Fisher pricing.
