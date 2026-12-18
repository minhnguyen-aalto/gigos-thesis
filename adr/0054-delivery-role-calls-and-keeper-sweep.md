# ADR-0054: Delivery is each role's own call on the persisted ledger, and a keeper sweep runs the timeouts

- **Status:** Accepted (built, Phase 7 step 1).
- **Code:**
  - `delivery_service/roles.py`, `service.py`, `__main__.py`;
  - API `GET /delivery/{sla_id}`, `POST /delivery/{sla_id}/{method}`, `POST /delivery/run`;
  - `test_delivery.py`.
- **Date:** 2026-11-12
- **Decided by:** M (Phase 7 plan):
  - Q1: manual calls plus simulated delivery (step 2);
  - Q2: delivery follows the pipeline clock;
  - Q4: single keys for the oracle and arbiter by default, k-of-n panels as an option.

## Context

- **Phase 6** locked the contracts on the simulated ledger, which is persisted as `chain_transactions` (ADR-0050). The payment journal follows every call (ADR-0052).
- **The escrow's own entry points** (ADR-0019) already exist in `GigosEscrow.sol` and its Python twin: `submit`, `requestRevision`, `accept`, `attest`, `dispute`, `resolve` and `claimTimeout`. Nothing on the database path called them.
- **The clock.** The ledger has one clock, and Phase 6 refuses locks whose deadlines are already past. Delivery must therefore never move the clock beyond the pipeline's time.

## Decision

1. **Role calls.** Each call is made as its role, checked twice: first by a role table, then by the escrow as `msg.sender`.

   | Role | Calls |
   |---|---|
   | worker | `submit`, `dispute` |
   | hirer | `request_revision`, `accept`, `dispute` |
   | oracle | `attest`, with the mock verifier's proof by default; a ZKP verifier is future work behind `IMilestoneVerifier` |
   | arbiter | `resolve`, with the worker's share in basis points |
   | keeper | `claim_timeout` (anyone may call it) |

   Each call goes through `Chain.act`, so it is recorded in `chain_transactions` and the payment journal updates in the same step. A k-of-n oracle or arbiter panel (ADR-0029) approves with its first k members.
2. **Keeper sweep.** Every delivery run makes, at its own time, every timeout that is due. The escrow's own `claim_timeout` rule decides what is due; the sweep only calls it when it would succeed.
   - **Release:** a submission waiting past the review window is released to the worker, so a silent hirer cannot hold the money.
   - **Slash:** a contract not finished by the deadline, plus the clock-stop credit, plus the days the late penalty needs to reach its cap, is slashed, and everything left goes back to the hirer.
3. **Pipeline clock (Q2).** Calls and sweeps happen at the given `as_of`. The ledger clock never runs ahead of it, so later contracting runs still lock.
4. **Run record and checks.** A run that made a call is recorded in `pipeline_runs` (step `delivery`). `verify` rebuilds the payment journal from the ledger and checks that every final escrow is empty.

## Results

The tests run on the mock market's contract:
- submitting and accepting every milestone resolves the escrow to a zero balance;
- a revision beyond those included is paid by the hirer;
- a dispute resolved at 30 % pays the worker 30 % and returns the rest to the hirer;
- the oracle releases with a valid proof and is refused with a wrong one;
- the keeper releases one minute after the review window and not one minute before;
- it slashes after the deadline plus grace and not before, returning the whole deposit;
- both calls, and the role check, are also exercised through the API.

## Consequences

- Delivery can now be driven by people (CLI and API) and by the protocol's keeper.
- **Next steps:**
  - step 2 adds the simulated delivery schedule for evaluation;
  - step 3 moves finished pairs to `done` (an abandoned job reopens for matching, Q3) and records verified skills;
  - step 4 uses the reliability factor in matching.
