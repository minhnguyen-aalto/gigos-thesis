# ADR-0052: Payments are tracked in a journal derived from the ledger

- **Status:** Accepted (built, Phase 6 step 3b).
- **Code:**
  - `contracting_service/journal.py`, plus `Chain.act` for role calls;
  - stablecoin transfers recorded by the escrow twin (`escrow.Ledger.transfers`);
  - tables `gigos.ledger_events`, `ledger_transfers`, `escrow_accounts`, `contract_milestones`;
  - the API's contract view;
  - `test_journal.py`.
- **Date:** 2026-11-11
- **Decided by:** M: "do you need to design the tables for tracking the payment as well?", then "yes".

## Context

- **What ADR-0050 and ADR-0051 stored:** every call on the simulated ledger (`chain_transactions`) and each bond's state.
- **What was missing:**
  - who was paid what, a contract's balance, its milestones and its penalties or bonuses existed only inside the ledger rebuilt in memory;
  - the escrow's events (`PaymentReleased`, `LatePenaltyApplied`, …) were not rows, so nothing could be queried or audited;
  - some money movements emit no event at all: the return of the stake, the unused bonus reserve and a dispute's split.
- **On a chain**, the stablecoin's `Transfer` events record those.

## Decision

1. **Transfers.** The escrow twin records every stablecoin movement, as the token's `Transfer` events would on a chain. Each record has from, to, cents and a purpose:
   - mint (faucet), deposit, stake, extra revision round;
   - bond posted, applied, refunded or forfeited;
   - milestone payment, late penalty, early bonus;
   - extra rounds and stake, unused bonus reserve;
   - dispute: the hirer's share;
   - slashed: back to the hirer.

   The contract events and the parity with `GigosEscrow.sol` are unchanged.
2. **Four read models.** They are written in the same step as each ledger call. A lost or older journal is backfilled from the ledger on the next call.

   | Table | Holds |
   |---|---|
   | `ledger_events` | every contract event, in order |
   | `ledger_transfers` | every money movement |
   | `escrow_accounts` | one current row per escrow: state, deposit, stake, balance, paid to each side, penalty, bonus, extra rounds |
   | `contract_milestones` | one row per milestone: amount, due, state, first submission, released by, paid |
3. **Derived, never edited.** `verify` rebuilds all four from `chain_transactions` and compares. It also checks that money is conserved:
   - per escrow: in = paid out + balance;
   - over the ledger: minted = wallets + escrows + posted bonds.
4. **Role calls.** `Chain.act(caller, method, args)` records a call by any role, checked by the escrow as `msg.sender`. Phase 7 uses it for delivery: worker submits, hirer accepts or requests a revision, oracle attests, keeper claims a timeout, arbiter resolves.
5. **Public schema.** On a chain these amounts are public in any case. ADR-0030 discusses that exposure, and its remedies would change both the chain and these tables.

## Results (copy of the local database, `baseline:5`)

- **Events:** 81 `SLALocked`, 162 `BondPosted`, 81 `BondApplied`, 81 `BondRefunded`, 2 `RoundCommitted`.
- **Transfers:** 243 mints, 81 deposits (€79,342.64), 162 bonds posted and their 162 closings.
- **Escrow accounts:** 81, all LOCKED, each holding its deposit.
- **Milestones:** 242, all PENDING.
- **Checks:** `verify` passes.

A test delivers one contract (submit and accept per milestone). Its account becomes RESOLVED with a zero balance, the milestones are released by the hirer, and the journal shows the milestone payments, the bonus and the release of the unused reserve.

## Consequences

- A contract's money can be queried and audited without replaying the ledger. The API's contract view returns its account, milestones and transfers.
- Phase 7 (delivery) only adds calls; the journal fills itself.
- The reliability record (step 4, ADR-0027) can read delivery outcomes (on time, late, disputed, slashed) from `escrow_accounts` and `ledger_events`.
