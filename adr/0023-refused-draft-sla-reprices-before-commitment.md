# ADR-0023: A refused Draft SLA is priced again, with the next option, before anything is committed

- **Status:** Accepted.
- **Date:** 2026-11-04
- **Decided by:** M
- **Code:** `pricing_engine.py` (`option_key`, `price_pair(..., refused)`, `PricingEngine(...,
  refused)`), `gigos_market_runner.py` (`settle_refusals`, `cmd_contract --refusal-rounds`,
  `cmd_price` keeping `private/price_args.json`, `seat_choosers` reusing a person's earlier
  picks)

## Context

The C4 dynamic view (level 2) has a loop from the Contracting Engine back to the Pricing Engine,
"Price reject → re-price", beside "incompatible → re-match". Only the second existed. A side
that declined a Draft SLA left the pair REJECTED, nothing was locked, and the pair came back only
if the person ran `price --exclude-rejected`, which removes the pair entirely. Yet a pair with
two or more cleared options (ADR-0022) has other contracts both sides' limits allow.

## Decision

1. **Fall back before the commitment.** At the start of `contract`, both enclaves check every
   Draft SLA (a person is asked, unless `--yes`). For each one a side declines:
   - the option is dropped for that pair;
   - the Pricing Engine prices again, and the selection rule (ADR-0016, with picks under
     ADR-0022) offers the best of the options left;
   - the new Draft SLAs are checked, up to `--refusal-rounds` times (default 3; 0 keeps the old
     behaviour).
2. **No option left means a re-match.** A pair whose cleared options are all declined is sent
   back as `no_price`, the same path as a pair nothing clears, and the Matching Engine matches
   again without it. The loop therefore ends in either a signed contract or a re-match.
3. **Commit the final round.** The loop runs before the round commitment (ADR-0021), so the
   committed `pricing.json` is the one that was signed and the audit is unchanged. What is still
   declined after the last round is left REJECTED, as before, and `price --exclude-rejected`
   still re-matches it.
4. **What is recorded.** `pricing.json` marks a declined option in its pair's quotes
   (`"refused": true`; it still cleared). `contracts.json` holds `refusal_rounds`: per round, who
   declined which option and what was offered next. An option is identified by its terms
   (revisions, delivery day, review days, milestones), not by its label, so a regenerated list
   cannot bring it back under another letter.
5. **Nobody is asked twice.** A person's yes or no is remembered per draft, and picks they made
   under `--choice confirm` are reused when the options they saw are unchanged
   (`private/choices.json` records what was offered).
6. **How the pricing is repeated.** `price` keeps its arguments in `private/price_args.json`
   (git-ignored), so `contract` runs the same stages with the same settings. A market priced
   before this record existed falls back to the old behaviour with a message.

## Consequences

- The design's re-price loop is built. The balanced option is no longer all-or-nothing: a refusal
  costs one round, not the pair.
- A refusal says the offered price lies outside that side's limit, so it is public in
  `contracts.json` (as it already was) and in `pricing.json`.
- With synthetic seats the Pricing Engine and the enclave test the same limits, so refusals arise
  only from people saying no, from limits changed between the two steps, or from tests. With
  people the rate of first-round refusals becomes a measure of how well the interview captured
  their limits.
- Not built: refusing a price and countering it (a negotiation round), using a refusal to update
  the stored limits, and the same loop in `run` (which uses its own contracting path for
  evaluation).
