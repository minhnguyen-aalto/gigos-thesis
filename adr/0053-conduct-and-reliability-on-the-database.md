# ADR-0053: Conduct is recorded and ADR-0027's reliability record is computed on the database

- **Status:** Accepted (built, Phase 6 step 4).
  - The use of the factor in the database matching is not wired yet; ADR-0027 keeps it off by default (see Consequences).
- **Code:**
  - `contracting_service/reliability.py` (`conduct`, `refresh`, `refusals`, `public`);
  - every contracting run refreshes it, and `python3 -m contracting_service reliability` runs it alone;
  - API `GET /reliability/{party_id}`;
  - the `Reliability` sheet in the contracting review;
  - tables `gigos.conduct_events` and `gigos.reliability`;
  - `test_reliability.py`.
- **Date:** 2026-11-11
- **Decided by:** M. Phase 5b item D with Q8 = (a): ADR-0027's record as designed, not a new score. Checked against ADR-0025, ADR-0027, ADR-0030, ADR-0031, ADR-0046 and pseudocode Algorithms 10 and 12.

## Context

- **What ADR-0027 defines:** the reliability record is a Beta posterior per worker over "delivers on time and undisputed":
  - prior at the market's pooled rate m, with strength 2;
  - estimate = mean + κ·sd, capped at 1;
  - factor = estimate / m, public.

  Only the file runner computed it, from its knowledge graph.
- **What the database path had:** after ADR-0049 to ADR-0052 it holds offers and per-side decisions, contracts and the payment journal, but no record of conduct.
- **The aim of Phase 5b item D and ADR-0046:** make strategic refusals and silence costly.
- **The constraint from ADR-0027:** nothing may learn from refusals in a way that makes refusing a strategy.

## Decision

1. **Conduct records.** `gigos.conduct_events` is rebuilt, not edited, from records that already exist. Per party and pair it holds:
   - offer received;
   - decided in time (accept or reject, with the mode);
   - silent at the deadline;
   - locked;
   - once the escrow is final, the worker's delivery outcome, read from the payment journal (ADR-0052): on time, late (a late penalty was applied), disputed (with the arbiter's worker share from the `Resolved` events) or slashed.
2. **Reliability with ADR-0027's own function.** `gmr.reliability_estimates` is called on a delivery record built from the conduct events, with the same counting as `knowledge_graph.delivery_record`:
   - on time and undisputed = 1;
   - disputed = the worker's share;
   - late or slashed = 0;
   - **added:** a silent expiry = 0, like an abandoned contract.

   A parity test compares it with the knowledge graph on the same outcomes.
3. **Refusals never count.** They are recorded and counted publicly, but they are neither a success nor a failure. The audit lists parties whose refusal rate is unusual: above the market's rate plus 2 standard deviations, with at least 3 decisions. That flag is for review only. Turning it into a penalty would need a later decision, gated like κ.
4. **Workers only,** as in ADR-0027. The conduct of hirers is recorded, but a hirer record waits for ADR-0031.
5. **Public, but minimal.** The table is public, as the factor is (ADR-0027). The API returns only the factor and the counts. No new token goes on chain: a portable reputation proof is ADR-0030 option D (future work).

## Results (copy of the local database, `baseline:5`)

- **Conduct events:** 162 offers received, 162 accept decisions, 162 locked.
- **Reliability:** 64 workers, all with the same factor (1.577), because there are no delivery outcomes or silences yet. With no history, m defaults to 0.5 and every worker is a newcomer.
- **Refusals:** none flagged.

The tests show:
- a silent worker's factor falls below a refusing worker's, and the refusing worker's equals a newcomer's;
- a delivered contract counts as a success and a slashed one as a failure, both read from the journal;
- the result is the same as the file runner's.

## Consequences

- The thesis can say that silence and failed delivery lower a worker's public reliability while refusals never do, and that the record is ADR-0027's, now on the real-data pipeline.
- **Not wired yet: using the factor in matching.**
  - The database matching uses the ranked lists frozen in Phase 2. Multiplying the hirers' utilities by the factor needs a re-ranking step in `matching_service`, off by default and behind ADR-0027's assessment gate.
  - With no delivery outcomes yet, every factor is equal, so it would change nothing today.
  - It belongs with Phase 7, once delivery produces outcomes.
