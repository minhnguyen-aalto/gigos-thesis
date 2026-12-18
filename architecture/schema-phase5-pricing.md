# Phase 5 — pricing and the engagement status: data flow, tables, documents

> Purpose of every table and column, in one list: [data dictionary](data-dictionary.md).
> **Status: built.** Engagement status: `matching_service/engagements.py`, written by the matching,
> options and pricing runs (step 2). Prices: `pricing_service/` (step 3). Running it:
> `operations.md` §6c–§6d.
> Decisions: [ADR-0042](../adr/0042-engagement-status-of-pairs-jobs-and-workers.md) (status) and
> [ADR-0043](../adr/0043-prices-and-draft-sla-documents-in-the-database.md) (prices and Draft SLA
> documents). The pricing maths: [ADR-0014](../adr/0014-pricing-engine-fisher-market-and-nash-split.md),
> [ADR-0015](../adr/0015-price-for-terms-per-option-price-zopa.md),
> [ADR-0016](../adr/0016-kalai-smorodinsky-reference-point-and-opposition.md).
> Previous phase: [`schema-phase4-options.md`](schema-phase4-options.md).
> DDL: [`mysql_schema.sql`](../schemas/phase2/mysql_schema.sql); JSON columns:
> [`json_columns.schema.json`](../schemas/phase2/json_columns.schema.json).

## 1. What the step does

**Goal (M):** calculate a price for each option generated for the `options_ready` pairs, and note
the reason for each price.

| | |
|---|---|
| **Input** | the `options_ready` (job, worker) pairs and their options list |
| **Output, pair with at least one price** | a price and its reason for each option (an option without a price keeps an empty price and a reason saying why); the pair's status becomes `priced` |
| **Output, pair where no option has a price** | every option keeps an empty price with the reason; the pair's status becomes `no_price_found` (job and worker released) |

For a `priced` pair the run also:
- selects the most balanced option and orders the priced options for offering (offers 1, 2, 3, all `pending` until Phase 6 opens them);
- saves a Draft SLA document for every priced option;
- starts the 7-day deadline.

A price is "found" when the option has a price ZOPA: the worker's minimum for its terms is at most
the hirer's maximum. Under fisher-nash every such option gets rate = minimum + β × (maximum −
minimum), which always lies inside it. Phase 4's R1 already keeps only options with a ZOPA, so
`no_price_found` appears only when the limits changed between Phase 4 and Phase 5, or under the
`fisher` comparison rule.

Every pair carries a status from matching to done. The status decides:
- which jobs and workers the next matching run may use;
- which pairs never meet again.

## 2. Status of a pair, a job and a worker

| Status | Set by | Job and worker | Same pair matched again? |
|---|---|---|---|
| `matched` | matching run | Busy: not in the next matching run | – |
| `options_ready` | options run (`ok`, `fewer_than_min`) | Busy | – |
| `no_options_found` | options run (`no_option_above_rv`, `empty_zopa`) | Both released | Yes |
| `priced` | pricing run (at least one option has a price; the 7-day deadline starts) | Busy: not in the next matching run | – |
| `no_price_found` | pricing run (no option has a price; every price empty) | Both released | Yes |
| `negotiation` | an offer is open (Phase 6) | Busy: not in the next matching run | – |
| `contracted` | an offered option accepted (Phase 6; by hand until then) | Busy: not in the next matching run | – |
| `rejected` | every offered option rejected | Both released | After a cooldown (ADR-0046): 30 days, then 90; **never** after the 3rd refusal of the same (job, worker) pair |
| `expired` | still `priced` or in `negotiation` 7 days after pricing (`negotiation_expires_at`) | Both released | After a cooldown (ADR-0046): 30 days, then 90; **never** after the 3rd refusal of the same (job, worker) pair |
| `done` | contract finished (Phase 7; by hand until then) | Worker free again; job never matched again | – |

The table rests on these rules:

