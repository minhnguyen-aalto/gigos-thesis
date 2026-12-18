# ADR-0049: Offers open one at a time and each side's enclave verifies them against its own limits (rule-based)

- **Status:** Accepted (built, Phase 6 step 1).
- **Code:**
  - `contracting_service/offers.py` and the CLI `python3 -m contracting_service`;
  - API `GET /contracting/offers/{match_id}`, `POST /contracting/offers/{match_id}/decision`, `POST /contracting/run`;
  - new columns on `gigos.option_offers`;
  - `test_offers.py`.
- **Date:** 2026-11-11
- **Decided by:** M (Phase 6 plan v2):
  - the Bilateral Verification Coordinator only confirms the wage against each side's hidden limits (thesis T3 item 4);
  - Consultant AIs that decide strategically are future work, and so is LANA MAS.

## Context

Pricing writes each priced pair's offers 1..n as `pending`, the most balanced first, with a 7-day deadline (ADR-0042, ADR-0043). Nothing opened them or recorded a decision. A decision needs both sides, and they may decide at different times.

## Decision

1. **Opening.** `open_offers` opens offer 1 of every `priced` pair and moves the pair to `negotiation` (actor `offer`).
2. **Deciding.** Each side decides alone with `decide(match_id, side, accept|reject, reason, mode)`:
   - both accept: the offer is `accepted`, the remaining offers become `not_needed`, and the pair waits for signing and the escrow lock (step 2), which make it `contracted`;
   - one side rejects: the offer is `rejected` and the next one opens;
   - the last offer is rejected: the pair is `rejected`, with the cooldown of ADR-0046;
   - a second decision by the same side, a decision on a pair not in negotiation, or one after the deadline is refused.
3. **Rule-based verification (mode `verify`).** Each side's enclave reads only its own limits:
   - **worker:** accepts if the offered rate is at least its minimum for the option's terms;
   - **hirer:** accepts if the rate is at most its maximum for those terms;
   - both limits are computed as in pricing (`option_floor`, `option_ceiling`), with the RV in force at the time of the decision (ADR-0047), so a refinement after pricing can turn an acceptance into a rejection;
   - both sides also check that the terms lie in the pair's structural ZOPA (Phase 4);
   - a one-cent tolerance covers the rate's rounding to the cent.
4. **Manual decisions.** A person decides through the CLI or the API (mode `manual`). This is how rejections, silence, bonds and reliability are exercised in tests until Consultant AIs exist.
5. **Silence.** When the deadline passes, the pair expires (ADR-0042). An undecided side of the open offer is recorded as `silent`, and a market event `offer_silent` names the side or sides. The bond (step 3) and the reliability record (step 4) read it.
6. **Records.**
   - **On the offer:** each side's decision, time, public reason and mode.
   - **Public reasons:** they name the check ("the rate is below the worker's minimum for these terms"), never the limit.
   - **Market events:** each decision, opening and acceptance is also a market event (outbox, ADR-0044).
   - **Replay:** `replay` recomputes every rule-based decision at its own time and compares.

## Results (`baseline:5` data, copy of the local database, 2026-11-12)

- 81 priced pairs: offer 1 opened for all 81 and both enclaves accepted it, giving 162 decisions.
- Offers 2 and 3 became `not_needed`.
- The replay of all 162 decisions matches.

Rational, rule-based enclaves accept every priced offer 1, because pricing put the rate inside both limits. A rejection appears only when a limit moves after pricing (tested with a refined RV) or when a person rejects.

## Consequences

- The thesis can describe the Bilateral Verification Coordinator as built: an asynchronous, per-side check of the hidden limits. It is not a negotiation.
- A strategic agent could reject offer 1 to wait for a later offer it prefers. The rule-based enclave does not do this; the bond (step 3) is what would make holding out costly.
- An accepted offer still in `negotiation` expires at the deadline unless it is signed and locked (step 2 runs in the same `run`).
