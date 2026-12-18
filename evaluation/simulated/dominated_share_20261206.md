# The 51 % dominated share: where it is reported and how it breaks down

Written 6 December 2026. Simulated round of 25 November 2026 (`upwork-2024:1`, pricing run
`P83df4ac1faf5b39`). Aggregates only: no pair, limit or importance is shown.

## Where the figure is reported

| Place | What it holds |
|---|---|
| `research_questions_20261125.md`, section A3 (and the same section in `research_questions_20261205.md`) | The sentence and the figure `selected_dominated_share = 0.5132` |
| `analytics_20261125.json`, `questions[2].figures.selected_dominated_share` | 0.513158 |
| `charts/C3_opposition.png` | The chart for A3 |
| Table `gigos_private.pair_opposition`, column `selected_dominated` | One row per priced pair (private) |
| `pricing_service/opposition.py` | How it is computed |
| `docs/adr/0048-...md`, `docs/adr/0074-...md` | What it means; the proposed change |

## What it measures

For each priced pair, the selected contract is placed among every template of the pair that meets
both RVs, each at 21 price levels. The contract counts as dominated when some outcome of that set
is better for both sides under their elicited importances.

It is an upper bound. A template is allowed any price level, including prices the rule would not
give it and prices at which it would not clear both RVs.

## Breakdown (recomputed from the snapshot of 25 November)

39 of 76 selected contracts are dominated (51.3 %).

**By which of the three offered options was selected**

| Selected option | Contracts | Dominated | Share |
|---|---|---|---|
| Hirer's end | 39 | 23 | 59 % |
| KS point on the ranks | 28 | 14 | 50 % |
| Worker's end | 9 | 2 | 22 % |
| All | 76 | 39 | 51 % |

**By the number of templates in the pair's domain** (range 3 to 150, median 37.5)

| Templates | Contracts | Dominated | Share |
|---|---|---|---|
| 10 or fewer | 7 | 0 | 0 % |
| 11 to 30 | 23 | 9 | 39 % |
| 31 to 60 | 19 | 9 | 47 % |
| More than 60 | 27 | 21 | 78 % |

**Distance to the point both sides want most, (1, 1)**

| Group | Contracts | Mean distance of the selected contract | Mean gap to the domain's KS point |
|---|---|---|---|
| Not dominated | 37 | 0.453 | 0.059 |
| Dominated | 39 | 0.467 | 0.066 |

## Reading

- The share rises with the size of the domain: the more templates a pair has, the more likely one
  of them, at some price, beats a shortlist of three. Pairs with ten templates or fewer have no
  dominated contract.
- Dominated contracts lie only slightly further from (1, 1) than the others (0.467 against 0.453).
  This suggests the gain available from a better option is small on average, but the size of the
  gain itself is not measured here.
- Every pair had three cleared options to select from.

## What is not measured

The exact share: each template at the rate the pricing rule gives it, and how much each side would
gain. That is step 1 of ADR-0074 (Proposed, not built).
