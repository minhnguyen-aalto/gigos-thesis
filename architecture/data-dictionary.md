# Data dictionary — the GIG-OS database (Phases 2–7)

> Generated from `elicitation_mock/schema_text.py` by `python3 -m elicitation_mock.schema_docs --markdown`; do not edit by hand (`test_docs_schemas.py` checks it). The same texts are the `COMMENT`s of the MySQL tables and columns ([`mysql_schema.sql`](../schemas/phase2/mysql_schema.sql)). Formats and rules per phase: [`schema-phase2-elicitation.md`](schema-phase2-elicitation.md), [`schema-phase3-matching.md`](schema-phase3-matching.md), [`schema-phase4-options.md`](schema-phase4-options.md), [`schema-phase5-pricing.md`](schema-phase5-pricing.md), [`schema-phase6-contracting.md`](schema-phase6-contracting.md), [`schema-phase7-delivery.md`](schema-phase7-delivery.md).

`gigos` holds what may leave a person's device; `gigos_private` holds what each person's enclave keeps (and, marked so, values kept only for evaluation).

## Tables

| Table | Phase | Purpose |
|---|---|---|
| [`gigos.elicitation_runs`](#gigoselicitation_runs) | 2 | One row per elicitation run (Phase 2): the mock's parameters, settings and sources, so every vector and score can be traced to how it was produced. |
| [`gigos.scenarios`](#gigosscenarios) | 3 | Named scenarios (baseline, hand-written test markets, robot or UI runs) that group epochs (ADR-0034). |
| [`gigos.epochs`](#gigosepochs) | 3 | One market snapshot per scenario: which elicitation run it uses and where the data came from. Matching and options run per epoch. |
| [`gigos.pipeline_runs`](#gigospipeline_runs) | 3 | Every run of a pipeline step (matching, options): status, idempotent id, parameters, summary and error, so a UI or API can start and poll it (ADR-0034, ADR-0041). |
| [`gigos.hirers`](#gigoshirers) | 2 | Public hirer profiles from Phase 1 (one per client fingerprint), versioned by epoch. |
| [`gigos.workers`](#gigosworkers) | 2 | Public worker profiles from Phase 1 with mocked logistics (lead time, max gigs), versioned by epoch. |
| [`gigos.jobs`](#gigosjobs) | 2 | Public job postings from Phase 1 with mocked logistics (hours, deadline, scope, review days, deliverables), versioned by epoch. |
| [`gigos.job_worker_preferences`](#gigosjob_worker_preferences) | 2 | Each job's saved picks of workers (top-x by skill overlap), the hirer side's candidate list. |
| [`gigos.worker_job_preferences`](#gigosworker_job_preferences) | 2 | Each worker's saved picks of jobs (top-y by skill overlap), the worker side's candidate list. |
| [`gigos.hirer_vectors`](#gigoshirer_vectors) | 2 | Public preference vector of each hirer per elicitation run: weights, ranked acceptable workers, capacity, profile; signed by the seat (ADR-0028). |
| [`gigos.job_vectors`](#gigosjob_vectors) | 2 | ADR-0066: the matching seat of each job per elicitation run: the workers its hirer accepted for that job, best first, capacity 1; signed by the hirer. |
| [`gigos.worker_vectors`](#gigosworker_vectors) | 2 | Public preference vector of each worker per elicitation run: weights, ranked acceptable jobs (ADR-0066), capacity, profile; signed by the seat. |
| [`gigos.epoch_participants`](#gigosepoch_participants) | 3 | Frozen matching input per run: every seat with its capacity, list hash and signature check (replay, Q1, Q10). |
| [`gigos.epoch_preferences`](#gigosepoch_preferences) | 3 | Frozen matching input per run: every entry of every ranked list, with in-market and mutual flags (Q1, Q9). |
| [`gigos.matches`](#gigosmatches) | 3 | The stable matching of a run: one row per matched pair with both ranks, the job it was ranked through and a price-risk flag (Phase 3). |
| [`gigos.unmatched`](#gigosunmatched) | 3 | Seats a matching run left with capacity, and why (empty list, no mutual partner, outcompeted, capacity unfilled). |
| [`gigos.matching_evaluations`](#gigosmatching_evaluations) | 3 | Checks and figures of a matching run: stability, reference engine, the other proposing side, certificate, hashes, versions (Q1-Q10). |
| [`gigos.option_sets`](#gigosoption_sets) | 4 | Phase 4: one row per matched pair of an options run: the job, status (ok, fewer_than_min, no_option_above_rv, empty_zopa) and how many templates survived each step (ADR-0040). |
| [`gigos.options`](#gigosoptions) | 4 | Phase 4: the un-priced options of each pair (milestones, revision rounds, due day, review days, why chosen); no price, no rank. Input of Pricing. |
| [`gigos.pote_disclosures`](#gigospote_disclosures) | 4 | Phase 4: what each side's enclave shared with the Option Generator (allow-listed non-financial limits), signed (POTE, ADR-0040). |
| [`gigos.engagements`](#gigosengagements) | 5 | Phase 5 (ADR-0042): one row per matched pair, the source of truth of its status from matching to done (matched, options_ready, no_options_found, priced, no_price_found, negotiation, contracted, rejected, expired, done, abandoned); decides which jobs and workers the next matching run may use and which (job, worker) pairs sit out a cooldown (ADR-0046). |
| [`gigos.engagement_events`](#gigosengagement_events) | 5 | Phase 5: append-only history of every status change of a pair (who changed it, in which run, why), for audit and the thesis. |
| [`gigos.job_status`](#gigosjob_status) | 5 | Phase 5: each job's current engagement status, kept with its pair's; matching uses only jobs whose status is new, no_options_found, no_price_found, rejected, expired or abandoned (never done). |
| [`gigos.worker_status`](#gigosworker_status) | 5 | Phase 5: each worker's current status and number of active pairs; a worker is free while active pairs < max_gigs (done, released and new workers are free). |
| [`gigos.pricing_markets`](#gigospricing_markets) | 5 | Phase 5 (ADR-0043): one row per pricing run: the Fisher market over the epoch (sizes, convergence, prices, bargaining power), counts, and the whole public pricing document (gigos.pricing/1) with its SHA-256. |
| [`gigos.priced_pairs`](#gigospriced_pairs) | 5 | Phase 5: one row per pair a pricing run looked at: priced or no_price_found, the worker's Fisher price and β, the selected (most balanced) option and why, the order the options are offered in, and the negotiation deadline. |
| [`gigos.price_quotes`](#gigosprice_quotes) | 5 | Phase 5: the price of every option: hours, rate, price, whether it clears, the Fisher-only comparison rate, the reason (which logic and numbers), its offer number, and the Draft SLA document (gigos.draft_sla/1) that Contracting turns into the signed SLA and the escrow registration. |
| [`gigos.option_offers`](#gigosoption_offers) | 5 | Phase 5-6: the priced options of a pair in the order they will be offered (offer 1, 2, 3; written pending by pricing, opened one at a time in negotiation): pending, open, accepted, rejected, expired or not_needed, with who decided and when; from Phase 6 (ADR-0049) each side's decision, time, public reason and mode (verify or manual). |
| [`gigos.contracts`](#gigoscontracts) | 6 | Phase 6 (ADR-0050): one row per signed SLA locked in escrow: the platform-standard SLA (gigos.sla/1, built from the pair's accepted Draft SLA), its keccak-256 document hash (the escrow id, the Single Source of Truth), the EIP-712 payload and digest both parties signed, both signatures, the nonce, the lock transaction, the ledger and the escrow state at lock. |
| [`gigos.contract_refusals`](#gigoscontract_refusals) | 6 | Phase 6 (ADR-0050): an accepted offer the Contracting Engine or the Trust Bridge refused to lock (a Draft SLA that does not match its digest, a failed feasibility or signature check), with the reason; the pair stays in negotiation and the next run retries it. |
| [`gigos.negotiation_bonds`](#gigosnegotiation_bonds) | 6 | Phase 6 (ADR-0051): each side's negotiation bond, 2 % of offer 1's price, posted when offer 1 opens: at lock each side's counts towards what it locks (APPLIED): the hirer's towards its escrow deposit, the worker's towards its 2 % stake (ADR-0051 amendment); a rejected pair refunds both; at expiry a side that did not decide forfeits its bond to the other side (both silent: both refunded). |
| [`gigos.chain_transactions`](#gigoschain_transactions) | 6 | Phase 6 (ADR-0050): every call on the simulated ledger in order (faucet funding, round commitments, locks), with caller, method, arguments and ledger time; the ledger is rebuilt by replaying them (event sourcing). Only the Blockchain Gateway writes. On a real chain (ADR-0064) each call also carries its receipt (block, gas, fee) and the twin-versus-chain parity check. |
| [`gigos.chain_ledgers`](#gigoschain_ledgers) | 6 | ADR-0064: each ledger kept on a real chain (for example base-sepolia): its chain id and the deployment (contract and role addresses) the twin is built for, so the ledger can be rebuilt from the database alone. |
| [`gigos.ledger_events`](#gigosledger_events) | 6 | Phase 6 (ADR-0052), payment journal: every event the escrow and bond contracts emitted on the ledger, in order (SLALocked, PaymentReleased, LatePenaltyApplied, EarlyBonusPaid, Slashed, Disputed, Resolved, CredentialMinted, Bond*, RoundCommitted); derived from chain_transactions and written in the same step. |
| [`gigos.ledger_transfers`](#gigosledger_transfers) | 6 | Phase 6 (ADR-0052), payment journal: every movement of the euro stablecoin (the token's Transfer events on a chain): faucet mint, deposit and stake into escrow, bonds, milestone payments, penalty, bonus, refunds, with from, to, cents and purpose. |
| [`gigos.escrow_accounts`](#gigosescrow_accounts) | 6 | Phase 6 (ADR-0052): one row per escrow, kept current: state, deposit, stake, balance, paid to the worker and to the hirer, late penalty, early bonus, paid extra revision rounds, next milestone. |
| [`gigos.contract_milestones`](#gigoscontract_milestones) | 6 | Phase 6 (ADR-0052): one row per milestone of each escrow: amount, due date, state (PENDING, SUBMITTED, RELEASED), first submission, who released it, paid to the worker. |
| [`gigos.conduct_events`](#gigosconduct_events) | 6 | Phase 6 (ADR-0053): what each party did, rebuilt from the offers, contracts and the payment journal: offer received, decided in time (accept or reject), silent at the deadline, locked, and the worker's delivery outcome once the escrow is final (on time, late, disputed with the arbiter's split, slashed). |
| [`gigos.reliability`](#gigosreliability) | 6 | Phase 6 (ADR-0027, ADR-0053): per worker, the outer MAPE-K loop's public reliability record: a Beta estimate of delivering on time and undisputed (prior at the market rate, optimism kappa for newcomers) and the factor hirers' rankings may multiply by (off by default); a silent expiry counts like an abandoned contract, a refusal never counts. |
| [`gigos.mapek_gate_decisions`](#gigosmapek_gate_decisions) | 7 | MAPE-K Assess (ADR-0060; Algorithm 12 line 19): every decision of the assessment gate. synthetic: a proposed kappa against the kappa in force on held-out SIMULATED markets; database: the next round with the reliability factor off and on, on two copies of the database (SIMULATED delivery). Accepted only if the realised share of the optimum does not fall and newcomers' share does not fall by more than the tolerance. The kappa in force is the latest accepted synthetic one. |
| [`gigos.skill_evidence`](#gigosskill_evidence) | 7 | Phase 7 (ADR-0056; Alg. 10, ADR-0020): each skill a job required, verified for the worker by an undisputed RESOLVED escrow that minted the soulbound credential; recorded, not used in matching (ADR-0025). |
| [`gigos.round_commitments`](#gigosround_commitments) | 6 | Phase 6 (ADR-0021, ADR-0050): per pricing run, the salted keccak-256 hashes of the matching input, the matching (pairs and certificate) and the pricing document, anchored on the ledger before the run's first lock; the salt is derived on the simulated ledger (never public) and random on a public chain. |
| [`gigos.capacity_ledger`](#gigoscapacity_ledger) | 5 | Phase 5b (ADR-0044): capacity in hours, kept current: per worker its capacity hours (elicited, or changed by an event), the hours committed by its active pairs and the hours left; per job its hours and posted rate per week (listing, or changed by an event), its budget and whether it is open. Matching and the market read it. |
| [`gigos.market_events`](#gigosmarket_events) | 5 | Phase 5b: the market's event outbox: every pair status change, job change (hours, rate, closed, reopened) and worker change (capacity, unavailable, available), in order; the market watcher re-solves the Fisher market after new events. |
| [`gigos.market_snapshots`](#gigosmarket_snapshots) | 5 | Phase 5b: the Fisher market solved over every active participant, after events (watcher, warm start) or by a pricing run: size, convergence, the three conditions, prices, bargaining power and the agents and edges it used. |
| [`gigos_private.seat_private`](#gigos_privateseat_private) | 2 | PRIVATE: what each seat's enclave keeps: elicited RV, BATNA, limits, beliefs, contract-term importances, hidden truth (evaluation only). |
| [`gigos_private.hirer_job_private`](#gigos_privatehirer_job_private) | 2 | PRIVATE: per job of a hirer: elicited RV (max EUR/h), latest day, price-for-terms steps, BATNA (ADR-0039). |
| [`gigos_private.candidate_scores`](#gigos_privatecandidate_scores) | 2 | PRIVATE: every candidate each seat scored, accepted or not, with the reason; the ranked list is the accepted ones by utility. |
| [`gigos_private.option_assessments`](#gigos_privateoption_assessments) | 4 | PRIVATE, evaluation only: every Phase 4 template with the worker floor, hirer ceiling, R1 bit, both ranks, Pareto layer and label. |
| [`gigos_private.price_assessments`](#gigos_privateprice_assessments) | 5 | PRIVATE, evaluation only: for every priced option the worker minimum and hirer maximum for its terms (from the elicited RVs and price-for-terms steps), where the rate sits between them, and both sides' utilities used to select the most balanced option. |
| [`gigos_private.pricing_inputs`](#gigos_privatepricing_inputs) | 5 | PRIVATE (ADR-0045): a digest of the inputs each pair was priced with (both limits, their price-for-terms steps, the job terms); a no_price_found pair may be priced again only when it changed. |
| [`gigos_private.pair_opposition`](#gigos_privatepair_opposition) | 5 | PRIVATE, evaluation only (ADR-0048): the opposition of each priced pair's negotiation scenario (Baarslag 2016): with price as the only issue (legacy), over the Phase 4 templates that meet both RVs (GigOS), and the selected contract's distance to complete satisfaction (1, 1). Computed from enclave-held importances and limits; only run-level means are public (pipeline_runs.summary). |
| [`gigos_private.delivery_schedule`](#gigos_privatedelivery_schedule) | 7 | PRIVATE, evaluation only (ADR-0055): the SIMULATED delivery plan of each locked escrow (contracting_engine.DeliveryModel, ADR-0018 assumptions, scaled by a MOCKED per-worker risk): each step's time, role, call and arguments, and whether it ran, was refused by the escrow, or was skipped because the escrow was already final. |
| [`gigos_private.limit_advice`](#gigos_privatelimit_advice) | 7 | PRIVATE (ADR-0058; MAPE-K Plan, Algorithm 12 lines 10-11): once a pricing run's round is closed, each party of its market left without a contract whose own limit lay beyond every rate that cleared for comparable counterparts gets a fixed sentence; no number, no counterpart's limit; the limit is never changed. |
| [`gigos_private.rv_updates`](#gigos_privaterv_updates) | 5 | PRIVATE (ADR-0047): each refinement of a reservation value by its party after pricing feedback, checked like the setup question; append-only; every step reads the RV in force at its own time. |
| [`gigos_private.interest_signals`](#gigos_privateinterest_signals) | 3 | PRIVATE (US-43/44): a hirer's or a worker's hidden mark on a candidate pair (interested, or withdrawn); append-only, the latest row per party, job and worker is in force; only the matching engine reads it, and only at the next round. |
| [`gigos_private.match_evaluation_truth`](#gigos_privatematch_evaluation_truth) | 3 | PRIVATE, evaluation only: a matching run judged against the hidden true preferences (Q5). |
| [`gigos_private.elicitation_dialogue`](#gigos_privateelicitation_dialogue) | 2 | PRIVATE: every question and answer of each seat's interview, contract-preference and setup (RV) blocks. |
| [`gigos_private.llm_calls`](#gigos_privatellm_calls) | 2 | PRIVATE (ADR-0065): every call to the language model during a seat's interview (the LLM persona and the answer parser): model, SHA-256 of the prompt and of the reply (no text; the answer itself is in elicitation_dialogue), tokens and latency. |

## Engagement status (Phase 5, ADR-0042)

Every matched pair has one row in gigos.engagements; its job and worker carry the same status in gigos.job_status and gigos.worker_status. Released = free for the next matching run. A worker is free while its active pairs (matched, options_ready, priced, negotiation, contracted) are fewer than max_gigs.

| Status | Set by | Job and worker | Same pair matched again? |
|---|---|---|---|
| `matched` | matching run | Busy: not in the next matching run | – |
| `options_ready` | options run (ok, fewer_than_min) | Busy | – |
| `no_options_found` | options run (no_option_above_rv, empty_zopa) | Both released | Yes |
| `priced` | pricing run (at least one option has a price; 7-day deadline starts) | Busy: not in the next matching run | – |
| `no_price_found` | pricing run (no option has a price; every price empty) | Both released | Yes |
| `negotiation` | an offer is open (Phase 6) | Busy: not in the next matching run | – |
| `contracted` | an offered option accepted (Phase 6; by hand until then) | Busy: not in the next matching run | – |
| `rejected` | every offered option rejected | Both released | After a cooldown: 30 days, then 90, never after the 3rd refusal of the same (job, worker) pair |
| `expired` | no agreement within 7 days of pricing (negotiation_expires_at) | Both released | After a cooldown: 30 days, then 90, never after the 3rd refusal of the same (job, worker) pair |
| `done` | escrow RESOLVED (Phase 7, ADR-0056) | Worker free again; job never matched again | – |
| `abandoned` | escrow SLASHED: the worker abandoned the job (Phase 7, ADR-0056) | Both released: the job is matched again | Never: that (job, worker) pair is blocked for good |

Data flow:

```
matching   → matches, engagements = matched; job_status, worker_status = busy
options    → option_sets, options; engagements = options_ready | no_options_found
pricing    → pricing_markets (pricing_doc gigos.pricing/1), priced_pairs, price_quotes
             (reason, draft_sla gigos.draft_sla/1 per clearing option), option_offers,
             price_assessments, pair_opposition (PRIVATE); engagements = priced | no_price_found
offers     → (Phase 6, ADR-0049) offer 1 open: negotiation, both post a 2 % bond (ADR-0051);
             each side decides (enclave rule or a
             person); offer n rejected → offer n+1 open;
             all rejected → rejected; both accept → offer accepted, then signed and locked → contracted
             (contracted_option_id, contracted_quote_id); 7 days after pricing → expired
contracting → (ADR-0050) price_quotes.draft_sla of the accepted offer (digest checked) →
             contracting_engine.build_sla → gigos.sla/1 → doc hash, EIP-712 signatures →
             round commitment (once per pricing run) → hirer's bond applied, worker's
             refunded (negotiation_bonds, ADR-0051) → escrow LOCKED → contracts,
             chain_transactions; engagements = contracted; escrow RESOLVED → done,
             SLASHED → abandoned (the job reopens; ADR-0056); skill_evidence on RESOLVED
journal    → (ADR-0052) every ledger call also writes ledger_events, ledger_transfers,
             escrow_accounts, contract_milestones (rebuilt from chain_transactions by verify)
delivery   → (ADR-0054) role calls and the keeper sweep on the ledger (journal follows);
             SIMULATED: delivery_schedule (PRIVATE, ADR-0055) runs the steps due
advice     → (ADR-0058) a closed round → limit_advice (PRIVATE) for parties whose own limit lay
             beyond every cleared rate; shown in their RV feedback; the limit never changes
gate       → (ADR-0060) mapek_gate_decisions: a proposed kappa on held-out SIMULATED markets,
             the factor off/on on database copies; the kappa in force = latest accepted
reliability → (ADR-0053) conduct_events from offers, contracts and the journal → reliability
             (ADR-0027 estimate and factor per worker; off in matching by default)
```

## gigos.elicitation_runs

One row per elicitation run (Phase 2): the mock's parameters, settings and sources, so every vector and score can be traced to how it was produced.

Primary key: `run_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `run_id` | VARCHAR(40) | no | Hash of settings + mock parameters + the processed data read (ADR-0034) |
| `seed` | INT | no | Random seed of the mock (settings.json seed unless overridden) |
| `noise` | DOUBLE | no | s.d. of the scripted answers |
| `max_turns` | INT | no | Most interview questions per seat |
| `sd_threshold` | DOUBLE | no | Interview stops when every belief s.d. is below it |
| `mock_version` | VARCHAR(255) | no | Version of the mock rules |
| `settings_json` | LONGTEXT | no | The Phase 1 settings.json |
| `sources_json` | LONGTEXT | no | {processed_dir, jobs_sha256, workers_sha256, processed_sha256} (the last: hash of the Phase 1 files read, part of the run id) |
| `hirers_completed_at` | VARCHAR(255) | yes | When each program finished |
| `workers_completed_at` | VARCHAR(255) | yes | When each program finished |
| `hirer_vectors` | INT | yes | Number of hirer vectors written by the hirer program |
| `worker_vectors` | INT | yes | Number of worker vectors written by the worker program |
| `returning_round` | LONGTEXT | yes | ADR-0059: a returning round (MAPE-K Execute) — digest of the workers' reliability factors and the carried refined RVs, kappa, market rate, newcomer factor, counts; NULL for a first round |

## gigos.scenarios

Named scenarios (baseline, hand-written test markets, robot or UI runs) that group epochs (ADR-0034).

Primary key: `scenario_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `scenario_id` | VARCHAR(40) | no | e.g. baseline, scope-off, robot-churn-01 |
| `description` | MEDIUMTEXT | yes | What the scenario tests or represents |
| `created_at` | VARCHAR(255) | no | When the scenario was created (ISO 8601, UTC) |

## gigos.epochs

One market snapshot per scenario: which elicitation run it uses and where the data came from. Matching and options run per epoch.

Primary key: `epoch_id`. References: `scenario_id` → `gigos.scenarios.scenario_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `epoch_id` | VARCHAR(40) | no | Epoch id: <scenario_id>:<epoch_no> |
| `scenario_id` | VARCHAR(40) | no | The scenario this epoch belongs to |
| `epoch_no` | INT | no | 1, 2, … within the scenario: the time axis of Q3, Q4, Q8, Q9 |
| `data_source` | VARCHAR(255) | no | Where the epoch's data came from: import (raw files), ui or robot |
| `elicitation_run_id` | VARCHAR(40) | no | The vectors of this epoch |
| `created_at` | VARCHAR(255) | no | When the epoch was created (ISO 8601, UTC) |
| `note` | MEDIUMTEXT | yes | What changed in this epoch |

## gigos.pipeline_runs

Every run of a pipeline step (matching, options): status, idempotent id, parameters, summary and error, so a UI or API can start and poll it (ADR-0034, ADR-0041).

Primary key: `pipeline_run_id`. References: `epoch_id` → `gigos.epochs.epoch_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `pipeline_run_id` | VARCHAR(40) | no | P + hash of (step, epoch, parameters): the same request gets the same id |
| `epoch_id` | VARCHAR(40) | no | The epoch the run worked on |
| `step` | VARCHAR(255) | no | matching, options, pricing, contracting (ADR-0050) or delivery (ADR-0054) |
| `params` | LONGTEXT | no | The run's parameters: matching {proposer, engine, availability_sha?, engage?}; options {matching_run_id, min_options, due_step, review_window, stage_single, r1}; pricing {options_run_id, rule, select, supply, …}; contracting {as_of, ledger, mode}; delivery {as_of, ledger, simulate} |
| `params_sha` | VARCHAR(255) | no | SHA-256 of params; part of the idempotent run id |
| `status` | VARCHAR(255) | no | running, succeeded, failed (queued reserved for an asynchronous API) |
| `requested_by` | VARCHAR(255) | no | Who started the run: cli, api, ui or robot |
| `started_at` | VARCHAR(255) | yes | When the run started (ISO 8601, UTC) |
| `finished_at` | VARCHAR(255) | yes | When the run finished (ISO 8601, UTC); NULL while running |
| `summary` | LONGTEXT | yes | Headline numbers for a UI (matches, unmatched, mutual edges, checks, certificate) |
| `error` | MEDIUMTEXT | yes | Error message of a failed run; NULL otherwise |

## gigos.hirers

Public hirer profiles from Phase 1 (one per client fingerprint), versioned by epoch.

Primary key: `hirer_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `hirer_id` | VARCHAR(40) | no | Stable hirer id from Phase 1 (C + hash of the client fingerprint) |
| `client_country` | VARCHAR(255) | yes | Client country as posted (cleaned) |
| `client_state` | VARCHAR(255) | yes | Client state or city as posted (Freelancer; NULL for Upwork) |
| `client_average_rating` | DOUBLE | yes | Client rating 0-5 (Freelancer; Upwork Apify export) |
| `client_review_count` | INT | yes | Reviews of the client; with the other client fields it identifies the hirer (no client id exists) |
| `fingerprint_reliable` | TINYINT(1) | no | True when the fingerprint very likely identifies one client (Freelancer: the client has reviews; Upwork: more than one job posted) |
| `job_count` | INT | no | Jobs of this hirer in the database (its capacity) |
| `first_seen_epoch` | VARCHAR(40) | yes | Epoch in which the row first and last appeared (ADR-0034) |
| `last_seen_epoch` | VARCHAR(40) | yes | Epoch in which the row first and last appeared (ADR-0034) |
| `data_source` | VARCHAR(255) | yes | Origin of the row: import, ui or robot |
| `platform` | VARCHAR(255) | yes | freelancer / upwork (ADR-0037) |

## gigos.workers

Public worker profiles from Phase 1 with mocked logistics (lead time, max gigs), versioned by epoch.

Primary key: `worker_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `worker_id` | VARCHAR(40) | no | Stable worker id from Phase 1 (W + hash of name, country, locality, title) |
| `name` | VARCHAR(255) | no | Display name as listed |
| `country` | VARCHAR(255) | yes | Country as listed |
| `locality` | VARCHAR(255) | yes | City or region as listed |
| `title` | VARCHAR(255) | yes | Profile headline |
| `skills` | LONGTEXT | no | Normalised skills (JSON array) |
| `hourly_rate` | DOUBLE | yes | Asking rate as listed, in currency (USD on Upwork) |
| `currency` | VARCHAR(255) | no | Currency of hourly_rate |
| `asking_rate_eur` | DOUBLE | yes | Asking rate converted to EUR per hour |
| `within_rate_band` | TINYINT(1) | no | Asking rate <= rate_band x the median posted rate (Phase 1 flag) |
| `job_success` | DOUBLE | yes | Upwork job-success score, 0-1 |
| `total_jobs` | INT | yes | Jobs done on the platform |
| `total_hours` | DOUBLE | yes | Hours worked on the platform |
| `lead_time_days` | INT | no | Mocked: days to first delivery |
| `max_gigs` | INT | no | Mocked: concurrent gigs (its capacity) |
| `logistics_synthetic` | TINYINT(1) | no | 1 = the two fields above are mocked |
| `first_seen_epoch` | VARCHAR(40) | yes | Epoch in which the row first and last appeared (ADR-0034) |
| `last_seen_epoch` | VARCHAR(40) | yes | Epoch in which the row first and last appeared (ADR-0034) |
| `data_source` | VARCHAR(255) | yes | Origin of the row: import, ui or robot |
| `field_sources` | LONGTEXT | yes | ADR-0047: where each mocked logistics field comes from (mocked, or a real field); NULL before mock version 5 |

## gigos.jobs

Public job postings from Phase 1 with mocked logistics (hours, deadline, scope, review days, deliverables), versioned by epoch.

Primary key: `job_id`. References: `hirer_id` → `gigos.hirers.hirer_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `job_id` | VARCHAR(40) | no | Stable job id from Phase 1: J<projectId> (Freelancer) or JU<hex> (Upwork) |
| `hirer_id` | VARCHAR(40) | no | The hirer that posted the job |
| `project_id` | VARCHAR(255) | no | The posting id on its platform (Freelancer projectId, Upwork uniq_id or id) |
| `title` | MEDIUMTEXT | yes | Job title (cleaned) |
| `required_skills` | LONGTEXT | no | Normalised skills the job asks for |
| `rate_type` | VARCHAR(255) | yes | hourly or fixed |
| `currency` | VARCHAR(255) | yes | Currency of the posted price |
| `avg_price` | DOUBLE | yes | Posted price (midpoint of the range) in currency |
| `posted_rate_eur` | DOUBLE | yes | Posted hourly rate in EUR (hourly jobs only; imputed for Upwork postings without one) |
| `market_eligibility` | VARCHAR(255) | no | ok, or why the job cannot be a market seat (e.g. rate outside the filter) |
| `hours_per_week` | INT | no | Mocked hours of work per week |
| `deadline_days` | INT | no | Mocked; equal (deadline = contract due date) |
| `due_days` | INT | no | Mocked; equal (deadline = contract due date) |
| `review_days` | INT | no | Mocked: days to review each delivery |
| `revisions_included` | INT | no | Mocked: revision rounds included in the posted scope |
| `unpaid_test` | TINYINT(1) | no | Mocked: the job asks for an unpaid test |
| `deliverables` | LONGTEXT | no | Mocked: one deliverable named after the job; Upwork: 1–3 staged deliverables by project type |
| `logistics_synthetic` | TINYINT(1) | no | 1 = the mocked fields above |
| `first_seen_epoch` | VARCHAR(40) | yes | Epoch in which the row first and last appeared (ADR-0034) |
| `last_seen_epoch` | VARCHAR(40) | yes | Epoch in which the row first and last appeared (ADR-0034) |
| `data_source` | VARCHAR(255) | yes | Origin of the row: import, ui or robot |
| `platform` | VARCHAR(255) | yes | Source platform: freelancer or upwork (ADR-0037) |
| `rate_imputed` | TINYINT(1) | yes | True when posted_rate_eur was imputed (Upwork posting without a scraped rate) |
| `rate_source` | VARCHAR(255) | yes | How posted_rate_eur was set: posted, posted hourly range, fixed price, or which median was imputed |
| `project_type` | VARCHAR(255) | yes | Upwork fields that shape the mocked deliverables and hours |
| `workload` | VARCHAR(255) | yes | Upwork fields that shape the mocked deliverables and hours |
| `duration` | VARCHAR(255) | yes | Upwork duration band (Apify export); bounds the deadline when present (ADR-0047) |
| `field_sources` | LONGTEXT | yes | ADR-0047: per logistics field, mocked or the real field it came from (upwork workload band, upwork duration band, upwork project type); NULL before mock version 5 |

## gigos.job_worker_preferences

Each job's saved picks of workers (top-x by skill overlap), the hirer side's candidate list.

Primary key: `job_id, worker_id`. References: `job_id` → `gigos.jobs.job_id`, `worker_id` → `gigos.workers.worker_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `job_id` | VARCHAR(40) | no | The job whose list this is |
| `worker_id` | VARCHAR(40) | no | The worker the job picked |
| `pref_rank` | INT | no | 1 = best (rank is reserved in MySQL 8) |
| `skill_overlap` | DOUBLE | no | Share of the job's skills the worker covers, in (0, 1] |
| `matched_skills` | LONGTEXT | no | The job skills the worker covers |
| `first_seen_epoch` | VARCHAR(40) | yes | Epoch in which the row first and last appeared (ADR-0034) |
| `last_seen_epoch` | VARCHAR(40) | yes | Epoch in which the row first and last appeared (ADR-0034) |

## gigos.worker_job_preferences

Each worker's saved picks of jobs (top-y by skill overlap), the worker side's candidate list.

Primary key: `worker_id, job_id`. References: `job_id` → `gigos.jobs.job_id`, `worker_id` → `gigos.workers.worker_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `worker_id` | VARCHAR(40) | no | The worker whose list this is |
| `job_id` | VARCHAR(40) | no | The job the worker picked |
| `pref_rank` | INT | no | Position in the worker's list, 1 = best |
| `skill_overlap` | DOUBLE | no | Share of the job's skills the worker covers, in (0, 1] |
| `matched_skills` | LONGTEXT | no | The job skills the worker covers |
| `job_eligibility` | VARCHAR(255) | no | The picked job's eligibility (ok or rate outside…) |
| `first_seen_epoch` | VARCHAR(40) | yes | Epoch in which the row first and last appeared (ADR-0034) |
| `last_seen_epoch` | VARCHAR(40) | yes | Epoch in which the row first and last appeared (ADR-0034) |

## gigos.hirer_vectors

Public preference vector of each hirer per elicitation run: weights, ranked acceptable workers, capacity, profile; signed by the seat (ADR-0028).

Primary key: `run_id, hirer_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `run_id` | VARCHAR(40) | no | The elicitation run that produced the vector |
| `hirer_id` | VARCHAR(40) | no | The hirer whose vector this is |
| `user_type` | VARCHAR(255) | no | Always HIRER |
| `w_skill_match` | DOUBLE | no | Elicited weights (sum to 1), one column each for queries |
| `w_speed` | DOUBLE | no | Elicited weights (sum to 1), one column each for queries |
| `w_cost` | DOUBLE | no | Elicited weights (sum to 1), one column each for queries |
| `weights` | LONGTEXT | no | Elicited importances {skill_match, speed, cost} as carried in the signed vector |
| `ranked_acceptable` | LONGTEXT | no | The hirer's overall order of acceptable workers (each at its best job), best first; matching uses job_vectors (ADR-0066) |
| `n_acceptable` | INT | no | Length of ranked_acceptable |
| `capacity_limit` | INT | no | The hirer's number of jobs |
| `profile` | LONGTEXT | no | Public profile; each job's scope/timeline validated by the enclave |
| `signer` | VARCHAR(255) | no | ADR-0028 signature of the vector by the seat key, bound to run_id |
| `digest` | VARCHAR(255) | no | ADR-0028 signature of the vector by the seat key, bound to run_id |
| `signature` | VARCHAR(255) | no | ADR-0028 signature of the vector by the seat key, bound to run_id |

## gigos.job_vectors

ADR-0066: the matching seat of each job per elicitation run: the workers its hirer accepted for that job, best first, capacity 1; signed by the hirer.

Primary key: `run_id, job_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `run_id` | VARCHAR(40) | no | The elicitation run that produced the vector |
| `job_id` | VARCHAR(40) | no | The job: the matching seat (ADR-0066) |
| `hirer_id` | VARCHAR(40) | no | The hirer that posted the job and signed its list |
| `user_type` | VARCHAR(255) | no | Always HIRER |
| `weights` | LONGTEXT | no | The hirer's elicited importances {skill_match, speed, cost}, as signed |
| `ranked_acceptable` | LONGTEXT | no | Workers the hirer accepted for this job, best first by its utility for this job |
| `n_acceptable` | INT | no | Length of ranked_acceptable |
| `capacity_limit` | INT | no | Workers the job takes: 1 (one job, one worker; a head count is future work) |
| `profile` | LONGTEXT | no | The job's public entry {hirer_id, job_id, required_skills, scope, timeline} |
| `signer` | VARCHAR(255) | no | Address of the hirer's seat key that signed the job's list |
| `digest` | VARCHAR(255) | no | Hash signed (the vector, bound to run_id) |
| `signature` | VARCHAR(255) | no | The hirer's signature over the job's vector |

## gigos.worker_vectors

Public preference vector of each worker per elicitation run: weights, ranked acceptable jobs (ADR-0066), capacity, profile; signed by the seat.

Primary key: `run_id, worker_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `run_id` | VARCHAR(40) | no | The elicitation run that produced the vector |
| `worker_id` | VARCHAR(40) | no | The worker whose vector this is |
| `user_type` | VARCHAR(255) | no | Always WORKER |
| `w_skill_match` | DOUBLE | no | Elicited importance of skill match |
| `w_workload` | DOUBLE | no | Elicited importance of workload fit |
| `w_pay` | DOUBLE | no | Elicited importance of pay |
| `weights` | LONGTEXT | no | Elicited importances {skill_match, workload, pay}, summing to 1 |
| `ranked_acceptable` | LONGTEXT | no | Acceptable jobs, best first (ADR-0066; hirers before) |
| `n_acceptable` | INT | no | Length of ranked_acceptable |
| `capacity_limit` | INT | no | How many gigs the worker can take (max gigs) |
| `profile` | LONGTEXT | no | Public profile carried in the vector: {skills} |
| `signer` | VARCHAR(255) | no | Address of the seat key that signed the vector (ADR-0028) |
| `digest` | VARCHAR(255) | no | Hash the seat signed |
| `signature` | VARCHAR(255) | no | The seat's signature over the vector |

## gigos.epoch_participants

Frozen matching input per run: every seat with its capacity, list hash and signature check (replay, Q1, Q10).

Primary key: `pipeline_run_id, agent_id`. References: `pipeline_run_id` → `gigos.pipeline_runs.pipeline_run_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `pipeline_run_id` | VARCHAR(40) | no | The matching run |
| `agent_id` | VARCHAR(40) | no | The seat: a job (ADR-0066; a hirer in scenarios and runs before it) or a worker |
| `side` | VARCHAR(255) | no | job, worker (hirer in scenarios and runs before ADR-0066) |
| `capacity` | INT | no | Capacity taken from the agent's vector |
| `n_acceptable` | INT | no | Length of the submitted list |
| `list_sha` | VARCHAR(255) | no | Hash of the ordered list (Q9) |
| `profile_sha` | VARCHAR(255) | no | Hash of the public profile (Q9) |
| `vector_digest` | VARCHAR(255) | no | The signed digest (ADR-0028) |
| `signature_ok` | TINYINT(1) | no | Always 1 in a succeeded run |
| `availability` | VARCHAR(255) | yes | ADR-0042: free, reduced (capacity or counterparts cut because jobs, workers or pairs were busy or blocked) or busy (sat out: capacity 0, not in the engine input); NULL before ADR-0042 |
| `excluded` | LONGTEXT | yes | ADR-0042: counterparts removed from the signed list for this run, each {id, why: busy / no free job / blocked / not enough hours}; the engine saw the rest (epoch_preferences) |

## gigos.epoch_preferences

Frozen matching input per run: every entry of every ranked list, with in-market and mutual flags (Q1, Q9).

Primary key: `pipeline_run_id, owner_id, pref_rank`. References: `pipeline_run_id` → `gigos.pipeline_runs.pipeline_run_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `pipeline_run_id` | VARCHAR(40) | no | The matching run |
| `owner_id` | VARCHAR(40) | no | The agent whose list this entry belongs to |
| `owner_side` | VARCHAR(255) | no | job or worker (hirer in scenarios and runs before ADR-0066) |
| `pref_rank` | INT | no | Position in the owner's list, 1 = best |
| `counterpart_id` | VARCHAR(40) | no | The agent listed at that position |
| `in_market` | TINYINT(1) | no | Both are in the epoch, so the entry reached the engine |
| `mutual` | TINYINT(1) | no | The counterpart lists the owner too |

## gigos.matches

The stable matching of a run: one row per matched pair with both ranks, the job it was ranked through and a price-risk flag (Phase 3).

Primary key: `match_id`. References: `pipeline_run_id` → `gigos.pipeline_runs.pipeline_run_id`, `hirer_id` → `gigos.hirers.hirer_id`, `worker_id` → `gigos.workers.worker_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `match_id` | VARCHAR(40) | no | M + hash of (run, hirer, worker): what later phases refer to (Q7) |
| `pipeline_run_id` | VARCHAR(40) | no | The matching run that produced the pair |
| `hirer_id` | VARCHAR(40) | no | The matched hirer |
| `worker_id` | VARCHAR(40) | no | The matched worker |
| `hirer_rank` | INT | no | Where the job's list ranks this worker (Q2); before ADR-0066 the hirer's merged list |
| `worker_rank` | INT | no | Where the worker ranked this hirer (Q2) |
| `ranked_for_job_id` | VARCHAR(40) | yes | The job: the matched seat (ADR-0066). Before ADR-0066 the job through which the hirer listed the worker |
| `job_rank` | INT | yes | The worker's position on the job's own list (the job's accepted candidates, by the hirer's utility); equals hirer_rank since ADR-0066 |
| `job_pick_rank` | INT | yes | Position among the job's saved top-5 picks; NULL when the worker entered as an applicant (it picked the job) |
| `price_risk` | TINYINT(1) | yes | ADR-0039: either side's enclave flagged a price risk for the job that put the pair on its list (the worker's asking rate above the job's elicited RV, or the posted rate below the worker's elicited RV). A one-bit warning from inside each enclave; no rate leaves. NULL for scenario data |

## gigos.unmatched

Seats a matching run left with capacity, and why (empty list, no mutual partner, outcompeted, capacity unfilled).

Primary key: `pipeline_run_id, agent_id`. References: `pipeline_run_id` → `gigos.pipeline_runs.pipeline_run_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `pipeline_run_id` | VARCHAR(40) | no | The matching run |
| `agent_id` | VARCHAR(40) | no | The hirer or worker with capacity left |
| `side` | VARCHAR(255) | no | hirer or worker |
| `capacity` | INT | no | The agent's capacity |
| `filled` | INT | no | How much of the capacity was filled (less than capacity) |
| `n_acceptable` | INT | no | Usable length of the agent's list (counterparts present in the epoch) |
| `n_mutual` | INT | no | Mutually acceptable partners |
| `reason` | VARCHAR(255) | no | capacity unfilled (filled > 0), empty list, no mutual partner, outcompeted (had mutual partners, all filled with agents they preferred) |

## gigos.matching_evaluations

Checks and figures of a matching run: stability, reference engine, the other proposing side, certificate, hashes, versions (Q1-Q10).

Primary key: `pipeline_run_id`. References: `pipeline_run_id` → `gigos.pipeline_runs.pipeline_run_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `pipeline_run_id` | VARCHAR(40) | no | The matching run evaluated |
| `epoch_id` | VARCHAR(40) | no | The epoch of the run |
| `elicitation_run_id` | VARCHAR(40) | no | The elicitation run whose vectors were matched |
| `proposer` | VARCHAR(255) | no | Which side proposed: hirers or workers |
| `engine` | VARCHAR(255) | no | Matching engine used (gigos) |
| `engine_version` | VARCHAR(255) | no | Content hash of the engine core (Q10: replay with the same code) |
| `code_version` | VARCHAR(255) | no | Content hash of matching_service |
| `input_sha256` | VARCHAR(255) | no | Hash of the canonical engine input (Q10; ready for an on-chain commitment, ADR-0021) |
| `context` | LONGTEXT | no | Context passed to the engine (part of the certificate) |
| `certificate` | VARCHAR(255) | no | The engine's stability certificate |
| `audit_digest` | VARCHAR(255) | no | Digest of the full proposal history |
| `rounds` | INT | no | Proposal rounds the engine ran |
| `proposals` | INT | no | Proposals made |
| `evictions` | INT | no | Tentative matches evicted |
| `n_hirers` | INT | no | Hiring seats in the market: jobs since ADR-0066 (hirers before) |
| `n_workers` | INT | no | Worker seats in the market |
| `n_hirers_with_list` | INT | no | Seats with a non-empty list |
| `n_workers_with_list` | INT | no | Seats with a non-empty list |
| `n_mutual_edges` | INT | no | Pairs that list each other (usable edges) |
| `hirer_capacity` | INT | no | Total capacity of the hiring side (one per job since ADR-0066) |
| `worker_capacity` | INT | no | Total capacity of the worker side |
| `n_matches` | INT | no | Number of matched pairs |
| `mean_hirer_rank` | DOUBLE | yes | Mean rank of the matched workers on their jobs' lists (Q2) |
| `mean_worker_rank` | DOUBLE | yes | Mean rank workers gave their matched hirers (Q2) |
| `blocking_pairs` | LONGTEXT | no | On the submitted lists (always empty for a stable result) |
| `ir_violations` | LONGTEXT | no | On the submitted lists (always empty for a stable result) |
| `reference_agrees` | TINYINT(1) | no | The independent reference engine found the same pairs |
| `other_side_n_matches` | INT | no | Matches when the other side proposes |
| `other_side_pairs_differ` | INT | no | Pairs in one result only (0 = the stable matching is unique) |
| `signatures_verified` | INT | no | Number of vectors whose signature was verified |
| `cooldown_blocking_pairs` | LONGTEXT | yes | ADR-0046: (hirer, worker) pairs that would block this matching if the cooldowns were lifted (refused pairs put back on the lists); empty when nothing is in a cooldown |
| `n_cooldown_blocking` | INT | yes | Their number |

## gigos.option_sets

Phase 4: one row per matched pair of an options run: the job, status (ok, fewer_than_min, no_option_above_rv, empty_zopa) and how many templates survived each step (ADR-0040).

Primary key: `pipeline_run_id, match_id`. References: `pipeline_run_id` → `gigos.pipeline_runs.pipeline_run_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `pipeline_run_id` | VARCHAR(40) | no | The options run |
| `match_id` | VARCHAR(40) | no | The matched pair (gigos.matches) |
| `matching_run_id` | VARCHAR(40) | no | The matching run the pair comes from |
| `job_id` | VARCHAR(40) | no | The job of the pair (ranked_for_job_id; the hirer's first job for scenario data) |
| `hirer_id` | VARCHAR(40) | no | The pair's hirer |
| `worker_id` | VARCHAR(40) | no | The pair's worker |
| `platform` | VARCHAR(255) | yes | Platform of the job: freelancer or upwork |
| `price_risk` | TINYINT(1) | yes | The match's price-risk flag, copied from gigos.matches |
| `status` | VARCHAR(255) | no | ok (≥ min_options), fewer_than_min, no_option_above_rv, empty_zopa |
| `reason` | MEDIUMTEXT | yes | Why the status is not ok; NULL when ok |
| `zopa` | LONGTEXT | yes | {review_days: [min, max], windows: [{review_days, revisions, due_days: [earliest, latest]}]} |
| `n_candidates` | INT | no | Templates built (every feasible bundle) |
| `n_meet_rv` | INT | no | Templates meeting R1 (worker floor <= hirer ceiling) |
| `n_pareto` | INT | no | Pareto front size (over the R1 templates) |
| `n_options` | INT | no | Options saved for the pair |
| `proposer` | VARCHAR(255) | no | Who drafted the templates: enumerator (or an LLM) |
| `regenerations` | INT | no | Proposer re-drafts and fallback (0 / false with the enumerator) |
| `fallback` | TINYINT(1) | no | Proposer re-drafts and fallback (0 / false with the enumerator) |

## gigos.options

Phase 4: the un-priced options of each pair (milestones, revision rounds, due day, review days, why chosen); no price, no rank. Input of Pricing.

Primary key: `option_id`. References: `pipeline_run_id` → `gigos.pipeline_runs.pipeline_run_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `option_id` | VARCHAR(40) | no | O + hash of (run, match, label) |
| `pipeline_run_id` | VARCHAR(40) | no | The options run |
| `match_id` | VARCHAR(40) | no | The matched pair the option is for |
| `label` | VARCHAR(255) | no | A, B, C, … in the hirer's order |
| `milestones` | LONGTEXT | no | Deliverables (or stages) per milestone, in order |
| `n_milestones` | INT | no | Number of milestones |
| `revisions` | INT | no | Revision rounds included |
| `due_days` | DOUBLE | no | Due day (days from the start) |
| `review_days` | INT | no | Days the hirer has to review each delivery |
| `selection` | VARCHAR(255) | no | hirer_end, worker_end, ks, spread, fill |

## gigos.pote_disclosures

Phase 4: what each side's enclave shared with the Option Generator (allow-listed non-financial limits), signed (POTE, ADR-0040).

Primary key: `pipeline_run_id, match_id, side`. References: `pipeline_run_id` → `gigos.pipeline_runs.pipeline_run_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `pipeline_run_id` | VARCHAR(40) | no | The options run |
| `match_id` | VARCHAR(40) | no | The matched pair |
| `side` | VARCHAR(255) | no | Which side disclosed: worker or hirer |
| `party_id` | VARCHAR(40) | no | The worker or hirer id |
| `fields` | LONGTEXT | no | Exactly the allow-listed fields shared (worker: max_hours, lead_days, turnaround_days, max_revisions; hirer: deliverables, hours_per_week, min_revisions, review_days, review_days_min, review_days_max, max_deadline_days) |
| `digest` | VARCHAR(255) | no | Signed with the seat key (ADR-0028); verify checks them |
| `signer` | VARCHAR(255) | no | Signed with the seat key (ADR-0028); verify checks them |
| `signature` | VARCHAR(255) | no | Signed with the seat key (ADR-0028); verify checks them |

## gigos.engagements

Phase 5 (ADR-0042): one row per matched pair, the source of truth of its status from matching to done (matched, options_ready, no_options_found, priced, no_price_found, negotiation, contracted, rejected, expired, done, abandoned); decides which jobs and workers the next matching run may use and which (job, worker) pairs sit out a cooldown (ADR-0046).

Primary key: `match_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `match_id` | VARCHAR(40) | no | The matched pair (gigos.matches); one engagement per match |
| `matching_run_id` | VARCHAR(40) | no | The matching run that formed the pair |
| `job_id` | VARCHAR(40) | no | The job of the pair (fixed at matching: ranked_for_job_id or the best free job of the hirer) |
| `hirer_id` | VARCHAR(40) | no | The job's hirer |
| `worker_id` | VARCHAR(40) | no | The pair's worker |
| `status` | VARCHAR(255) | no | matched, options_ready, no_options_found, priced, no_price_found, negotiation, contracted, rejected, expired, done, abandoned |
| `status_reason` | MEDIUMTEXT | yes | Why the status was set (e.g. the options status, no option clears, every offer rejected, past the deadline) |
| `blocked` | TINYINT(1) | no | True once the pair was rejected or expired: the (job, worker) pair sits out matching until blocked_until (ADR-0046); no_options_found and no_price_found never block |
| `options_run_id` | VARCHAR(40) | yes | The options run that built its options |
| `pricing_run_id` | VARCHAR(40) | yes | The pricing run that priced it |
| `current_offer_no` | INT | yes | The offer now open in negotiation (1, 2, 3); NULL outside negotiation |
| `contracted_option_id` | VARCHAR(40) | yes | The option both sides accepted (gigos.options); NULL until contracted |
| `contracted_quote_id` | VARCHAR(40) | yes | Its price quote (gigos.price_quotes) holding the Draft SLA for Contracting |
| `negotiation_expires_at` | VARCHAR(255) | yes | UTC deadline for an agreement (priced + 7 days); a pair still priced or in negotiation past it becomes expired |
| `created_at` | VARCHAR(255) | no | UTC time the pair was matched |
| `updated_at` | VARCHAR(255) | no | UTC time of the last status change |
| `refusals` | INT | yes | ADR-0046: which refusal (rejected or expired) of the same (job, worker) pair this is: 1, 2, 3, …; NULL otherwise |
| `blocked_until` | VARCHAR(255) | yes | ADR-0046: UTC time the cooldown ends (refusal 1: +30 days, 2: +90 days, 3rd and later: 9999-12-31 = for good); matching skips the pair until then |

## gigos.engagement_events

Phase 5: append-only history of every status change of a pair (who changed it, in which run, why), for audit and the thesis.

Primary key: `match_id, seq`. References: `match_id` → `gigos.engagements.match_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `match_id` | VARCHAR(40) | no | The pair |
| `seq` | INT | no | Order of the change for this pair (1, 2, …) |
| `from_status` | VARCHAR(255) | yes | Status before (NULL for the first event) |
| `to_status` | VARCHAR(255) | no | Status after |
| `actor` | VARCHAR(255) | no | Who changed it: matching, options, pricing, offer, expiry, manual, api |
| `pipeline_run_id` | VARCHAR(40) | yes | The run that changed it, if any |
| `reason` | MEDIUMTEXT | yes | Why |
| `at` | VARCHAR(255) | no | UTC time of the change (the run's as_of time for runs) |

## gigos.job_status

Phase 5: each job's current engagement status, kept with its pair's; matching uses only jobs whose status is new, no_options_found, no_price_found, rejected, expired or abandoned (never done).

Primary key: `job_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `job_id` | VARCHAR(40) | no | The job (gigos.jobs); no row = new |
| `status` | VARCHAR(255) | no | new, matched, options_ready, priced, negotiation, contracted, done, or a released status (no_options_found, no_price_found, rejected, expired, abandoned) |
| `match_id` | VARCHAR(40) | yes | The pair that set the status |
| `pipeline_run_id` | VARCHAR(40) | yes | The run that set it, if any |
| `updated_at` | VARCHAR(255) | no | UTC time of the change |

## gigos.worker_status

Phase 5: each worker's current status and number of active pairs; a worker is free while active pairs < max_gigs (done, released and new workers are free).

Primary key: `worker_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `worker_id` | VARCHAR(40) | no | The worker (gigos.workers); no row = new |
| `status` | VARCHAR(255) | no | Status of the worker's latest pair (busy while any pair is active) |
| `active_pairs` | INT | no | Pairs in matched, options_ready, priced, negotiation or contracted |
| `max_gigs` | INT | no | How many pairs the worker can hold at once (gigos.workers.max_gigs) |
| `match_ids` | LONGTEXT | no | The active pairs |
| `pipeline_run_id` | VARCHAR(40) | yes | The run that last changed it, if any |
| `updated_at` | VARCHAR(255) | no | UTC time of the change |

## gigos.pricing_markets

Phase 5 (ADR-0043): one row per pricing run: the Fisher market over the epoch (sizes, convergence, prices, bargaining power), counts, and the whole public pricing document (gigos.pricing/1) with its SHA-256.

Primary key: `pipeline_run_id`. References: `pipeline_run_id` → `gigos.pipeline_runs.pipeline_run_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `pipeline_run_id` | VARCHAR(40) | no | The pricing run |
| `options_run_id` | VARCHAR(40) | no | The options run it priced |
| `matching_run_id` | VARCHAR(40) | no | The matching run behind it |
| `epoch_id` | VARCHAR(40) | no | The epoch |
| `as_of` | VARCHAR(255) | no | UTC time the run treats as now (expiry check, negotiation deadline); in the run parameters, so a replay is exact |
| `rule` | VARCHAR(255) | no | Rate rule: fisher-nash (default) or fisher |
| `select_rule` | VARCHAR(255) | no | How one option per pair is selected: ks (most balanced) or rank-sum |
| `supply` | VARCHAR(255) | no | Worker supply in the market: demand-capped (default), demand-scaled, capacity |
| `config` | LONGTEXT | no | Every Pricing Engine setting (revision hours factor, contingency rates, tolerances, negotiation days) |
| `n_jobs` | INT | no | Jobs in the Fisher market (each brings a budget = posted rate × hours per week) |
| `n_workers` | INT | no | Workers in the Fisher market |
| `n_edges` | INT | no | Mutually acceptable (job, worker) edges with a positive utility |
| `iterations` | INT | no | Proportional-response rounds to converge |
| `converged` | TINYINT(1) | no | The solver converged |
| `conditions_hold` | TINYINT(1) | no | Supply clearing, budget exhaustion and best value per € hold |
| `problems` | LONGTEXT | no | The conditions that failed, if any |
| `reference_price` | DOUBLE | no | p_ref: the market average €/h (all budgets over all hours on sale) |
| `fisher_prices` | LONGTEXT | no | p_w: each worker's Fisher price €/h |
| `bargaining_power` | LONGTEXT | no | β_w = p_w / (p_w + p_ref) per worker |
| `n_pairs` | INT | no | Pairs of the options run looked at |
| `n_priced` | INT | no | Pairs with at least one priced option (status priced) |
| `n_no_price` | INT | no | Pairs with no priced option (status no_price_found: released, may match again) |
| `n_skipped` | INT | no | Pairs not priced because they were already past options_ready (priced or later); always 0, such pairs are not selected |
| `pricing_doc` | LONGTEXT | no | The whole public result as one document (gigos.pricing/1): equilibrium, pairs, quotes, Draft SLA digests; no private number |
| `pricing_doc_sha256` | VARCHAR(255) | no | SHA-256 of the canonical JSON of pricing_doc |

## gigos.priced_pairs

Phase 5: one row per pair a pricing run looked at: priced or no_price_found, the worker's Fisher price and β, the selected (most balanced) option and why, the order the options are offered in, and the negotiation deadline.

Primary key: `pipeline_run_id, match_id`. References: `pipeline_run_id` → `gigos.pipeline_runs.pipeline_run_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `pipeline_run_id` | VARCHAR(40) | no | The pricing run |
| `match_id` | VARCHAR(40) | no | The pair |
| `options_run_id` | VARCHAR(40) | no | The options run its options come from |
| `job_id` | VARCHAR(40) | no | The job |
| `hirer_id` | VARCHAR(40) | no | The job's hirer |
| `worker_id` | VARCHAR(40) | no | The worker |
| `status` | VARCHAR(255) | no | priced (at least one option has a price) or no_price_found (none has: every price empty) |
| `reason` | MEDIUMTEXT | yes | Why no_price_found (no option's rate lies between the worker's minimum and the hirer's maximum); the limits are not named |
| `fisher_price` | DOUBLE | yes | The worker's Fisher price €/h |
| `beta` | DOUBLE | yes | The worker's bargaining power β |
| `n_quotes` | INT | no | Options priced |
| `n_cleared` | INT | no | Options whose rate clears |
| `selected_option_id` | VARCHAR(40) | yes | The most balanced clearing option (offered first; the Draft SLA of the pair) |
| `selection_reason` | MEDIUMTEXT | yes | Why it was selected (Kalai-Smorodinsky: the most even share of both sides' gains) |
| `offer_order` | LONGTEXT | no | Option ids in the order they are offered (selected first, then from most to least balanced) |
| `negotiation_expires_at` | VARCHAR(255) | yes | UTC deadline for an agreement (as_of + negotiation days) |

## gigos.price_quotes

Phase 5: the price of every option: hours, rate, price, whether it clears, the Fisher-only comparison rate, the reason (which logic and numbers), its offer number, and the Draft SLA document (gigos.draft_sla/1) that Contracting turns into the signed SLA and the escrow registration.

Primary key: `quote_id`. References: `pipeline_run_id` → `gigos.pipeline_runs.pipeline_run_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `quote_id` | VARCHAR(40) | no | Q + hash of (pricing run, option) |
| `pipeline_run_id` | VARCHAR(40) | no | The pricing run |
| `match_id` | VARCHAR(40) | no | The pair |
| `option_id` | VARCHAR(40) | no | The option (gigos.options) |
| `label` | VARCHAR(255) | no | The option label (A, B, C) |
| `rule` | VARCHAR(255) | no | Rule that set the rate: fisher-nash or fisher |
| `hours` | DOUBLE | no | Hours = hours per week × posted due day / 7 × (1 + 0.15 × revision rounds) (MOCKED hours per week) |
| `rate` | DOUBLE | yes | Hourly rate €/h; NULL when the option has no price ZOPA |
| `price` | DOUBLE | yes | rate × hours, € |
| `currency` | VARCHAR(255) | no | EUR |
| `clears` | TINYINT(1) | no | The rate lies between the worker's minimum and the hirer's maximum for these terms |
| `fisher_rate` | DOUBLE | yes | Comparison: the worker's Fisher price as the rate |
| `fisher_clears` | TINYINT(1) | no | Whether the comparison rate would clear |
| `offer_no` | INT | yes | Position in the offer order (1 = offered first); NULL when it does not clear |
| `reason_text` | MEDIUMTEXT | no | The reason in words: rule, formula and the numbers (β, hours, rate, price), assumptions marked MOCKED, imputed posted rates flagged |
| `reason` | LONGTEXT | no | The same reason as data: rule, formula, inputs, assumptions, sources |
| `draft_sla` | LONGTEXT | yes | Draft SLA document (gigos.draft_sla/1) for this option if it clears: the exact input of contracting_engine.build_sla; NULL otherwise |
| `draft_sla_sha256` | VARCHAR(255) | yes | SHA-256 of the canonical JSON of draft_sla (checked again at contracting and before chain registration) |

## gigos.option_offers

Phase 5-6: the priced options of a pair in the order they will be offered (offer 1, 2, 3; written pending by pricing, opened one at a time in negotiation): pending, open, accepted, rejected, expired or not_needed, with who decided and when; from Phase 6 (ADR-0049) each side's decision, time, public reason and mode (verify or manual).

Primary key: `match_id, offer_no`. References: `match_id` → `gigos.engagements.match_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `match_id` | VARCHAR(40) | no | The pair |
| `offer_no` | INT | no | 1, 2, 3: the order the options are offered in |
| `pricing_run_id` | VARCHAR(40) | no | The pricing run that set the order |
| `option_id` | VARCHAR(40) | no | The option offered |
| `quote_id` | VARCHAR(40) | no | Its price quote and Draft SLA |
| `status` | VARCHAR(255) | no | pending, open, accepted, rejected, expired, not_needed |
| `opened_at` | VARCHAR(255) | yes | UTC time it was offered |
| `decided_at` | VARCHAR(255) | yes | UTC time of the decision |
| `decided_by` | VARCHAR(255) | yes | hirer, worker, both, expiry, manual |
| `reason` | MEDIUMTEXT | yes | Free-text reason given, if any |
| `hirer_decision` | VARCHAR(255) | yes | Phase 6 (ADR-0049): the hirer's decision on this offer: accept, reject, or silent (undecided at the deadline) |
| `hirer_decided_at` | VARCHAR(255) | yes | UTC time of the hirer's decision |
| `hirer_reason` | MEDIUMTEXT | yes | The hirer's public reason: for a rule-based decision the check that passed or failed (never the limit itself) |
| `hirer_mode` | VARCHAR(255) | yes | verify (the enclave checked its own limits) or manual (a person, CLI or API) |
| `worker_decision` | VARCHAR(255) | yes | The worker's decision on this offer: accept, reject, or silent |
| `worker_decided_at` | VARCHAR(255) | yes | UTC time of the worker's decision |
| `worker_reason` | MEDIUMTEXT | yes | The worker's public reason (the check, never the limit) |
| `worker_mode` | VARCHAR(255) | yes | verify or manual |

## gigos.contracts

Phase 6 (ADR-0050): one row per signed SLA locked in escrow: the platform-standard SLA (gigos.sla/1, built from the pair's accepted Draft SLA), its keccak-256 document hash (the escrow id, the Single Source of Truth), the EIP-712 payload and digest both parties signed, both signatures, the nonce, the lock transaction, the ledger and the escrow state at lock.

Primary key: `sla_id`. References: `match_id` → `gigos.engagements.match_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `sla_id` | VARCHAR(255) | no | The escrow id: the document hash (0x + 64 hex) |
| `match_id` | VARCHAR(40) | no | The pair |
| `contracting_run_id` | VARCHAR(40) | yes | The contracting run that locked it |
| `pricing_run_id` | VARCHAR(40) | no | The pricing run of the Draft SLA |
| `offer_no` | INT | no | The offer both sides accepted |
| `option_id` | VARCHAR(40) | no | The contracted option |
| `quote_id` | VARCHAR(40) | no | Its price quote and Draft SLA |
| `job_id` | VARCHAR(40) | no | The job |
| `hirer_id` | VARCHAR(40) | no | The hirer |
| `worker_id` | VARCHAR(40) | no | The worker |
| `hirer_address` | VARCHAR(255) | no | The hirer's signing address (PROTOTYPE: the key that signed its Phase 2 vector) |
| `worker_address` | VARCHAR(255) | no | The worker's signing address |
| `sla` | LONGTEXT | no | The platform-standard SLA gigos.sla/1: header, economic terms in integer cents, milestones with amounts and unix-second dates, contingency |
| `doc_hash` | VARCHAR(255) | no | keccak-256 of the canonical SLA (sorted keys, no whitespace) |
| `draft_sla_sha256` | VARCHAR(255) | no | SHA-256 of the Draft SLA it was built from (checked against price_quotes) |
| `typed_data` | LONGTEXT | no | The EIP-712 payload: domain (name, version, chain id, escrow contract) and the SLA message (docHash, amounts, deadlines, contingency, nonce) |
| `eip712_digest` | VARCHAR(255) | no | The EIP-712 digest both parties signed |
| `nonce` | INT | no | The hirer's nonce on the ledger (replay protection) |
| `sig_hirer` | VARCHAR(255) | no | The hirer's signature (65 bytes, hex) |
| `sig_worker` | VARCHAR(255) | no | The worker's signature (65 bytes, hex) |
| `ledger` | VARCHAR(255) | no | simulated (the Python twin, event-sourced), anvil or a public test network |
| `chain_id` | INT | no | Chain id of the EIP-712 domain |
| `escrow_address` | VARCHAR(255) | no | The escrow contract |
| `tx` | VARCHAR(255) | no | The lock transaction |
| `state` | VARCHAR(255) | no | Escrow state at lock: LOCKED (Phase 7 moves it on) |
| `start` | VARCHAR(255) | no | Contract start: the second acceptance (UTC) |
| `locked_at` | VARCHAR(255) | no | UTC time of the lock |
| `created_at` | VARCHAR(255) | no | UTC time the row was written |

## gigos.contract_refusals

Phase 6 (ADR-0050): an accepted offer the Contracting Engine or the Trust Bridge refused to lock (a Draft SLA that does not match its digest, a failed feasibility or signature check), with the reason; the pair stays in negotiation and the next run retries it.

Primary key: `match_id, offer_no, at`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `match_id` | VARCHAR(40) | no | The pair |
| `contracting_run_id` | VARCHAR(40) | yes | The run that tried |
| `offer_no` | INT | no | The accepted offer |
| `quote_id` | VARCHAR(40) | no | Its quote |
| `ledger` | VARCHAR(255) | no | The ledger |
| `at` | VARCHAR(255) | no | UTC time |
| `reason` | MEDIUMTEXT | no | Why it was refused |

## gigos.negotiation_bonds

Phase 6 (ADR-0051): each side's negotiation bond, 2 % of offer 1's price, posted when offer 1 opens: at lock each side's counts towards what it locks (APPLIED): the hirer's towards its escrow deposit, the worker's towards its 2 % stake (ADR-0051 amendment); a rejected pair refunds both; at expiry a side that did not decide forfeits its bond to the other side (both silent: both refunded).

Primary key: `match_id, side`. References: `match_id` → `gigos.engagements.match_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `match_id` | VARCHAR(40) | no | The pair |
| `side` | VARCHAR(255) | no | hirer or worker |
| `bond_id` | VARCHAR(255) | no | The bond on the ledger: keccak-256 of the pair and side |
| `party_id` | VARCHAR(40) | no | The hirer or worker |
| `address` | VARCHAR(255) | no | The payer's address |
| `counterparty_address` | VARCHAR(255) | no | The other side's address (receives a forfeited bond) |
| `cents` | INT | no | The bond: 2 % of offer 1's price, in cents |
| `state` | VARCHAR(255) | no | POSTED, APPLIED (at lock: to the hirer's deposit or the worker's stake), REFUNDED or FORFEITED |
| `to_address` | VARCHAR(255) | yes | Where the bond went when it closed |
| `sla_id` | VARCHAR(255) | yes | The escrow it was applied to (at lock) |
| `posted_at` | VARCHAR(255) | no | UTC time posted (offer 1 opened) |
| `closed_at` | VARCHAR(255) | yes | UTC time closed |
| `post_tx` | VARCHAR(255) | no | The postBond transaction |
| `close_tx` | VARCHAR(255) | yes | The applyBond, refundBond or forfeitBond transaction |
| `ledger` | VARCHAR(255) | no | The ledger |

## gigos.chain_transactions

Phase 6 (ADR-0050): every call on the simulated ledger in order (faucet funding, round commitments, locks), with caller, method, arguments and ledger time; the ledger is rebuilt by replaying them (event sourcing). Only the Blockchain Gateway writes. On a real chain (ADR-0064) each call also carries its receipt (block, gas, fee) and the twin-versus-chain parity check.

Primary key: `ledger, seq`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `ledger` | VARCHAR(255) | no | simulated (the only ledger kept this way) |
| `seq` | INT | no | Order of the call (1, 2, …) |
| `at` | VARCHAR(255) | no | UTC time |
| `time` | BIGINT | no | Ledger time (unix seconds) |
| `caller` | VARCHAR(255) | no | The calling address (the Blockchain Gateway; "faucet" for funding) |
| `method` | VARCHAR(255) | no | fund, commit, lock, post_bond, apply_bond, refund_bond or forfeit_bond (Phase 7 adds submit, accept, …) |
| `args` | LONGTEXT | no | The arguments as sent (signatures as hex) |
| `tx` | VARCHAR(255) | yes | The transaction id (none for faucet funding on the simulated ledger) |
| `chain_id` | INT | yes | On a real chain: the chain id (ADR-0064) |
| `block` | INT | yes | On a real chain: the block that included the call |
| `gas_used` | BIGINT | yes | On a real chain: the receipt's gas used |
| `gas_price_wei` | BIGINT | yes | On a real chain: the receipt's effective gas price (wei) |
| `fee_wei` | BIGINT | yes | On a real chain: the fee paid (wei), including the L1 data fee on a rollup |
| `l1_fee_wei` | BIGINT | yes | On a rollup: the L1 data fee (wei) |
| `parity` | VARCHAR(255) | yes | On a real chain: ok, or how the twin and the chain disagreed after the call |
| `credential` | BIGINT | yes | On a real chain: the token ID of the credential this call minted, read from the escrow's summary (the twin adopts it; ADR-0064 amendment) |

## gigos.chain_ledgers

ADR-0064: each ledger kept on a real chain (for example base-sepolia): its chain id and the deployment (contract and role addresses) the twin is built for, so the ledger can be rebuilt from the database alone.

Primary key: `ledger`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `ledger` | VARCHAR(255) | no | The ledger name (for example base-sepolia) |
| `chain_id` | INT | no | Chain id |
| `deployment` | LONGTEXT | no | {escrow_contract, token, verifier, credential, commitments_contract, bond_contract, gateway, oracle, arbiter, keeper, explorer} |
| `registered_at` | VARCHAR(255) | no | UTC time of the first call on this ledger |

## gigos.ledger_events

Phase 6 (ADR-0052), payment journal: every event the escrow and bond contracts emitted on the ledger, in order (SLALocked, PaymentReleased, LatePenaltyApplied, EarlyBonusPaid, Slashed, Disputed, Resolved, CredentialMinted, Bond*, RoundCommitted); derived from chain_transactions and written in the same step.

Primary key: `ledger, seq`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `ledger` | VARCHAR(255) | no | The ledger |
| `seq` | INT | no | Order of the event (1, 2, …) |
| `tx` | VARCHAR(255) | yes | The transaction that emitted it |
| `block` | INT | yes | Block number |
| `time` | BIGINT | no | Ledger time (unix seconds) |
| `at` | VARCHAR(255) | no | Ledger time (UTC) |
| `event` | VARCHAR(255) | no | Event name, as the contract emits it |
| `ref_id` | VARCHAR(255) | no | The escrow (docHash), bond or round it concerns |
| `data` | LONGTEXT | no | The event's other fields (amounts in cents, milestone index, who, …) |

## gigos.ledger_transfers

Phase 6 (ADR-0052), payment journal: every movement of the euro stablecoin (the token's Transfer events on a chain): faucet mint, deposit and stake into escrow, bonds, milestone payments, penalty, bonus, refunds, with from, to, cents and purpose.

Primary key: `ledger, seq`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `ledger` | VARCHAR(255) | no | The ledger |
| `seq` | INT | no | Order of the transfer (1, 2, …) |
| `tx` | VARCHAR(255) | yes | The transaction (none for a faucet mint) |
| `block` | INT | yes | Block number |
| `time` | BIGINT | no | Ledger time (unix seconds) |
| `at` | VARCHAR(255) | no | Ledger time (UTC) |
| `ref_id` | VARCHAR(255) | yes | The escrow (docHash) or bond it belongs to; empty for a mint |
| `from_address` | VARCHAR(255) | no | From (0x0…0 for a mint; the escrow or bond contract when it pays out) |
| `to_address` | VARCHAR(255) | no | To |
| `cents` | BIGINT | no | Amount in euro cents |
| `purpose` | VARCHAR(255) | no | mint, deposit, stake, bond posted/applied/refunded/forfeited, milestone payment, late penalty, early bonus, extra revision round, extra rounds and stake, unused bonus reserve, dispute: hirer's share, slashed: back to the hirer |

## gigos.escrow_accounts

Phase 6 (ADR-0052): one row per escrow, kept current: state, deposit, stake, balance, paid to the worker and to the hirer, late penalty, early bonus, paid extra revision rounds, next milestone.

Primary key: `sla_id, ledger`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `sla_id` | VARCHAR(255) | no | The escrow (docHash) |
| `ledger` | VARCHAR(255) | no | The ledger |
| `state` | VARCHAR(255) | no | LOCKED, EVALUATE, DISPUTED, RESOLVED or SLASHED |
| `hirer` | VARCHAR(255) | no | The hirer's address |
| `worker` | VARCHAR(255) | no | The worker's address |
| `price` | BIGINT | no | Price in cents |
| `hirer_deposit` | BIGINT | no | Deposit locked (price + early-bonus cap), cents |
| `worker_stake` | BIGINT | no | Stake locked, cents |
| `balance` | BIGINT | no | Still held in escrow, cents |
| `paid_worker` | BIGINT | no | Paid out to the worker so far, cents |
| `paid_hirer` | BIGINT | no | Paid back to the hirer so far, cents |
| `penalty` | BIGINT | no | Late penalty applied, cents |
| `bonus` | BIGINT | no | Early bonus paid, cents |
| `overage_paid` | BIGINT | no | Extra revision rounds the hirer paid, cents |
| `rounds_used` | INT | no | Revision rounds used |
| `next_milestone` | INT | no | Index of the next milestone |
| `disputed` | TINYINT(1) | no | A milestone was disputed |
| `credential` | INT | yes | Soulbound credential token id (on RESOLVED) |
| `updated_at` | VARCHAR(255) | no | Ledger time of the last event (UTC) |

## gigos.contract_milestones

Phase 6 (ADR-0052): one row per milestone of each escrow: amount, due date, state (PENDING, SUBMITTED, RELEASED), first submission, who released it, paid to the worker.

Primary key: `sla_id, idx`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `sla_id` | VARCHAR(255) | no | The escrow (docHash) |
| `idx` | INT | no | Milestone index (0, 1, …) |
| `amount` | BIGINT | no | Amount, cents |
| `due` | BIGINT | no | Due date (unix seconds) |
| `due_at` | VARCHAR(255) | no | Due date (UTC) |
| `state` | VARCHAR(255) | no | PENDING, SUBMITTED or RELEASED |
| `first_submitted_at` | VARCHAR(255) | yes | First submission (UTC); lateness counts from it |
| `released_by` | VARCHAR(255) | yes | hirer, oracle, timeout or arbiter |
| `paid_worker` | BIGINT | no | Paid to the worker for it (after any penalty), cents |

## gigos.conduct_events

Phase 6 (ADR-0053): what each party did, rebuilt from the offers, contracts and the payment journal: offer received, decided in time (accept or reject), silent at the deadline, locked, and the worker's delivery outcome once the escrow is final (on time, late, disputed with the arbiter's split, slashed).

Primary key: `seq`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `seq` | INT | no | Order (1, 2, …) |
| `party_id` | VARCHAR(40) | no | The hirer or worker |
| `side` | VARCHAR(255) | no | hirer or worker |
| `match_id` | VARCHAR(40) | no | The pair |
| `offer_no` | INT | yes | The offer, if any |
| `kind` | VARCHAR(255) | no | offer_received, decided_accept, decided_reject, silent_expiry, locked, on_time, late, disputed, slashed |
| `at` | VARCHAR(255) | yes | UTC time |
| `detail` | VARCHAR(255) | yes | Decision mode (verify / manual), the escrow id for locked, the worker's share for disputed |

## gigos.reliability

Phase 6 (ADR-0027, ADR-0053): per worker, the outer MAPE-K loop's public reliability record: a Beta estimate of delivering on time and undisputed (prior at the market rate, optimism kappa for newcomers) and the factor hirers' rankings may multiply by (off by default); a silent expiry counts like an abandoned contract, a refusal never counts.

Primary key: `party_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `party_id` | VARCHAR(40) | no | The worker |
| `side` | VARCHAR(255) | no | worker (a hirer record is ADR-0031, future work) |
| `successes` | DOUBLE | no | On time and undisputed, plus the worker's share of disputed contracts |
| `failures` | DOUBLE | no | Late, slashed, the hirer's share of disputed contracts, silent expiries |
| `mean` | DOUBLE | no | Posterior mean (Beta, prior at the market rate with strength 2) |
| `estimate` | DOUBLE | no | mean + kappa × sd, capped at 1 |
| `factor` | DOUBLE | no | estimate / a newcomer's estimate (ADR-0061; 1 = no history); in a returning round the hirer's enclave rescales its candidates' factors to average 1 per job and multiplies their feature values by them (ADR-0062) |
| `market_rate` | DOUBLE | no | Pooled success rate m, clipped to [0.05, 0.95] |
| `kappa` | DOUBLE | no | Exploration (ADR-0027 default 1) |
| `offers` | INT | no | Offers received |
| `accepted` | INT | no | Offers accepted |
| `rejected` | INT | no | Offers rejected (never counted against the worker) |
| `silent_expiries` | INT | no | Deadlines let pass without deciding |
| `locked` | INT | no | Contracts locked |
| `on_time` | INT | no | Escrows resolved on time and undisputed |
| `late` | INT | no | Escrows resolved late |
| `disputed` | INT | no | Escrows resolved after a dispute |
| `slashed` | INT | no | Escrows slashed (abandoned) |
| `as_of` | VARCHAR(255) | no | UTC time of the computation |

## gigos.mapek_gate_decisions

MAPE-K Assess (ADR-0060; Algorithm 12 line 19): every decision of the assessment gate. synthetic: a proposed kappa against the kappa in force on held-out SIMULATED markets; database: the next round with the reliability factor off and on, on two copies of the database (SIMULATED delivery). Accepted only if the realised share of the optimum does not fall and newcomers' share does not fall by more than the tolerance. The kappa in force is the latest accepted synthetic one.

Primary key: `decision_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `decision_id` | VARCHAR(40) | no | Hash of the decision (kind, proposal, settings, setup, time) |
| `seq` | INT | no | Order of the decisions; the kappa in force is the latest accepted synthetic one |
| `kind` | VARCHAR(255) | no | synthetic (held-out simulated markets) or database (two copies of the database) |
| `proposal` | VARCHAR(255) | no | kappa (the exploration bonus of the reliability estimate) or returning_factor (the factor in the hirers' scoring, off against on) |
| `current_eta` | DOUBLE | no | Learning rate from picks in force (default; no picks on the database path) |
| `current_kappa` | DOUBLE | no | kappa in force when the gate ran |
| `proposed_eta` | DOUBLE | no | Proposed learning rate (the default) |
| `proposed_kappa` | DOUBLE | no | Proposed kappa (database: the kappa in force) |
| `accepted` | INT | no | 1 if both criteria hold |
| `reasons` | LONGTEXT | no | Why it was rejected (empty when accepted) |
| `criteria` | LONGTEXT | no | Current and proposed realised share, newcomers' share, failed share, contracts and top-10 % share, and the tolerance |
| `setup` | LONGTEXT | no | SIMULATED label, markets, rounds, shape, seeds and noise; or the database copies, epochs and runs |
| `requested_by` | VARCHAR(255) | no | Who ran the gate |
| `at` | VARCHAR(255) | no | UTC |

## gigos.skill_evidence

Phase 7 (ADR-0056; Alg. 10, ADR-0020): each skill a job required, verified for the worker by an undisputed RESOLVED escrow that minted the soulbound credential; recorded, not used in matching (ADR-0025).

Primary key: `worker_id, skill, sla_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `worker_id` | VARCHAR(40) | no | The worker |
| `skill` | VARCHAR(255) | no | A skill the job required |
| `sla_id` | VARCHAR(255) | no | The escrow that verified it (docHash) |
| `job_id` | VARCHAR(40) | no | The job |
| `credential` | INT | no | The soulbound credential token id |
| `tier` | VARCHAR(255) | no | verified (stated and evidenced claims are in the knowledge graph of the file runner) |
| `at` | VARCHAR(255) | no | UTC time recorded |

## gigos.round_commitments

Phase 6 (ADR-0021, ADR-0050): per pricing run, the salted keccak-256 hashes of the matching input, the matching (pairs and certificate) and the pricing document, anchored on the ledger before the run's first lock; the salt is derived on the simulated ledger (never public) and random on a public chain.

Primary key: `round_id, ledger`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `round_id` | VARCHAR(255) | no | keccak-256 of the pricing run id (the round) |
| `ledger` | VARCHAR(255) | no | The ledger it was committed on |
| `pricing_run_id` | VARCHAR(40) | no | The pricing run committed |
| `salt` | VARCHAR(255) | no | The salt (derived on the simulated ledger; kept private on a public chain) |
| `hashes` | LONGTEXT | no | {inputs, matching, pricing}: salted keccak-256 of each document |
| `chain_id` | INT | no | Chain id |
| `tx` | VARCHAR(255) | no | The commit transaction |
| `at` | VARCHAR(255) | no | UTC time |

## gigos.capacity_ledger

Phase 5b (ADR-0044): capacity in hours, kept current: per worker its capacity hours (elicited, or changed by an event), the hours committed by its active pairs and the hours left; per job its hours and posted rate per week (listing, or changed by an event), its budget and whether it is open. Matching and the market read it.

Primary key: `party_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `party_id` | VARCHAR(40) | no | The worker or job |
| `side` | VARCHAR(255) | no | worker or job |
| `capacity_hours` | DOUBLE | yes | Worker: hours per week it can work (elicited, or the last capacity_changed event); NULL for a job |
| `hours_per_week` | DOUBLE | yes | Job: hours per week (the listing, or the last hours_changed event); NULL for a worker |
| `posted_rate` | DOUBLE | yes | Job: posted EUR/h (the listing, or the last rate_changed event) |
| `budget_per_week` | DOUBLE | yes | Job: posted rate × hours per week (the Fisher budget m_j) |
| `committed_hours` | DOUBLE | no | Worker: hours per week of the jobs of its active pairs (matched … contracted); job: its hours while its pair is active |
| `contracted_hours` | DOUBLE | no | Worker: hours per week already contracted (not on sale in the market); job: its hours once contracted |
| `remaining_hours` | DOUBLE | yes | Worker: capacity − committed hours; a job needing more is not offered to it; NULL when the capacity is unknown |
| `active_match_ids` | LONGTEXT | no | The active pairs counted |
| `available` | TINYINT(1) | no | False after closed (job) or unavailable (worker) |
| `source` | VARCHAR(255) | no | Where capacity, hours and rate come from: elicited / listing, or event |
| `updated_at` | VARCHAR(255) | no | UTC time of the last refresh |
| `last_event_seq` | INT | yes | The last market event applied to this row |

## gigos.market_events

Phase 5b: the market's event outbox: every pair status change, job change (hours, rate, closed, reopened) and worker change (capacity, unavailable, available), in order; the market watcher re-solves the Fisher market after new events.

Primary key: `seq`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `seq` | INT | no | Order of the event (1, 2, …); the watcher's cursor |
| `at` | VARCHAR(255) | no | UTC time |
| `source` | VARCHAR(255) | no | engagement, job or worker |
| `subject_id` | VARCHAR(40) | no | The match, job or worker |
| `kind` | VARCHAR(255) | no | A status (engagement) or hours_changed, rate_changed, closed, reopened (job), capacity_changed, unavailable, available (worker) |
| `payload` | LONGTEXT | no | The change: {from, run} for a status; the new value for a job or worker event |
| `actor` | VARCHAR(255) | no | Who: matching, options, pricing, offer, expiry, manual, api, feed |

## gigos.market_snapshots

Phase 5b: the Fisher market solved over every active participant, after events (watcher, warm start) or by a pricing run: size, convergence, the three conditions, prices, bargaining power and the agents and edges it used.

Primary key: `snapshot_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `snapshot_id` | VARCHAR(40) | no | S + hash of (trigger, inputs) |
| `created_at` | VARCHAR(255) | no | UTC time |
| `epoch_id` | VARCHAR(40) | no | The epoch whose elicited utilities and limits the market uses |
| `trigger_seq` | INT | no | The last market event included |
| `pricing_run_id` | VARCHAR(40) | yes | The pricing run that solved it; NULL for the watcher |
| `warm_start` | TINYINT(1) | no | Solved from the previous snapshot's prices (watcher) or from equal bids (pricing runs, for exact replay) |
| `inputs_sha` | VARCHAR(255) | no | SHA-256 of the market inputs (jobs, workers, edges, budgets, supplies, utilities) |
| `n_jobs` | INT | no | Jobs in the market (not contracted, done or closed) |
| `n_workers` | INT | no | Workers with hours on sale (capacity − contracted hours > 0, available) |
| `n_edges` | INT | no | Mutually acceptable (job, worker) edges with utility > 0, minus blocked pairs |
| `iterations` | INT | no | Proportional-response rounds |
| `converged` | TINYINT(1) | no | The solver converged |
| `conditions_hold` | TINYINT(1) | no | Supply clearing, budget exhaustion and best value per € hold |
| `problems` | LONGTEXT | no | The conditions that failed, if any |
| `reference_price` | DOUBLE | no | p_ref: all budgets over all hours on sale |
| `fisher_prices` | LONGTEXT | no | p_w per worker |
| `bargaining_power` | LONGTEXT | no | β_w per worker |
| `market` | LONGTEXT | no | {jobs, workers, edges, worker_hours, job_terms}: the agents, edges and supplies it used |

## gigos_private.seat_private

PRIVATE: what each seat's enclave keeps: elicited RV, BATNA, limits, beliefs, contract-term importances, hidden truth (evaluation only).

Primary key: `run_id, seat_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `run_id` | VARCHAR(40) | no | seat_id = hirer or worker id |
| `seat_id` | VARCHAR(40) | no | seat_id = hirer or worker id |
| `seat_role` | VARCHAR(255) | no | hirer or worker |
| `reservation_value` | DOUBLE | yes | Worker: the elicited min rate (EUR/h, ADR-0039). Hirer: NULL (a hirer can have several jobs; per job in hirer_job_private) |
| `batna` | DOUBLE | yes | Worker: utility of the outside option. Hirer: the lowest of its jobs' BATNAs |
| `constraints_json` | LONGTEXT | no | Hirer {jobs: [ids]}; worker {skills, min_rate, capacity_hours, max_revisions, accepts_unpaid_test, lead_days, turnaround_days} |
| `belief_params` | LONGTEXT | no | Final Beta belief per aspect |
| `private_inputs` | LONGTEXT | no | What the enclave uses: hirer {jobs: {id: {max_rate, latest_days, price_terms}}}; worker {min_rate, capacity_hours, max_revisions, accepts_unpaid_test, turnaround_days, price_terms}. RVs and steps are the setup answers |
| `struct_importance` | LONGTEXT | no | Contract preferences (for the Option Generator) |
| `synthetic_truth` | LONGTEXT | no | Hidden θ, the hidden limits the persona answers from (hirer jobs, worker private) and the worker's delivery risk — evaluation only, would not exist with real people |
| `turns` | INT | no | Interview questions asked |
| `stop_reason` | VARCHAR(255) | no | converged… or turn budget reached… |
| `elicitation_source` | VARCHAR(255) | no | How the answers were produced: synthetic-scripted (later human or an LLM persona) |
| `ref_values` | LONGTEXT | yes | Worker: the outside option's feature values {skill_match, workload, pay} (for the truth evaluation, Q5); hirer: NULL (per job) |
| `rv_truth` | DOUBLE | yes | Worker: the hidden min rate and answer − hidden (ADR-0039); NULL for hirers and runs before mock version 3 |
| `rv_error` | DOUBLE | yes | Worker: the hidden min rate and answer − hidden (ADR-0039); NULL for hirers and runs before mock version 3 |
| `rv_reasks` | INT | yes | Worker: times the RV question was asked again |
| `batna_rate` | DOUBLE | yes | Worker: the BATNA in €/h, the reference job's posted rate |

## gigos_private.hirer_job_private

PRIVATE: per job of a hirer: elicited RV (max EUR/h), latest day, price-for-terms steps, BATNA (ADR-0039).

Primary key: `run_id, job_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `run_id` | VARCHAR(40) | no | The elicitation run |
| `hirer_id` | VARCHAR(40) | no | The hirer that owns the job |
| `job_id` | VARCHAR(40) | no | The job these private values belong to |
| `max_rate` | DOUBLE | no | The job's reservation value, EUR/h (same as reservation_value; kept for compatibility) |
| `latest_days` | INT | no | Latest acceptable delivery (private) |
| `price_terms` | LONGTEXT | no | Price-for-terms (ADR-0015) |
| `batna` | DOUBLE | no | The job's BATNA: utility of the outside option (a reference worker) |
| `constraints_json` | LONGTEXT | no | Scoring context of the job {required_skills, deadline_days, max_rate} |
| `ref_values` | LONGTEXT | yes | The outside option's feature values for this job (Q5) |
| `reservation_value` | DOUBLE | yes | The job's elicited RV: the highest €/h the hirer can pay (ADR-0038, ADR-0039) |
| `rv_truth` | DOUBLE | yes | Hidden max rate, answer − hidden, re-asks |
| `rv_error` | DOUBLE | yes | Hidden max rate, answer − hidden, re-asks |
| `rv_reasks` | INT | yes | Hidden max rate, answer − hidden, re-asks |
| `batna_rate` | DOUBLE | yes | The job's BATNA in €/h: the reference worker's asking rate |

## gigos_private.candidate_scores

PRIVATE: every candidate each seat scored, accepted or not, with the reason; the ranked list is the accepted ones by utility.

Primary key: `run_id, seat_id, counterpart_id, job_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `run_id` | VARCHAR(40) | no | The elicitation run |
| `seat_id` | VARCHAR(40) | no | The hirer or worker who scored |
| `seat_role` | VARCHAR(255) | no | hirer or worker |
| `counterpart_id` | VARCHAR(40) | no | Worker (for a hirer) or hirer (for a worker) |
| `job_id` | VARCHAR(40) | no | The job the score is about |
| `feature_values` | LONGTEXT | yes | Hirer {skill_match, speed, cost}, worker {skill_match, workload, pay}; NULL when a hard filter rejected |
| `utility` | DOUBLE | yes | Weighted sum of the feature values |
| `batna` | DOUBLE | no | The BATNA threshold used |
| `decision` | VARCHAR(255) | no | accept or reject |
| `reason` | VARCHAR(255) | no | ≥ BATNA, below BATNA, no skill overlap, scope: …, timeline: …, overcapacity (U = …), lead time … misses deadline, posted rate €x/h is more than 25% below your minimum €y/h (worker, ADR-0039 amendment B) |
| `price_risk` | TINYINT(1) | no | Posted/asking rate already conflicts with the RV (a warning only) |
| `pref_rank` | INT | yes | Position on the list the row belongs to (NULL = not accepted): a hirer row on its job's list, a worker row on the worker's list of jobs (ADR-0066) |

## gigos_private.option_assessments

PRIVATE, evaluation only: every Phase 4 template with the worker floor, hirer ceiling, R1 bit, both ranks, Pareto layer and label.

Primary key: `pipeline_run_id, match_id, template_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `pipeline_run_id` | VARCHAR(40) | no | The options run |
| `match_id` | VARCHAR(40) | no | The matched pair |
| `template_id` | VARCHAR(40) | no | Template id within the pair (T1, T2, ...) |
| `milestones` | LONGTEXT | no | The template's milestones |
| `revisions` | INT | no | The template's revision rounds |
| `due_days` | DOUBLE | no | The template's due day |
| `review_days` | INT | no | The template's review days |
| `worker_floor` | DOUBLE | no | The worker's minimum €/h for this template (elicited RV and steps) |
| `hirer_ceiling` | DOUBLE | no | The hirer's maximum €/h for this template |
| `meets_rv` | TINYINT(1) | no | R1: floor ≤ ceiling (the only bit that left) |
| `hirer_rank` | INT | yes | Private ranks among the R1 templates (NULL if dropped) |
| `worker_rank` | INT | yes | Private ranks among the R1 templates (NULL if dropped) |
| `pareto_layer` | INT | yes | Pareto layer among the R1 templates, 1 = the front; NULL if dropped by R1 |
| `chosen_label` | VARCHAR(255) | yes | The option label, if chosen |

## gigos_private.price_assessments

PRIVATE, evaluation only: for every priced option the worker minimum and hirer maximum for its terms (from the elicited RVs and price-for-terms steps), where the rate sits between them, and both sides' utilities used to select the most balanced option.

Primary key: `pipeline_run_id, match_id, option_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `pipeline_run_id` | VARCHAR(40) | no | The pricing run |
| `match_id` | VARCHAR(40) | no | The pair |
| `option_id` | VARCHAR(40) | no | The option |
| `worker_floor` | DOUBLE | no | The worker's minimum €/h for these terms (elicited RV moved by its price-for-terms steps) |
| `hirer_ceiling` | DOUBLE | no | The hirer's maximum €/h for these terms (the job's elicited RV moved by its steps) |
| `rate` | DOUBLE | yes | The quoted rate |
| `surplus_share` | DOUBLE | yes | Where the rate sits: 0 = worker minimum, 1 = hirer maximum (= β under fisher-nash) |
| `hirer_utility` | DOUBLE | yes | The hirer's gain from the option, scaled 0..1 (selection) |
| `worker_utility` | DOUBLE | yes | The worker's gain from the option, scaled 0..1 (selection) |
| `ks_selected` | TINYINT(1) | no | The option the Kalai-Smorodinsky rule selected |
| `explanation` | LONGTEXT | yes | PRIVATE: the numbers behind the rate {text, worker_min, hirer_max, beta, rate}: each side's limit for these terms from its RV and price-for-terms steps, then the rate (ADR-0043 amendment 2026-11-13) |

## gigos_private.pricing_inputs

PRIVATE (ADR-0045): a digest of the inputs each pair was priced with (both limits, their price-for-terms steps, the job terms); a no_price_found pair may be priced again only when it changed.

Primary key: `pipeline_run_id, match_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `pipeline_run_id` | VARCHAR(40) | no | The pricing run |
| `match_id` | VARCHAR(40) | no | The pair |
| `inputs_sha` | VARCHAR(255) | no | SHA-256 of the pair's pricing inputs (worker minimum and steps, job maximum and steps, posted rate, hours, due day, included rounds) |
| `at` | VARCHAR(255) | no | UTC time |

## gigos_private.pair_opposition

PRIVATE, evaluation only (ADR-0048): the opposition of each priced pair's negotiation scenario (Baarslag 2016): with price as the only issue (legacy), over the Phase 4 templates that meet both RVs (GigOS), and the selected contract's distance to complete satisfaction (1, 1). Computed from enclave-held importances and limits; only run-level means are public (pipeline_runs.summary).

Primary key: `pipeline_run_id, match_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `pipeline_run_id` | VARCHAR(40) | no | The pricing run |
| `match_id` | VARCHAR(40) | no | The pair |
| `opposition_legacy` | DOUBLE | no | Opposition with the posted terms and price as the only issue: always √0.5 ≈ 0.707 (the KS point is (0.5, 0.5)) |
| `n_templates` | INT | no | Phase 4 templates that meet both RVs (R1): the GigOS domain, each at 21 price levels |
| `opposition_gigos` | DOUBLE | yes | Opposition over that domain: distance of its Kalai-Smorodinsky point to (1, 1); NULL without a template |
| `opposition_gigos_min` | DOUBLE | yes | Smallest distance of any outcome of the domain to (1, 1) |
| `selected_distance` | DOUBLE | yes | Distance to (1, 1) of the selected contract (KS option at its rate) placed in the same domain; NULL for a pair without a price |
| `selected_dominated` | TINYINT(1) | yes | Some outcome of the domain is better for both sides (an upper bound: that outcome may not clear both RVs at its price level) |

## gigos_private.delivery_schedule

PRIVATE, evaluation only (ADR-0055): the SIMULATED delivery plan of each locked escrow (contracting_engine.DeliveryModel, ADR-0018 assumptions, scaled by a MOCKED per-worker risk): each step's time, role, call and arguments, and whether it ran, was refused by the escrow, or was skipped because the escrow was already final.

Primary key: `sla_id, step`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `sla_id` | VARCHAR(255) | no | The escrow (docHash) |
| `step` | INT | no | Order in its plan (0, 1, …) |
| `time` | BIGINT | no | Planned time (unix seconds) |
| `at` | VARCHAR(255) | no | Planned time (UTC) |
| `role` | VARCHAR(255) | no | worker, hirer, oracle, arbiter or keeper |
| `method` | VARCHAR(255) | no | submit, request_revision, accept, dispute, attest, resolve or claim_timeout |
| `args` | LONGTEXT | no | The call's arguments (milestone index, proof, worker share) |
| `risk` | DOUBLE | no | The worker's MOCKED hidden delivery risk (late, abandoned and disputed are that many times as likely) |
| `seed` | VARCHAR(255) | no | Seed of the plan (with the docHash) |
| `status` | VARCHAR(255) | no | pending, done, refused (by the escrow) or skipped (the escrow was already final) |
| `tx` | VARCHAR(255) | yes | The transaction, if it ran |
| `executed_at` | VARCHAR(255) | yes | Ledger time it ran (UTC) |
| `reason` | MEDIUMTEXT | yes | Why it was refused or skipped |

## gigos_private.limit_advice

PRIVATE (ADR-0058; MAPE-K Plan, Algorithm 12 lines 10-11): once a pricing run's round is closed, each party of its market left without a contract whose own limit lay beyond every rate that cleared for comparable counterparts gets a fixed sentence; no number, no counterpart's limit; the limit is never changed.

Primary key: `pricing_run_id, party_id, job_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `pricing_run_id` | VARCHAR(40) | no | The round (a pricing run) |
| `party_id` | VARCHAR(40) | no | The worker, or the hirer of the job |
| `job_id` | VARCHAR(255) | no | The hirer's job; empty for a worker |
| `side` | VARCHAR(255) | no | worker or hirer |
| `kind` | VARCHAR(255) | no | minimum_above_cleared or maximum_below_cleared |
| `message` | MEDIUMTEXT | no | The fixed sentence shown to the party |
| `n_comparable` | INT | no | How many cleared rates of comparable counterparts it was checked against |
| `at` | VARCHAR(255) | no | UTC time written |

## gigos_private.rv_updates

PRIVATE (ADR-0047): each refinement of a reservation value by its party after pricing feedback, checked like the setup question; append-only; every step reads the RV in force at its own time.

Primary key: `party_id, job_id, seq`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `party_id` | VARCHAR(40) | no | The worker, or the hirer of the job |
| `job_id` | VARCHAR(255) | no | The hirer's job; empty for a worker |
| `seq` | INT | no | Version number for this party and job (1, 2, …) |
| `run_id` | VARCHAR(40) | no | The elicitation run whose RV it refines |
| `old_value` | DOUBLE | yes | RV in force before (EUR/h) |
| `new_value` | DOUBLE | no | Refined RV (EUR/h): a worker minimum or a hirer maximum |
| `at` | VARCHAR(255) | no | UTC time it takes effect |
| `source` | VARCHAR(255) | no | party, api or cli |
| `reason` | MEDIUMTEXT | yes | Free text, if given |

## gigos_private.interest_signals

PRIVATE (US-43/44): a hirer's or a worker's hidden mark on a candidate pair (interested, or withdrawn); append-only, the latest row per party, job and worker is in force; only the matching engine reads it, and only at the next round.

Primary key: `seq`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `seq` | INT | no | Order of the mark (1, 2, …; append-only) |
| `party_id` | VARCHAR(40) | no | Who marked: the hirer (of the job) or the worker |
| `side` | VARCHAR(255) | no | hirer or worker |
| `job_id` | VARCHAR(40) | no | The job of the pair |
| `worker_id` | VARCHAR(40) | no | The worker of the pair |
| `mark` | VARCHAR(255) | no | interested, or withdrawn (cancels an earlier mark); the API calls it signal |
| `at` | VARCHAR(255) | no | When the mark was made (UTC) |
| `epoch_seen` | VARCHAR(40) | yes | The latest epoch when the mark was made (the mark applies from the next round) |

## gigos_private.match_evaluation_truth

PRIVATE, evaluation only: a matching run judged against the hidden true preferences (Q5).

Primary key: `pipeline_run_id`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `pipeline_run_id` | VARCHAR(40) | no | The matching run evaluated |
| `n_seats_with_truth` | INT | no | Seats with a hidden truth (synthetic seats) |
| `n_true_matches` | INT | no | Matches when every seat submits its true list (same candidates and hard filters, ranked by true θ against the true BATNA) |
| `true_pairs` | LONGTEXT | no | The pairs of the stable matching under the true preferences |
| `blocking_true` | LONGTEXT | no | Pairs of the actual matching that block under the true preferences |
| `n_blocking_true` | INT | no | Number of blocking pairs under the true preferences |
| `partner_agreement` | DOUBLE | no | Share of agents with the same partners in both matchings |
| `welfare_actual` | DOUBLE | no | Sum of both sides' true utilities in each matching |
| `welfare_true` | DOUBLE | no | Sum of both sides' true utilities in each matching |

## gigos_private.elicitation_dialogue

PRIVATE: every question and answer of each seat's interview, contract-preference and setup (RV) blocks.

Primary key: `run_id, seat_id, block, turn`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `run_id` | VARCHAR(40) | no | The elicitation run |
| `seat_id` | VARCHAR(40) | no | The hirer or worker asked |
| `block` | VARCHAR(255) | no | interview, contract, or setup (RV and price-for-terms, ADR-0039) |
| `turn` | INT | no | Question number within the block |
| `aspect` | VARCHAR(255) | no | Aspect asked about; setup: reservation_value or a price-for-terms key, with :<job_id> for a hirer's job |
| `question` | MEDIUMTEXT | no | The question as asked |
| `answer_text` | MEDIUMTEXT | yes | The answer as given |
| `rating` | INT | yes | Parsed rating 1-5 (NULL for numeric setup answers) |
| `answer_source` | VARCHAR(255) | no | scripted, scripted-reask, parsed:llm:<model> (ADR-0065: LLM persona, LLM answer parser), or the replayed source |
| `ratings` | LONGTEXT | yes | ADR-0065: all ratings the parser read from a free-text answer, [[aspect, 1-5], ...] (NULL for scripted and numeric answers) |
| `parse_attempts` | INT | yes | ADR-0065: attempts of the parser's repair loop (NULL for scripted and numeric answers) |
| `parse_failed` | TINYINT(1) | yes | ADR-0065: the parser found no valid reading after its attempts (the answer is skipped) |

## gigos_private.llm_calls

PRIVATE (ADR-0065): every call to the language model during a seat's interview (the LLM persona and the answer parser): model, SHA-256 of the prompt and of the reply (no text; the answer itself is in elicitation_dialogue), tokens and latency.

Primary key: `run_id, seat_id, seq`.

| Column | Type (MySQL) | Null | Purpose |
|---|---|---|---|
| `run_id` | VARCHAR(40) | no | The elicitation run |
| `seat_id` | VARCHAR(40) | no | The hirer or worker interviewed |
| `seq` | INT | no | Order of the call within the seat |
| `component` | VARCHAR(255) | no | persona (the LLM playing the seat) or parser (the LLM answer parser) |
| `model` | VARCHAR(255) | no | Model name as served (Ollama or vLLM) |
| `prompt_sha256` | VARCHAR(255) | no | SHA-256 of the messages sent |
| `reply_sha256` | VARCHAR(255) | no | SHA-256 of the reply text |
| `prompt_tokens` | INT | yes | Tokens in, as the server reports them (NULL if it does not) |
| `completion_tokens` | INT | yes | Tokens out, as the server reports them |
| `latency_ms` | INT | no | Time of the call (ms) |
| `at` | VARCHAR(255) | no | UTC time |
