# ADR-0029: The oracle and the arbiter can be k-of-n panels

- **Status:** Accepted (built; default 1/1).
- **Date:** 2026-11-05
- **Decided by:** M
- **Code:** `contracts/src/GigosPanel.sol`, `contracts/test/GigosPanel.t.sol`, `escrow.py`
  (`Panel`, `approve_attest`, `approve_resolve`), `trust_bridge.py` (`act_as`, `new_ledger`
  panels), `contracting_engine.py` (`Config` panels; `run_plans` sends oracle and arbiter
  decisions through `act_as`), `chain_anvil.py` (deploys and drives panels),
  `gigos_market_runner.py` (`--oracle-panel`, `--arbiter-panel`), tests

## Context

The escrow (ADR-0019) trusts two single keys beyond the parties: the oracle, which relays the
proof that releases the final milestone, and the arbiter, which splits a disputed milestone. One
key can release money on its own or decide every dispute; if it is lost, compromised or biased,
nothing in the protocol stops it. The trust chapter and the requirements traceability list this
as "single-key oracle and arbiter".

The escrow stores only the two addresses and checks `msg.sender` against them. A contract can
hold either role, so a panel can take the place of a key without changing the escrow.

## Decision

1. **A panel contract, `GigosPanel`.** Fixed at deployment: n member addresses (distinct, non-zero)
   and a threshold k with 1 ≤ k ≤ n. No member changes after deployment.
2. **Approvals on one exact decision.** A member approves a decision, identified by its hash:
   - oracle panel: `approveAttest(escrow, docHash, index, proof)`, the decision being
     (escrow, docHash, index, keccak(proof));
   - arbiter panel: `approveResolve(escrow, docHash, index, workerBps)`, the decision being
     (escrow, docHash, index, workerBps).
   A member's second approval of the same decision counts once. When the k-th distinct member
   approves, the panel calls the escrow (`attest` or `resolve`) in the same transaction, and the
   decision is marked executed. Approvals of different decisions do not add up: two members
   who want a 50 % split and one who wants 0 % give a 50 % split under 2-of-3, and no split under
   3-of-3.
3. **The escrow does not change.** Its constructor gets the panels' addresses as oracle and
   arbiter; with a 1-of-1 setting the runner passes the single key, as now.
4. **Python twin.** `escrow.py` gets the same panel (members, threshold, approvals, execution),
   so `evaluate` and the cross-check against the Solidity escrow (`test_chain_anvil.py`) run with
   panels too.
5. **Settings.** `--oracle-panel K/N` and `--arbiter-panel K/N` on the commands that build a
   ledger (`contract`, `deliver`, `run`, `evaluate`, `deploy`). Synthetic members' keys are
   derived like the other role keys; on a public test network the deploying key funds them with
   test ETH for gas, as it does for the parties.
6. **Default: 1/1 (a single key, as now).** Every reported number (outcomes, gas per contract,
   costs) stays as it is, and the panel is measured as an option. The alternative, a 2-of-3
   default, would change the gas and cost figures of ADR-0021 for disputed and oracle-released
   contracts.

## How it is tested

- Solidity (`GigosPanel.t.sol`): a non-member cannot approve; one approval of k does not call the
  escrow; the k-th distinct approval resolves (or attests) in the same transaction; a repeated
  approval by one member counts once; approvals of different splits do not add up; an executed
  decision cannot run twice; a wrong proof is still refused by the escrow's verifier; a panel
  with k > n or a repeated member cannot be deployed.
- Python twin: the same cases on `escrow.py`.
- Cross-check: with 2-of-3 panels, the Python and Solidity escrows end every contract in the same
  state and the same balances (`test_chain_anvil.py`, run with Foundry).
- A dishonest member: under 2-of-3, one member voting a different split does not change the
  outcome; under 3-of-3 the dispute stays open (reported as the cost of unanimity).
- Measured: gas per oracle release and per resolved dispute with 1/1 and 2/3 panels on anvil; the
  outcomes of `evaluate` with 2-of-3 panels equal those with single keys.

## What stays out

- Who the members are, how they are chosen, paid or punished (staking, juries such as Kleros),
  and how a member reaches a split. The panel only counts approvals.
- Changing members or the threshold after deployment.
- A deadline for an undecided dispute. The escrow has none today (a silent single arbiter also
  leaves a dispute open); a panel that never reaches k does the same. Reported as a limitation.
- The keeper (`claimTimeout`) stays permissionless, as now, and the gateway stays one key: it can
  only relay terms both parties signed (ADR-0018).
- Redeploying on Base Sepolia: the public run of ADR-0021 stays with single keys unless M
  redeploys with `deploy --oracle-panel 2/3 --arbiter-panel 2/3`.
- A real milestone verifier: the oracle panel still relays to `MockVerifier`.

## As built and measured

- On chain the panels are deployed before the escrow, so with panels the escrow lands at another
  address than the default anvil one; every run reads the domain from the deployed escrow, so
  nothing depends on it.
- A member's approval on the Python twin is rolled back with the whole call when the escrow
  refuses the decision (a share above 100 %, a rejected proof), as a reverted transaction is on
  chain.
- Members' keys are derived from the deploying key (`chain_anvil.panel_member_key`), so on a
  public network they are as secret as `GIGOS_PRIVATE_KEY`; the deploying key sends each member
  test ETH for gas. `deploy` writes the panels into the deployment file, `contract` records them
  in `contracts.json` (`"panels": {"oracle": "2/3", "arbiter": "2/3"}`) and `deliver` uses them;
  a `contract` that asks for panels the deployment does not have is refused.
- Tests: 10 Solidity tests (`GigosPanel.t.sol`), 48 Python tests (the twin's cases, a dishonest
  member under 2-of-3, unanimity blocked by one member under 3-of-3, and 40 random delivery
  plans that end identically with 1/1 and 2/3), 3 runner tests (`contract` and `deliver` with
  panels end as with single keys and pass the audit; `evaluate` gives an identical summary with
  2/3 and 3/5 panels; a bad K/N is refused), and 2 chain tests on anvil (the Python and Solidity
  escrows agree with 2-of-3 panels; the public-network path with panels, from `deploy` to `audit`
  and `costs`).

Gas on anvil (the cross-check market, 8 × 8, busy delivery model), per decision:

| Decision | Single key | 2-of-3 panel | of which: first approval, executing approval |
| --- | --- | --- | --- |
| Oracle releases the final milestone | 117,648 | 252,973 | 75,280 + 177,693 |
| Arbiter resolves a dispute | 190,753 | 324,422 | 74,182 + 250,240 |
| Deploying one panel (once) | — | about 637,200 | — |

A panel adds about 135,000 gas per decision (one more transaction and the approval book-keeping):
at 1 gwei and €3,000 per ETH about €0.40, at Base Sepolia's 0.01 gwei well under a cent. Only
contracts with an oracle release or a dispute pay it; the other calls are unchanged.

## Consequences

- "Single-key oracle and arbiter" becomes an option the protocol supports and has measured: no
  one member can release or split money under k ≥ 2.
- About 135,000 more gas per oracle release or dispute with 2-of-3 (measured above).
- The escrow's code, its tests and every reported result are unchanged at the default 1/1.
- Unanimity (k = n) lets one member keep a dispute open; with no dispute deadline the money
  waits. 2-of-3 avoids this as long as two members agree.
