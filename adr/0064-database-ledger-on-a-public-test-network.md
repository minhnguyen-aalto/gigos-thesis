# ADR-0064: The database ledger runs on a public test network, mirrored by its twin

- **Status:** Accepted (built, steps 1–5: schema, the mirror, the CLI and safety rails, delivery on the chain's clock, the anvil integration test).
- **Date:** 2026-11-12
- **Decided by:** M (Phase 9 plan, `phase9-onchain-plan.md`): Base Sepolia, the testnet that is already deployed; the delivery mode was left open, so the plan's recommendation stands: the immediate plan first, then real days.
- **Code:**
  - `contracting_service/onchain.py`: `AnvilBackend`, `FakeChain`, `connect`, `compare`, `verify`, `PartyKeys`, and the safety rails `check_time`, `check_fresh`, `budget`, `check_budget`;
  - `contracting_service/chain.py`: `session`, `active`, `Chain(db, ledger, backend)` with `_mirror`, `_party` and replay of receipts;
  - `contracting_service/signing.py`: the chain's EIP-712 domain, a fresh round id and a random salt on a chain;
  - `contracting_service/service.py` and `delivery_service/service.py`: `ledger`, `backend`, `limit`, `max_eth`;
  - `chain_anvil.py`: `GigosBond` calls, approvals for the bond contract, `deploy_bond`, `bond`, `block_time`, `last_receipt`;
  - `gigos_market_runner.py deploy --add-bond`;
  - tables `gigos.chain_transactions` (7 new columns) and `gigos.chain_ledgers`;
  - `pipeline_analytics`: chain scaffolding, rehearsal label, fee actually paid (A5);
  - `test_onchain.py`.

## Context

- **What existed.** The database pipeline kept its ledger in `gigos.chain_transactions` and rebuilt the Python twin by replay (ADR-0050). It knew only the simulated ledger. Base Sepolia was reached only by the file runner (ADR-0021), which writes `ledger.json` in a market folder, so the analytics (ADR-0063) never saw a real call.
- **Three facts shape the design.**
  1. **The SLA's EIP-712 domain holds the chain id and the escrow address.** Contracts signed on the simulated ledger cannot be moved to a chain, so a chain run contracts afresh.
  2. **A public chain's clock cannot be moved.** Late work, review windows, timeouts and slashes take real days.
  3. **A chain call cannot be rolled back,** while a database transaction can.

## Decision

1. **One `Chain`, mirrored.** `Chain(db, "base-sepolia")` keeps the twin, the replay and the payment journal. For each call it does five things:
   - **dry run:** it runs the call on a copy of the twin at the chain's current time. A call the twin refuses is refused before any gas is spent;
   - **send:** it sends the call from the role's own key: seat keys for the hirer and the worker, `GIGOS_PRIVATE_KEY` for the gateway, oracle, arbiter and keeper;
   - **apply:** it applies the call to the twin at the block's timestamp;
   - **record:** it records the call with its receipt (`chain_id`, `block`, `gas_used`, `gas_price_wei`, `fee_wei`, `l1_fee_wei`) and commits at once;
   - **parity:** it compares the escrow (or the bond, or the round) on the chain with the twin.

   A difference is recorded in `parity`, and the ledger then refuses further calls.
2. **The database alone rebuilds the twin.**
   - The first call stores the deployment (contract and role addresses) in `gigos.chain_ledgers`. The RPC URL is never stored (ADR-0021).
   - Replay uses the recorded block times.
   - The journal's events carry the chain's transaction hashes, so each can be looked up on the explorer.
3. **Test scaffolding is recorded but kept apart.**
   - Each party's gas top-up (`gas_topup`) and its token approvals for the escrow and the bond (`approve`) are rows that the twin does not replay.
   - Minting test euros stays `fund`.
   - The analytics leave all three out of the protocol's cost.
4. **Bonds on chain.** The negotiation bonds (ADR-0051) are `GigosBond` calls. A deployment made before this ADR gets the bond contract with `deploy --add-bond`; the other contracts stay where they are.
5. **On a chain, a round commitment gets a fresh round id (pricing run plus commit time) and a random salt** (ADR-0021).
6. **Safety rails.**
   - A chain run is at the chain's present: an `--as-of` more than 10 minutes away is refused.
   - It runs only on a database whose bonds and contracts are all on that ledger (a copy taken after pricing).
   - `--limit N` takes at most N new priced pairs.
   - The estimated spend, plus the parties' gas top-ups, must stay under `--max-eth` and under the deploying key's balance.
   - The steps a delivery run is about to execute must also fit `--max-eth` (amendment below).
7. **Rehearsal.** `--ledger anvil` runs the same path with real transactions on a local anvil, deployed as the README's rehearsal of the public path (`deployments/public-31337.json`). `--ledger rehearsal` runs the same path on an in-memory chain (`FakeChain`, chain id 1337) whose receipts carry the ADR-0063 gas table. The analytics label it SIMULATED.

## Consequences

- **What the run delivers.** A Base Sepolia run puts real receipts into the database. A5 then reports the chain's own gas and the fee actually paid, and the delivery label names the chain. Every escrow and bond can be checked on the explorer against the twin (`delivery_service verify --ledger base-sepolia`).
- **What is still SIMULATED.** The parties' decisions (the enclaves' accept or reject, and, from step 4, the delivery plan's submissions and disputes). Only the calls and their costs are real.
- **Costs and limits.**
  - On Base Sepolia gas is cheap, but each new party needs at least 0.0001 ETH of top-up.
  - A run of N pairs needs about N × 1.1 M gas plus 2N top-ups.
  - On Ethereum Sepolia the same run is far more expensive, so keep N small.
- **Risks.**
  - A parity failure leaves a ledger that refuses calls. The cause has to be found before the run can continue.
  - The salt of a chain round is stored in the public schema, so the commitment hides nothing from readers of the database. It only proves that nothing changed after the commitment.

## Amendment (2026-11-12, step 4): delivery on the chain's clock

M confirmed step 4. The delivery mode was left open, so the plan's recommendation stands: the demonstration plan first, then the SIMULATED plan on real days.

1. **`run --demo`.** Each LOCKED escrow of the run's ledger gets the ADR-0021 demonstration plan: every milestone is submitted and accepted at once, and the oracle attests the last milestone of every second escrow. The plan goes into `gigos_private.delivery_schedule` with seed `demo`, and runs in the same call. It also works on the simulated ledger.
2. **`run --simulate` on a chain.** The ADR-0055 plan as it is. Its times count from the real signing time, so a run executes the steps the chain's clock has reached, and the next run continues.
   - A cron job on the Mac runs it, for example every hour, until every escrow is final. The keeper sweep in the same run makes the timeouts in real days.
   - A step's `executed_at` is its block's time. Its distance from the planned `at` is the **slip**, at most about the cron interval; the run's summary reports the largest.
   - Lateness and the early bonus are computed by the escrow from the block times, so a slip can move a day boundary.
   - On the `baseline:5` copy contracts run 4–28 days (median 14), so a full run takes up to four weeks of real time.
3. **Only the run's ledger.** Scheduling and execution take only escrows on the active ledger, so a chain run leaves the simulated ledger's plans alone (and the reverse).
4. **Budget.** Before executing, the run estimates the steps due (150,000 gas each, with the same margin and balance check as contracting) and refuses a run over `--max-eth`, before anything is written.
5. **Labels.** On a real chain the analytics' delivery label names who chose the steps: the demonstration plan, the SIMULATED delivery plan, or neither (single role calls).

**Consequences.** Every escrow state reached on chain is real, including late penalties, early bonuses, disputes, the arbiter's split, timeouts and slashes. The parties' choices stay SIMULATED or scripted.

## Amendment (2026-11-12, step 5): tested on the Solidity contracts

`test_onchain_anvil.py` runs the database ledger on a local anvil chain in public mode: one deploying key, the chain's own clock, gas top-ups and receipts. That is the code path of Base Sepolia. It is skipped without Foundry. Three tests:
- **Contracting and the demonstration plan.** Bonds are posted and applied, the round is committed, and the escrow locks and resolves. The twin rebuilt from the database alone equals every escrow on chain. A5 uses the receipts.
- **The SIMULATED plan with the chain's clock moved a day at a time.** On the test market it ran a revision request and oracle attestations. Every step ran at or after its planned time.
- **Late work, a timeout and the arbiter.** The hirer accepts the first milestone, stays silent on the second (the keeper releases it after the review window), and disputes the late final milestone. The arbiter splits it 50/50 and the late penalty is charged.

Every call's `parity` is `ok`.

**One fix found by the anvil run.** A deployment now includes `GigosBond`. The file runner would therefore have approved the bond contract for every party, an approval it never uses (about 46,000 gas each). Bond approvals are now made only by the database ledger (`AnvilLedger.approve_bond`), so the file runner's costs (ADR-0021) are unchanged.

## Amendment (2026-11-12): the full baseline:5 round rehearsed on anvil

M asked for every contract of the contracting step on chain, not a sample. A copy of M's database after pricing (81 priced pairs, 4 without options) was run on anvil in public mode, the Base Sepolia code path. Because the VM ends processes after each command, the run was in batches: anvil saved its state to a file, and `run_contracting(limit=4)` ran repeatedly.

**Results.**
- All 81 pairs were contracted and locked, and the demonstration plan resolved all 81. All 162 bonds were posted and applied.
- There were 1,668 chain calls, each with a receipt and a parity check of `ok`. `verify` found no problems.
- Gas per contract is **1,525,125, all measured** from the receipts (A5; earlier 21 % estimated). At 1 gwei and €3,000/ETH that is €4.58, 0.49 % of the mean price.
- The funnel, efficiency and surplus figures equal the simulated run: 77 % of the optimum; worker €264 and hirer €220.
- Expected on Base Sepolia, about 1,600 transactions:
  - gas: about 0.001 ETH at 0.006 gwei;
  - parties' gas top-ups: about 0.014 ETH (0.0001 ETH each for about 139 accounts).

**Fixed (each would have stopped or bent a full run on Base Sepolia):**
1. **Private keys with a leading zero digit.** `hex(key)` drops leading zeros, and `cast` refuses the shorter key; about one seat key in sixteen. Keys now go to Foundry as 64 digits (`chain_anvil.key_hex`).
2. **Resume between a pair's two bonds.** A run stopped after the hirer's bond left the pair in negotiation, and the worker's bond was never posted. `open_offers` now completes a pair with a missing bond, and `bonds.post` posts only the missing side.
3. **Robust receipts.** `cast send --json` once printed a second line after the receipt. The receipt is now the first JSON object with a transaction hash.
4. **A database that never contracted.** The fresh-copy check now accepts a database without the contracting tables.
5. **Analytics.**
   - A5 says when the gas is all measured.
   - A12 counts a round from one matching run to the next, so a round contracted in batches stays one round. The baseline:5 copies show one round, 100 % to newcomers; before, they showed 96 % or 21 batches.

## Amendment (2026-12-02): the credential's token ID is the chain's

**Problem.** The credential contract numbers tokens over its whole deployment, and the twin numbered them per database. The parity check compared the escrow's state and money, not the credential. For the running example on Base Sepolia (M708) the database recorded credential 1 while the chain minted token 2; the chain had minted one credential before. The chain client already read the ID (`chain_anvil._summary`, the tenth value of `summary`) but nothing used it.

**Decision.**
1. When a call mints a credential on a real chain, the ledger reads the escrow's `summary`, the twin adopts the chain's token ID (`escrow.Ledger.adopt_credential`), and the ID is recorded with the call in a new nullable column, `chain_transactions.credential`. The journal (`escrow_accounts.credential`, the `CredentialMinted` event) is written from the twin, so it carries the chain's ID.
2. A rebuild from the database adopts the recorded ID, so the twin keeps it without the chain.
3. `credential` is one of the `ESCROW_FIELDS` that parity compares after every call and in `delivery_service verify`; `journal.check` compares it too.
4. The twin's next ID is the highest it holds plus one, so an adopted ID is never reused. On the simulated ledger nothing changes: IDs run 1, 2, 3, …
5. Calls recorded before this amendment get the ID with `python3 -m contracting_service backfill-credentials --ledger L`. It reads `summary` for each minted credential (no gas), refuses unless `docHashOf` of that token is the escrow's docHash, records the ID on the minting call and rewrites the two journal rows. It is idempotent.
6. A database whose `chain_transactions` lacks the column gets it when a ledger is first opened (`db.migrate`).

**Tests.** `test_credential_parity.py`: on a chain that has already minted one credential, the database records token 2, keeps it on a rebuild and verifies; a different token on the chain fails parity; the backfill fixes a database recorded the old way, once, and refuses a token that carries another agreement; an older database gets the column.

