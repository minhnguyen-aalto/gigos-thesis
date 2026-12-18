# ADR-0050: Accepted offers are signed and locked in escrow; the simulated ledger is kept in the database by event sourcing

- **Status:** Accepted (built, Phase 6 step 2).
- **Code:**
  - `contracting_service/signing.py`, `chain.py`, `service.py`, `review.py`;
  - CLI `python3 -m contracting_service run | verify | contracts | review`;
  - API `/contracting/contracts`, `/contracting/contracts/{sla_id}`, `/contracting/runs/{id}/verify`;
  - tables `gigos.contracts`, `contract_refusals`, `chain_transactions`, `round_commitments`;
  - `test_contracting.py`.
- **Date:** 2026-11-11
- **Decided by:** M (Phase 6 plan v2):
  - Q3: the contract starts at the second acceptance;
  - Q5: the thesis runs use the simulated ledger kept in the database, with a sample on anvil;
  - Q6: each seat signs with its prototype seat key.

## Context

- The Contracting Engine (`contracting_engine.py`), the Trust Bridge (`trust_bridge.py`) and the escrow's Python twin (`escrow.py`, parity-tested against `GigosEscrow.sol`) already existed. Only the file-based market runner used them.
- After ADR-0049, accepted offers sat in `negotiation`. Nothing turned them into signed SLAs or locked them.
- The twin's ledger lives in memory, so its state was lost between runs.

## Decision

1. **Path, in the C4 L3.6 order.** The path from an accepted offer to a locked escrow, and the code for each component:

   | Component | What it does |
   |---|---|
   | Draft-SLA Receiver | Reads the Draft SLA; refuses it unless it matches its stored SHA-256 |
   | JSON-SLA Serializer, Contingent-Contract Compiler | `build_sla`: `gigos.sla/1`, start = the second acceptance, `created_at` fixed, so the hash is stable |
   | SLA Hasher | `doc_hash` |
   | Payload Signer | `typed_data`, `digest`: EIP-712, with the hirer's next nonce on the ledger |
   | Bilateral Verification Coordinator | `approve_and_sign`: each enclave signs only terms that carry the hash of the document it read |
   | Feasibility Evaluator, Blockchain Gateway | `Gateway.lock` |

   The pair becomes `contracted` (actor `contracting`).

2. **Two distinct hashes, as on the diagram.**
   - `doc_hash` is the escrow id and the single source of truth for the document.
   - `eip712_digest` is what the parties sign.

   The digest's message contains the `docHash`.

3. **Round commitment before the first lock.** Once per pricing run, the gateway commits salted keccak hashes of three documents (ADR-0021):
   - the matching input (`epoch_preferences` of the matching run);
   - the matching (`matches` and the certificate);
   - the pricing document `gigos.pricing/1`.

   The salt is derived on the simulated ledger, so runs are reproducible. It would be random on a public chain.

4. **The simulated ledger is event-sourced in the database.**
   - Every call is appended to `gigos.chain_transactions` with its caller, arguments and ledger time: faucet funding of the deposit and stake, `commit`, and `lock`.
   - `Chain(db)` rebuilds the ledger by replaying them.
   - The Blockchain Gateway is the only writer (separation of duty). The faucet stands in for the parties' own stablecoin balances.
5. **Keys (PROTOTYPE).** Each seat signs with the key that signed its Phase 2 vector (`gmr.seat_key(elicitation run, seat)`), so a contract's hirer address equals the signer of that hirer's Phase 2 vector. A person would use their own wallet.
6. **Refusals are recorded, and the pair can be retried.** A refused lock is written to `contract_refusals` and the pair stays in `negotiation`. Causes include:
   - a Draft SLA that no longer matches its digest;
   - a deadline already past;
   - a wrong nonce;
   - missing funds;
   - a signature that does not recover.
7. **Run record and verify.**
   - A run that changed something is recorded in `pipeline_runs` (step `contracting`).
   - `verify` rebuilds every contract of the run from its Draft SLA and checks:
     - the same document hash and digest;
     - signatures that recover to both addresses;
     - the escrow on the rebuilt ledger;
     - the round commitment on the ledger and its documents;
     - the replay of the offer decisions (ADR-0049).
   - Tampering with a stored SLA or signature is detected.

## Results (copy of the local database, `baseline:5`, as of 2026-11-12 10:00 UTC)

- **Offers and contracts:** 81 offers opened; 162 rule-based decisions, all accepting; 81 SLAs signed and locked; 81 pairs `contracted`.
- **Ledger:** 2 round commitments (one per pricing run), 162 faucet fundings, 81 locks.
- **Checks:** `verify` passes; the ledger rebuilt from the database has the same state digest; cents are conserved.

## Consequences

- The thesis's T3 handoff runs end to end on the real-data pipeline: equilibrium wage → Draft SLA → bilateral verification → hashed, EIP-712-signed SLA → gateway → escrow LOCKED.
- **Not yet built:**
  - the bond (step 3) and the reliability record (step 4);
  - delivery (Phase 7: submit, accept, oracle, dispute) on the persisted ledger;
  - the same path on anvil, which needs Foundry.
- **Thesis wording (Q7).**
  - The Pricing Engine produces the Draft SLA, and the Serializer turns it into the platform-standard SLA.
  - The parties sign the EIP-712 digest; the gateway only sends the transaction.
