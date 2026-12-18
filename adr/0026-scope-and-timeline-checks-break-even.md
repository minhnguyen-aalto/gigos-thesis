# ADR-0026: The scope and timeline checks are judged by the contracts they leave, not by matched pairs

- **Status:** Accepted. The stages stay as hard filters (decided by M, 5 November 2026).
- **Date:** 2026-11-05
- **Decided by:** M
- **Code:** `scripts/simulate_stages.py`, `test_simulate_stages.py`

## Context

ADR-0008 and ADR-0009 report that without the scope and timeline stages about half of matched
pairs have a scope conflict and over a third miss their date, and none do with the stages. Both
figures needed a closer look before they could carry a thesis claim:

- They are the generator's arithmetic. Revision rounds of 0-4 for jobs and limits of 0-4 for
  workers, drawn independently, conflict with probability 10/25 = 40 %; unpaid tests in 25 % of
  jobs, refused by 70 % of workers, add 17.5 %; together 1 − 0.6 × 0.825 = 50.5 %.
- The 0 % holds by construction: the stage rejects pairs by the same rule that counts conflicts,
  applied to limits people state.
- They count pairs at the matching step. After matching, the Option Generator's structural ZOPA
  checks revision rounds and schedules again and sends an incompatible pair back for a re-match,
  so most of those conflicts never reach a contract, with or without the stages.
- The delivery simulation does not make a conflicting contract more likely to fail, so the cost
  of the stages (fewer matches) was counted and their benefit was not.

## Decision

1. **Judge contracts, not matched pairs.** A signed contract conflicts when its terms (its
   option's revision rounds, date and review days; the job's unpaid-test requirement) lie outside
   the worker's true limits.
2. **Three mechanisms on the same markets.** GIG-OS with the stages; GIG-OS without them (only the
   Option Generator's check); and the price-only reverse auction on the posted terms, on the lists
   built without the stages, where nothing checks scope or schedule.
3. **Failure rate q.** A conflicting contract fails with probability q and loses its joint surplus
   (true ceiling − true floor, times the hours). The break-even q is where two mechanisms realise
   the same surplus. q is not known; the survey's real-case questions (more revision rounds than
   agreed, a dispute) give a first estimate.

## Results

100 synthetic markets per size, seed 1; surplus under the true limits, per market.

| Size | Mechanism | Contracts | Conflicting | Surplus € (q = 0) | q = 0.5 | q = 1 | Break-even q vs auction |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 5 × 5 | GIG-OS, stages on | 1.31 | 0 % | 1,994 | 1,994 | 1,994 | 0.79 |
| 5 × 5 | GIG-OS, stages off | 1.79 | 12 % | 2,507 | 2,415 | 2,324 | 0.63 |
| 5 × 5 | Auction | 2.99 | 65 % | 3,988 | 2,722 | 1,456 | |
| 10 × 10 | GIG-OS, stages on | 3.45 | 0 % | 4,874 | 4,874 | 4,874 | 0.69 |
| 10 × 10 | GIG-OS, stages off | 4.56 | 20 % | 6,342 | 5,707 | 5,073 | 0.57 |
| 10 × 10 | Auction | 6.75 | 68 % | 9,250 | 6,063 | 2,877 | |
| 20 × 20 | GIG-OS, stages on | 8.92 | 0 % | 12,429 | 12,429 | 12,429 | 0.60 |
| 20 × 20 | GIG-OS, stages off | 11.30 | 18 % | 15,440 | 14,037 | 12,635 | 0.48 |
| 20 × 20 | Auction | 15.59 | 66 % | 20,781 | 13,822 | 6,863 | |

- **The price-only platform signs about twice as many contracts, but two thirds of them conflict**
  with the worker's limits. Counting only contracts that do not conflict, GIG-OS signs more
  (10 × 10: 3.45 with the stages, about 3.6 without, against about 2.2).
- **GIG-OS realises more surplus than the price-only platform when a conflicting contract fails
  more than about half the time** (q above 0.48-0.63 without the stages, 0.60-0.79 with them).
  Below that, the auction's extra, risky contracts are worth more than GIG-OS's safe ones.
- **Within GIG-OS the stages do not pay at any q.** Without them GIG-OS signs 21-27 % more
  contracts with 20-23 % more surplus, and even if every conflicting contract failed it would
  still realise more (q = 1: 5,073 against 4,874 at 10 × 10). The stages reject a job outright when
  its posted terms exceed a worker's limits; the Option Generator, given the chance, often finds
  terms that fit (fewer rounds, a later date) and keeps the deal.
- **Only unpaid tests get through without the stages.** All the conflicting contracts in the
  stage-off runs (27 of 147 contracts in 30 markets of 10 × 10) are jobs that require an unpaid
  test the worker refuses: the Option Generator does not check that requirement.
- **The matched-pair figures stand as reported** (66-67 % of pairs matched without the stages
  conflict, 0 % with them), but they describe the matching step, not the contracts.

## Consequences

- The thesis claim becomes: GIG-OS signs no contract that conflicts with a worker's limits, where
  a price-only platform signs about two thirds such contracts; it realises more surplus whenever a
  conflicting contract fails more than about half the time. "47 % of matched pairs conflicted,
  0 % with the stage" is a property of the matching step and of the generator, not a result.
- The stages as hard filters cost deals the Option Generator could save. The alternative (keep the
  Option Generator's check, add the unpaid-test requirement to it, and turn the stages into
  warnings) was considered and not taken: the stages stay as hard filters. The thesis reports
  their cost (21-27 % fewer contracts than without them) beside their guarantee (no conflicting
  contract, decided inside the worker's enclave before matching).
- q is the number that decides the comparison with legacy platforms and it is not measured; the
  survey's real cases give the first estimate, and the thesis should state the break-even rather
  than assume q.
- Not modelled: a conflicting contract that is renegotiated rather than failing, the cost of
  re-matching (time), and the privacy difference (the stages decide inside the worker's enclave;
  the Option Generator sees the worker's allow-listed limits).
- Re-create: `python3 scripts/simulate_stages.py --markets 100 --size 5 10 20` (about 3 minutes).
