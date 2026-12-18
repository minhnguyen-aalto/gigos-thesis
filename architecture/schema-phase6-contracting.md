# Phase 6 — contracting, Trust Bridge and escrow lock: data flow, tables, documents

> **Steps:**
> - offers and rule-based bilateral verification: [ADR-0049](../adr/0049-offers-and-rule-based-bilateral-verification.md);
> - sign and lock: [ADR-0050](../adr/0050-sign-and-lock-on-an-event-sourced-ledger.md);
> - negotiation bond: [ADR-0051](../adr/0051-negotiation-bond-counted-towards-the-deposit.md);
> - payment journal: [ADR-0052](../adr/0052-payment-journal-from-the-ledger.md);
> - conduct and reliability: [ADR-0053](../adr/0053-conduct-and-reliability-on-the-database.md).
>
> **Design:** C4 L3.6 (Contracting Engine → Trust Bridge), thesis §T3.
>
> **Code:** `contracting_service/` on top of `contracting_engine.py`, `trust_bridge.py` and `escrow.py`.
>
> **Purpose of every column:** [`data-dictionary.md`](data-dictionary.md).

## 1. What the step does

**Input:** pairs in `priced` (Phase 5): their offers in `gigos.option_offers` and their Draft SLAs in `gigos.price_quotes.draft_sla`.

**Output, per pair:** a signed SLA locked in escrow (table `contracts`), with the pair `contracted`. Otherwise the pair ends `rejected` (every offer rejected) or `expired` (deadline passed).

One run (`python3 -m contracting_service run`) does the following, in order:

1. **Expire.** Pairs past their deadline expire; an undecided side of the open offer is recorded as `silent`.
2. **Open.** Offer 1 of every `priced` pair opens, and the pair moves to `negotiation`. Both sides post a bond of 2 % of offer 1's price.
3. **Bilateral Verification Coordinator.** Each side's enclave checks the offer against its own limit for the option's terms (RV in force now), and checks the terms against the structural ZOPA.
   - accept + accept → the offer is `accepted`;
   - a reject → the next offer opens;
   - the last offer rejected → the pair is `rejected` (cooldown).
4. **Draft-SLA Receiver.** For each accepted offer, the Draft SLA must match its SHA-256.
5. **JSON-SLA Serializer and Contingent-Contract Compiler.** `build_sla` produces `gigos.sla/1`: the start is the second acceptance, amounts are in integer cents, dates are unix seconds.
6. **SLA Hasher.** `doc_hash` = keccak-256 of the canonical SLA.
7. **Payload Signer.** EIP-712 typed data and digest, with the hirer's next nonce. Each enclave signs the digest only if it carries the hash of the document it read.
8. **Round commitment.** Once per pricing run, before its first lock, the gateway commits salted hashes of the matching input, the matching and the pricing document.
9. **Bond at lock.** Each side's bond counts towards what it locks (`apply_bond`), so only the rest is new money: the hirer's towards its deposit (price + early-bonus cap), the worker's towards its stake (2 % of the price; ADR-0051 amendment). Both parties have a stake in the escrow before work begins.
10. **Feasibility Evaluator and Blockchain Gateway.** These check the number ranges, that deadlines are in the future, the nonce, the funds and both signatures, then `lock` moves the escrow from NONE to LOCKED.
11. **Result.** The engagement becomes `contracted`, with `contracted_option_id` and `contracted_quote_id`.

A refused lock is recorded in `contract_refusals`. The pair stays in `negotiation`, and the next run retries it. Feasibility is checked before any bond or deposit moves.

**Bonds when no contract is made:**
- **Every offer rejected:** both bonds are refunded.
- **Deadline passed:** a side that did not decide the open offer forfeits its bond to the other side. A side that decided is refunded. If both were silent, both are refunded.

## 2. Tables

### `gigos.contracts`

| Column | Type | Meaning |
|---|---|---|
| `sla_id` | PK | The escrow id = `doc_hash` |
| `match_id`, `contracting_run_id`, `pricing_run_id`, `offer_no`, `option_id`, `quote_id` | | Where it came from |
| `job_id`, `hirer_id`, `worker_id` | | The parties |
| `hirer_address`, `worker_address` | VARCHAR | Signing addresses (PROTOTYPE: the keys that signed the Phase 2 vectors) |
| `sla` | JSON | `gigos.sla/1` (§3) |
| `doc_hash` | VARCHAR | keccak-256 of the canonical SLA |
| `draft_sla_sha256` | VARCHAR | The Draft SLA it was built from |
| `typed_data`, `eip712_digest` | JSON, VARCHAR | The EIP-712 payload and its digest |
| `nonce` | INT | The hirer's nonce |
| `sig_hirer`, `sig_worker` | VARCHAR | 65-byte signatures (hex) |
| `ledger`, `chain_id`, `escrow_address`, `tx` | | Where and how it was locked |
| `state` | VARCHAR | `LOCKED` at lock |
| `start`, `locked_at`, `created_at` | VARCHAR | UTC |

