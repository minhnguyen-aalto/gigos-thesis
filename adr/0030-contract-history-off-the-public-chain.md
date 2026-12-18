# ADR-0030: Contract amounts and counterparties stay off the public chain

- **Status:** Proposed (deferred to future work; nothing built).
- **Date:** 2026-11-08
- **Decided by:** M
- **Code:** none yet. It would change `contracts/src/GigosEscrow.sol`, `GigosCredential.sol`,
  `MockEUR.sol`, `escrow.py`, `trust_bridge.py` and `chain_anvil.py`.

## Context

The escrow (ADR-0019) and the public test network (ADR-0021) put each contract's history on a
public chain, readable by anyone:

| On chain | Where |
|---|---|
| hirer and worker addresses, deposit and stake | `SLALocked` event; `summary` and `terms` views |
| milestone payments, late penalties, early bonuses, slashed stakes | `PaymentReleased`, `LatePenaltyApplied`, `EarlyBonusPaid`, `Slashed`; `milestone` view |
| revisions, disputes and the arbiter's split | `RevisionRequested`, `Disputed`, `Resolved` |
| every amount moved | the token's own `Transfer` events (`safeTransferFrom` into and out of escrow) |
| one non-transferable credential per resolved contract, on the worker's address | `GigosCredential.mint(worker, docHash)` |

The terms themselves (scope, skills, dates) are on chain only as `docHash`, and each round is
committed as hashes only (`GigosCommitments`).

So for any worker address, anyone can list each contract's counterparty, date, price, payments,
revisions, disputes and outcome. In the Base Sepolia run of 2 November 2026, W3's address shows
two credentials and two locked deposits, with H3 (€340.24) and H4 (€1,386.15).

The reputation design makes this worse on purpose: the credentials count only on one stable
address, so all of a worker's contracts are linked, and every counterparty knows the person
behind the address because they worked together.

Risks for people once an address is linked to them (through a counterparty, an exchange's
identity check, their own disclosure, analysis of the transaction graph, or matching amounts and
dates to invoices):

- **Bargaining.** The Consultant AI keeps a worker's limits private, but past prices are public;
  a hirer can read them and infer the worker's floor, which undermines the private-limits design.
- **Income exposure.** An employer, a landlord, a lender or an ex-partner can see what someone
  earns and from whom.
- **Permanent judgements.** Disputes, penalties and slashed stakes stay forever, without context,
  and can be compiled into profiles by people outside the EU Platform Work Directive's limits.
- **Hirers' business.** A hirer's address shows its freelance workforce, spend and projects.
- **Safety.** Visible payments single out people who hold crypto for scams and coercion.
- **Data protection.** A pseudonymous address is personal data once it can be linked to a person,
  and an immutable record conflicts with the right to erasure.

None of this harms anyone today: the prototype runs on a test network with simulated people. It
rules out real users.

It cannot be fixed by editing the contracts' events. The token transfer into escrow records the
amount whatever the escrow emits, and contract storage is readable by anyone. A fix changes the
payment layer, and with it the testnet run, the gas figures and the implementation chapter.

## Options

A. **Off-chain payments, on-chain commitments.** Euros move through a licensed payment provider;
   the escrow keeps its state machine but records a salted commitment to each amount instead of
   the amount, and the provider confirms payments as an oracle (ADR-0029 panels apply). Simplest,
   and fits the licensing a real service needs anyway. The chain no longer holds the money, so
   trust moves to the provider and the oracle.

B. **A privacy-preserving chain or rollup** with confidential balances; amounts are encrypted and
   auditors get view keys. Keeps on-chain escrow; tooling is less mature and costs are higher.

C. **A permissioned chain** run by the pilot partners, readable by participants and auditors only.
   Easy to build; public verifiability narrows to whoever may read it.

D. **Selective-disclosure credentials** in place of the public SBT: W3C Verifiable Credentials held
   by the worker, with only a commitment or revocation entry on chain. The worker proves "12
   completed contracts, no lost disputes" to a hirer without revealing the contracts, by selective
   disclosure or a zero-knowledge proof, and can use a fresh address per contract.

A or C for payments combined with D for reputation is the likely shape.

Whatever is chosen must keep the round commitments and their audit (ADR-0021), and market
statistics that anyone can verify (contract volumes, completion and dispute rates, price levels,
newcomers' share) published as committed aggregates rather than as individual records.

## Decision (proposed)

Defer. The prototype keeps its public-chain design for the thesis evaluation.

- The thesis states the limitation and discusses the trade-off: a public chain gives verifiable
  statistics, a stable address gives reputation, and together they expose each worker's history.
- Before any real person is enrolled (a pilot), no plain amounts or counterparties go on a public
  chain: one of the options above is chosen, built and accepted in a new revision of this ADR.

## Consequences

- No code changes; all numbers, tests and gas figures stay valid.
- The README's known issues list this problem and point here.
- Enrolling real users is gated on this ADR being Accepted with an option built.

## Test (when built)

- A script reads every log, storage view and token transfer of a test run and tries to rebuild
  each worker's contract history; it must recover no amounts and no link between a worker's
  contracts.
- A worker can still prove the number of completed contracts to a hirer.
- The round audit (ADR-0021) still passes.
