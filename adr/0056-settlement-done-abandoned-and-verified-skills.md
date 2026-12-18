# ADR-0056: A final escrow settles its engagement: RESOLVED is done, SLASHED is abandoned and reopens the job; undisputed delivery verifies skills

- **Status:** Accepted (built, Phase 7 step 3). Amends ADR-0042 with the status `abandoned`.
- **Code:**
  - `delivery_service/settle.py`, called by every delivery run and role call;
  - `matching_service/engagements.py` (status `abandoned`, actor `delivery`, a permanent block);
  - table `gigos.skill_evidence`;
  - `test_settlement.py`.
- **Date:** 2026-11-12
- **Decided by:** M:
  - Q3 of the Phase 7 plan: an abandoned job reopens for matching;
  - the permanent block on that (job, worker) pair;
  - Q6: verified skills are recorded, not used in matching.

## Context

- **Contracts stayed `contracted`.** After delivery (ADR-0054, ADR-0055), finished contracts were still `contracted`, so their workers stayed busy and their jobs out of the market.
- **The lifecycle had no place for an abandoned job.** ADR-0042 lets `contracted` move only to `done`, and a done job is never matched again. That fits a delivered job, but an abandoned job still needs doing.

## Decision

1. **RESOLVED → `done`.**
   - The worker's hours are free again (capacity ledger), and the job is closed for good.
   - The reason carries the money summary: paid to the worker, paid back to the hirer.
2. **SLASHED → `abandoned`.** This is a new released status.
   - The job is free for the next matching, and the worker is free too.
   - That (job, worker) pair is blocked for good (`blocked_until` = forever), not for a cooldown.
   - The failure is in the worker's reliability record (ADR-0053).
3. **Verified skills.** When the escrow is RESOLVED, undisputed and has minted the worker's soulbound credential, each skill the job requires is recorded as verified for the worker in `gigos.skill_evidence`, with the escrow and the credential (pseudocode Alg. 10, ADR-0020). It is not used in matching, because ADR-0025 measured that it concentrates work.
4. **When settlement runs.** It runs after every delivery run and after every role call, in the same transaction. It is idempotent: only `contracted` pairs with a final escrow move.

## Results (copy of the local database, `baseline:5`, simulated delivery to 2027-12-31)

| Engagements | Count |
|---|---|
| done | 77 |
| abandoned | 4 |
| no_options_found (released earlier) | 4 |

- **Abandoned jobs:** all 4 are free for matching again, and each of their (job, worker) pairs is blocked.
- **Verified skills:** 257 skill verifications for 61 workers.

## Consequences

- The pipeline loops: a delivered job leaves the market, an abandoned job comes back to it, and every worker is free again for the next epoch.
- Step 4 can now use the reliability factor in the next matching run, and measure the effect.

## Re-run after the ADR-0051 amendment (2026-11-12)

79 pairs are `done` and 2 `abandoned`. Both abandoned jobs are open for matching again, each blocked from its worker. There are 247 skill verifications for 58 workers.
