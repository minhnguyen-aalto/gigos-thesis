# ADR-0019: The escrow is a Solidity state machine on a local chain, with a Python twin checked against it

- **Status:** Accepted
- **Date:** 2026-10-24
- **Decided by:** M (the diagram L3.7 and the choice of a real local ledger); the decisions below
  fill what the diagram leaves open
- **Code:** `contracts/src/GigosEscrow.sol`, `GigosCredential.sol`, `MockEUR.sol`,
  `IMilestoneVerifier.sol`, `MockVerifier.sol`; `contracts/test/` (Foundry);
  `trust_bridge.py` (hash, payload, feasibility, gateway, oracle adapter); `escrow.py` (the
  Python twin); `chain_anvil.py` (the same interface on anvil); `test_chain_anvil.py` (parity)

## Context

ADR-0018 ended at a simulated ledger. The L3.7 diagram adds an EIP-712 Signature Verifier, an
SLA-Hash Registry, an FSM State Controller with the states LOCKED, EVALUATE, RESOLVED and
SLASHED, a Precondition & Deadline Guard woken by a keeper network, an Oracle Ingest with a ZKP
Verifier, an Autonomous Settlement Router, a Verifiable-Credential Minter and a Vault. The
diagram does not say who may call what, how a milestone is released when the hirer is silent,
what the oracle proves, what happens to a dispute, or which token the vault holds. The contract
must also reach the same result as the Python simulation, or the evaluation numbers would
describe a different mechanism from the one on chain.

## Decision

1. **Who signs and who calls.** The parties sign the EIP-712 digest in their enclaves; the
   Trust Bridge computes the hash and the payload and checks the round trip (the payload carries
   the docHash of the document read); the gateway only relays and is the only caller of `lock`.
   Every later call is checked against a role: worker (`submit`), hirer (`requestRevision`,
   `accept`), hirer or worker (`dispute`), oracle (`attest`), arbiter (`resolve`), anyone
   (`claimTimeout`, the keeper).
2. **States.** NONE → LOCKED ⇄ EVALUATE → RESOLVED, with DISPUTED between EVALUATE and the
   release, and LOCKED → SLASHED. LOCKED means "work in progress, funds locked"; EVALUATE means
   "a milestone waits for a decision".
3. **Three ways to release a milestone.** The hirer accepts; or the oracle relays a proof that
   `IMilestoneVerifier` accepts (the prototype's `MockVerifier` accepts keccak256(docHash, index);
   a ZKP verifier can replace it behind the same interface); or the keeper calls `claimTimeout`
   after the review window, so a silent hirer cannot hold the worker's money.
4. **Slashing.** `claimTimeout` on a LOCKED escrow after the deadline, plus the clock-stop
   credit, plus the days the late penalty needs to reach its cap, returns everything left to the
   hirer; the worker's stake is forfeited. Before that, a late delivery only costs the penalty.
5. **Disputes are optional.** With arbiter = 0 they are disabled. The arbiter splits the
   disputed milestone in basis points; a disputed contract earns no early bonus.
6. **Vault.** An ERC-20 test token (MockEUR) with two decimals, so one unit is one cent, the
   same integer amounts as the canonical SLA.
7. **Credential.** On RESOLVED the escrow mints an ERC-5192 soulbound token to the worker,
   carrying the docHash; transfers revert. This is the evidence the ontology's relatedness
   scores can later be calibrated from (README, open items).
8. **SLA-Hash Registry.** One escrow per docHash; a second lock of the same document reverts,
   on top of the per-hirer nonce.
9. **reviewDays is a signed term,** because the timeout path needs it on chain.
10. **One mechanism, two implementations.** `escrow.py` mirrors the contract call for call and
    is what `evaluate` runs (fast, no node). `test_chain_anvil.py` runs the same signed contracts
    and the same delivery plans on both and requires equal states, payouts, penalties, bonuses,
    balances, release paths and credentials. `CrossCheck.t.sol` locks an SLA signed in Python, so
    the two EIP-712 encodings are the same.
11. **The signed contract address is the deployed one.** `verifyingContract` is the address of
    the deployed escrow (`AnvilLedger.deploy` reads it back); the default in `trust_bridge.py` is
    where anvil puts it (deployer account 0, nonce 3).

## Consequences

- `contract --ledger anvil` and `deliver` run the pipeline's last two steps as real transactions
  on a local chain: `deliver` continues on the escrow `contract` deployed, so the escrows that
  are delivered are the ones the parties signed for. `run --ledger anvil` does the whole
  pipeline in one command. `--ledger simulated` (the default) needs no Foundry; the simulated
  ledger lives in memory, so there `deliver` replays the signed locks first.
- On 200 synthetic markets (seed 1, all stages on), 97.6 % of escrows end with a credential;
  27.8 % of releases come from an oracle proof and 3.5 % from a keeper timeout; the other
  outcome shares are unchanged from ADR-0018 within half a point (61.6 % on time, 31.5 % late,
  4.5 % disputed, 2.4 % slashed), and every escrow balances to zero. These come from the
  delivery model's assumptions, not from data.
- Gas on anvil (forge gas report): `lock` about 0.50 M, a non-final `accept` about 0.22 M, the
  final one with the credential about 0.27 M, deployment of the escrow about 2.7 M. Fine for a
  rollup; on Ethereum mainnet the 18-field struct would be worth compressing.
- The verifier is a mock, the oracle and arbiter are single keys, and the keeper is whoever
  calls. A ZKP verifier, an oracle committee and an arbitration protocol are future work.
- Foundry is now an optional dependency: `contracts/lib` (OpenZeppelin v5.0.2, forge-std v1.9.4)
  is fetched by `scripts/setup_contracts.sh` and not committed.
