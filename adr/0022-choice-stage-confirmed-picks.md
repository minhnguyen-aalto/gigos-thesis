# ADR-0022: A choice stage lets each person confirm a favourite among the priced options

- **Status:** Accepted (phase 1: log only; the pick feeds the selection rule, never the contract).
- **Date:** 2026-11-04
- **Decided by:** M
- **Code:** `pricing_engine.py` (`CHOICES`, `Config.choice`, `predicted_picks`, `promote`,
  `select_option`, `price_pair`), `gigos_market_runner.py` (`seat_choosers`, `human_pick`,
  `synthetic_pick`, `report_choices`, `add_choice_args`), `scripts/simulate_choice.py`

## Context

The Kalai-Smorodinsky rule (ADR-0016) selects among the cleared options using each side's
importances for price, delivery time, revisions and milestones. Those importances come from the
interview (ADR-0007, ADR-0015). Two problems follow. People construct preferences when they face
concrete options and do not report them reliably in the abstract, so the elicited weights can be
wrong. And the trade-offs only exist once the Option Generator has produced options, so the
interview cannot ask about them directly. Requirement R1 (Problem Analysis) needs the options to
reflect what each side values.

## Decision

1. **Ask after pricing.** Once the Pricing Engine has priced the options, a seat sees the
   options that cleared, each with its rate, hours, price and terms, and names the one it
   prefers (`price --choice confirm`). Nothing is asked when fewer than two options cleared.
2. **A pick is a rating, not a veto.** The picked option becomes that seat's best-rated one
   (utility 1.0 under `ks`; rank 1 under `rank-sum`). The selection rule then runs over all
   cleared options, so a pick can never force the contract. If both sides pick different
   options, the rule still looks for the balanced point. An early version forced the picked
   option; that would have overridden the compromise the thesis argues for, so it was dropped.
3. **Abstaining falls back to the model.** A seat that gives no pick is treated as picking its
   model-predicted favourite (`predicted_picks`; ties go to the cheaper option for the hirer,
   the dearer for the worker, then to the option id).
4. **Modes.** `off` (default, unchanged), `model` (each side's favourite is its own model's
   best option, which cannot change the outcome and is the control), `confirm` (people are asked
   through the enclave; personas choose by a logit over their hidden true importances, with
   `--choice-noise`, 0 meaning argmax).
5. **Privacy.** Picks are private. They go to `private/choices.json`, never to `pricing.json`.
   Each prompt shows only the option's own public terms and the price the seat would pay or be
   paid, and the pricing module still imports only the standard library and `outcome_space`.
6. **Phase 1 is log only.** The pick does not update the stored importances. Whether to learn
   from the pick (a belief update or a MAPE-K step) waits for the survey to show how noisy real
   picks are.

## Simulation (upper bound)

`scripts/simulate_choice.py`: 200 synthetic markets of 6 x 6, seed 1, 343 pairs with two or more
cleared options, every selected option scored under the true importances. The picks come from
the same hidden truth as the score, so this is the most a confirmation step could recover, not
evidence about people.

| mode | joint utility | worse-off side | = true KS | moved | better / worse | gain ± se |
| --- | --- | --- | --- | --- | --- | --- |
| off | 1.317 | 0.418 | 82.2 % | 0 % | 0 / 0 | 0 |
| confirm, noise 0 | 1.373 | 0.450 | 86.0 % | 3.8 % | 13 / 0 | +0.056 ± 0.017 |
| confirm, noise 0.1 | 1.370 | 0.447 | 85.7 % | 3.5 % | 12 / 0 | +0.053 ± 0.016 |
| confirm, noise 0.3 | 1.359 | 0.438 | 82.5 % | 6.7 % | 12 / 10 | +0.042 ± 0.017 |
| confirm, noise 1 | 1.249 | 0.347 | 65.6 % | 25.9 % | 24 / 50 | −0.067 ± 0.021 |

## Consequences

- The gain is small (the elicited weights are already right for 82 % of pairs) and it shrinks as
  picks get noisier. A very noisy pick (noise 1) makes outcomes worse than the model alone.
  Whether the stage helps with real people therefore depends on how consistent real picks are.
- The survey (Part C in `docs/evaluation/human-parser-test-set.md`) measures that: the pick
  against the model's prediction from the Part B importances, and against a one-in-three chance.
- The number of questions per person rises by one per pair with two or more cleared options.
- Not built: learning from picks, a pick among options that did not clear, a ranking instead of
  a single pick.
