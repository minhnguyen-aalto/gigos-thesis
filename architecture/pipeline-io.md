# GIG-OS: inputs and outputs across the pipeline

> Versioned copy of the shared architecture page, 4 November 2026 (iteration 14). The page and
> this copy are updated together; this copy is versioned with the code it describes. Which requirement each stage
> meets is in [`requirements-traceability.md`](requirements-traceability.md); each stage as an
> algorithm is in `pseudocode.md`.

## Overview

Each person's Consultant AI feeds the Matching Engine. The Option Generator turns stable pairs
into un-priced options, the Pricing Engine prices them, the Contracting Engine and the Trust
Bridge turn the priced option into a contract both parties sign, and the Smart Contract Escrow
enforces it. Private values never leave the person's device: each stage sees only what the
previous one emits.

| Part | Code | Runs | Takes in | Gives out |
| --- | --- | --- | --- | --- |
| Consultant AI (`HirerConsultantAI`, `WorkerConsultantAI`) | `llm_elicitation_enclave_v3.py` | On the person's device, one per person | Setup answers, interview answers, counterpart listings | A public preference vector; non-financial limits, option ranks and price limits on request; an optional pick among the priced options; signatures; a private state that never leaves |
| Matching Engine | `matching-engine/gigos/matching/` | Once per generation | The envelope: ordered lists and capacities | A stable match set with a certificate; no prices |
| Matching per epoch on real data (Phase 3) | `matching_service/` | Once per epoch and proposing side, from the CLI or a UI button | Signed vectors of the epoch's elicitation run, from the database | Matches with ranks, unmatched seats with reasons, evaluations, a run record |
| Option Generator | `option_generator.py` | After each match set | Stable pairs, allow-listed non-financial limits, private ranks | Up to three un-priced options per pair, or pairs sent back for re-match |
| Pricing Engine | `pricing_engine.py`, `outcome_space.py` | After the options, and again after a refusal to sign | Shortlists, posted rates, private limits and price-for-terms steps, hirers' utilities; optional picks; options declined at signing | A Draft SLA per pair, or pairs sent back with `no_price` |
| Contracting Engine | `contracting_engine.py` | After pricing | Draft SLAs, both parties' approvals and keys | Canonical SLA, docHash, EIP-712 terms, two signatures |
| Trust Bridge (Interoperability Module) | `trust_bridge.py` | Between the Contracting Engine and the chain | Canonical SLA, signed terms; the round's matching input, matching and pricing | Feasibility verdict; the round's commitment; one `lock` transaction per contract; oracle proofs |
| Smart Contract Escrow | `contracts/src/GigosEscrow.sol`, `GigosCommitments.sol` (Python twin `escrow.py`; `chain_anvil.py` connects to anvil or a public test network) | On chain | The round's salted hashes; signed terms, deposit and stake, delivery calls | The commitment; payouts, penalty, bonus, a soulbound credential, events with gas |
| Audit and costs | `gigos_market_runner.py` (`audit`, `costs`) | After `contract` or `deliver`, by anyone given the files and the salt | The round's files, `commitments.json`, the chain | Pass or fail per check; gas and fees per call and per contract |
| Policy-driven harness (test tool) | `matching-engine/gigos/harness/` | In tests and scenarios only | `policy.json`, raw workers and tasks | The same envelope the engine accepts |
| Knowledge graph | `knowledge_graph.py`, `skills.py` | After `collect` and after delivery | Workers' skill claims; contract outcomes and credentials | Skill claims by tier (stated, evidenced, verified) and per-skill evidence scores |
| Evaluation benchmarks | `benchmarks.py` | `evaluate` only | The same markets | Full-information optimum, reverse-auction baseline |

### What passes from one stage to the next

Five artefacts carry the market forward. Private values travel with none of them.

| Artefact | Made by | Content | Goes to |
| --- | --- | --- | --- |
| Public preference vector | Each Consultant AI | Normalised weights, a ranked list of acceptable counterparts, a capacity, a public profile; signed with the seat's key (ADR-0028) | API Gateway, then the Matching Engine |
| Stable match set | Matching Engine | Pairs with a certificate; no prices | Option Generator |
| Option shortlist | Option Generator | Up to three un-priced options per pair (milestones, revisions, due days, review days) | Pricing Engine |
| Draft SLA | Pricing Engine | The selected option among those that both sides' limits allow, the rate, the price, the contingency terms (lateness, early delivery, extra revisions) | Contracting Engine |
| Signed payload | Contracting Engine, both enclaves, Trust Bridge | The canonical SLA with its docHash, the EIP-712 terms and two signatures; the Trust Bridge submits it as one `lock` transaction | Smart Contract Escrow |

Reservation values, BATNAs and hard constraints stay in the enclave. The Pricing Engine receives
only the price limits it asks for, in an allow-listed form, and not through the API Gateway. The
SLA has milestones with named deliverables, amounts and due dates, the revision rounds included
and a fee for extra rounds; it has no acceptance-criteria field, and the milestone verifier is a
mock (see Open gaps).

The design has one Consultant AI, configured by role; the harness stands in for it only to test
the engine and run scenarios (ADR-0013).

## Consultant AI (Hirer and Worker)

One Consultant AI runs per person, on their device. `HirerConsultantAI` and `WorkerConsultantAI`
are the same engine configured by role (ADR-0001). It turns private answers into one public
preference vector, and later answers the logic layer's call-backs with ranks, decisions and
signatures, never with private values except the allow-listed limits the Pricing Engine needs.
Code: `llm_elicitation_enclave_v3.py`.

### Inputs

