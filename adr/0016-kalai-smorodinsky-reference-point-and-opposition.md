# ADR-0016: Kalai-Smorodinsky is the fairness reference; opposition measures how far it lies from the ideal

- **Status:** Accepted. **Corrected 2026-11-26:** decision 4 overstated the link between the rate
  and Kalai-Smorodinsky; see the Correction at the end. No code changes.
- **Date:** 2026-10-23
- **Decided by:** M
- **Code:** `outcome_space.py` (`utilities`, `pareto`, `kalai`, `opposition`, `opposition_min`,
  `ks_choice`), `option_generator.py` (`ks_point`, `select_spread`), `pricing_engine.py`
  (`Config.select`, `price_pair`), `gigos_market_runner.py` (`issue_importance`,
  `pair_domains`, `opposition_review`), `scripts/plot_outcome_space.py`

## Context

The thesis argues that a price-only gig market is a scenario of strong opposition and that
GIG-OS weakens it by adding contract issues. Baarslag (2016, Sect. 2.2) gives the measure: the
opposition of a scenario is the distance from the Kalai-Smorodinsky (KS) outcome to the point of
complete satisfaction (1, 1) (eq. 2.6), with KS the outcome whose two utilities are closest
(eq. 2.5). Nothing in the code computed it, and the two places that pick a "fair" option did so
by rules with no standing: the Option Generator took the middle of the frontier by list position,
and the Pricing Engine took the lowest sum of two ordinal ranks.

## Decision

1. **The measure.** For each matched pair, two outcome spaces: the posted terms with price as the
   only issue, and every template in the pair's structural ZOPA crossed with 21 price levels.
   Utilities are additive over price, delivery time, revision rounds and milestones, with each
   side's importances (price from the interview's cost / pay aspect, the rest from the contract
   questions), each issue scaled to [0, 1] over the space and each side's utility rescaled so its
   worst outcome is 0 and its best 1. KS is taken over the Pareto set (over all outcomes the
   argmin of |u_A − u_B| could be a dominated outcome). `evaluate` reports eq. 2.6 and, as a
   robustness check, Baarslag's alternative in his footnote: the minimum distance from any
   outcome to (1, 1).
2. **Additive utilities, not money.** If every issue is converted into money (as the
   price-for-terms answers do for pricing), money moves one-for-one between the parties, the
   normalised frontier stays the line u_A + u_B = 1, and the opposition is 0.707 whatever the
   options. Opposition can only weaken when the two sides weight the issues differently, which is
   what the additive model with elicited weights expresses. The money surplus is reported
   separately by the pricing rows.
3. **Selection.** The Option Generator's shortlist keeps both ends of the frontier (each side's
   ideal) and the KS option, computed on ranks scaled between each side's worst and best rank
   on the frontier. Among the options that clear their price ZOPA, the Pricing Engine selects the
   KS option in the additive utilities, with each option's total price as the price issue
   (`--select ks`, default; `--select rank-sum` keeps the earlier rule). The importances reach
   the Pricing Engine through its allow-list (`importance`).
4. **The rate is unchanged.** The rate of each option stays the split floor + β (ceiling − floor)
   of ADR-0014, the asymmetric Nash solution on that option. It equals the KS solution only when
   β = ½ (corrected 2026-11-26; see the Correction).
5. **Disagreement point.** As in Baarslag, utilities are normalised with the disagreement point at
   0. A BATNA-based disagreement point (the enclaves compute one) is a possible variant, not used.

## Consequences

- On 200 synthetic markets (5 × 5, seed 1, true weights) the opposition falls from 0.707 with
  price only to 0.452 with the GIG-OS options (elicited weights: 0.478; equal weights: 0.564).
  Part of the fall comes from milestones, an issue both sides prefer more of in this model;
  without it the opposition is 0.577, and with price and time only 0.607.
- The result depends on modelling choices that the thesis must state: additive utilities, the
  issue directions (a hirer wants earlier delivery and more rounds, a worker the opposite, both
  want more milestones), and that the price issue is ordinal within the space.
- `docs/thesis/outcome_space.png` shows one pair in both spaces (after Baarslag's Fig. 2.2).
- In the 8 × 8 example market, hirer H8's middle option changes from 3 revision rounds to 4 (the
  KS option). Matching figures and the Fisher-Nash rejections and contracts are unchanged; the
  midpoint baseline with price-for-terms answers moves from 32.8 % to 32.5 % rejected, because
  some shortlists now hold a different middle option.
- The opposition is computed from outside, with both sides' utilities, which only the Pricing
  Engine as neutral joint analyst could do in the protocol; the parties themselves never see the
  frontier (Baarslag, Sect. 2.2).

## Correction (2026-11-26)

Decision 4 first read: "On one option, money moves one-for-one, the frontier is a line, and KS
and Nash coincide: the split floor + β (ceiling − floor) of ADR-0014 is both." That holds only
for β = ½.

- **One option.** With the disagreement point at the zone's ends, the worker gains rate − floor
  and the hirer ceiling − rate, out of the same room c − f. The frontier is a line, and both
  sides' best possible gain is c − f.
- **Kalai-Smorodinsky** gives each side the same share of its best gain, so it lands at the
  midpoint, rate = floor + ½ (ceiling − floor). The symmetric Nash solution lands there too: on a
  line the two coincide.
- **The rate GIG-OS uses** is floor + β (ceiling − floor) with β = p_w / (p_w + p_ref) from the
  Fisher market (ADR-0014). That is the asymmetric Nash solution with bargaining power β for the
  worker, or equivalently a weighted KS solution with weights β and 1 − β. It is the standard
  (symmetric) KS solution only when β = ½, which is when the worker's Fisher price equals the
  market's average price.
- **What does not change.** Neither the code nor any result changes: the rate was always
  computed by the asymmetric split, and KS (decision 3) is still the rule that selects among the
  options that clear. Only the description of the rate was wrong.

Correct wording for the thesis: "On a single option the frontier is a line, where the symmetric
Nash and Kalai-Smorodinsky solutions coincide at the midpoint (β = ½); for other values of β the
rate is the asymmetric Nash solution, which shifts the split towards the side with more market
power."
