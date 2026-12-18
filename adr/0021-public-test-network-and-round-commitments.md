# ADR-0021: The escrow runs on a public test network; each round's allocation is committed on chain and can be audited

- **Status:** Accepted
- **Date:** 2026-10-30
- **Decided by:** M (a public blockchain network; on-chain commitments of the off-chain
  allocation; GIG-OS as a proof of concept of a Web3 application, in which the critical
  computing is verifiable)
- **Code:** `contracts/src/GigosCommitments.sol`, `contracts/test/GigosCommitments.t.sol`;
  `escrow.py` (`_commit`, the Python twin); `trust_bridge.py` (`salted_hash`, `round_id`,
  `round_commitment`, `Gateway.commit_round`); `chain_anvil.py` (public mode, gas per
  transaction); `contracting_engine.py` (`demo_plan`); `gigos_market_runner.py` (`deploy`,
  `contract` commits the round, `deliver --demo`, `audit`, `costs`, `--ledger public`); tests in
  `test_contracting_engine.py`, `test_market_runner.py`, `test_chain_anvil.py`

## Context

ADR-0019 put the escrow on a local chain (anvil). Settlement was then verifiable in principle,
but only on a chain that exists on one computer. The thesis frames GIG-OS as a proof of concept of
a Web3 application, taking Web3 to mean computing whose critical parts are verifiable. Two parts
are critical here. The first is **settlement**: who is paid what, and when. The second is
**allocation**: who is matched with whom, and at what price. Settlement runs in the escrow
contract. Allocation runs off chain, in the matching engine, the Option Generator and the Pricing
Engine, and nothing tied the escrows to the allocation that produced them.

## Decision

1. **A public test network, unchanged contracts.** The contracts that run on anvil are deployed
   once on a public Ethereum test network: Sepolia, or Base Sepolia (an Ethereum rollup, with much
   lower fees). `deploy` writes the addresses and the deployment's gas to
   `deployments/public-<chain id>.json`. `contract`, `deliver`, `audit` and `costs` connect to it
   with `--ledger public`. There is no mainnet and no real money.
2. **Keys stay out of git.** One testnet-only key (`GIGOS_PRIVATE_KEY`) and the RPC endpoint
   (`GIGOS_RPC_URL`) are read from a git-ignored `.env`. The RPC endpoint is never written to an
   output file, because provider URLs often contain an API key. On a public network this key
   deploys the contracts and plays the gateway, the oracle, the arbiter and the keeper (on anvil
   these are four development keys). The parties sign with their own keys. In the prototype these
   keys are derived from the market and the seat, so they are test keys; a real service would use
   each person's own wallet. The deploying key sends each party a little test ETH for gas: twice
   the gas a party's calls may need at the current gas price, and at least 0.0001 ETH, because a
   rollup also charges an L1 data fee.
3. **Delivery on a public network is a demonstration.** A public chain's clock cannot be moved,
   so the delivery simulation's late work, revisions, timeouts and disputes cannot be replayed
   there. `deliver` therefore runs the demonstration plan on a public network, and with `--demo`
   elsewhere. In that plan every milestone is submitted and accepted at once, and the oracle
   attests the last milestone of every second contract. Because the work is delivered before it
   is due, the early bonus is paid. The other paths are shown on anvil, where block times follow
   the plan: the parity test (ADR-0019) and the Foundry tests.
4. **Commit the round before any escrow is locked.** A new contract, `GigosCommitments`, stores
   one record per round. The round id is keccak256 of the market fingerprint and the contract
   start. The record holds three hashes:
   - the matching inputs (`matching_input.json`: ranked lists and capacities);
   - the matching (`matching.json`: pairs, the stability certificate, ejected and refused pairs);
   - the pricing (`pricing.json`: the Draft SLAs).

   Each hash is keccak256(salt ‖ canonical JSON). Only the gateway can commit, a round is
   committed once, and empty hashes are refused. `contract` commits the round before the first
   lock and writes `commitments.json`, which holds the salt and the hashes. On a chain the salt
   is 32 random bytes, so a short, guessable document such as a ranked list cannot be found from
   its hash. On the simulated ledger, which is never public, the salt is derived from the round,
   so runs can be reproduced. The salt goes to the people who audit the round, together with the
   files.
