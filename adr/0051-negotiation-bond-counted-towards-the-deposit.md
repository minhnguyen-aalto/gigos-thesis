# ADR-0051: Both sides post a 2 % negotiation bond; the hirer's counts towards its escrow deposit

- **Status:** Accepted (built, Phase 6 step 3); **amended 2026-11-12**: the worker locks a 2 % stake, and its bond counts towards it (see the Amendment).
  - The Python twin and the database path are tested here.
  - `GigosBond.sol` and its Foundry test are written but not yet compiled: this environment has no Foundry, so run `forge test` on M's machine.
- **Code:**
  - `contracting_service/bonds.py`;
  - hooks in `offers.py` (open, rejection, expiry) and `signing.py` (lock);
  - `escrow.Ledger._post_bond / _apply_bond / _refund_bond / _forfeit_bond`;
  - `contracts/src/GigosBond.sol` and `contracts/test/GigosBond.t.sol`;
  - table `gigos.negotiation_bonds`;
  - `test_bonds.py`.
- **Date:** 2026-11-11
- **Decided by:** M.
  - Phase 5b item E, decision 7: 2 % of the selected option's price, posted by both sides, forfeited to the other side on silent expiry.
  - Q4: both silent, both refunded.
  - Option 2 of 2026-11-11: the hirer's bond counts towards its deposit.

## Context

- **At lock**, the escrow already pulls the hirer's deposit and the worker's stake in one step (ADR-0018 §4, ADR-0019):
  - the deposit is the price plus the largest early bonus, 105 % of the price on `baseline:5`;
  - the worker's stake is 0 % by default.
- **Before the lock**, during the up-to-7-day negotiation (ADR-0042, ADR-0049), nothing is at stake. A party can hold an offer and let it expire at no cost.
- **The bond covers that window.** It is small next to the deposit: €16.45 at the median contract price of €822.70, against about €864 locked at signing.

## Decision

1. **Posting.** When offer 1 opens, each side posts a bond of 2 % of offer 1's price (the most balanced option), in integer cents, through the gateway (`postBond`). It is keyed by keccak-256 of the pair and side, because no escrow exists yet.
2. **At lock, the hirer's bond counts towards its deposit.** Feasibility is checked first, counting the bond in the hirer's funds. Then:
   - the hirer adds only the rest of the deposit;
   - `applyBond` returns the bond to the hirer's balance;
   - the lock pulls the full deposit;
   - the bond row is marked `APPLIED` with the escrow's docHash.

   The escrow contract and its parity with the twin are unchanged.
3. **At lock, the worker's bond is refunded.** The worker's stake stays at the ADR-0018 default (0 %).
4. **Every offer rejected:** both bonds are refunded. Refusing is a right (ADR-0027).
5. **Deadline passed:**
   - a side that did not decide the open offer forfeits its bond to the other side (`forfeitBond`);
   - a side that decided is refunded;
   - if both were silent, both are refunded, because no one was harmed (Q4).
6. **Only the gateway moves bonds.** A bond closes exactly once. Every call is in `gigos.chain_transactions`, so the bond state is rebuilt with the ledger.
7. **Opting out.** `open_offers(..., bonds=False)` leaves the bond out. The lock then works as in ADR-0050.

## Results (copy of the local database, `baseline:5`)

- **Bonds:** 81 pairs, 162 bonds posted, €1,511.24 per side in total.
- **At lock:** 81 hirer bonds applied to deposits and 81 worker bonds refunded.
- **Contracts and checks:** 81 contracts LOCKED with their full deposits; `verify` passes and cents are conserved.
- **Silence, rejection and the two closing rules** are exercised by the tests: forfeit to the other side, both refunded when both are silent, and both refunded on rejection.

## Consequences

- Silence before signing now costs the silent side 2 % of the price, paid to the counterparty. Holding several pairs and picking late becomes costly.
- The hirer puts no extra money in: its bond is the first 2 % of the deposit it pays anyway. The worker's bond is temporary.
- **Prototype limit:** the bonds are funded by the simulation's faucet. On a real chain each party approves `GigosBond` on its stablecoin and pays from its own balance.
- **Still open:**
  - the bond on the anvil path, which needs Foundry;
  - a smaller bond for parties in good standing (Phase 5b item E idea), which waits for the reliability record (step 4).

## Amendment (2026-11-12): both parties lock a stake

**Context.** The thesis's PEA-T text (Hinchey 2010) states under *Plan* that both parties lock a crypto-economic stake in the escrow before work begins. Decision 3 above refunded the worker's bond at lock and kept the worker's stake at the ADR-0018 default of 0 %, so only the hirer had money at stake during the work.

**Decision (M).**
- **The worker's stake** is 2 % of the price (`contracting_service.signing.WORKER_STAKE_SHARE`, passed as `contracting_engine.Config(worker_stake_share=0.02)`).
- **At lock, each side's bond counts towards what it locks** (`apply_bond` for both):
  - the hirer's bond counts towards its deposit (price + early-bonus cap);
  - the worker's bond counts towards its stake.
- **What happens to the stake** is the escrow's existing rule (ADR-0019), unchanged in the contract:
  - on RESOLVED the stake goes back to the worker (`extra rounds and stake`);
  - on SLASHED it goes to the hirer with the rest of the escrow.

This replaces decision 3. Decisions 1, 2 and 4–7 stand.

**Results (copy of the local database, `baseline:5`).**
- **At lock:** 162 bonds were applied (81 hirer, 81 worker; €1,511.24 per side). The 81 escrows hold €80,853.88: deposits €79,342.64 plus stakes €1,511.24.
- **Changed documents, changed simulation:** the SLA documents changed (they include the stake), so their hashes changed too, and the simulated delivery, which is seeded by the hash, drew different outcomes. ADR-0055 to ADR-0057 record the re-run.
