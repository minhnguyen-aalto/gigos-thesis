# ADR-0048: The opposition of each priced pair is measured in the pricing pipeline (evaluation only)

- **Status:** Accepted (built, Phase 6 step 0).
- **Code:**
  - `pricing_service/opposition.py`;
  - `pricing_service/service.py` (`opposition_rows`, `record_opposition`, `verify`);
  - table `gigos_private.pair_opposition`;
  - CLI `python3 -m pricing_service opposition RUN`;
  - review sheet `Opposition (PRIVATE)` and the audit summary;
  - `test_opposition.py`.
- **Date:** 2026-11-11
- **Decided by:** M (Phase 6 plan v2, step 0), after checking the thesis claim that the Option Generator and the Pricing Engine move a negotiation from strong to weak opposition.

## Context

The thesis argues with Baarslag's (2016) opposition, opposition(Ω) = d(ω^Kalai, (1, 1)):
- legacy platforms negotiate on price only, which gives strong opposition;
- GigOS adds delivery time, revisions and milestones, which weakens it.

`outcome_space.py` implements the measure (ADR-0016), but only the file-based runner used it (`gmr.opposition_review`). The database pipeline (Phases 3–5) did not, so the thesis could not cite it from the real-data runs.

## Decision

1. **What pricing records.** For each pair in the market, pricing computes these with the importances it selects with:
   - **legacy:** the posted terms, with price as the only issue;
   - **GigOS:** every Phase 4 template that meets both RVs, at 21 price levels (the Option Generator's domain). The record holds its opposition and the closest outcome to (1, 1);
   - **selected:** the contract pricing selected (the KS option at its rate), placed in the same domain with the same scaling. The rate is put on the price axis from the lowest worker minimum to the highest hirer maximum over the templates. The record holds its distance to (1, 1) and whether some outcome of the domain is better for both sides.
2. **Evaluation only.** No price, selection, offer or pricing document changes. `verify` compares the rows when present, so a run priced before this ADR still replays (`same_opposition = None`). `pricing_service opposition RUN` adds the rows to such a run from its frozen market.
3. **Private rows, public means.** The rows come from enclave-held importances and limits, so they are stored in `gigos_private`. Only run-level figures go into `pipeline_runs.summary.opposition` and the audit.
4. **The shortlist alone is not measured.** Over 3 options, each side's 0–1 rescaling makes the measure jump between 0 and 1 (`baseline:5`: mean 0.52, 34 % of pairs exactly 0), so it is not meaningful there.

## Results

| Run | Pairs | Legacy | GigOS (KS) | GigOS closest | Selected contract | Selected beaten for both |
|---|---|---|---|---|---|---|
| `baseline:4` (P3edc0d1898b4c47) | 8 | 0.707 | 0.436 (0.24–0.58) | 0.428 | 0.518 | 4 of 8 |
| `baseline:5` (P8d5b27aea4faac2) | 73 | 0.707 | 0.409 (0.25–0.64) | 0.396 | 0.471 (0.29–0.77) | 38 of 73 |

Both runs replay with `same_opposition = True`.

- **The claim holds in direction.** Every pair has weaker opposition in the GigOS domain than with price only: 73 of 73, and 8 of 8.
- **It does not hold in degree.** Opposition falls by about 0.3, not to 0, because price still pulls the two sides apart. "Neutralising" overstates it.
- **The selected contract sits further from (1, 1) than the domain's KS point:** 0.47 against 0.41, closer in only 5 of 73 pairs, and in 1 pair further than the price-only KS point.
- **The selection is Pareto-optimal among the offered options, not over the whole domain.** In up to 38 of 73 pairs some template at some price is better for both sides. That is an upper bound, because such a template may not clear both RVs at that price.
- **Two causes:**
  - the shortlist is taken from the private ranks before pricing;
  - the wage is the Fisher-Nash wage, chosen for the market, not for this pair's efficiency.

## Consequences

- The thesis can cite opposition figures from the pipeline (`pipeline_runs.summary.opposition`), recomputable with `verify`.
- Suggested thesis wording: "reduces the opposition of the negotiation scenario (on the prototype data from 0.71 for the price-only scenario to 0.41 on average); the Pricing Engine prices each option at its Fisher-Nash wage and selects the Kalai-Smorodinsky option among them, which is Pareto-optimal among the offered options."
- If whole-domain efficiency matters, the place to act is the shortlist (Phase 4: rank after pricing, or shortlist from the priced Pareto front). That is a design question for later and changes no result now.