### `gigos.contract_refusals`

| Column | Type | Meaning |
|---|---|---|
| `match_id`, `offer_no`, `at` | PK | The accepted offer and when |
| `contracting_run_id`, `quote_id`, `ledger` | | Context |
| `reason` | TEXT | Why it was refused (digest, feasibility, signature) |

### `gigos.negotiation_bonds`

| Column | Type | Meaning |
|---|---|---|
| `match_id`, `side` | PK | The pair and `hirer` / `worker` |
| `bond_id` | VARCHAR | keccak-256 of the pair and side: the bond on the ledger |
| `party_id`, `address`, `counterparty_address` | | Payer and the other side |
| `cents` | INT | 2 % of offer 1's price |
| `state` | VARCHAR | `POSTED`, `APPLIED` (hirer, at lock), `REFUNDED`, `FORFEITED` |
| `to_address`, `sla_id` | VARCHAR \| NULL | Where it went; the escrow it was applied to |
| `posted_at`, `closed_at`, `post_tx`, `close_tx`, `ledger` | | When and how |

### `gigos.chain_transactions`

| Column | Type | Meaning |
|---|---|---|
| `ledger`, `seq` | PK | The ledger and the order |
| `at`, `time` | VARCHAR, BIGINT | UTC and ledger time (unix) |
| `caller` | VARCHAR | The Blockchain Gateway, or `faucet` |
| `method` | VARCHAR | `fund`, `commit`, `lock`, `post_bond`, `apply_bond`, `refund_bond`, `forfeit_bond` |
| `args` | JSON | The arguments (signatures as hex) |
| `tx` | VARCHAR \| NULL | Transaction id |
| `chain_id`, `block` | INT \| NULL | On a real chain (ADR-0064): the chain and the block that included the call |
| `gas_used`, `gas_price_wei`, `fee_wei`, `l1_fee_wei` | BIGINT \| NULL | On a real chain: the receipt's gas, effective gas price and fee in wei (the L1 data fee is part of the fee on a rollup) |
| `parity` | VARCHAR \| NULL | On a real chain: `ok`, or how the twin and the chain disagreed after the call (the ledger then refuses further calls) |
| `credential` | BIGINT \| NULL | On a real chain: the token ID of the credential this call minted, read from the escrow's `summary`. The credential contract numbers tokens over its whole deployment, so the twin adopts this ID on the call and on every rebuild; parity compares it (ADR-0064 amendment). Older rows get it with `contracting_service backfill-credentials` |

`contracting_service.chain.Chain(db)` rebuilds the simulated ledger by replaying these rows. On a real chain (`Chain(db, "base-sepolia")`, ADR-0064) the same rows rebuild the twin at the recorded block times; the methods `gas_topup` and `approve` are test scaffolding on the chain and are not replayed.

### `gigos.chain_ledgers`

| Column | Type | Meaning |
|---|---|---|
| `ledger` | PK | The ledger name, for example `base-sepolia` |
| `chain_id` | INT | Chain id (84532 for Base Sepolia) |
| `deployment` | JSON | Contract and role addresses: the EIP-712 domain and the roles the twin is built with |
| `registered_at` | VARCHAR | UTC time of the first call |

### `gigos.round_commitments`

| Column | Type | Meaning |
|---|---|---|
| `round_id`, `ledger` | PK | The round (from the pricing run id) and the ledger |
| `pricing_run_id` | VARCHAR | The pricing run committed |
| `salt` | VARCHAR | Derived on the simulated ledger (kept private on a public chain) |
| `hashes` | JSON | `{inputs, matching, pricing}` |
| `chain_id`, `tx`, `at` | | The commit transaction |

### `gigos.ledger_events`

The payment journal ([ADR-0052](../adr/0052-payment-journal-from-the-ledger.md)): every event the contracts emitted, in order.

| Column | Type | Meaning |
|---|---|---|
| `ledger`, `seq` | PK | The ledger and the order |
| `tx`, `block`, `time`, `at` | | Where and when |
| `event` | VARCHAR | `SLALocked`, `PaymentReleased`, `LatePenaltyApplied`, `EarlyBonusPaid`, `Slashed`, `Disputed`, `Resolved`, `Resolved_SLA`, `CredentialMinted`, `BondPosted` / `Applied` / `Refunded` / `Forfeited`, `RoundCommitted`, … |
| `ref_id` | VARCHAR | The escrow (docHash), bond or round |
| `data` | JSON | The event's other fields |

### `gigos.ledger_transfers`

