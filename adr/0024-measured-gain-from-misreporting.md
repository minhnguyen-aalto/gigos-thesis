# ADR-0024: The gain from misreporting is measured per channel, and the claim is made per channel

- **Status:** Accepted (measurement only; no pricing change yet).
- **Date:** 2026-11-05
- **Decided by:** M
- **Code:** `scripts/simulate_misreport.py`, `test_simulate_misreport.py`

## Context

The thesis claimed that the Fisher market's Nash equilibrium stops anyone gaining by feigning.
Adsul et al. (2010) show the opposite for the plain Fisher market: a buyer (here, a job's hirer) can gain by
misreporting its utilities, truthful reporting is not an equilibrium, and the truthful outcome is
only one Nash equilibrium of the reporting game (their Corollary 1). Full incentive compatibility
is also out of reach for the rest of GIG-OS: no stable matching is strategy-proof for both sides
(Roth 1982), and no bilateral price rule is efficient, individually rational, budget-balanced and
incentive-compatible at once (Myerson and Satterthwaite 1983). So the system cannot make
truthful reporting optimal everywhere, and the honest claim has to be made per channel: per kind
of report a person makes.

## Decision

1. **Five channels.** The ranked list (who is matched), the hirer's utilities (the Fisher prices,
   so β), the limits and price-for-terms steps (the ends of each zone of agreement), the
   importances (which option is selected) and, under ADR-0022, the pick.
2. **Measure, one liar at a time.** For every seat in a synthetic market and every lie in a fixed
   set, everyone else stays truthful; the pipeline is matched and priced again, and the outcome is
   scored with the seat's true limits and preferences. The gain is the seat's true euro surplus
   (its true ceiling for the option minus the rate, or the rate minus its true floor, times the
   hours) with the lie minus without it. A contract outside the seat's true limit counts as lost.
