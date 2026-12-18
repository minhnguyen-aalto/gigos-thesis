# Normalisation test of the KS selection (P83df4ac1faf5b39)

76 priced pairs. Reproduction of the stored selection under the current rule: all pairs match.

| | current | V1 (same 3, full-set scale) | V2 (Pareto front of the full set) |
|---|---|---|---|
| offer 1's role in the shortlist | hirer_end 39 / ks 28 / worker_end 9 / outside 0 | hirer_end 41 / ks 23 / worker_end 12 / outside 0 | hirer_end 20 / ks 9 / worker_end 7 / outside 40 |
| lean on the full-set scale (u_h > u_w / u_w > u_h / equal) | hirer 35 / worker 27 / equal 14 | hirer 35 / worker 26 / equal 15 | hirer 38 / worker 22 / equal 16 |
| mean utility hirer / worker (full-set scale) | 0.8795 / 0.8695 | 0.8879 / 0.8764 | 0.8972 / 0.8879 |
| utility gain over posted terms, hirer / worker (A9 measure) | 0.4757 / 0.35 | 0.4721 / 0.3541 | 0.4827 / 0.3471 |
| worker's share of the money surplus | 0.5485 | 0.5474 | 0.5493 |
| dominated share (A3 measure) | 0.5132 | 0.4737 | 0.4474 |
| pairs whose selection differs from current | 0 | 24 | 48 |

## Where A9's utility gain comes from (current rule, the report's own scale)

| Issue | hirer: gain | hirer: importance | worker: gain | worker: importance |
|---|---|---|---|---|
| price | +0.1053 | 0.237 | +0.1435 | 0.258 |
| time | +0.0255 | 0.260 | +0.0190 | 0.225 |
| revisions | +0.0896 | 0.257 | -0.0524 | 0.243 |
| milestones | +0.2471 | 0.247 | +0.2745 | 0.275 |
| **total** | **+0.4675** | | **+0.3846** | |

Chosen contract against the posted terms, mean over pairs: due day -1.08 days (49% of pairs earlier), revision rounds +0.39, milestones +2.00, review days +1.03 (review days are not an issue in the utilities). Gain = importance × (scaled value of the chosen contract − that of the posted terms at the side's own limit); the issues sum to A9's gain.

Feasible set: every Phase 4 template meeting R1, priced at its own Fisher-Nash rate and cleared. Under V2 the selection is on the Pareto front of that priced set; A3's dominated share uses ADR-0048's domain, where every template may take any of 21 price levels, so a V2 selection can still be dominated there (an upper bound). The A9 gains here use one scale for all rules (posted terms and the feasible set), so the current rule's values differ slightly from the report's A9. Read-only what-if: the pipeline's rule is unchanged.