- **Released** means free for the next matching run. A job is free when it has no status row or its status is `new`, `no_options_found`, `no_price_found`, `rejected` or `expired`.
- **Workers:** a worker is free while its active pairs number fewer than `max_gigs`. Active pairs are those in `matched`, `options_ready`, `priced`, `negotiation` or `contracted`.
- **Blocked pairs** are (job, worker) pairs, never (hirer, worker): the hirer can still reach the worker through another free job that accepted it. While the pair's cooldown runs (`blocked_until` later than the run's `as_of`), matching removes that job as a way to the worker, and the removal is recorded in the run's frozen input. Each run reports the (hirer, worker) pairs that would block its result if the cooldowns were lifted (`matching_evaluations.cooldown_blocking_pairs`).
- **Expiry** is checked at the start of every matching and pricing run against the run's `as_of` time. That time is stored in the run parameters, so a replay is exact.
- **Sources of truth:**
  - the pair's status lives in `engagements`;
  - every change is logged in `engagement_events`;
  - `job_status` and `worker_status` copy the current status in the same transaction, so matching and a UI read it in one query.

## 3. Data flow

```
Phase 3 matching ──▶ matches ──▶ engagements: matched            job_status / worker_status: busy
      ▲  (skips busy jobs and workers and blocked pairs)
      │
Phase 4 options ───▶ option_sets, options ──▶ engagements: options_ready | no_options_found (released)
      │
Phase 5 pricing ───▶ pricing_markets (one Fisher market, the gigos.pricing/1 document)
      │              priced_pairs (selected option, offer order, deadline)
      │              price_quotes (rate, price, reason, gigos.draft_sla/1 per priced option;
      │                            empty price and the reason when none)
      │              price_assessments (PRIVATE: limits, share, utilities)
      │              option_offers (offers 1, 2, 3: pending)
      └────────────▶ engagements: priced | no_price_found (released)
                         │
Phase 6:  offer 1 open ──▶ negotiation ──▶ offer 1 rejected ──▶ offer 2 open ──▶ …
   every offer rejected ──▶ rejected (released, blocked)
   an offer accepted ──▶ contracted (contracted_option_id, contracted_quote_id)
   7 days pass ────────▶ expired (released, blocked)
                         │
Phase 6 contracting ──▶ reads price_quotes.draft_sla of contracted_quote_id
                        ──▶ contracting_engine.build_sla ──▶ canonical SLA gigos.sla/1 (integer cents,
                            unix seconds) ──▶ doc hash, EIP-712 signatures ──▶ escrow registration
Phase 7 escrow ───────▶ resolved ──▶ done
```

## 4. Input (database only)

| Input | Table | Used for |
|---|---|---|
| The options run and its sets | `gigos.pipeline_runs` (step `options`), `gigos.option_sets`, `gigos.options` | pairs and their options |
| Pairs to price | `engagements` with status `options_ready` | only these are priced; later statuses are skipped |
| Market edges | `gigos.epoch_preferences` (mutual), `gigos.matches` | the (job, worker) edges of the Fisher market |
| Job terms | `gigos.jobs` (posted rate, imputed flag, hours per week, due day, revisions included) | budget, hours |
| Hirer's enclave, per job | `gigos_private.hirer_job_private` (RV = max €/h, price-for-terms steps), `gigos_private.candidate_scores` (utility) | maximum per option, utilities |
| Worker's enclave | `gigos_private.seat_private` (RV = min €/h, steps, capacity, importances) | minimum per option, supply, selection |

## 5. Tables

### `gigos.engagements`

| Column | Type | Meaning |
|---|---|---|
| `match_id` | VARCHAR(40) PK | The matched pair (`gigos.matches`) |
| `matching_run_id` | VARCHAR(40) | The matching run that formed it |
| `job_id`, `hirer_id`, `worker_id` | VARCHAR(40) | The pair; the job is fixed at matching |
| `status` | VARCHAR | See §2 |
| `status_reason` | TEXT \| NULL | Why |
| `blocked` | TINYINT(1) | Set once the pair is `rejected` or `expired` |
| `refusals` | INT \| NULL | Which refusal of the same (job, worker) pair this is (1, 2, 3, …) |
| `blocked_until` | VARCHAR \| NULL | End of the cooldown: +30 days, +90 days, then `9999-12-31…` (for good) |
| `options_run_id`, `pricing_run_id` | VARCHAR(40) \| NULL | The runs that moved it on |
| `current_offer_no` | INT \| NULL | The open offer (1, 2, 3) |
| `contracted_option_id`, `contracted_quote_id` | VARCHAR(40) \| NULL | What was agreed, and the quote holding its Draft SLA |
| `negotiation_expires_at` | VARCHAR \| NULL | UTC deadline (priced + 7 days); past it a `priced` or `negotiation` pair becomes `expired` |
| `created_at`, `updated_at` | VARCHAR | UTC times |

