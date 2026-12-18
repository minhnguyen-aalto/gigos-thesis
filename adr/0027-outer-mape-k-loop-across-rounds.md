# ADR-0027: An outer MAPE-K loop learns across rounds: importances from picks, reliability from outcomes, behind an assessment gate

- **Status:** Accepted (built; results below).
- **Date:** 2026-11-05
- **Decided by:** M
- **Code:** `llm_elicitation_enclave_v3.py` (belief update from picks),
  `gigos_market_runner.py` (`adapt`, reliability estimates, returning seats, `deliver
  --worker-risk`), `knowledge_graph.py` (`delivery_record`, the arbiter's split),
  `scripts/simulate_adaptation.py` (variants and the gate), tests

## Context

GIG-OS already runs a MAPE-K loop inside each round: the interview monitors and analyses, the
matching and pricing engines plan, the contracting engine and the escrow execute, and the re-match
(ADR-0004, ADR-0014) and re-price (ADR-0023) loops feed failures back within the round. The
knowledge graph (ADR-0020) is the Knowledge. Nothing carries what a round taught into the next one:
the importances stay as the first interview left them, and every worker is ranked as if no
contract had ever been delivered.

The design (C4 dynamic view, MAPE-K pseudocode lines 18-25) closes that loop across rounds. Three
findings shape what it may learn:

- One noisy pick can make an outcome worse (ADR-0022 simulation, noise 1); picks averaged over
  rounds should not.
- Ranking on a track record concentrates work and costs newcomers (ADR-0025: credentials at credit
  0.8 raise the top tenth's share from 73 % to 79 % and cut newcomers' from 28 % to 22 %).
- Price limits are the channel where misreporting pays (ADR-0024); a loop that moved a person's
  limit after refusals would make refusing a strategy.

## Decision

1. **Monitor (per round).** Each seat's picks among the cleared options (private, the enclave's
   own log, ADR-0022); refusals at signing (ADR-0023); and each locked contract's public outcome:
   resolved on time, late, disputed (with the arbiter's split), or slashed.
2. **Learn importances from picks, inside each enclave (private).** After each round, each pick
   updates the person's Beta beliefs over price, time, revisions and milestones: for every issue
   on which the picked option beats an option not picked, a small pseudo-observation in favour of
   that issue's importance, and against it where the picked option is worse. The step size η is
   small (one pick weighs less than one interview answer), so a noisy pick moves little and a
   consistent pattern moves a lot. Nothing leaves the enclave; the next round's selection reads
   the updated importances as it reads the elicited ones now.
3. **Advise, never change, limits.** When a person's stated limit left them without a contract in
   a round where options cleared for others, the enclave says so ("your maximum was below every
   rate that cleared"). Only the person changes the limit.
4. **Learn worker reliability from public outcomes (central).** Per worker, a Beta posterior over
   "delivers on time and undisputed", from the outcomes the escrow emits (a dispute counts by the
   arbiter's split, so a hirer cannot damage a worker by disputing alone). Hirers' rankings
   multiply a candidate's utility by an estimate of that reliability.
5. **Explore, so newcomers are uncertain rather than bad.** The estimate used in the ranking is
   optimistic: the posterior mean plus κ times its standard deviation, capped at 1. A worker with
   no history gets the benefit of the doubt; evidence narrows it. κ = 0 is the plain posterior
   mean (exploitation only), the comparison that shows what exploration buys.
6. **Assessment gate for the loop's own settings.** A change to η or κ (the loop's only tunable
   settings) applies only if, on a fixed set of held-out benchmark markets, the share of the
   optimum does not fall and the newcomers' share does not fall by more than a stated tolerance.
   The gate logs each decision. Nothing on chain changes; contract upgrades stay a manual decision.
7. **Make the simulation able to show reliability.** Today every contract has the same delivery
   risk (`DeliveryModel`), so there is nothing to learn. Each synthetic worker gets a hidden
   reliability that scales its chance of being late, abandoning and being disputed (the market
   averages stay as now, so earlier results keep their meaning when it is off).

## How it is tested

Repeated-rounds markets as in ADR-0025, with one change: hirers persist across rounds as workers
do (same hidden preferences, a new job each round), so their enclaves have picks to learn from.
10 rounds, 10 markets per shape, 10 × 10 and 10 × 30, `--choice confirm` with personas picking
from their true importances with noise.

| Variant | Learns importances | Reliability in ranking | Exploration |
| --- | --- | --- | --- |
| Off (GIG-OS today) | no | no | no |
| Importances | yes | no | no |
| Reliability, exploit | no | yes | κ = 0 |
| Reliability, explore | no | yes | κ > 0 |
| Full loop | yes | yes | κ > 0 |

Measured per round and over the rounds:

- **Importance error:** the distance between each seat's importances in use and its true ones;
  it should fall over the rounds when picks are informative and stay flat when they are noise
  (run at pick noise 0.1, 0.3 and 1).
- **Realised surplus:** the share of the full-information optimum under the true limits,
  counting a contract that does not end RESOLVED as lost.
- **Failed contracts:** share not resolved (late, abandoned, slashed) or disputed.
- **Access:** newcomers' share of contracts, the top tenth's share, workers never hired.

Expected trade-off before the runs: reliability with κ = 0 lowers failures but concentrates work
like the reputation auction; exploration should keep most of the failure reduction while
restoring the newcomers' share. (The Results confirm the lower failures and the newcomers' gain
from exploration; κ = 0 did not concentrate work in these markets.) The gate's runs show whether a proposed η or κ
would have been accepted.

## What stays out

- Changing any stated limit, reservation value or BATNA automatically, or learning limits from
  refusals or past prices (item 3 is advice only).
- Learning one person's private preferences from another person's data; only public outcomes are
  pooled centrally.
- Any on-chain upgrade, governance or automatic change to the contracts.
- The LLM in the outer loop: analysis is Bayesian updating and counting, not language.
- DIDs, real ZKP verification and an automated keeper network (future work, as before).
- Credentials in the ranking (ADR-0025) stay off; reliability replaces them as the outcome signal,
  with exploration that credentials lack.

## As built

- **Pick learning is error-driven** (`learn_from_pick`): a pick moves the beliefs only when the
  current importances would have picked a different option. Then, per issue, the picked option's
  advantage over the predicted favourite (scaled to the issue's range) is added to that issue's
  Beta as a pseudo-observation of weight η. A first version that added evidence on every pick
  drifted towards whichever issue varied most across options; the error-driven rule does not.
  Offline check, one seat, 20 picks at noise 0.1, η = 1: the importance error falls from 0.139
  to 0.087.
- **Reliability** (`reliability_estimates`): per worker a Beta with a prior at the pooled market
  rate m (strength 2), updated by the worker's delivery record (on time and undisputed = 1;
  disputed = the arbiter's worker share; late or slashed = 0). The estimate is min(1, mean + κ·sd)
  and the ranking multiplies the hirer's utility for that worker by estimate / m, so an average
  worker keeps its utility and only the differences move the ranking. **Amended by
  [ADR-0061](0061-reliability-factor-relative-to-a-newcomer.md):** that holds only at κ = 0; the
  factor is now estimate / a newcomer's estimate, so κ > 0 no longer lifts every factor. The
  tables below were measured with estimate / m. The factor is public, on
  the listing (`reliability_factor`).
- **Hidden delivery risk** per synthetic worker, uniform on [0.2, 1.8], scales the chance of
  being late, abandoning and being disputed; the mean is 1, so `deliver` without `--worker-risk`
  behaves as before.
- **Limit advice** is a message in the seat's private `adaptation.json`; no limit is changed.
- **Returning seats** keep their updated beliefs from round to round instead of being
  re-interviewed.
- The command is `adapt --market --eta --kappa --importances on|off --reliability on|off`; with
  both off GIG-OS is as before.

## Results under ADR-0061 and ADR-0062 (re-run 2026-11-12)

The reliability factor is now relative to a newcomer's estimate (ADR-0061). The hirer's enclave rescales its candidates' factors to average 1 per job (ADR-0062), so the factors only reorder. The same commands and seeds as below were used: `Off` and `Importances` read no factor and reproduce the first figures exactly.

Pick noise 0.3, η = 1, κ = 1:

| Shape | Variant | Imp. error 1st → last | Realised | Failed | Contracts | To newcomers | Top 10 % |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10 × 10 | Off | 0.100 → 0.100 | 79 % | 8 % | 3.55 | 14 % | 36 % |
| 10 × 10 | Reliability, κ = 0 | 0.100 → 0.100 | 77 % | 7 % | 3.52 | 15 % | 31 % |
| 10 × 10 | Reliability, explore | 0.100 → 0.100 | 79 % | 5 % | 3.50 | 16 % | 32 % |
| 10 × 10 | Full loop | 0.100 → 0.101 | 80 % | 7 % | 3.46 | 15 % | 33 % |
| 10 × 30 | Off | 0.092 → 0.092 | 72 % | 8 % | 5.36 | 23 % | 48 % |
| 10 × 30 | Reliability, κ = 0 | 0.092 → 0.092 | 70 % | 6 % | 5.37 | 24 % | 48 % |
| 10 × 30 | Reliability, explore | 0.092 → 0.092 | 71 % | 6 % | 5.39 | 26 % | 45 % |
| 10 × 30 | Full loop | 0.092 → 0.092 | 71 % | 6 % | 5.39 | 26 % | 45 % |

Pick noise sweep, 10 × 30, full loop (`Off` and `Importances` as below):

| Noise | Imp. error 1st → last | Realised | Failed | To newcomers | Top 10 % |
| --- | --- | --- | --- | --- | --- |
| 0.1 | 0.096 → 0.093 | 71 % | 5 % | 24 % | 46 % |
| 1 | 0.096 → 0.108 | 73 % | 7 % | 24 % | 45 % |

Assessment gate, run as below (4 held-out 10 × 30 markets, 8 rounds, current η = 1, κ = 1):

| Proposal | Realised | Newcomers | Decision |
| --- | --- | --- | --- |
| η = 2, κ = 1 | 69 % → 69 % | 28 % → 28 % | Accepted |
| η = 1, κ = 0 | 69 % → 71 % | 28 % → 23 % | Rejected: newcomers' share falls |
| η = 1, κ = 2 | 69 % → 70 % | 28 % → 26 % | Rejected: newcomers' share falls |

**What changed against the first figures.**
- **The cost in surplus mostly disappears.** With exploration (κ = 1), the full loop realises 80 % against 79 % without the loop at 10 × 10, and 71 % against 72 % at 10 × 30. The first rule had 77 % and 70 %.
  - The first rule's 2–3 points of lost surplus came largely from the inflated factors. Those let riskier workers past the BATNAs.
- **Failures still fall.** They drop from 8 % to 5–7 %, as before.
- **Exploration still keeps access.** At 10 × 30, newcomers' share rises from 23 % to 26 % and the top tenth's share falls from 48 % to 45 %. These are the same as before.
- **κ = 0 now loses on access, not on surplus.** It realises more (71 %) but cuts newcomers' share by 5 points. The gate rejects it on the newcomers' criterion. κ = 2 is rejected the same way, and κ = 1 stays.
- **Learning from picks is unchanged:** little movement, and drift when picks are noise.
- **Overall:** under this rule the loop is close to neutral on surplus. It still lowers failures and widens access.
- **Not the same evidence as the database check.** The database check (ADR-0060, ADR-0062) judges one SIMULATED round on `baseline:5`, not the ten rounds used here.

## Results as first measured (factor = estimate / m; history)

Repeated-rounds markets, 10 rounds, 10 markets per shape, `--choice confirm`, personas picking
with noise. Realised = the surplus (under the true limits) of the contracts that end RESOLVED, as a share
of the full-information optimum; a late, abandoned or slashed contract counts as lost, a disputed
one that the arbiter resolves still counts. Failed = contracts not resolved, or disputed.
Importance error = half the L1 distance between the normalised importances in use and the true
ones, in round 1 and round 10.

Pick noise 0.3, η = 1, κ = 1:

| Shape | Variant | Imp. error 1st → last | Realised | Failed | Contracts | To newcomers | Top 10 % |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 10 × 10 | Off | 0.100 → 0.100 | 79 % | 8 % | 3.55 | 14 % | 36 % |
| 10 × 10 | Importances | 0.100 → 0.101 | 79 % | 8 % | 3.56 | 14 % | 35 % |
| 10 × 10 | Reliability, κ = 0 | 0.100 → 0.100 | 78 % | 6 % | 3.45 | 15 % | 33 % |
| 10 × 10 | Reliability, explore | 0.100 → 0.100 | 78 % | 7 % | 3.65 | 15 % | 32 % |
| 10 × 10 | Full loop | 0.100 → 0.101 | 77 % | 7 % | 3.66 | 15 % | 32 % |
| 10 × 30 | Off | 0.092 → 0.092 | 72 % | 8 % | 5.36 | 23 % | 48 % |
| 10 × 30 | Importances | 0.092 → 0.091 | 72 % | 8 % | 5.36 | 23 % | 48 % |
| 10 × 30 | Reliability, κ = 0 | 0.092 → 0.092 | 69 % | 5 % | 5.34 | 24 % | 48 % |
| 10 × 30 | Reliability, explore | 0.092 → 0.092 | 70 % | 6 % | 5.49 | 26 % | 45 % |
| 10 × 30 | Full loop | 0.092 → 0.091 | 70 % | 6 % | 5.49 | 26 % | 45 % |

Pick noise sweep, 10 × 30:

| Noise | Variant | Imp. error 1st → last | Realised | Failed | To newcomers | Top 10 % |
| --- | --- | --- | --- | --- | --- | --- |
| 0.1 | Off | 0.096 → 0.096 | 71 % | 7 % | 20 % | 46 % |
| 0.1 | Importances | 0.096 → 0.093 | 71 % | 7 % | 20 % | 46 % |
| 0.1 | Full loop | 0.096 → 0.093 | 70 % | 7 % | 23 % | 45 % |
| 1 | Off | 0.096 → 0.096 | 71 % | 7 % | 20 % | 46 % |
| 1 | Importances | 0.096 → 0.106 | 72 % | 7 % | 20 % | 46 % |
| 1 | Full loop | 0.096 → 0.107 | 70 % | 6 % | 24 % | 43 % |

Assessment gate: 4 held-out 10 × 30 markets, 8 rounds, current setting η = 1, κ = 1, tolerance
2 points on the newcomers' share:

| Proposal | Realised | Newcomers | Decision |
| --- | --- | --- | --- |
| η = 2, κ = 1 | 69 % → 70 % | 27 % → 27 % | Accepted |
| η = 1, κ = 0 | 69 % → 65 % | 27 % → 28 % | Rejected: realised share falls |
| η = 1, κ = 2 | 69 % → 68 % | 27 % → 26 % | Rejected: realised share falls |

What this shows:

- **Learning importances from picks does little in a market.** A seat picks only in rounds where
  it signs a contract with two or more cleared options, so over ten rounds most seats make only a
  few picks; the error moves by at most 0.003 at low noise, and rises (0.096 → 0.106) when picks
  are noise. The offline check shows the rule itself learns when picks are frequent; in the
  market the evidence is too thin. Realised surplus does not change.
- **Reliability lowers failures and costs some surplus.** At 10 × 30 the failed share falls from
  8 % to 5-6 %; realised surplus falls by 2-3 points, because the ranking now trades fit and
  price for reliability and some well-matched but risky pairs are no longer formed. At 10 × 10,
  with fewer alternatives, both effects are smaller.
- **Exploration is what keeps access.** κ = 0 alone does not concentrate work here (48 % top
  tenth, as without the loop), but exploration lowers the top tenth's share from 48 % to 45 %,
  raises newcomers' from 23 % to 26 % and signs slightly more contracts. It also recovers one
  point of realised surplus over κ = 0. This is the opposite of credentials in the ranking
  (ADR-0025), which raised concentration.
- **The gate works as intended.** It rejected both pure exploitation (κ = 0, −4 points) and more
  optimism (κ = 2, −1 point and fewer newcomers), and accepted a larger step size that did no
  harm.
- **Overall the loop is a trade-off, not a welfare gain:** fewer failed contracts and better
  access for newcomers, for about 2 points of realised surplus. It stays behind a switch (off by
  default); the thesis reports it as what self-adaptation buys and costs under this model.

Limits: the delivery risk is synthetic and independent of skill; picks are simulated from true
importances; ten rounds is short for a track record; no strategic behaviour towards the loop
(for example, newcomer identities to reset a poor record) is modelled.

## Consequences

- The design's feedback arrow becomes code that can be measured, and the thesis can report what
  self-adaptation buys and costs, not only describe it.
- The loop is off by default; `adapt` with both parts off leaves GIG-OS as before, and all earlier
  results stand.
- Noisy picks make the importance update drift (noise 1: error 0.096 → 0.106); with real people
  the step size should stay small and pass the gate.
- A worker with a poor record could re-enter as a newcomer to reset it; identity (DIDs) is future
  work, as before.