| Input | Visibility | Content |
| --- | --- | --- |
| Hirer setup | Mixed | Job description (free text, never exported), from which the required skills are read and confirmed (public); the highest hourly rate it can pay, its RV in €/h (ADR-0038), and the latest acceptable delivery (private); number of hires |
| Worker setup | Mixed | A description of one or two recent projects (free text, never exported), from which the skills are read and confirmed (public); minimum hourly rate (the reservation value); hours per week; maximum concurrent gigs |
| Scope answers | Hirer public, worker private | Hirer: deliverables with acceptance checks, included revision rounds, unpaid test yes or no. Worker: most revision rounds included, whether unpaid tests are accepted |
| Timeline answers | Hirer public, worker private | Hirer: review days and the contract delivery date. Worker: days to a first delivery and days per revision round |
| Preference answers | Private | Likert 1 to 5 or free text, read by the keyword parser or a local LLM; they update a Beta belief per aspect |
| Contract-preference answers | Private | Hirer: revision rounds and milestones (time reuses the speed belief). Worker: extra days, few revision rounds, payment per milestone (ADR-0012) |
| Price-for-terms answers | Private | Hirer: € per hour more per week earlier, per extra revision round. Worker: € per hour less per week later, per extra milestone (ADR-0015) |
| Counterpart pool | Public | Candidate workers for a hirer (skills, delivery days, rate); jobs for a worker (skills, hours, rate, scope, timeline) |
| Market reference | Public | A typical outside option, used to compute the BATNA |
| Call-backs | From the logic layer | Templates to rank (Option Generator); a Draft SLA to check and sign (Contracting Engine) |

### What happens inside

1. Skills are read from the description of work (ADR-0020): the local model, or a keyword
   baseline, proposes skills from the ontology only, each with a level and the quote it came
   from; the person accepts or edits the list. Claims whose quote is not in the text are
   dropped; skills outside the ontology are kept as written and marked unrecognised.
2. Hard constraints and reservation values are asked directly; they are stated, not inferred.
3. The adaptive interview estimates the importance of each aspect, asking where uncertainty is
   highest and stopping once it is low; the result is a set of weights that sum to 1.
4. A short block asks for contract preferences, reusing beliefs the interview already holds, then
   the price-for-terms steps.
