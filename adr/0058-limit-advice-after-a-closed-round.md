# ADR-0058: After a closed round, a party whose own limit lay beyond every cleared rate is advised; the limit is never changed

- **Status:** Accepted (built; MAPE-K fix M3).
- **Code:**
  - `pricing_service/advice.py` (`closed`, `advise`, `after_round`, `of_party`);
  - called by every delivery run;
  - shown in the party's RV feedback (`pricing_service/feedback.py`, `GET /parties/{id}/rv-feedback`);
  - table `gigos_private.limit_advice`;
  - `test_limit_advice.py`.
- **Date:** 2026-11-12
- **Decided by:** M (MAPE-K fixes plan, Q4). This is Algorithm 12, lines 10–11 (ADR-0027 item 3) on the database path.

## Context

- **The file runner** advises a seat after a delivered round (`gmr.limit_advice`).
- **The database path** had only on-request RV feedback (ADR-0047), so a party whose own limit kept it out of every deal was never told.

## Decision

1. **A round** is the pairs of one pricing run. It is **closed** when every one of them is final: done, abandoned, rejected, expired or no_price_found.
2. **Who is advised.** Once a round closes, each party of that run's Fisher market that ended the round without a contract is checked:
   - **a worker** is advised when its minimum (the RV in force) was above every rate that cleared for **jobs sharing a skill with it**;
   - **a hirer's job** is advised when its maximum was below every rate that cleared for **workers sharing a skill with the job**.

   The file runner compares with every cleared rate. Restricting to comparable counterparts avoids advice driven by unrelated work.
3. **The advice is a fixed sentence.** It carries no number and no counterpart's limit (ADR-0047's privacy rule), and it says the limit is unchanged and how to refine it. The limit is **never** changed; refining stays the party's own act.
4. **Storage and visibility.**
   - It is stored PRIVATE in `gigos_private.limit_advice` and written once per round.
   - The party sees it in its RV feedback. The public API, which has no authentication (ADR-0041), shows only the sentence and the round.
5. **When it runs.** Every delivery run calls it after settlement, so the round's advice appears in the run that closes the round.

## Consequences

- Algorithm 12's Plan step exists on the database path. The loop advises; it does not adapt limits (ADR-0027: a loop that moved limits after refusals would make refusing a strategy).
- The advice rule depends on the skill overlap used throughout the pipeline (Phase 1).