### `gigos.engagement_events`

| Column | Type | Meaning |
|---|---|---|
| `match_id`, `seq` | PK | The pair and the order of the change |
| `from_status`, `to_status` | VARCHAR | Before (NULL first) and after |
| `actor` | VARCHAR | `matching`, `options`, `pricing`, `offer`, `expiry`, `manual`, `api` |
| `pipeline_run_id` | VARCHAR(40) \| NULL | The run, if any |
| `reason` | TEXT \| NULL | Why |
| `at` | VARCHAR | UTC time (the run's `as_of`) |

### `gigos.job_status`

| Column | Type | Meaning |
|---|---|---|
| `job_id` | VARCHAR(40) PK | The job; no row = `new` |
| `status` | VARCHAR | The status of its pair |
| `match_id` | VARCHAR(40) \| NULL | That pair |
| `pipeline_run_id` | VARCHAR(40) \| NULL | The run that set it |
| `updated_at` | VARCHAR | UTC time |

### `gigos.worker_status`

| Column | Type | Meaning |
|---|---|---|
| `worker_id` | VARCHAR(40) PK | The worker; no row = `new` |
| `status` | VARCHAR | The status of its latest pair |
| `active_pairs` | INT | Pairs in `matched`, `options_ready`, `priced`, `negotiation`, `contracted` |
| `max_gigs` | INT | Free while `active_pairs` < `max_gigs` |
| `match_ids` | JSON | The active pairs |
| `pipeline_run_id` | VARCHAR(40) \| NULL | The run that changed it |
| `updated_at` | VARCHAR | UTC time |

### `gigos.pricing_markets`

| Column | Type | Meaning |
|---|---|---|
| `pipeline_run_id` | VARCHAR(40) PK, FK → pipeline_runs | The pricing run (step `pricing`) |
| `options_run_id`, `matching_run_id`, `epoch_id` | VARCHAR(40) | Where its pairs come from |
| `as_of` | VARCHAR | The run's "now" (expiry, deadline) |
| `rule`, `select_rule`, `supply` | VARCHAR | `fisher-nash`, `ks`, `demand-capped` by default |
| `config` | JSON | Every engine setting |
| `n_jobs`, `n_workers`, `n_edges` | INT | Size of the Fisher market |
| `iterations`, `converged`, `conditions_hold`, `problems` | | The solver and the three equilibrium conditions |
| `reference_price` | DOUBLE | p_ref, the market average €/h |
| `fisher_prices`, `bargaining_power` | JSON | p_w and β_w per worker |
| `n_pairs`, `n_priced`, `n_no_price`, `n_skipped` | INT | Counts |
| `pricing_doc` | JSON | The public result as one document, `gigos.pricing/1` (§6) |
| `pricing_doc_sha256` | VARCHAR | Its SHA-256 |

### `gigos.priced_pairs`

| Column | Type | Meaning |
|---|---|---|
| `pipeline_run_id`, `match_id` | PK | The run and the pair |
| `options_run_id` | VARCHAR(40) | Its options run |
| `job_id`, `hirer_id`, `worker_id` | VARCHAR(40) | The pair |
| `status` | VARCHAR | `priced` (at least one option has a price) or `no_price_found` |
| `reason` | TEXT \| NULL | Why `no_price_found` (the limits are not named) |
| `fisher_price`, `beta` | DOUBLE \| NULL | The worker's market price and bargaining power |
| `n_quotes`, `n_cleared` | INT | Options priced, options that clear |
| `selected_option_id` | VARCHAR(40) \| NULL | The most balanced clearing option (offer 1) |
| `selection_reason` | TEXT \| NULL | Why selected |
| `offer_order` | JSON | Option ids in offer order |
| `negotiation_expires_at` | VARCHAR \| NULL | UTC deadline |

### `gigos.price_quotes`

| Column | Type | Meaning |
|---|---|---|
| `quote_id` | VARCHAR(40) PK | `Q` + hash of (run, option) |
| `pipeline_run_id`, `match_id`, `option_id`, `label` | | Which option of which pair |
| `rule` | VARCHAR | `fisher-nash` or `fisher` |
| `hours` | DOUBLE | Hours per week × posted due day / 7 × (1 + 0.15 × revision rounds) |
| `rate`, `price`, `currency` | | €/h, € (= rate × hours, to the cent), `EUR`; **empty (NULL) when the option has no price** |
| `clears` | TINYINT(1) | The option has a price: the rate lies between the worker's minimum and the hirer's maximum for these terms |
| `fisher_rate`, `fisher_clears` | | The comparison rule |
| `offer_no` | INT \| NULL | Position in the offer order |
| `reason_text` | TEXT | Which logic produced the price, in words (§6) |
| `reason` | JSON | The same as data |
| `draft_sla` | JSON \| NULL | `gigos.draft_sla/1` (§6) when the option clears |
| `draft_sla_sha256` | VARCHAR \| NULL | Its SHA-256 |

### `gigos.option_offers`

| Column | Type | Meaning |
|---|---|---|
| `match_id`, `offer_no` | PK | The pair and the offer (1, 2, 3) |
| `pricing_run_id` | VARCHAR(40) | The run that set the order |
| `option_id`, `quote_id` | VARCHAR(40) | What is offered, at which price |
| `status` | VARCHAR | `pending`, `open`, `accepted`, `rejected`, `expired`, `not_needed` |
| `opened_at`, `decided_at` | VARCHAR \| NULL | UTC times |
| `decided_by` | VARCHAR \| NULL | `hirer`, `worker`, `both`, `expiry`, `manual` |
| `reason` | TEXT \| NULL | Given reason |
| `hirer_decision`, `worker_decision` | VARCHAR \| NULL | Phase 6 ([ADR-0049](../adr/0049-offers-and-rule-based-bilateral-verification.md)): `accept`, `reject`, or `silent` (undecided at the deadline) |
| `hirer_decided_at`, `worker_decided_at` | VARCHAR \| NULL | UTC time of each side's decision |
| `hirer_reason`, `worker_reason` | TEXT \| NULL | Public reason: the check that passed or failed, never the limit |
| `hirer_mode`, `worker_mode` | VARCHAR \| NULL | `verify` (the enclave checked its own limits) or `manual` (a person, CLI or API) |

### `gigos_private.price_assessments`

PRIVATE, evaluation only. The minimum and maximum never leave this table and the PRIVATE review sheet.

| Column | Type | Meaning |
|---|---|---|
| `pipeline_run_id`, `match_id`, `option_id` | PK | The option priced |
| `worker_floor` | DOUBLE | The worker's minimum €/h for these terms |
| `hirer_ceiling` | DOUBLE | The hirer's maximum €/h for these terms |
| `rate` | DOUBLE \| NULL | The quoted rate |
| `surplus_share` | DOUBLE \| NULL | 0 = minimum, 1 = maximum |
| `hirer_utility`, `worker_utility` | DOUBLE \| NULL | Scaled gains used by the selection |
| `ks_selected` | TINYINT(1) | Selected by Kalai-Smorodinsky |
| `explanation` | JSON \| NULL | The numbers behind the rate: `{text, worker_min {rv, time, milestones, value…}, hirer_max {rv, time, revisions, value…}, beta, rate}`; e.g. "Worker's minimum €12.61/h = RV €13.00 − €0.39 (due 0.57 weeks later) … Rate = €12.61 + 0.438 × (€16.55 − €12.61) = €14.34/h" (ADR-0043 amendment 2026-11-13) |

### `gigos.capacity_ledger`

Phase 5b ([ADR-0044](../adr/0044-live-capacity-and-one-market-over-every-active-participant.md)). One row per worker or job that has had a pair or an event.

| Column | Type | Meaning |
|---|---|---|
| `party_id` | VARCHAR(40) PK | The worker or job |
| `side` | VARCHAR | `worker` / `job` |
| `capacity_hours` | DOUBLE \| NULL | Worker: hours per week (elicited, or a `capacity_changed` event) |
| `hours_per_week`, `posted_rate`, `budget_per_week` | DOUBLE \| NULL | Job: hours, EUR/h and their product (the Fisher budget m_j); the listing, or an event |
| `committed_hours` | DOUBLE | Worker: hours of the jobs of its active pairs; job: its hours while its pair is active |
| `contracted_hours` | DOUBLE | Worker: hours already contracted (off the market); job: its hours once contracted |
| `remaining_hours` | DOUBLE \| NULL | Worker: capacity − committed; a job needing more is not offered to it |
| `active_match_ids` | JSON | The active pairs counted |
| `available` | TINYINT(1) | False after `closed` (job) / `unavailable` (worker) |
| `source` | VARCHAR | `elicited` / `listing`, or `event` (a posted change wins) |
| `updated_at` | VARCHAR | UTC |
| `last_event_seq` | INT \| NULL | Last market event applied |

### `gigos.market_events`

The outbox: every pair status change and every posted job or worker change, in order.

| Column | Type | Meaning |
|---|---|---|
| `seq` | INT PK | Order; the watcher's cursor |
| `at` | VARCHAR | UTC |
| `source` | VARCHAR | `engagement`, `job`, `worker` |
| `subject_id` | VARCHAR(40) | The match, job or worker |
| `kind` | VARCHAR | A status, or `hours_changed`, `rate_changed`, `closed`, `reopened`, `capacity_changed`, `unavailable`, `available` |
| `payload` | JSON | The change |
| `actor` | VARCHAR | Who |

### `gigos.market_snapshots`

The Fisher market over every active participant, solved by the watcher (warm start) or a pricing run (cold start).

| Column | Type | Meaning |
|---|---|---|
| `snapshot_id` | VARCHAR(40) PK | `S` + hash |
| `created_at`, `epoch_id` | | When, and whose utilities and limits |
| `trigger_seq` | INT | The last event included |
| `pricing_run_id` | VARCHAR(40) \| NULL | Set when a pricing run solved it |
| `warm_start` | TINYINT(1) | Started from the previous prices |
| `inputs_sha` | VARCHAR | Digest of the market inputs |
| `n_jobs`, `n_workers`, `n_edges` | INT | Size |
| `iterations`, `converged`, `conditions_hold`, `problems` | | Solver and the three conditions |
| `reference_price` | DOUBLE | p_ref |
| `fisher_prices`, `bargaining_power` | JSON | p_w and β_w |
| `market` | JSON | `{jobs, workers, edges, worker_hours, job_terms}` |

### `gigos_private.pricing_inputs`

PRIVATE ([ADR-0045](../adr/0045-feasibility-wider-rate-aware-picks-audit-and-retry.md)). The digest of what each pair was priced with; `pricing_service retry` prices a `no_price_found` pair again only when it changed.

| Column | Type | Meaning |
|---|---|---|
| `pipeline_run_id`, `match_id` | PK | The pricing run and the pair |
| `inputs_sha` | VARCHAR | SHA-256 of both limits, their steps and the job terms |
| `at` | VARCHAR | UTC (the run's `as_of`) |

### `gigos_private.pair_opposition`

PRIVATE, evaluation only ([ADR-0048](../adr/0048-opposition-measured-in-the-pricing-pipeline.md)). The opposition of each pair's negotiation scenario (Baarslag 2016), computed with the importances pricing selects with. Nothing in it changes a price, a selection or an offer. Only run-level figures are public, in `pipeline_runs.summary.opposition`. `pricing_service opposition RUN` adds the rows to a run priced before the measure existed. `verify` compares them when they are present.

| Column | Type | Meaning |
|---|---|---|
| `pipeline_run_id`, `match_id` | PK | The pricing run and the pair |
| `opposition_legacy` | DOUBLE | Posted terms, price the only issue: always √0.5 ≈ 0.707 |
| `n_templates` | INT | Phase 4 templates meeting both RVs (the GigOS domain, × 21 price levels) |
| `opposition_gigos`, `opposition_gigos_min` | DOUBLE | KS point of that domain to (1, 1); the closest outcome to (1, 1) |
| `selected_distance` | DOUBLE | The selected contract (KS option at its rate) placed in the same domain, distance to (1, 1) |
| `selected_dominated` | BOOL | Some outcome of the domain is better for both sides (an upper bound) |

### `gigos_private.rv_updates`

PRIVATE ([ADR-0047](../adr/0047-rv-feedback-refinement-and-data-sources.md)). A party's refined reservation value, append-only. Options, pricing and retry read the RV in force at their own time; runs made earlier replay with the RV they used.

| Column | Type | Meaning |
|---|---|---|
| `party_id`, `job_id`, `seq` | PK | The worker (job empty) or the hirer and its job; version |
| `run_id` | VARCHAR(40) | The elicitation run it refines |
| `old_value`, `new_value` | DOUBLE | RV before and after (EUR/h) |
| `at` | VARCHAR | UTC time it takes effect |
| `source` | VARCHAR | `party`, `api`, `cli` |
| `reason` | TEXT \| NULL | Given reason |

## 6. Documents stored as JSON

### Draft SLA: `gigos.draft_sla/1` (`price_quotes.draft_sla`)

There is one Draft SLA for every option that clears, not only the selected one, because offer 2 or 3 may be the one accepted. The document is the exact input of `contracting_engine.build_sla`. Phase 6 then:
- turns it into the canonical SLA `gigos.sla/1` (integer cents, unix seconds);
- hashes it;
- has both sides sign it (EIP-712);
- registers it with the escrow.

`draft_sla_sha256` lets Contracting check that the document it reads is the one Pricing wrote.

```json
{"schema": "gigos.draft_sla/1", "match_id": "M…", "pricing_run_id": "P…", "quote_id": "Q…",
 "task_id": "J…", "hirer_id": "H…", "worker_id": "W…",
 "option": {"id": "O…", "milestones": [["stage 1"], ["stage 2"]], "revisions": 1,
            "due_days": 14, "review_days": 2},
 "rate_per_hour": 55.0, "hours": 23.0, "price": 1265.0, "currency": "EUR",
 "pricing_rule": "fisher-nash",
 "contingency": {"late_penalty": {"per_day": 12.65, "cap": 126.5},
                 "early_bonus": {"per_day": 6.33, "cap": 63.25}, "revision_overage_fee": 8.25},
 "status": "DRAFT_PENDING_BILATERAL_APPROVAL"}
```

`task_id` is the job, and `hirer_id` is the hirer who posted it. The document holds public terms only: no RV, no price-for-terms step, no utility.

### Pricing result: `gigos.pricing/1` (`pricing_markets.pricing_doc`)

This is the database twin of the file runner's `pricing.json`. It is one document per run that an API or an export can return as it is:
- the run ids and `as_of`;
- the engine config;
- the equilibrium summary (Fisher prices, β, p_ref, convergence);
- for each pair, its status, selected option, offer order and quotes, each quote with its id, option, hours, rate, price, clears flag, offer number and the SHA-256 of its Draft SLA.

`pricing_doc_sha256` is the digest to commit if a round's prices are ever anchored on chain (ADR-0021).

### Price reason (`price_quotes.reason`, `reason_text`)

The reason names the logic that produced the price and shows its public numbers. The worker's minimum and the hirer's maximum are never shown. Example `reason_text`:

> Rule fisher-nash: rate = worker minimum for these terms + β × (hirer maximum for these terms −
> worker minimum). β = 0.43 = market price of W12 (€31.20) / (€31.20 + market average €41.30),
> from one Fisher market of 38 jobs and 11 workers. Hours = 20 h/week (MOCKED) × 14 days / 7 ×
> (1 + 0.15 × 2 revision rounds) = 52 h. Price = €36.10/h × 52 h = €1,877.20. Clears: yes.
> Fisher-only rate for comparison: €31.20/h. Posted rate imputed from workers sharing the skill.

`reason` (JSON) holds `rule`, `formula`, `inputs` (fisher_price, reference_price, beta, hours_per_week, due_days, revisions, rework_factor, hours, rate, price), `assumptions` (name, value, source such as "MOCKED (elicitation mock)"), `posted_rate_source` and `clears`.

## 7. Typical queries

```sql
-- free workers for the next matching run
SELECT w.worker_id FROM gigos.workers w LEFT JOIN gigos.worker_status s USING (worker_id)
 WHERE s.worker_id IS NULL OR s.active_pairs < s.max_gigs;

-- (job, worker) pairs in their cooldown
SELECT job_id, hirer_id, worker_id, refusals, blocked_until FROM gigos.engagements
 WHERE blocked = 1 AND blocked_until > '2026-11-11T12:00:00+00:00';   -- in their cooldown now

-- every priced pair's offers in order, with price and reason
SELECT e.match_id, o.offer_no, o.status, q.label, q.rate, q.price, q.reason_text, e.negotiation_expires_at
  FROM gigos.engagements e JOIN gigos.option_offers o ON o.match_id = e.match_id
  JOIN gigos.price_quotes q ON q.quote_id = o.quote_id
 WHERE e.status IN ('priced', 'negotiation') ORDER BY e.match_id, o.offer_no;

-- the Draft SLA Contracting turns into the signed SLA
SELECT q.draft_sla, q.draft_sla_sha256 FROM gigos.engagements e
  JOIN gigos.price_quotes q ON q.quote_id = e.contracted_quote_id WHERE e.match_id = ?;
```

## 8. Results (`baseline:4`, 2026-11-11)

Options run `Pf612ac1e1401ec4` (8 pairs, 24 options, all `options_ready`) → pricing run
`P3edc0d1898b4c47` (fisher-nash, ks):

- **Market:** 8 jobs, 11 workers, 11 edges; converged; the three equilibrium conditions hold; market average p_ref = €11.24/h.
- **Pairs:** 8 `priced`, 0 `no_price_found` (R1 in Phase 4 had already removed every option without a ZOPA).
- **Options:** 24 of 24 priced, each with its reason, a Draft SLA and an offer number.
- **Rates and prices:** €10.03–28.40/h, €160.90–2,002.29 per option. β runs from 0.37 to 0.71; the rate sits at that share of the gap between the two private limits.
- **Market prices:** most workers have one edge, so their Fisher price is their job's budget over the hours on sale, i.e. the job's posted rate. One worker is also on the lists of jobs with small budgets, so its market price (€6.55/h) is below its matched job's posted rate and its β is 0.37.
- **Hours** depend only on the posted due day and the option's revision rounds (rework 0.15 per round), so options with the same rounds have the same hours. The rate differs between them because each option's due day and milestones move both limits (price-for-terms steps).
- **Replay:** `verify` reproduces the same quotes, selection, offer order and document digests.
- A second `run` reuses the run, because no pair is `options_ready` any more.

## 9. Results (`baseline:5`, 2026-11-11, ADR-0044 and ADR-0045)

Phase 1–5 rerun with 25 rate-aware worker picks, while `baseline:4`'s 8 priced pairs stay busy:

| Step | Result |
|---|---|
| Phase 2 | 1,512 hirer and 132 worker vectors; 3,277 worker candidate scores (was 103), 313 accepted |
| Matching `P447207dcda72ab3` | 263 mutual edges; 77 matches; 8 busy jobs and 9 agents sat out (the `baseline:4` pairs); replay ok |
| Options `P59b08531b5e7031` | 73 `ok`, 4 `no_option_above_rv` (→ `no_options_found`); 219 options |
| Pricing `P8d5b27aea4faac2` | 73 `priced`, 0 `no_price_found`; 219 of 219 options priced, €3.76–60.58/h, €166.83–3,018.73; β 0.19–0.80; replay ok |
| Market | 126 jobs, 87 workers, 306 edges (up to 14 per worker); converged, conditions hold; p_ref €19.96/h |
| Fisher-only comparison | 82 of 219 options would clear with the market price as the wage |