5. Each candidate is checked against the hard constraints; a failure is dropped with a reason
   (`scope: ...`, `timeline: ...`). Survivors are scored with the weights, and those below the
   BATNA are rejected; the rest form the ranked acceptable list. With a credit below 1
   (`--unverified-credit`, ADR-0025, off by default) a hirer counts a worker's stated skill as that
   share of a skill verified by a delivered contract (public, the listing's `verified_skills`).
6. The public vector is validated before it leaves: weights sum to 1, ids are known, the profile
   carries only public keys.
7. When the Pricing Engine asks (`--choice confirm`, ADR-0022), the enclave shows the person the
   options that cleared, with their rates and prices, and returns the option id they pick, or
   none. A persona picks from its true importances with noise (evaluation only). The pick stays
   private.
8. At contracting, the enclave checks the Draft SLA against its own limit, checks that the terms
   it signs carry the docHash of the document it read, asks the person, and signs. A refusal
   returns the pair to the Pricing Engine (ADR-0023).

### Outputs

| Output | Goes to | When |
| --- | --- | --- |
| Public preference vector and its signature (`vectors/<id>.sig`: signer, digest, signature; EIP-191 over the canonical vector and the market fingerprint) | API Gateway, then the Matching Engine | After the interview |
| Non-financial limits (allow-listed fields only) | Option Generator | After matching |
| Option ranks (1 = best, ranks only) | Option Generator, Pricing Engine | On request |
| Price limits, price-for-terms steps, importance, candidate utilities (allow-listed) | Pricing Engine only | After the options |
| Pick among the cleared options (an option id, or none) | Pricing Engine only | After pricing, only with `--choice confirm`; logged privately |
| Accept or refuse, and an EIP-712 signature | Contracting Engine | After pricing |

The public vector's fields:

| Field | Meaning |
| --- | --- |
| `user_id`, `user_type` | Pseudonym; HIRER or WORKER |
| `weights` | Normalised importance per aspect. Hirer: skill\_match, speed, cost. Worker: skill\_match, workload, pay |
| `ranked_acceptable` | Candidate ids, best first; the preference list for Gale-Shapley |
| `capacity_limit` | Hires wanted (hirer) or concurrent gigs (worker) |
| `profile` | Hirer: required skills, scope, timeline. Worker: skills only |

The private state stays on the device: the reservation value, the BATNA, the hard constraints
including scope and timing limits, the belief parameters, the contract preferences, the
price-for-terms steps, the full dialogue, per-candidate scores with reasons, and the signing key.
The prototype writes it as `private/*.UNENCRYPTED.json` and derives the key from the market and
the seat; neither must be used for real.

## Policy-driven harness (test tool, not a Consultant AI)

The harness computes every agent's preferences from `policy.json`, `schema.json` and the
ontology, with fixed weights and no interview, and signs every message. It exists so the Matching
Engine can be tested and the scenario experiments run on markets of any size, through the same
wire format the Consultant AIs use (ADR-0013). Its agents are `PolicyWorkerAgent` and
`PolicyHirerAgent`; `run.py harness` runs it alone.

| Input | Content |
| --- | --- |
| Policy and schema | Formulas for the predicates (price, time, scope, reputation), worker utility and hirer QoS; which fields are public or private |
| Ontology | Skill aliases and implications |
| Workers (raw) | Private: reservation value `RV`, difficulty factor `theta`, `cap`. Public: `window`, reputation `R`, `slots`, skills |
| Tasks (raw) | All public: budget `B`, size `kappa`, time cap `TC`, headcount `K`, minimum reputation `R_min`, required skills as alternatives |

Message flow: the orchestrator publishes the public board; each worker agent tests its
predicates and sends one attested offer per acceptable task (rank and the disclosed
`That = kappa / theta` only); each hirer agent verifies the attestations, scores with
`QoS = R x C x tau` and returns an ordered list; the API Gateway drops anything unverifiable and
assembles the envelope.

| Output | Content | Goes to |
| --- | --- | --- |
| Worker submission | `{epoch, worker, capacity, offers[{epoch, worker, task, rank, disclosed, predicates, attestation}]}`, attested | Gateway |
| Hirer submission | `{epoch, task, capacity, acceptable[], scores{worker: {qos, parts, predicates}}}`, attested | Gateway |
| Envelope | The engine input below; `context` carries the policy hash | Matching Engine |
| Transcript, drop list | Every message exchanged; refused submissions with reasons | Tests, diagnostics |

The gateway accepts exact field sets only, so an enclave cannot smuggle extra information through
a signed message.

## Matching Engine

The engine turns ordered lists and capacities into a stable match set and a certificate; it never
sees a price, a weight, a skill or a private value.

### Input

```json
{"body": {"epoch": "str", "context": {},
          "workers": {"id": {"capacity": 0, "acceptable": ["task ids, best first"]}},
          "tasks":   {"id": {"capacity": 1, "acceptable": ["worker ids, best first"]}}},
 "attestation": "token"}
```

The Preference Ingestion API refuses the envelope when the attestation fails (when a verifier is
installed), the body has unknown fields, a capacity is out of range (workers 0 or more, tasks 1 or
more), a list repeats an id, or a list names an id that does not exist. Configuration: which side
proposes, the round order, and the maximum number of re-matches.

### Internal steps

1. Phase I removes pairs that are not mutually acceptable and builds the indexes.
2. The Round Sequencer runs the proposal-rejection loop; the Capacity Manager holds tentative
   matches and evicts the least preferred.
3. The Stability Resolver re-derives feasibility, individual rationality and no blocking pair from
   the raw lists; a failed check raises an error instead of returning a result.

### Output

| Field | Meaning |
| --- | --- |
| `epoch`, `generation` | Which epoch, and which re-match round (0 for the first) |
| `certificate` | Hash of the epoch, context, proposing side, generation and matching |
| `matches` | List of `{task, worker}` pairs |
| `unfilled_tasks` | Task id to remaining headcount |

No price or wage field, by design.

### Feedback input

The downstream sink can answer with pairs to remove: an empty structural ZOPA (Option Generator)
or `no_price` (Pricing Engine). The engine removes them and matches again; a removed pair never
returns, and the loop stops at the configured limit. A pair whose enclave refused to sign is
priced again with its next cleared option (`contract --refusal-rounds`, ADR-0023); with none
left it comes back as `no_price`. `price --exclude-rejected` still drops a pair that stays
REJECTED.

## Matching on the real-data path (Phase 3, `matching_service`)

The same engine core runs per **epoch** on the signed vectors stored by Phase 2, and every run is
recorded for the ten evaluation questions (ADR-0034). Field-level formats:
[`schema-phase3-matching.md`](schema-phase3-matching.md); hand-written test markets:
[ADR-0036](../adr/0036-scenario-markets-for-testing-the-matching.md).

### Inputs (database only)

| Input | Table | Notes |
| --- | --- | --- |
| The epoch | `epochs` | scenario, epoch number, which elicitation run it uses, data source (`import`, `ui`, `robot`) |
| Public vectors | `hirer_vectors`, `worker_vectors` of that run | ranked acceptable list, capacity, weights, profile; each signature is checked (ADR-0028) before use |
| Job-level view of the hirers' lists | `gigos_private.candidate_scores`, `job_worker_preferences` | read back for `job_rank` (ADR-0035); not used by the algorithm |
| True preferences (optional) | `gigos_private` truth and `ref_values` | only for the Q5 evaluation, after the matching |
| Request | `MatchingRequest(scenario, epoch_id, proposer, force, evaluate_truth, requested_by)` | from the CLI, Python, or later a UI button or API |

### Internal steps

1. Find the epoch (latest of the scenario by default) and the idempotent run id
   `P` + hash(step, epoch, parameters); return the stored run when it already succeeded.
2. Record the run as `running`; load and verify the vectors.
3. Build the engine envelope (hirers are the engine's tasks), drop ids that are not in the epoch,
   and keep only mutually acceptable pairs.
4. Run deferred acceptance on the requested side, then on the other side; the engine's stability
   resolver and an independent reference engine check the result.
5. Derive unmatched seats with a reason, both ranks of each pair, and the job-level ranks.
6. Optionally evaluate against the true preferences; write everything and mark the run
   `succeeded` (or `failed` with the error).

### Outputs

| Output | Table |
| --- | --- |
| Run record (status, summary, error) | `pipeline_runs` |
| Frozen input | `epoch_participants`, `epoch_preferences` |
| Matches (`match_id`, hirer and worker ranks, `ranked_for_job_id`, `job_rank`, `job_pick_rank`, `price_risk`) | `matches` |
| Unmatched seats with a reason | `unmatched` |
| Checks, certificate, audit digest, hashes, versions | `matching_evaluations`; `gigos_private.match_evaluation_truth` |

No job is assigned and no price is set here: the Option Generator takes `match_id` next.

## Option generation on the real-data path (Phase 4, `option_service`)

One recorded round of POTE per match of a matching run (ADR-0040). Field-level formats:
[`schema-phase4-options.md`](schema-phase4-options.md).

### Inputs

| Input | Source |
| --- | --- |
| Matches, `ranked_for_job_id`, `price_risk` | `gigos.matches` of a succeeded matching run |
| Job terms | `gigos.jobs`: deliverables, hours/week, included revisions, review days, due day |
| Worker's disclosure | its enclave: `max_hours`, `lead_days`, `turnaround_days`, `max_revisions` |
| Hirer's disclosure | its enclave: `deliverables`, `hours_per_week`, `min_revisions`, `review_days` (± 2), `max_deadline_days` |
| R1 bit and ranks | computed inside each enclave from the elicited RVs, price-for-terms steps and contract-term importances (ADR-0039) |

### Internal steps

1. Sign and store both disclosures; refuse any field outside the allow-lists.
2. Build every template: review days × feasible revision rounds × due days (earliest, latest,
   weekly) × milestone plans (splits, or 2–3 stages of a single deliverable); validate them.
3. Keep the templates whose worker floor ≤ hirer ceiling (R1, one bit).
4. Rank them privately on both sides; Pareto layers; keep both ends and the Kalai-Smorodinsky
   point, fill to at least three from the next layers.

### Outputs

| Output | Table |
| --- | --- |
| One row per pair with status (`ok`, `fewer_than_min`, `no_option_above_rv`, `empty_zopa`) and counts | `option_sets` |
| Options A, B, C… (milestones, revisions, due day, review days, why chosen); no price, no rank | `options` |
| What each side shared, signed | `pote_disclosures` |
| Floor, ceiling, R1 bit, ranks per template (evaluation only) | `gigos_private.option_assessments` |
| Pair status `options_ready` or `no_options_found` (released) | `engagements` (Phase 5, ADR-0042) |

## Pricing and the engagement status on the real-data path (Phase 5, `pricing_service`)

Every option of the pairs whose status is `options_ready` gets a price and a reason, or an empty
price and the reason (ADR-0042, ADR-0043). A pair with at least one price becomes `priced`; a pair
with none becomes `no_price_found` (released). Each priced option gets a Draft SLA document and an
offer number; Phase 6 offers them one at a time.
Field-level formats, the status rules and the data flow: [`schema-phase5-pricing.md`](schema-phase5-pricing.md).

### Inputs

| Input | Source |
| --- | --- |
| Pairs to price | `gigos.engagements` with status `options_ready`, their `gigos.options` |
| Market edges | mutual (job, worker) edges of the epoch among free and newly matched agents |
| Job terms | `gigos.jobs`: posted rate (imputed flag), hours/week, due day, revisions included |
| Limits and utilities | the enclaves: elicited RVs (€/h) and price-for-terms steps, utilities, importances |
| Hours on sale and posted changes | `gigos.capacity_ledger` (ADR-0044): the market spans every open job not contracted and every available worker with hours left |

### Outputs

| Output | Table |
| --- | --- |
| The Fisher market and the run's public document `gigos.pricing/1` (+ SHA-256) | `pricing_markets` |
| Per pair: `priced` / `no_price_found`, β, the selected option and why, offer order, deadline | `priced_pairs` |
| Per option: hours, rate, price (empty when none), has-a-price flag, reason (rule, formula, numbers, MOCKED assumptions), Draft SLA `gigos.draft_sla/1` (+ SHA-256) | `price_quotes` |
| The offers 1, 2, 3 (`pending` until Phase 6 opens them) | `option_offers` |
| Minimum, maximum, share, utilities (evaluation only) | `gigos_private.price_assessments` |
| Pair status `priced` or `no_price_found`; later `negotiation`, `contracted`, `rejected`, `expired`, `done` | `engagements`, `engagement_events`, `job_status`, `worker_status` |
| A market snapshot (also solved by the watcher after events) | `market_snapshots` |

Contracting (Phase 6) reads the `draft_sla` of the contracted quote and builds the canonical SLA
`gigos.sla/1` from it unchanged (`contracting_engine.build_sla`).

## Option Generator

Turns each stable pair into up to three un-priced contract options, or sends the pair back when
no contract both sides accept exists (ADR-0010, ADR-0011).

### Inputs

| Input | From | Content |
| --- | --- | --- |
| Stable matches | Matching Engine | `{task, worker}` pairs of the current generation |
| Worker limits | Worker Consultant AI | Exactly `max_hours`, `lead_days`, `turnaround_days`, `max_revisions` |
| Hirer terms | Hirer Consultant AI | Exactly `deliverables`, `hours_per_week`, `min_revisions`, `review_days`, `max_deadline_days` |
| Rankings | Both Consultant AIs, on request | A rank per drafted template (1 = best); never utilities |

A message with any other field is refused whole.

### Internal steps

1. **Structural ZOPA**: every revision count both sides accept, each with the due days that fit
   the first delivery, every review and every revision round, up to the hirer's latest
   acceptable date.
2. **Empty ZOPA**: such pairs go back to the engine at once for a re-match.
3. **Drafting** by a proposer (the deterministic enumerator by default, or a local LLM).
4. **Validation**: exact template fields (so no price), inside the ZOPA, the hirer's review window
   kept, every deliverable covered once and in order; up to three re-generations, then the
   enumerator.
5. **Pareto filter** over the two private rankings; at most three kept: the hirer's favourite,
   the Kalai-Smorodinsky option, the worker's favourite.

### Outputs

| Output | Content | Goes to |
| --- | --- | --- |
| Incompatible pairs | `(worker, task)` with an empty ZOPA and a reason | Matching Engine |
| Shortlist per pair | Options A, B, C: `{milestones, revisions, due_days, review_days}`; no price | Pricing Engine |
| Diagnostics | ZOPA, candidates, Pareto size, re-generations, fallback, rejected drafts | `options.json` |

## Pricing Engine

Solves one Fisher market over the whole market and prices every shortlisted option inside that
option's own price ZOPA. A pair with no option that clears goes back for a re-match (ADR-0014,
ADR-0015, ADR-0016).

### Inputs

| Input | From | Content |
| --- | --- | --- |
| Shortlists | Option Generator | Up to three un-priced options per pair |
| Acceptable edges | Matching input | Pairs each side lists as acceptable; only these enter the Fisher market |
| Refused options | Contracting Engine | The options a side declined at signing, per pair (ADR-0023); they stay in the quotes, marked, and are not selected |
| Picks (optional) | Both enclaves | One option id per seat among the cleared options; a pick makes that option the seat's best-rated, and the selection rule still runs (ADR-0022) |
| Job terms (allow-listed) | Listing and the hirer's enclave, per job | Public: posted rate, weekly hours, posted due day, revisions included. Private: maximum rate, utility for each candidate, price-for-terms steps, importance per issue |
| Worker terms (allow-listed) | Worker enclave | Private: minimum rate, weekly capacity, price-for-terms steps, importance per issue |

Any field outside `ALLOWED_JOB` or `ALLOWED_W` refuses the whole message.

### Internal steps

1. Fisher market: each job's budget is its posted rate × weekly hours; a worker's supply is at most
   the hours her acceptable jobs ask for in total.
2. Eisenberg-Gale by proportional response, deterministically; supply clearing, budget
   exhaustion and best value per euro checked to 0.01 %.
3. Bargaining power β = p / (p + p\_ref), p\_ref the market's average price per hour.
4. Per option, the price ZOPA from the private limits moved by the price-for-terms steps.
5. Rate = floor + β (ceiling − floor) where the ZOPA is non-empty; among the options that clear,
   the Kalai-Smorodinsky one (`--select ks`).
6. No option clears: back to the engine with the reason `no_price` only.
7. Optional choice stage (`--choice confirm`, ADR-0022): with two or more cleared options, each
   seat names a favourite; the pick makes that option the seat's best-rated one and step 5's
   selection runs again. No pick falls back to the model's favourite. Picks go to
   `private/choices.json` only.

### Outputs

| Output | Goes to | Content |
| --- | --- | --- |
| Draft SLA per pair | Contracting Engine | `task_id`, `hirer_id`, `worker_id`, `option` (id, milestones, revisions, due\_days, review\_days), `rate_per_hour`, `hours`, `price`, `currency`, `pricing_rule`, `contingency` (late penalty per day and cap, early bonus per day and cap, fee per extra revision round), `status: DRAFT_PENDING_BILATERAL_APPROVAL` |
| `pricing.json` | Runner, evaluation | Fisher price and β per worker, every option's quote and whether it cleared or was refused, the Draft SLAs, `no_price` ejections; no reservation value, price term, utility or allocation |
| Re-match request | Matching Engine | Pairs with `no_price` |

## Contracting Engine and Trust Bridge

The Contracting Engine turns a Draft SLA into a canonical contract and coordinates both parties'
approval; the Trust Bridge hashes it, formats the EIP-712 payload, checks feasibility and is the
only writer to the chain (ADR-0018, ADR-0019).

### Inputs

| Input | From | Content |
| --- | --- | --- |
| Draft SLA | Pricing Engine (`pricing.json`) | As above |
| Approval | Each Consultant AI | Accept or refuse against its own hidden limit; a person is asked first (`--yes` skips). A refusal returns the pair to the Pricing Engine before the round is committed (ADR-0023) |
| Signing keys | Each enclave | secp256k1 keys; prototype keys derived from the market and the seat |
| Contract start, creation time | Runner | `--start` (default 2026-11-02 09:00 UTC; later on anvil if the chain is past it; on a public network the next 09:00 UTC at least an hour ahead); `created_at` fixed once |
| The round's files | `matching_input.json`, `matching.json`, `pricing.json` | Committed before any lock (ADR-0021) |
| Domain | The escrow | Chain id, escrow address (`verifyingContract`) |
| Next nonce, wallet balances | The escrow | For the feasibility check |

### Internal steps

1. **Draft-SLA Receiver and JSON-SLA Serializer** (`build_sla`): amounts in integer cents,
   milestone amounts in proportion to their deliverables, milestone dates spread up to
   deliver\_by = deadline − (revisions + 1) × review days; deposit = price + early-bonus cap;
   stake = share × price (default 0).
2. **Contingent-Contract Compiler** (`compile_terms`): the 16 fields the escrow executes (the bridge adds docHash and the nonce).
3. **SLA Hasher** (`doc_hash`): docHash = keccak256 of canonical JSON (UTF-8, sorted keys, no
   whitespace).
4. **Payload Signer** (`typed_data`, `digest`): EIP-712 domain "GIG-OS Market Protocol", version
   1, and the terms with docHash and the hirer's nonce.
5. **Bilateral Verification Coordinator** (`coordinate`, `approve_and_sign`): each enclave checks
   its limit and that the terms carry the docHash of the document it read, then signs (low-s,
   v ∈ {27, 28}). A refusal stops here; the pair can be re-matched.
6. **Feasibility Evaluator** (`feasibility`): deadline in the future, nonce is the hirer's next,
   both wallets cover deposit and stake, both signatures recover to their parties.
7. **Round commitment** (`round_commitment`, `Gateway.commit_round`), once per round, before the
   first lock: round id = keccak256("gigos-round:" fingerprint ":" start); three hashes
   keccak256(salt ‖ canonical JSON) of the matching input, the matching and the pricing. The salt
   is 32 random bytes on a chain and derived from the round on the simulated ledger (ADR-0021).
8. **Blockchain Gateway** (`Gateway.lock`): re-derives docHash and sends one `lock` transaction.

### Outputs

| Output | Goes to | Content |
| --- | --- | --- |
| `commit(roundId, inputs, matching, pricing)` | `GigosCommitments` | One transaction from the gateway |
| `commitments.json` | Auditors, `audit`, `deliver` (replay on the simulated ledger) | `round_id`, `salt`, `files`, `hashes` {inputs, matching, pricing}, `ledger`, `chain_id`, `commitments_contract`, `tx` |
| `lock(terms, sigHirer, sigWorker)` | Smart Contract Escrow | One transaction from the gateway |
| `contracts.json` | Runner, `deliver` | `ledger`, `chain_id`, `escrow_contract`, `round_id`, `worker_stake_share`, `start`, `created_at`, and per pair: `sla_id`, `hirer`, `worker`, `sla` (the canonical SLA), `doc_hash`, `digest`, `nonce`, `hirer_decision`, `worker_decision`, `signatures`, `tx`, `status` (LOCKED or REJECTED) |
| Oracle proofs (`OracleAdapter.attest`) | Smart Contract Escrow | A milestone proof; the mock proof is keccak256(docHash, index) |

The canonical SLA:

| Section | Fields |
| --- | --- |
| `schema` | `gigos.sla/1` |
| `header` | `task_id`, `hirer_id`, `worker_id`, `hirer_address`, `worker_address`, `created_at`, `start` |
| `economic_terms` | `currency` EUR, `unit` cent, `pricing_rule`, `rate_per_hour`, `hours`, `price`, `hirer_deposit`, `worker_stake` |
| `logistical_scope` | `option_id`, `revisions_included`, `review_days`, `deadline`, `deliver_by`, `milestones[{index, deliverables, amount, due}]` |
| `contingency` | `late_penalty_per_day`, `late_penalty_cap`, `early_bonus_per_day`, `early_bonus_cap`, `revision_overage_fee` |

The signed EIP-712 terms (`SLA` type): `docHash`, `taskId`, `hirer`, `worker`, `price`,
`hirerDeposit`, `workerStake`, `milestoneAmounts[]`, `milestoneDeadlines[]`, `deadline`,
`revisionsIncluded`, `reviewDays`, `latePerDay`, `lateCap`, `earlyPerDay`, `earlyCap`,
`overageFee`, `nonce`.

## Smart Contract Escrow

A Solidity state machine that holds the deposit and the stake and releases them by the signed
terms (ADR-0019). `escrow.py` is its Python twin, used by `evaluate`; `test_chain_anvil.py`
requires both to give the same outcome.

### Inputs

| Call | Caller | Effect |
| --- | --- | --- |
| `commit(roundId, inputs, matching, pricing)` (`GigosCommitments`) | Gateway only | Stores the round's three hashes and the block time; once per round; empty hashes revert |
| `lock(terms, sigHirer, sigWorker)` | Gateway only | Verifies both signatures, chain, contract, nonce, sums; registers docHash once; pulls deposit and stake; NONE → LOCKED |
| `submit(id, i)` | Worker | Milestone i submitted; LOCKED → EVALUATE |
| `requestRevision(id, i)` | Hirer | Back to the worker; beyond the included rounds the hirer pays the overage fee now; EVALUATE → LOCKED |
| `accept(id, i)` | Hirer | Release milestone i |
| `attest(id, i, proof)` | Oracle | Release milestone i if `IMilestoneVerifier` accepts the proof |
| `dispute(id, i)` | Hirer or worker | EVALUATE → DISPUTED (only with an arbiter) |
| `resolve(id, i, workerBps)` | Arbiter | Split milestone i in basis points |
| `claimTimeout(id)` | Anyone (the keeper) | Release after the review window; or SLASHED after deadline + clock stop + days to the penalty cap |

### Outputs

| Output | Goes to | Content |
| --- | --- | --- |
| Payouts | Worker and hirer, same transaction | Milestone amounts, late penalty back to the hirer, early bonus, paid extra rounds and stake to the worker, unused reserve back to the hirer |
| Soulbound credential | Worker | ERC-5192 token for the docHash, minted on RESOLVED; transfers revert |
| Events | Anyone | `RoundCommitted`; `SLALocked`, `MilestoneSubmitted`, `RevisionRequested`, `Disputed`, `Resolved`, `PaymentReleased`, `LatePenaltyApplied`, `EarlyBonusPaid`, `SLAResolved`, `Slashed`; the credential's `Locked` |
| Views | Anyone | `rounds(roundId)`: the three hashes and the time; `summary(id)`: state, paid to worker and hirer, penalty, bonus, balance, overage paid, rounds used, clock-stop extension, credential id, releases by hirer / oracle / timeout / arbiter; `terms(id)`; `milestone(id, i)`; `nonces(hirer)` |

### `ledger.json`

Written by `contract` and `deliver`: the ledger kind (simulated, anvil, public), chain id, the
escrow, token, credential, verifier and commitments addresses, the gateway, oracle and arbiter
accounts, the number of transactions, every event with its time and transaction hash (on a chain
also `gas_used`, `gas_price_wei`, `fee_wei`, and `l1_fee_wei` on a rollup; the parties' token
approvals, test-euro mints and gas top-ups are events too), the round commitments, the
deployment (addresses and gas), and per docHash the escrow's `state`, `price`,
`hirer_deposit`, `worker_stake`, `paid_worker`, `paid_hirer`, `penalty`, `bonus`, `balance`,
`overage_paid`, `rounds_used`, `extension`, `released_by`, `disputed` and `credential`. All
amounts are in cents.

On a chain, `deliver` reconnects to the escrow `contract` locked on (the address in
`ledger.json`), so the escrows that are delivered are the ones the parties signed for. On a
public network the RPC endpoint is not written (it often carries an API key), and delivery is the
demonstration plan: every milestone submitted and accepted at once (ADR-0021).

## Audit and costs

`audit` (ADR-0021) takes the market folder's `matching_input.json`, `matching.json`,
`pricing.json`, `contracts.json`, `commitments.json` (with the salt), `ledger.json` and the signed
vectors (`vectors/`), and reads
the commitment back from the chain. Checks, in order:

1. The three files hash to the hashes in `commitments.json`.
2. The ledger (`ledger.json` for the simulated one, `GigosCommitments.rounds` on a chain) holds
   those hashes under the round id.
3. `RoundCommitted` comes before the first `SLALocked`.
4. The reference deferred acceptance, run on the committed lists without the pairs the Option
   Generator ejected or a party refused at signing, gives the pairs in `matching.json`.
5. Those pairs have no blocking pair and no IR violation on the same lists.
6. Every committed list and capacity equals a vector its seat signed (ADR-0028): the signature
   recovers to the seat's key and the vector's list and capacity are the committed ones.
7. Every locked escrow is `build_sla` of the committed Draft SLA of a matched pair, with the same
   docHash, and an escrow exists under that docHash.

Output: `audit.json` {`round_id`, `ledger`, `passed`, `checks[{check, ok, detail}]`}; the exit
status is 1 if a check fails.

`costs` takes `ledger.json` (a chain run) and gives `costs.json`: `gas_by_call` (count, mean,
total), `deployment_gas`, `per_contract` (escrow calls plus the round commitment's share),
`paid_wei` (public network), and `scenarios` per gas price: euros per contract including both
parties' one-off approvals, and that as a share of the price (mean, max); with the assumed ETH
price and platform fee in `assumptions`.

## Knowledge graph

The graph records who claims which skill and how that claim is backed; it is the Knowledge of
the outer MAPE-K loop (ADR-0020, ADR-0027). Code: `knowledge_graph.py`; skills and their ESCO links from
`skills.py` and `matching-engine/config/ontology.json`.

### Inputs

| Input | From | Content |
| --- | --- | --- |
| Skill claims | Consultant AI (interview) or the listing (`collect`) | Skill id, level when stated, and whether it was read from described work; never the quote |
| Contract outcomes | Smart Contract Escrow (`deliver`) | docHash, hirer, worker, the job's required skills, final state, credential id, disputed (with the arbiter's worker share), late |
| Skill catalog | `ontology.json` | Labels, categories, aliases, ESCO links (chosen by a person with `scripts/map_esco.py`) |

### Internal steps

1. A listed skill becomes a `stated` claim; a skill the person kept from described work, an
   `evidenced` claim. Unrecognised skills and broad categories stay out.
2. A RESOLVED escrow with a credential and no dispute makes each skill the job required a
   `verified` claim of the worker, with the docHash as its source.
3. A dispute or a SLASHED escrow counts as a failure against the job's skills.
4. Per worker and skill: the highest tier, the stated level, contracts delivered and failed, and
   the evidence score (1 + delivered) / (2 + delivered + failed).
5. Per worker (`delivery_record`): successes and failures over all contracts. On time and
   undisputed counts 1; disputed counts the arbiter's worker share as success and the rest as
   failure (so a hirer cannot damage a worker by disputing alone); late, abandoned or SLASHED
   counts 0.

### Outputs

| Output | Goes to | Content |
| --- | --- | --- |
| `knowledge_graph.json` | Runner, outer MAPE-K loop (`adapt`) | `people`, `claims` (person, skill, tier, source, level), `contracts` (by docHash), `skills` (label, ESCO link) |
| Skill profiles (`knowledge`) | People, evaluation | Per skill: tier, delivered, failed, score |

## How the market runner connects them

`run` executes the steps below in order; each is also a command of its own.

| Step | File | Content |
| --- | --- | --- |
| `make-market` | `market.json`, `truth.json` | Synthetic listings and the market rules (`market_reference`, `skill_model`, `scope_stage`, `timeline_stage`, `credentials`; see [`market-rules.md`](market-rules.md)); the hidden ground truth (would not exist in a real market) |
| `elicit` | `vectors/<id>.json`, `vectors/<id>.sig`, `private/<id>.UNENCRYPTED.json` | The public vector, its signature by the seat's key, and the private state |
| `collect` | `matching_input.json`, `knowledge_graph.json` | `{hirers: {id: {capacity, prefs}}, workers: {...}}` from the validated vectors, each signature checked against the seat's key (an unsigned or changed vector is refused; `--allow-unsigned` accepts old folders and lists them under `unsigned`); the workers' listed skills as stated claims |
| `match` | `matching.json` | Pairs (with scope and timeline), unmatched ids, certificate, stability checks |
| `price` | `options.json`, `pricing.json`; `matching.json` updated after a re-match | Shortlists, ZOPAs, quotes, Draft SLAs, ejected pairs with reasons |
| `deploy` | `deployments/public-<chain id>.json` | Once per public network: contract addresses and deployment gas |
| `contract` | `commitments.json`, `contracts.json`, `ledger.json` | The round committed, then signed and locked contracts |
| `deliver` | `ledger.json`, `knowledge_graph.json` | Simulated delivery on the locked escrows (evaluation only; assumptions in `DeliveryModel`; `--worker-risk` scales them by each synthetic worker's hidden delivery risk), or the demonstration (`--demo`, always on a public network); each outcome into the graph |
| `adapt` | `private/<id>.UNENCRYPTED.json`, `private/adaptation.json`, `reliability.json` | After delivery, the outer loop (ADR-0027, off unless switched on): importances updated from the seat's picks; advice on a limit that left the seat without a contract (the limit is not changed); per-worker reliability estimate and the `reliability_factor` the next round's listings carry |
| `knowledge` | (prints) | Every worker's skill profile from the graph |
| `audit` | `audit.json` | The round re-checked against its commitment (`run` ends with it) |
| `costs` | `costs.json` | Gas and fees per call and per contract (chain runs only) |
| `evaluate` | `evaluation_summary.json` | All of the above on many markets, judged under the true preferences, with the benchmarks |

## Data flow

![Data flow from the Consultant AIs to the escrow, with the re-match and re-price loops and the outer MAPE-K loop](pipeline-data-flow.png)

Read left to right. Solid arrows carry data forward; dashed arrows are the re-match loops back to
the Matching Engine (empty ZOPA, `no_price`), the re-price loop from the Contracting Engine back to
the Pricing Engine (a refusal to sign: the next option, before the commitment) and the exchanges
with the Consultant AIs (limits, ranks, picks, signatures, payouts). On the right, the round's commitment
(made before any lock), the audit that compares it with the files and the escrows, and the
knowledge graph fed by the interviews and the delivered contracts. The thick arrows at the bottom
are the outer MAPE-K loop between rounds (ADR-0027, off by default): the graph's delivery records
and each seat's own picks go in; updated importances, advice on limits (both private) and each
worker's reliability factor come back for the next round. The source is
[`pipeline-data-flow.mmd`](pipeline-data-flow.mmd).

## Outer MAPE-K loop across rounds (ADR-0027)

The loop inside a round (interview, match, price, contract, the re-match and re-price loops) is
closed across rounds by `adapt`. Code: `llm_elicitation_enclave_v3.py` (`learn_from_pick`),
`gigos_market_runner.py` (`adapt`, `reliability_estimates`, `returning_seat`).

### Inputs

| Input | From | Content |
| --- | --- | --- |
| Picks | The seat's own choice log in its enclave (ADR-0022) | The picked option and the other cleared options; private |
| The seat's result | `pricing.json`, `contracts.json` | Whether the seat signed, and whether options cleared for others |
| Delivery records | Knowledge graph | Per worker: successes and failures (the arbiter's split for a dispute) |
| Settings | Command line, after the gate | η (pick step size), κ (optimism); importances and reliability on or off |

### Internal steps

1. **Importances (in each enclave).** For each pick: if the current importances would have picked
   the same option, nothing changes. Otherwise, per issue (price, time, revisions, milestones),
   the picked option's advantage over the predicted favourite, scaled to the issue's range, is
   added with weight η to that issue's Beta (for if positive, against if negative).
2. **Advice.** A seat whose limit left it without a contract, in a round where options cleared
   for others, gets a message; no limit, reservation value or BATNA is changed.
3. **Reliability (central, public outcomes only).** Pooled market rate m (clipped to 0.05-0.95);
   per worker a Beta(2m + ok, 2(1 − m) + bad); estimate min(1, mean + κ·sd); factor
   estimate / m.
4. **Next round.** Returning seats keep their updated beliefs (no new interview); each worker's
   listing carries `reliability_factor`, by which hirers' utilities for that worker are
   multiplied before ranking.
5. **Gate (`scripts/simulate_adaptation.py --gate`).** A proposed η or κ is applied only if, on
   held-out markets, the realised share of the optimum does not fall and the newcomers' share does
   not fall by more than 2 points; each decision is logged.

### Outputs

| Output | Goes to | Content |
| --- | --- | --- |
| Updated private state | The seat's enclave, next round | `belief_params` (price), `struct_belief`, `struct_importance` |
| `private/adaptation.json` | The enclaves (private, git-ignored) | η, the number of picks learned per seat, the advice on limits |
| `reliability.json` | Next round's listings, evaluation | κ; per worker: successes, failures, the mean, the optimistic estimate and the factor |

## Open gaps

- Vectors are signed with a key derived from the market and the seat (a person's wallet in a
  real market); the engine envelope stays unsigned inside the platform's process (ADR-0028).
- The private enclave state is unencrypted and signing keys are derived from the market seed.
- About a quarter of matched pairs cannot be priced: their limits overlap in no option.
- A refusal to sign is priced again with the next option, up to `--refusal-rounds`, then
  re-matched (ADR-0023). A refusal is not countered: there is no negotiation round.
- The milestone verifier is a mock; the oracle and arbiter are single keys by default (k-of-n
  panels are an option, ADR-0029); no automated keeper.
- On a public test network the delivery is a demonstration only (no time control); the allocation
  is audited by re-execution, not proven on chain; the gateway, oracle and arbiter are one key
  there; prices, amounts and deadlines are public on chain.
- The outer MAPE-K loop (ADR-0027) reads delivery records back into the hirers' rankings and
  picks back into importances; it is off by default, learns no limits, and nothing reads the graph
  back into pricing. A market reference listing stands in for market data.
- On the real-data path the workers' lists are short (20 of 132 workers accept anyone), so most
  hirers stay unmatched; the stable matching on the current data is unique (17 pairs).
- Skill levels are proposed and confirmed but not used in matching; ESCO links await a person
  running `scripts/map_esco.py`.