Every stablecoin movement (the token's Transfer events on a chain).

| Column | Type | Meaning |
|---|---|---|
| `ledger`, `seq` | PK | The ledger and the order |
| `tx`, `block`, `time`, `at` | | Where and when |
| `ref_id` | VARCHAR \| NULL | Escrow or bond |
| `from_address`, `to_address` | VARCHAR | From and to (0x0…0 for a mint; the escrow or bond contract) |
| `cents` | BIGINT | Amount |
| `purpose` | VARCHAR | `mint`, `deposit`, `stake`, `bond …`, `milestone payment`, `late penalty`, `early bonus`, `extra revision round`, `extra rounds and stake`, `unused bonus reserve`, `dispute: hirer's share`, `slashed: back to the hirer` |

### `gigos.escrow_accounts`

| Column | Type | Meaning |
|---|---|---|
| `sla_id`, `ledger` | PK | The escrow |
| `state` | VARCHAR | `LOCKED`, `EVALUATE`, `DISPUTED`, `RESOLVED`, `SLASHED` |
| `hirer`, `worker` | VARCHAR | Addresses |
| `price`, `hirer_deposit`, `worker_stake`, `balance` | BIGINT | Cents |
| `paid_worker`, `paid_hirer`, `penalty`, `bonus`, `overage_paid` | BIGINT | Paid out so far, cents |
| `rounds_used`, `next_milestone` | INT | Progress |
| `disputed`, `credential` | | Dispute flag; soulbound token id |
| `updated_at` | VARCHAR | Ledger time of the last event |

### `gigos.contract_milestones`

| Column | Type | Meaning |
|---|---|---|
| `sla_id`, `idx` | PK | The escrow and milestone |
| `amount`, `due`, `due_at` | | Amount (cents) and due date |
| `state` | VARCHAR | `PENDING`, `SUBMITTED`, `RELEASED` |
| `first_submitted_at`, `released_by`, `paid_worker` | | First submission; `hirer`, `oracle`, `timeout` or `arbiter`; paid (cents) |

Invariants checked by `verify`:
- **Per escrow:** deposit + stake + paid extra rounds = paid to the worker + paid to the hirer + balance.
- **Over the ledger:** minted = wallets + escrow balances + posted bonds.

### `gigos.conduct_events`

Rebuilt by `contracting_service reliability`, and by every run, from the offers, contracts and payment journal ([ADR-0053](../adr/0053-conduct-and-reliability-on-the-database.md)).

| Column | Type | Meaning |
|---|---|---|
| `seq` | PK | Order |
| `party_id`, `side`, `match_id`, `offer_no` | | Who and which pair and offer |
| `kind` | VARCHAR | `offer_received`, `decided_accept`, `decided_reject`, `silent_expiry`, `locked`, `on_time`, `late`, `disputed`, `slashed` |
| `at` | VARCHAR | UTC |
| `detail` | VARCHAR | Decision mode; escrow id; the worker's share of a dispute |

### `gigos.reliability`

ADR-0027's record, computed with the file runner's own `reliability_estimates`.

| Column | Type | Meaning |
|---|---|---|
| `party_id` | PK | The worker |
| `side` | VARCHAR | `worker` |
| `successes`, `failures` | DOUBLE | The delivery record (a dispute splits by the arbiter's share; a silent expiry is a failure; a refusal is nothing) |
| `mean`, `estimate`, `factor`, `market_rate`, `kappa` | DOUBLE | Beta posterior, optimistic estimate, factor = estimate / m |
| `offers`, `accepted`, `rejected`, `silent_expiries`, `locked`, `on_time`, `late`, `disputed`, `slashed` | INT | Public counts |
| `as_of` | VARCHAR | When computed |

The API (`GET /reliability/{id}`) returns the factor and the counts only.

## 3. The platform-standard SLA `gigos.sla/1` (`contracts.sla`)

```
{"schema": "gigos.sla/1",
 "header": {task_id, hirer_id, worker_id, hirer_address, worker_address, created_at, start},
 "economic_terms": {currency: "EUR", unit: "cent", pricing_rule, rate_per_hour, hours, price,
                    hirer_deposit (= price + early-bonus cap), worker_stake},
 "logistical_scope": {option_id, revisions_included, review_days, deadline, deliver_by,
                      milestones: [{index, deliverables, amount, due}]},
 "contingency": {late_penalty_per_day, late_penalty_cap, early_bonus_per_day, early_bonus_cap,
                 revision_overage_fee}}
```

The two hashes are kept apart, as on the diagram:
- **`doc_hash`** fingerprints the agreement document;
- **`eip712_digest`** is what the parties sign.

The digest's message carries `docHash`, so a signature binds the document.

## 4. Typical queries

```sql
-- contracts of a run with their escrow transaction
SELECT match_id, hirer_id, worker_id, JSON_EXTRACT(sla, '$.economic_terms.price') / 100 AS eur, tx
FROM gigos.contracts WHERE contracting_run_id = 'K…';
-- the ledger's history
SELECT seq, method, caller, tx FROM gigos.chain_transactions ORDER BY seq;
```