3. **Lies tried.** List: swap the top two, keep only the top one or two. Utilities (hirers): the
   partner's halved or cut to a fifth, lowered only as far as the list order allows, the others
   doubled, all made equal. Limits: shaded by 5, 10 or 20 %; price-for-terms steps set to zero.
   Importances: all or none on price. The pick is not measured (it only raises one option to the
   seat's best-rated, and with choice off it plays no part).
4. **What it is.** An upper bound on what one person could gain: the liar knows every other
   report and tries every lie in the set. Real participants see no other report (those stay in
   the enclaves) and answer an interview rather than typing numbers. Lies by groups are not
   measured.
5. **No pricing change yet.** What to change, if anything, is decided from these numbers.

## Results

30 markets of 6 x 6 and of 10 x 10, 10 of 20 x 20; seed 1. "Matched" are seats with a contract
when everyone is truthful (about a third of seats). "Pays" is the share of matched seats with at
least one lie that gains €1 or more. Gains are per matched seat (its best lie, 0 if none pays);
"median share" is the best gain over the truthful surplus. Mean truthful surplus: about €600-740
per matched hirer, €970-1,000 per matched worker.

| Channel | Role | Pays (6 / 10 / 20) | Mean gain € (6 / 10 / 20) | Median share (6 / 10 / 20) |
| --- | --- | --- | --- | --- |
| Limits | hirer | 98 / 99 / 97 % | 386 / 412 / 422 | 46 / 55 / 61 % |
| Limits | worker | 98 / 99 / 94 % | 209 / 251 / 206 | 21 / 31 / 25 % |
| Utilities | hirer | 53 / 71 / 63 % | 136 / 103 / 85 | 5 / 8 / 3 % |
| Importances | hirer | 45 / 36 / 29 % | 73 / 42 / 41 | 0 / 0 / 0 % |
| Importances | worker | 62 / 53 / 45 % | 100 / 96 / 84 | 3 / 1 / 0 % |
| List | hirer | 33 / 14 / 6 % | 33 / 23 / 22 | 0 / 0 / 0 % |
| List | worker | 27 / 32 / 18 % | 6 / 69 / 7 | 0 / 0 / 0 % |

- **Limits are the large channel.** Almost every matched seat gains by shading its limit; a
  hirer who reports a maximum 10 % below its true one gains about €190-200 on average, and the
  gain does not fall with market size. Shading is rarely punished: 1-6 % of the shading lies
  lose the contract. This is the Myerson-Satterthwaite trade-off made visible: the split
  rewards whoever moves its end of the zone.
- **Utilities pay, but less as markets grow.** The mean gain falls from €136 to €85 per matched
  hirer between 6 x 6 and 20 x 20, as the large-market argument predicts. A lie that keeps the
  list order (the partner's utility lowered only to just above the next one) gains €15, €11 and
  €8: tying the Fisher utilities to the ranked list would remove about 90 % of this channel.
- **Lists hardly pay.** No hirer got a better partner by misordering its list, except 3 of 861
  lies at 10 x 10 where the swap happened to undo an elicitation error (the list follows the
  elicited, not the true, preferences). The euro gains on lists come through prices: a shorter
  list removes edges from the Fisher market. A third to a quarter of list lies cost the liar.
- **Importances pay moderately** by steering which option is selected; the gain falls with size.

## Consequences

- The thesis claims, per channel: hirers' lists are strategy-proof for the partner; workers'
  lists and hirers' utilities give gains that fall with market size; importances give moderate
  gains; limits give large gains that do not fall, which is the bilateral-trade limit.
- The next decision is about the limits channel, the only large one. Options: a price rule less
  sensitive to a party's own report (with fewer trades), making a stated limit costly to shade
  (for example, binding it to matching or to the escrow), or stating it as a limitation.
- The utilities channel can be narrowed cheaply by requiring the Fisher utilities to follow the
  ranked list's order, or closed by computing Fisher prices from public inputs.
- `results/` is git-ignored; the numbers above are re-created with
  `python3 scripts/simulate_misreport.py --markets 30 --size 6 10` and
  `--markets 10 --size 20` (about 4 and 7 minutes).

## Amendment (2026-11-12): the price rule against manipulability (sub-question 1)

The option named above, "a price rule less sensitive to a party's own report (with fewer trades)", is now measured.
- `scripts/simulate_misreport.py --rule fisher` prices every run (the truthful one and every lie) at the Fisher price itself. The default `fisher-nash` splits each option's price ZOPA.
- The truthful run's feasibility is reported beside the gains: the pairs matched before pricing, the contracts both sides would sign under their true limits, and the joint true surplus.
- The same 20 markets per size (seed 1) under both rules, one liar at a time, scored under the truth:

| Size | Rule | Contracts / matched pairs | Joint true surplus | A limit lie pays (hirers / workers) | Mean best limit gain € (h / w) | Any lie pays (h / w) |
| --- | --- | --- | --- | --- | --- | --- |
| 6×6 | fisher-nash | 35/40 (88 %) | €57,628 | 97 % / 97 % | 124 / 58 | 100 % / 97 % |
| 6×6 | fisher | 21/40 (52 %) | €37,550 | 48 % / 16 % | 42 / 11 | 81 % / 37 % |
| 10×10 | fisher-nash | 69/82 (84 %) | €113,613 | 96 % / 93 % | 141 / 63 | 97 % / 96 % |
| 10×10 | fisher | 29/82 (35 %) | €65,656 | 7 % / 9 % | 5 / 4 | 59 % / 43 % |

**Reading.**
- **The price of resisting manipulation of limits.** The Fisher price uses a party's stated limit only as the acceptability test, so shading it rarely pays (7–9 % at 10×10, against 93–96 % under the Nash split). It signs fewer than half as many contracts, though (35 % against 84 % of matched pairs), and loses **42 % of the joint true surplus** (€65,656 against €113,613). The gap grows with market size.
- **This is the strategic side of sub-question 1.** The Nash split is what makes the protocol feasible (most matched pairs get a price both accept), and it is what makes limits worth shading. No rule tried gets both.
- **Other channels.** Lists, utilities and importances still pay for 37–81 % of matched seats under either rule: they act through the matching and the option selection, not the price. Prices alone do not make the protocol strategy-proof.
- **The design keeps fisher-nash.** The loss of contracts under the Fisher price is larger than the gains from shading (a mean best limit gain of €141 per hirer against about €1,650 of joint surplus per contract at 10×10). Shading stays a stated limitation, with the remedies above (a costly stated limit, binding it to the escrow) as future work.
- **Size 20:** too slow for the sandbox that built it; re-create on a laptop with `--markets 20 --size 20 --rule fisher-nash` and `--rule fisher`, a few minutes each.
- **Results:** `results/misreport-rules/<rule>-<size>.json` (git-ignored). Run each size on its own: the seeds are drawn per run, so `--size 6 10` in one run gives size 10 other markets than `--size 10` alone.