5. **The audit re-executes; it does not trust.** `audit` re-checks a round from the market
   folder's files, the salt and the chain:
   - the files hash to the recorded commitment;
   - the chain holds that commitment;
   - the round was committed before the first lock;
   - an independent implementation (the runner's reference deferred acceptance) re-derives the
     same pairs from the committed lists, leaving out the pairs the Option Generator ejected or a
     party refused;
   - the matching is stable on those lists;
   - every locked escrow is an SLA rebuilt from the committed Draft SLA of a matched pair, with
     the same docHash.

   It writes `audit.json` and exits with status 1 if any check fails.
6. **Measure the cost.** Each transaction's gas, gas price and fee (including the L1 data fee on
   a rollup) is read from its receipt and stored with its event in `ledger.json`. `costs` reports:
   - the gas per call;
   - the gas per contract: its escrow calls plus its share of the round's commitment, with the
     two token approvals each account makes once;
   - the deployment's gas, paid once;
   - on a public network, the fee actually paid;
   - the cost in euros at stated gas prices and an assumed ETH price, as a share of the contract
     price, beside a platform's percentage fee.

   Minting test euros and the gas top-ups are test scaffolding and are listed apart.

## Consequences

- **What becomes verifiable.** Settlement can be checked by anyone on a public explorer: escrow
  states, payouts, penalties, bonuses and soulbound credentials. Allocation can be audited after
  the fact by re-execution against a commitment made before the money moved. This is
  verifiability by re-execution, not by proof. The gateway is still one key, and it could commit
  a wrong allocation. What it can no longer do is change the allocation after the commitment
  without the audit showing it. A succinct proof that the matching and the prices were computed
  correctly (a zkVM proof of the engines, verified on chain) is future work.
- **What the audit cannot show.** It cannot show that the ranked lists reflect what people
  actually want: that is the elicitation's accuracy, measured by the human test set. The escrow
  does not check the commitment when it locks, because it does not know which round an SLA
  belongs to. The audit makes that link by rebuilding the docHashes.
- **Measured gas** (synthetic market, 5 x 5, seed 3), per call:

  | Call | Gas |
  | --- | --- |
  | lock | about 490,000 |
  | submit | 48,000-52,000 |
  | accept | 152,000-156,000 (more when it mints the credential) |
  | oracle attest | 211,000-249,000 |
  | round commitment | 114,000 |
  | token approval | 37,000-46,000, once per account |
  | deployment | 4.5 million, once |

  - A contract costs 1.1 to 1.25 million gas.
  - At 1 gwei and an assumed €3,000 per ETH that is about €3.6-3.7, or 0.12 % of the contract
    price on average, against a 20 % platform fee of about €820 on the same contracts.
  - At 0.01 gwei it is about €0.04.

  These are assumptions about gas and ETH prices, stated on the command line. The fee actually
  paid on Base Sepolia is given next.
- **Measured on Base Sepolia** (chain 84532, deployed 2 November 2026; synthetic market 6 x 6,
  seed 5; three contracts worth €3,030.77 in all, delivered by the demonstration plan):
  - The audit passed all six checks (three pairs, three escrows).
  - Gas per call, mean: lock 462,000; round commitment 114,000; accept 179,000; submit 53,000;
    oracle attest 237,000; token approval 46,000. The deployment used 4.50 million gas.
  - A contract used 0.82-1.16 million gas, 0.98 million on average, counting its share of the
    round's commitment and the first token approvals.
  - The gas price was 0.005-0.006 gwei. The round's calls cost 0.0000182 ETH in all and the
    deployment 0.0000265 ETH. Test ETH has no market price.
  - At the assumed €3,000 per ETH that is €0.055 for the round, €0.018 per contract,
    0.002 % of the mean contract price (€1,010). A 20 % platform fee on the same contracts
    is €606, about 11,000 times more.
  - The rollup's L1 data fee was under 10,000 wei per transaction, a negligible part of each
    fee. That holds for this testnet today. On a main network the gas price and the L1 data fee
    differ; only the gas used carries over.
  - Minting test euros and the gas top-ups are not counted.
  - Transactions: the round commitment
    (https://sepolia.basescan.org/tx/0x2a1a0cda69c6f692d47f4e9f20ddb958413fb3721ede02ac2aadbbede97bb827) and the first
    lock (https://sepolia.basescan.org/tx/0xf925a50d8b4530e83fcdc2c443f19684fb38e61cd41f5ebdd17c0f8f189f8a8d). The
    contract addresses are in `deployments/public-84532.json`.
- **Public data.** A public chain makes pseudonymous addresses, prices, milestone amounts,
  deadlines and docHashes public; the SLA text and the preferences are not on chain. For a real
  service, confidential terms are an open problem.
- **Still mocks.** MockEUR stands in for a euro stablecoin, and MockVerifier for a real
  deliverable verifier; the oracle and the arbiter are single keys.
- **Reproducibility is unchanged.** `evaluate` and the thesis numbers do not touch the chain.
  The simulated ledger now also records the commitment, and repeated runs produce identical files.
