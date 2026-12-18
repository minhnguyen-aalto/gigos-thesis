# ADR-0018: The Contracting Engine signs a canonical SLA with both parties' keys and runs a simulated escrow state machine

- **Status:** Accepted. Decisions 4 and 5 were refined by ADR-0019: the hash, payload and
  feasibility checks moved into the Trust Bridge (`trust_bridge.py`), the gateway calls the
  Solidity escrow's `lock`, and the states are now NONE, LOCKED, EVALUATE, DISPUTED, RESOLVED and
  SLASHED (COMPLETED became RESOLVED, REFUNDED became SLASHED). The simulated ledger is now the
  escrow's Python twin.
- **Date:** 2026-10-24
- **Decided by:** M
- **Code:** `contracting_engine.py` (`build_sla`, `canonical`, `doc_hash`, `typed_data`,
  `approve_and_sign`, `Gateway`, `delivery_plan`, `run_plans`), `escrow.py` (`Ledger`, `Escrow`),
  `eth_primitives.py` (Keccak-256, secp256k1, EIP-712), `gigos_market_runner.py`
  (`contract_all`, `cmd_contract`, `cmd_deliver`, `contracting_review`)

## Context

The pipeline ended at a Draft SLA. The design (Layer 3.6) turns it into an enforceable contract:
a canonical document, a fingerprint, an EIP-712 authorisation, and an escrow that moves from INIT
to LOCKED and then through delivery. The first pseudocode had the platform's key sign alone,
made the hirer fund the worker's stake, read a block timestamp before any block existed, and
answered a rejection by re-pricing, which with deterministic pricing would loop.

## Decision

1. **Canonical SLA.** Amounts in integer cents; milestone amounts in proportion to their
   deliverables (largest remainder, so they sum to the price); milestone dates spread evenly up
   to the last delivery date, which is the deadline minus one review per delivery and per
   included revision round; absolute timestamps from a contract start; the creation time fixed
   once. Canonical JSON: UTF-8, sorted keys, no whitespace.
2. **Two hashes.** docHash = keccak256(canonical JSON) fixes the content; the EIP-712 digest
   over the execution terms (which contain docHash, the milestone amounts and dates, the
   contingency amounts and a per-hirer nonce) authorises the execution.
3. **Both parties sign.** Each enclave checks the SLA against its own limit, checks that the terms
   it signs carry the docHash of the document it read, and signs the digest with the party's own
   key. Refusing to sign is the bilateral rejection; the pair is priced again with its next option
   and, with none left, re-matched (ADR-0023; `price --exclude-rejected` still drops a pair). Prototype keys are derived from the market and the seat.
4. **Gateway is the only writer.** It re-derives docHash and calls `initialize_escrow`; the
   ledger recovers both signers, checks chain id, contract address and nonce, and pulls the
   hirer's deposit (price plus the largest early bonus) and the worker's stake (default 0 %,
   `--worker-stake`) in one step.
5. **Escrow state machine.** LOCKED → IN_PROGRESS → COMPLETED, with DISPUTED (an arbiter splits a
   milestone) and REFUNDED (abandonment after the deadline plus the days the late penalty takes
   to reach its cap; the stake is forfeited). Milestones are released in order. Lateness is the
   worker's own: the first delivery of the final milestone against its date, with the clock
   stopped while the hirer reviews and while requested revisions are reworked. Revision rounds
   beyond those included are paid by the hirer at request time.
6. **Cryptography in plain Python,** verified against the published vectors (Keccak-256, the
   address of key 1, the EIP-712 "Mail" example including its signature). Chain id 31337 and the
   first contract address on anvil are used, so the signatures will verify unchanged on the local
   test chain. Not for real funds.
7. **Delivery simulation for evaluation:** per contract, a plan of time-stamped actions under
   stated assumptions (`DeliveryModel`); the plans of all contracts are merged in time order and
   run on one ledger.

## Consequences

- On 200 synthetic markets every priced pair was signed and locked (1.46 per market); in the
  simulation 61 % completed on time or early, 32 % late with a penalty, 4.5 % went to the
  arbiter, 2.4 % were abandoned and refunded, workers received 102 % of the agreed price on
  average (bonuses and paid extra rounds included), and every escrow closed with a zero balance.
- The delivery figures come from the simulation's assumptions, not from data; they show that
  the contingency terms and the state machine work, not how real workers behave.
- Human seats are asked before their enclave signs (`contract`, unless `--yes`).
- Pure-Python elliptic-curve code makes `evaluate` slower (about 20 s more for 200 markets);
  `--contracts off` skips the escrow rows.
- Not built at the time: the Solidity escrow (built since, ADR-0019), the ZKP milestone verifier
  and the knowledge-graph audit trail (still open).
