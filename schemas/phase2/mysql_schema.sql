-- GIG-OS elicitation database (MySQL 8). Generated from elicitation_mock/db.py
-- (python3 -c 'from elicitation_mock.db import mysql_schema_sql as m; print(m())').
-- Do not edit by hand: test_docs_schemas.py checks it matches the code.

CREATE DATABASE IF NOT EXISTS gigos CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS gigos_private CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS gigos.elicitation_runs (
  run_id VARCHAR(40) NOT NULL COMMENT 'Hash of settings + mock parameters + the processed data read (ADR-0034)',
  seed INT NOT NULL COMMENT 'Random seed of the mock (settings.json seed unless overridden)',
  noise DOUBLE NOT NULL COMMENT 's.d. of the scripted answers',
  max_turns INT NOT NULL COMMENT 'Most interview questions per seat',
  sd_threshold DOUBLE NOT NULL COMMENT 'Interview stops when every belief s.d. is below it',
  mock_version VARCHAR(255) NOT NULL COMMENT 'Version of the mock rules',
  settings_json LONGTEXT NOT NULL COMMENT 'The Phase 1 settings.json',
  sources_json LONGTEXT NOT NULL COMMENT '{processed_dir, jobs_sha256, workers_sha256, processed_sha256} (the last: hash of the Phase 1 files read, part of the run id)',
  hirers_completed_at VARCHAR(255) COMMENT 'When each program finished',
  workers_completed_at VARCHAR(255) COMMENT 'When each program finished',
  hirer_vectors INT COMMENT 'Number of hirer vectors written by the hirer program',
  worker_vectors INT COMMENT 'Number of worker vectors written by the worker program',
  returning_round LONGTEXT COMMENT 'ADR-0059: a returning round (MAPE-K Execute) — digest of the workers'' reliability factors and the carried refined RVs, kappa, market rate, newcomer factor, counts; NULL for a first round',
  PRIMARY KEY (run_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='One row per elicitation run (Phase 2): the mock''s parameters, settings and sources, so every vector and score can be traced to how it was produced.';

CREATE TABLE IF NOT EXISTS gigos.scenarios (
  scenario_id VARCHAR(40) NOT NULL COMMENT 'e.g. baseline, scope-off, robot-churn-01',
  description MEDIUMTEXT COMMENT 'What the scenario tests or represents',
  created_at VARCHAR(255) NOT NULL COMMENT 'When the scenario was created (ISO 8601, UTC)',
  PRIMARY KEY (scenario_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Named scenarios (baseline, hand-written test markets, robot or UI runs) that group epochs (ADR-0034).';

CREATE TABLE IF NOT EXISTS gigos.epochs (
  epoch_id VARCHAR(40) NOT NULL COMMENT 'Epoch id: <scenario_id>:<epoch_no>',
  scenario_id VARCHAR(40) NOT NULL COMMENT 'The scenario this epoch belongs to',
  epoch_no INT NOT NULL COMMENT '1, 2, … within the scenario: the time axis of Q3, Q4, Q8, Q9',
  data_source VARCHAR(255) NOT NULL COMMENT 'Where the epoch''s data came from: import (raw files), ui or robot',
  elicitation_run_id VARCHAR(40) NOT NULL COMMENT 'The vectors of this epoch',
  created_at VARCHAR(255) NOT NULL COMMENT 'When the epoch was created (ISO 8601, UTC)',
  note MEDIUMTEXT COMMENT 'What changed in this epoch',
  PRIMARY KEY (epoch_id),
  FOREIGN KEY (scenario_id) REFERENCES gigos.scenarios(scenario_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='One market snapshot per scenario: which elicitation run it uses and where the data came from. Matching and options run per epoch.';

CREATE TABLE IF NOT EXISTS gigos.pipeline_runs (
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'P + hash of (step, epoch, parameters): the same request gets the same id',
  epoch_id VARCHAR(40) NOT NULL COMMENT 'The epoch the run worked on',
  step VARCHAR(255) NOT NULL COMMENT 'matching, options, pricing, contracting (ADR-0050) or delivery (ADR-0054)',
  params LONGTEXT NOT NULL COMMENT 'The run''s parameters: matching {proposer, engine, availability_sha?, engage?}; options {matching_run_id, min_options, due_step, review_window, stage_single, r1}; pricing {options_run_id, rule, select, supply, …}; contracting {as_of, ledger, mode}; delivery {as_of, ledger, simulate}',
  params_sha VARCHAR(255) NOT NULL COMMENT 'SHA-256 of params; part of the idempotent run id',
  status VARCHAR(255) NOT NULL COMMENT 'running, succeeded, failed (queued reserved for an asynchronous API)',
  requested_by VARCHAR(255) NOT NULL COMMENT 'Who started the run: cli, api, ui or robot',
  started_at VARCHAR(255) COMMENT 'When the run started (ISO 8601, UTC)',
  finished_at VARCHAR(255) COMMENT 'When the run finished (ISO 8601, UTC); NULL while running',
  summary LONGTEXT COMMENT 'Headline numbers for a UI (matches, unmatched, mutual edges, checks, certificate)',
  error MEDIUMTEXT COMMENT 'Error message of a failed run; NULL otherwise',
  PRIMARY KEY (pipeline_run_id),
  FOREIGN KEY (epoch_id) REFERENCES gigos.epochs(epoch_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Every run of a pipeline step (matching, options): status, idempotent id, parameters, summary and error, so a UI or API can start and poll it (ADR-0034, ADR-0041).';

CREATE TABLE IF NOT EXISTS gigos.hirers (
  hirer_id VARCHAR(40) NOT NULL COMMENT 'Stable hirer id from Phase 1 (C + hash of the client fingerprint)',
  client_country VARCHAR(255) COMMENT 'Client country as posted (cleaned)',
  client_state VARCHAR(255) COMMENT 'Client state or city as posted (Freelancer; NULL for Upwork)',
  client_average_rating DOUBLE COMMENT 'Client rating 0-5 (Freelancer; Upwork Apify export)',
  client_review_count INT COMMENT 'Reviews of the client; with the other client fields it identifies the hirer (no client id exists)',
  fingerprint_reliable TINYINT(1) NOT NULL COMMENT 'True when the fingerprint very likely identifies one client (Freelancer: the client has reviews; Upwork: more than one job posted)',
  job_count INT NOT NULL COMMENT 'Jobs of this hirer in the database (its capacity)',
  first_seen_epoch VARCHAR(40) COMMENT 'Epoch in which the row first and last appeared (ADR-0034)',
  last_seen_epoch VARCHAR(40) COMMENT 'Epoch in which the row first and last appeared (ADR-0034)',
  data_source VARCHAR(255) COMMENT 'Origin of the row: import, ui or robot',
  platform VARCHAR(255) COMMENT 'freelancer / upwork (ADR-0037)',
  PRIMARY KEY (hirer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Public hirer profiles from Phase 1 (one per client fingerprint), versioned by epoch.';

CREATE TABLE IF NOT EXISTS gigos.workers (
  worker_id VARCHAR(40) NOT NULL COMMENT 'Stable worker id from Phase 1 (W + hash of name, country, locality, title)',
  name VARCHAR(255) NOT NULL COMMENT 'Display name as listed',
  country VARCHAR(255) COMMENT 'Country as listed',
  locality VARCHAR(255) COMMENT 'City or region as listed',
  title VARCHAR(255) COMMENT 'Profile headline',
  skills LONGTEXT NOT NULL COMMENT 'Normalised skills (JSON array)',
  hourly_rate DOUBLE COMMENT 'Asking rate as listed, in currency (USD on Upwork)',
  currency VARCHAR(255) NOT NULL COMMENT 'Currency of hourly_rate',
  asking_rate_eur DOUBLE COMMENT 'Asking rate converted to EUR per hour',
  within_rate_band TINYINT(1) NOT NULL COMMENT 'Asking rate <= rate_band x the median posted rate (Phase 1 flag)',
  job_success DOUBLE COMMENT 'Upwork job-success score, 0-1',
  total_jobs INT COMMENT 'Jobs done on the platform',
  total_hours DOUBLE COMMENT 'Hours worked on the platform',
  lead_time_days INT NOT NULL COMMENT 'Mocked: days to first delivery',
  max_gigs INT NOT NULL COMMENT 'Mocked: concurrent gigs (its capacity)',
  logistics_synthetic TINYINT(1) NOT NULL COMMENT '1 = the two fields above are mocked',
  first_seen_epoch VARCHAR(40) COMMENT 'Epoch in which the row first and last appeared (ADR-0034)',
  last_seen_epoch VARCHAR(40) COMMENT 'Epoch in which the row first and last appeared (ADR-0034)',
  data_source VARCHAR(255) COMMENT 'Origin of the row: import, ui or robot',
  field_sources LONGTEXT COMMENT 'ADR-0047: where each mocked logistics field comes from (mocked, or a real field); NULL before mock version 5',
  PRIMARY KEY (worker_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Public worker profiles from Phase 1 with mocked logistics (lead time, max gigs), versioned by epoch.';

CREATE TABLE IF NOT EXISTS gigos.jobs (
  job_id VARCHAR(40) NOT NULL COMMENT 'Stable job id from Phase 1: J<projectId> (Freelancer) or JU<hex> (Upwork)',
  hirer_id VARCHAR(40) NOT NULL COMMENT 'The hirer that posted the job',
  project_id VARCHAR(255) NOT NULL COMMENT 'The posting id on its platform (Freelancer projectId, Upwork uniq_id or id)',
  title MEDIUMTEXT COMMENT 'Job title (cleaned)',
  required_skills LONGTEXT NOT NULL COMMENT 'Normalised skills the job asks for',
  rate_type VARCHAR(255) COMMENT 'hourly or fixed',
  currency VARCHAR(255) COMMENT 'Currency of the posted price',
  avg_price DOUBLE COMMENT 'Posted price (midpoint of the range) in currency',
  posted_rate_eur DOUBLE COMMENT 'Posted hourly rate in EUR (hourly jobs only; imputed for Upwork postings without one)',
  market_eligibility VARCHAR(255) NOT NULL COMMENT 'ok, or why the job cannot be a market seat (e.g. rate outside the filter)',
  hours_per_week INT NOT NULL COMMENT 'Mocked hours of work per week',
  deadline_days INT NOT NULL COMMENT 'Mocked; equal (deadline = contract due date)',
  due_days INT NOT NULL COMMENT 'Mocked; equal (deadline = contract due date)',
  review_days INT NOT NULL COMMENT 'Mocked: days to review each delivery',
  revisions_included INT NOT NULL COMMENT 'Mocked: revision rounds included in the posted scope',
  unpaid_test TINYINT(1) NOT NULL COMMENT 'Mocked: the job asks for an unpaid test',
  deliverables LONGTEXT NOT NULL COMMENT 'Mocked: one deliverable named after the job; Upwork: 1–3 staged deliverables by project type',
  logistics_synthetic TINYINT(1) NOT NULL COMMENT '1 = the mocked fields above',
  first_seen_epoch VARCHAR(40) COMMENT 'Epoch in which the row first and last appeared (ADR-0034)',
  last_seen_epoch VARCHAR(40) COMMENT 'Epoch in which the row first and last appeared (ADR-0034)',
  data_source VARCHAR(255) COMMENT 'Origin of the row: import, ui or robot',
  platform VARCHAR(255) COMMENT 'Source platform: freelancer or upwork (ADR-0037)',
  rate_imputed TINYINT(1) COMMENT 'True when posted_rate_eur was imputed (Upwork posting without a scraped rate)',
  rate_source VARCHAR(255) COMMENT 'How posted_rate_eur was set: posted, posted hourly range, fixed price, or which median was imputed',
  project_type VARCHAR(255) COMMENT 'Upwork fields that shape the mocked deliverables and hours',
  workload VARCHAR(255) COMMENT 'Upwork fields that shape the mocked deliverables and hours',
  duration VARCHAR(255) COMMENT 'Upwork duration band (Apify export); bounds the deadline when present (ADR-0047)',
  field_sources LONGTEXT COMMENT 'ADR-0047: per logistics field, mocked or the real field it came from (upwork workload band, upwork duration band, upwork project type); NULL before mock version 5',
  PRIMARY KEY (job_id),
  FOREIGN KEY (hirer_id) REFERENCES gigos.hirers(hirer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Public job postings from Phase 1 with mocked logistics (hours, deadline, scope, review days, deliverables), versioned by epoch.';

CREATE TABLE IF NOT EXISTS gigos.job_worker_preferences (
  job_id VARCHAR(40) NOT NULL COMMENT 'The job whose list this is',
  worker_id VARCHAR(40) NOT NULL COMMENT 'The worker the job picked',
  pref_rank INT NOT NULL COMMENT '1 = best (rank is reserved in MySQL 8)',
  skill_overlap DOUBLE NOT NULL COMMENT 'Share of the job''s skills the worker covers, in (0, 1]',
  matched_skills LONGTEXT NOT NULL COMMENT 'The job skills the worker covers',
  first_seen_epoch VARCHAR(40) COMMENT 'Epoch in which the row first and last appeared (ADR-0034)',
  last_seen_epoch VARCHAR(40) COMMENT 'Epoch in which the row first and last appeared (ADR-0034)',
  PRIMARY KEY (job_id, worker_id),
  FOREIGN KEY (job_id) REFERENCES gigos.jobs(job_id),
  FOREIGN KEY (worker_id) REFERENCES gigos.workers(worker_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Each job''s saved picks of workers (top-x by skill overlap), the hirer side''s candidate list.';

CREATE TABLE IF NOT EXISTS gigos.worker_job_preferences (
  worker_id VARCHAR(40) NOT NULL COMMENT 'The worker whose list this is',
  job_id VARCHAR(40) NOT NULL COMMENT 'The job the worker picked',
  pref_rank INT NOT NULL COMMENT 'Position in the worker''s list, 1 = best',
  skill_overlap DOUBLE NOT NULL COMMENT 'Share of the job''s skills the worker covers, in (0, 1]',
  matched_skills LONGTEXT NOT NULL COMMENT 'The job skills the worker covers',
  job_eligibility VARCHAR(255) NOT NULL COMMENT 'The picked job''s eligibility (ok or rate outside…)',
  first_seen_epoch VARCHAR(40) COMMENT 'Epoch in which the row first and last appeared (ADR-0034)',
  last_seen_epoch VARCHAR(40) COMMENT 'Epoch in which the row first and last appeared (ADR-0034)',
  PRIMARY KEY (worker_id, job_id),
  FOREIGN KEY (job_id) REFERENCES gigos.jobs(job_id),
  FOREIGN KEY (worker_id) REFERENCES gigos.workers(worker_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Each worker''s saved picks of jobs (top-y by skill overlap), the worker side''s candidate list.';

CREATE TABLE IF NOT EXISTS gigos.hirer_vectors (
  run_id VARCHAR(40) NOT NULL COMMENT 'The elicitation run that produced the vector',
  hirer_id VARCHAR(40) NOT NULL COMMENT 'The hirer whose vector this is',
  user_type VARCHAR(255) NOT NULL COMMENT 'Always HIRER',
  w_skill_match DOUBLE NOT NULL COMMENT 'Elicited weights (sum to 1), one column each for queries',
  w_speed DOUBLE NOT NULL COMMENT 'Elicited weights (sum to 1), one column each for queries',
  w_cost DOUBLE NOT NULL COMMENT 'Elicited weights (sum to 1), one column each for queries',
  weights LONGTEXT NOT NULL COMMENT 'Elicited importances {skill_match, speed, cost} as carried in the signed vector',
  ranked_acceptable LONGTEXT NOT NULL COMMENT 'The hirer''s overall order of acceptable workers (each at its best job), best first; matching uses job_vectors (ADR-0066)',
  n_acceptable INT NOT NULL COMMENT 'Length of ranked_acceptable',
  capacity_limit INT NOT NULL COMMENT 'The hirer''s number of jobs',
  profile LONGTEXT NOT NULL COMMENT 'Public profile; each job''s scope/timeline validated by the enclave',
  signer VARCHAR(255) NOT NULL COMMENT 'ADR-0028 signature of the vector by the seat key, bound to run_id',
  digest VARCHAR(255) NOT NULL COMMENT 'ADR-0028 signature of the vector by the seat key, bound to run_id',
  signature VARCHAR(255) NOT NULL COMMENT 'ADR-0028 signature of the vector by the seat key, bound to run_id',
  PRIMARY KEY (run_id, hirer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Public preference vector of each hirer per elicitation run: weights, ranked acceptable workers, capacity, profile; signed by the seat (ADR-0028).';

CREATE TABLE IF NOT EXISTS gigos.job_vectors (
  run_id VARCHAR(40) NOT NULL COMMENT 'The elicitation run that produced the vector',
  job_id VARCHAR(40) NOT NULL COMMENT 'The job: the matching seat (ADR-0066)',
  hirer_id VARCHAR(40) NOT NULL COMMENT 'The hirer that posted the job and signed its list',
  user_type VARCHAR(255) NOT NULL COMMENT 'Always HIRER',
  weights LONGTEXT NOT NULL COMMENT 'The hirer''s elicited importances {skill_match, speed, cost}, as signed',
  ranked_acceptable LONGTEXT NOT NULL COMMENT 'Workers the hirer accepted for this job, best first by its utility for this job',
  n_acceptable INT NOT NULL COMMENT 'Length of ranked_acceptable',
  capacity_limit INT NOT NULL COMMENT 'Workers the job takes: 1 (one job, one worker; a head count is future work)',
  profile LONGTEXT NOT NULL COMMENT 'The job''s public entry {hirer_id, job_id, required_skills, scope, timeline}',
  signer VARCHAR(255) NOT NULL COMMENT 'Address of the hirer''s seat key that signed the job''s list',
  digest VARCHAR(255) NOT NULL COMMENT 'Hash signed (the vector, bound to run_id)',
  signature VARCHAR(255) NOT NULL COMMENT 'The hirer''s signature over the job''s vector',
  PRIMARY KEY (run_id, job_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='ADR-0066: the matching seat of each job per elicitation run: the workers its hirer accepted for that job, best first, capacity 1; signed by the hirer.';

CREATE TABLE IF NOT EXISTS gigos.worker_vectors (
  run_id VARCHAR(40) NOT NULL COMMENT 'The elicitation run that produced the vector',
  worker_id VARCHAR(40) NOT NULL COMMENT 'The worker whose vector this is',
  user_type VARCHAR(255) NOT NULL COMMENT 'Always WORKER',
  w_skill_match DOUBLE NOT NULL COMMENT 'Elicited importance of skill match',
  w_workload DOUBLE NOT NULL COMMENT 'Elicited importance of workload fit',
  w_pay DOUBLE NOT NULL COMMENT 'Elicited importance of pay',
  weights LONGTEXT NOT NULL COMMENT 'Elicited importances {skill_match, workload, pay}, summing to 1',
  ranked_acceptable LONGTEXT NOT NULL COMMENT 'Acceptable jobs, best first (ADR-0066; hirers before)',
  n_acceptable INT NOT NULL COMMENT 'Length of ranked_acceptable',
  capacity_limit INT NOT NULL COMMENT 'How many gigs the worker can take (max gigs)',
  profile LONGTEXT NOT NULL COMMENT 'Public profile carried in the vector: {skills}',
  signer VARCHAR(255) NOT NULL COMMENT 'Address of the seat key that signed the vector (ADR-0028)',
  digest VARCHAR(255) NOT NULL COMMENT 'Hash the seat signed',
  signature VARCHAR(255) NOT NULL COMMENT 'The seat''s signature over the vector',
  PRIMARY KEY (run_id, worker_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Public preference vector of each worker per elicitation run: weights, ranked acceptable jobs (ADR-0066), capacity, profile; signed by the seat.';

CREATE TABLE IF NOT EXISTS gigos.epoch_participants (
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The matching run',
  agent_id VARCHAR(40) NOT NULL COMMENT 'The seat: a job (ADR-0066; a hirer in scenarios and runs before it) or a worker',
  side VARCHAR(255) NOT NULL COMMENT 'job, worker (hirer in scenarios and runs before ADR-0066)',
  capacity INT NOT NULL COMMENT 'Capacity taken from the agent''s vector',
  n_acceptable INT NOT NULL COMMENT 'Length of the submitted list',
  list_sha VARCHAR(255) NOT NULL COMMENT 'Hash of the ordered list (Q9)',
  profile_sha VARCHAR(255) NOT NULL COMMENT 'Hash of the public profile (Q9)',
  vector_digest VARCHAR(255) NOT NULL COMMENT 'The signed digest (ADR-0028)',
  signature_ok TINYINT(1) NOT NULL COMMENT 'Always 1 in a succeeded run',
  availability VARCHAR(255) COMMENT 'ADR-0042: free, reduced (capacity or counterparts cut because jobs, workers or pairs were busy or blocked) or busy (sat out: capacity 0, not in the engine input); NULL before ADR-0042',
  excluded LONGTEXT COMMENT 'ADR-0042: counterparts removed from the signed list for this run, each {id, why: busy | no free job | blocked | not enough hours}; the engine saw the rest (epoch_preferences)',
  PRIMARY KEY (pipeline_run_id, agent_id),
  FOREIGN KEY (pipeline_run_id) REFERENCES gigos.pipeline_runs(pipeline_run_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Frozen matching input per run: every seat with its capacity, list hash and signature check (replay, Q1, Q10).';

CREATE TABLE IF NOT EXISTS gigos.epoch_preferences (
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The matching run',
  owner_id VARCHAR(40) NOT NULL COMMENT 'The agent whose list this entry belongs to',
  owner_side VARCHAR(255) NOT NULL COMMENT 'job or worker (hirer in scenarios and runs before ADR-0066)',
  pref_rank INT NOT NULL COMMENT 'Position in the owner''s list, 1 = best',
  counterpart_id VARCHAR(40) NOT NULL COMMENT 'The agent listed at that position',
  in_market TINYINT(1) NOT NULL COMMENT 'Both are in the epoch, so the entry reached the engine',
  mutual TINYINT(1) NOT NULL COMMENT 'The counterpart lists the owner too',
  PRIMARY KEY (pipeline_run_id, owner_id, pref_rank),
  FOREIGN KEY (pipeline_run_id) REFERENCES gigos.pipeline_runs(pipeline_run_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Frozen matching input per run: every entry of every ranked list, with in-market and mutual flags (Q1, Q9).';

CREATE TABLE IF NOT EXISTS gigos.matches (
  match_id VARCHAR(40) NOT NULL COMMENT 'M + hash of (run, hirer, worker): what later phases refer to (Q7)',
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The matching run that produced the pair',
  hirer_id VARCHAR(40) NOT NULL COMMENT 'The matched hirer',
  worker_id VARCHAR(40) NOT NULL COMMENT 'The matched worker',
  hirer_rank INT NOT NULL COMMENT 'Where the job''s list ranks this worker (Q2); before ADR-0066 the hirer''s merged list',
  worker_rank INT NOT NULL COMMENT 'Where the worker ranked this hirer (Q2)',
  ranked_for_job_id VARCHAR(40) COMMENT 'The job: the matched seat (ADR-0066). Before ADR-0066 the job through which the hirer listed the worker',
  job_rank INT COMMENT 'The worker''s position on the job''s own list (the job''s accepted candidates, by the hirer''s utility); equals hirer_rank since ADR-0066',
  job_pick_rank INT COMMENT 'Position among the job''s saved top-5 picks; NULL when the worker entered as an applicant (it picked the job)',
  price_risk TINYINT(1) COMMENT 'ADR-0039: either side''s enclave flagged a price risk for the job that put the pair on its list (the worker''s asking rate above the job''s elicited RV, or the posted rate below the worker''s elicited RV). A one-bit warning from inside each enclave; no rate leaves. NULL for scenario data',
  PRIMARY KEY (match_id),
  FOREIGN KEY (pipeline_run_id) REFERENCES gigos.pipeline_runs(pipeline_run_id),
  FOREIGN KEY (hirer_id) REFERENCES gigos.hirers(hirer_id),
  FOREIGN KEY (worker_id) REFERENCES gigos.workers(worker_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='The stable matching of a run: one row per matched pair with both ranks, the job it was ranked through and a price-risk flag (Phase 3).';

CREATE TABLE IF NOT EXISTS gigos.unmatched (
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The matching run',
  agent_id VARCHAR(40) NOT NULL COMMENT 'The hirer or worker with capacity left',
  side VARCHAR(255) NOT NULL COMMENT 'hirer or worker',
  capacity INT NOT NULL COMMENT 'The agent''s capacity',
  filled INT NOT NULL COMMENT 'How much of the capacity was filled (less than capacity)',
  n_acceptable INT NOT NULL COMMENT 'Usable length of the agent''s list (counterparts present in the epoch)',
  n_mutual INT NOT NULL COMMENT 'Mutually acceptable partners',
  reason VARCHAR(255) NOT NULL COMMENT 'capacity unfilled (filled > 0), empty list, no mutual partner, outcompeted (had mutual partners, all filled with agents they preferred)',
  PRIMARY KEY (pipeline_run_id, agent_id),
  FOREIGN KEY (pipeline_run_id) REFERENCES gigos.pipeline_runs(pipeline_run_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Seats a matching run left with capacity, and why (empty list, no mutual partner, outcompeted, capacity unfilled).';

CREATE TABLE IF NOT EXISTS gigos.matching_evaluations (
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The matching run evaluated',
  epoch_id VARCHAR(40) NOT NULL COMMENT 'The epoch of the run',
  elicitation_run_id VARCHAR(40) NOT NULL COMMENT 'The elicitation run whose vectors were matched',
  proposer VARCHAR(255) NOT NULL COMMENT 'Which side proposed: hirers or workers',
  engine VARCHAR(255) NOT NULL COMMENT 'Matching engine used (gigos)',
  engine_version VARCHAR(255) NOT NULL COMMENT 'Content hash of the engine core (Q10: replay with the same code)',
  code_version VARCHAR(255) NOT NULL COMMENT 'Content hash of matching_service',
  input_sha256 VARCHAR(255) NOT NULL COMMENT 'Hash of the canonical engine input (Q10; ready for an on-chain commitment, ADR-0021)',
  context LONGTEXT NOT NULL COMMENT 'Context passed to the engine (part of the certificate)',
  certificate VARCHAR(255) NOT NULL COMMENT 'The engine''s stability certificate',
  audit_digest VARCHAR(255) NOT NULL COMMENT 'Digest of the full proposal history',
  rounds INT NOT NULL COMMENT 'Proposal rounds the engine ran',
  proposals INT NOT NULL COMMENT 'Proposals made',
  evictions INT NOT NULL COMMENT 'Tentative matches evicted',
  n_hirers INT NOT NULL COMMENT 'Hiring seats in the market: jobs since ADR-0066 (hirers before)',
  n_workers INT NOT NULL COMMENT 'Worker seats in the market',
  n_hirers_with_list INT NOT NULL COMMENT 'Seats with a non-empty list',
  n_workers_with_list INT NOT NULL COMMENT 'Seats with a non-empty list',
  n_mutual_edges INT NOT NULL COMMENT 'Pairs that list each other (usable edges)',
  hirer_capacity INT NOT NULL COMMENT 'Total capacity of the hiring side (one per job since ADR-0066)',
  worker_capacity INT NOT NULL COMMENT 'Total capacity of the worker side',
  n_matches INT NOT NULL COMMENT 'Number of matched pairs',
  mean_hirer_rank DOUBLE COMMENT 'Mean rank of the matched workers on their jobs'' lists (Q2)',
  mean_worker_rank DOUBLE COMMENT 'Mean rank workers gave their matched hirers (Q2)',
  blocking_pairs LONGTEXT NOT NULL COMMENT 'On the submitted lists (always empty for a stable result)',
  ir_violations LONGTEXT NOT NULL COMMENT 'On the submitted lists (always empty for a stable result)',
  reference_agrees TINYINT(1) NOT NULL COMMENT 'The independent reference engine found the same pairs',
  other_side_n_matches INT NOT NULL COMMENT 'Matches when the other side proposes',
  other_side_pairs_differ INT NOT NULL COMMENT 'Pairs in one result only (0 = the stable matching is unique)',
  signatures_verified INT NOT NULL COMMENT 'Number of vectors whose signature was verified',
  cooldown_blocking_pairs LONGTEXT COMMENT 'ADR-0046: (hirer, worker) pairs that would block this matching if the cooldowns were lifted (refused pairs put back on the lists); empty when nothing is in a cooldown',
  n_cooldown_blocking INT COMMENT 'Their number',
  PRIMARY KEY (pipeline_run_id),
  FOREIGN KEY (pipeline_run_id) REFERENCES gigos.pipeline_runs(pipeline_run_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Checks and figures of a matching run: stability, reference engine, the other proposing side, certificate, hashes, versions (Q1-Q10).';

CREATE TABLE IF NOT EXISTS gigos.option_sets (
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The options run',
  match_id VARCHAR(40) NOT NULL COMMENT 'The matched pair (gigos.matches)',
  matching_run_id VARCHAR(40) NOT NULL COMMENT 'The matching run the pair comes from',
  job_id VARCHAR(40) NOT NULL COMMENT 'The job of the pair (ranked_for_job_id; the hirer''s first job for scenario data)',
  hirer_id VARCHAR(40) NOT NULL COMMENT 'The pair''s hirer',
  worker_id VARCHAR(40) NOT NULL COMMENT 'The pair''s worker',
  platform VARCHAR(255) COMMENT 'Platform of the job: freelancer or upwork',
  price_risk TINYINT(1) COMMENT 'The match''s price-risk flag, copied from gigos.matches',
  status VARCHAR(255) NOT NULL COMMENT 'ok (≥ min_options), fewer_than_min, no_option_above_rv, empty_zopa',
  reason MEDIUMTEXT COMMENT 'Why the status is not ok; NULL when ok',
  zopa LONGTEXT COMMENT '{review_days: [min, max], windows: [{review_days, revisions, due_days: [earliest, latest]}]}',
  n_candidates INT NOT NULL COMMENT 'Templates built (every feasible bundle)',
  n_meet_rv INT NOT NULL COMMENT 'Templates meeting R1 (worker floor <= hirer ceiling)',
  n_pareto INT NOT NULL COMMENT 'Pareto front size (over the R1 templates)',
  n_options INT NOT NULL COMMENT 'Options saved for the pair',
  proposer VARCHAR(255) NOT NULL COMMENT 'Who drafted the templates: enumerator (or an LLM)',
  regenerations INT NOT NULL COMMENT 'Proposer re-drafts and fallback (0 / false with the enumerator)',
  fallback TINYINT(1) NOT NULL COMMENT 'Proposer re-drafts and fallback (0 / false with the enumerator)',
  PRIMARY KEY (pipeline_run_id, match_id),
  FOREIGN KEY (pipeline_run_id) REFERENCES gigos.pipeline_runs(pipeline_run_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 4: one row per matched pair of an options run: the job, status (ok, fewer_than_min, no_option_above_rv, empty_zopa) and how many templates survived each step (ADR-0040).';

CREATE TABLE IF NOT EXISTS gigos.options (
  option_id VARCHAR(40) NOT NULL COMMENT 'O + hash of (run, match, label)',
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The options run',
  match_id VARCHAR(40) NOT NULL COMMENT 'The matched pair the option is for',
  label VARCHAR(255) NOT NULL COMMENT 'A, B, C, … in the hirer''s order',
  milestones LONGTEXT NOT NULL COMMENT 'Deliverables (or stages) per milestone, in order',
  n_milestones INT NOT NULL COMMENT 'Number of milestones',
  revisions INT NOT NULL COMMENT 'Revision rounds included',
  due_days DOUBLE NOT NULL COMMENT 'Due day (days from the start)',
  review_days INT NOT NULL COMMENT 'Days the hirer has to review each delivery',
  selection VARCHAR(255) NOT NULL COMMENT 'hirer_end, worker_end, ks, spread, fill',
  PRIMARY KEY (option_id),
  FOREIGN KEY (pipeline_run_id) REFERENCES gigos.pipeline_runs(pipeline_run_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 4: the un-priced options of each pair (milestones, revision rounds, due day, review days, why chosen); no price, no rank. Input of Pricing.';

CREATE TABLE IF NOT EXISTS gigos.pote_disclosures (
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The options run',
  match_id VARCHAR(40) NOT NULL COMMENT 'The matched pair',
  side VARCHAR(255) NOT NULL COMMENT 'Which side disclosed: worker or hirer',
  party_id VARCHAR(40) NOT NULL COMMENT 'The worker or hirer id',
  fields LONGTEXT NOT NULL COMMENT 'Exactly the allow-listed fields shared (worker: max_hours, lead_days, turnaround_days, max_revisions; hirer: deliverables, hours_per_week, min_revisions, review_days, review_days_min, review_days_max, max_deadline_days)',
  digest VARCHAR(255) NOT NULL COMMENT 'Signed with the seat key (ADR-0028); verify checks them',
  signer VARCHAR(255) NOT NULL COMMENT 'Signed with the seat key (ADR-0028); verify checks them',
  signature VARCHAR(255) NOT NULL COMMENT 'Signed with the seat key (ADR-0028); verify checks them',
  PRIMARY KEY (pipeline_run_id, match_id, side),
  FOREIGN KEY (pipeline_run_id) REFERENCES gigos.pipeline_runs(pipeline_run_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 4: what each side''s enclave shared with the Option Generator (allow-listed non-financial limits), signed (POTE, ADR-0040).';

CREATE TABLE IF NOT EXISTS gigos.engagements (
  match_id VARCHAR(40) NOT NULL COMMENT 'The matched pair (gigos.matches); one engagement per match',
  matching_run_id VARCHAR(40) NOT NULL COMMENT 'The matching run that formed the pair',
  job_id VARCHAR(40) NOT NULL COMMENT 'The job of the pair (fixed at matching: ranked_for_job_id or the best free job of the hirer)',
  hirer_id VARCHAR(40) NOT NULL COMMENT 'The job''s hirer',
  worker_id VARCHAR(40) NOT NULL COMMENT 'The pair''s worker',
  status VARCHAR(255) NOT NULL COMMENT 'matched, options_ready, no_options_found, priced, no_price_found, negotiation, contracted, rejected, expired, done, abandoned',
  status_reason MEDIUMTEXT COMMENT 'Why the status was set (e.g. the options status, no option clears, every offer rejected, past the deadline)',
  blocked TINYINT(1) NOT NULL COMMENT 'True once the pair was rejected or expired: the (job, worker) pair sits out matching until blocked_until (ADR-0046); no_options_found and no_price_found never block',
  options_run_id VARCHAR(40) COMMENT 'The options run that built its options',
  pricing_run_id VARCHAR(40) COMMENT 'The pricing run that priced it',
  current_offer_no INT COMMENT 'The offer now open in negotiation (1, 2, 3); NULL outside negotiation',
  contracted_option_id VARCHAR(40) COMMENT 'The option both sides accepted (gigos.options); NULL until contracted',
  contracted_quote_id VARCHAR(40) COMMENT 'Its price quote (gigos.price_quotes) holding the Draft SLA for Contracting',
  negotiation_expires_at VARCHAR(255) COMMENT 'UTC deadline for an agreement (priced + 7 days); a pair still priced or in negotiation past it becomes expired',
  created_at VARCHAR(255) NOT NULL COMMENT 'UTC time the pair was matched',
  updated_at VARCHAR(255) NOT NULL COMMENT 'UTC time of the last status change',
  refusals INT COMMENT 'ADR-0046: which refusal (rejected or expired) of the same (job, worker) pair this is: 1, 2, 3, …; NULL otherwise',
  blocked_until VARCHAR(255) COMMENT 'ADR-0046: UTC time the cooldown ends (refusal 1: +30 days, 2: +90 days, 3rd and later: 9999-12-31 = for good); matching skips the pair until then',
  PRIMARY KEY (match_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 5 (ADR-0042): one row per matched pair, the source of truth of its status from matching to done (matched, options_ready, no_options_found, priced, no_price_found, negotiation, contracted, rejected, expired, done, abandoned); decides which jobs and workers the next matching run may use and which (job, worker) pairs sit out a cooldown (ADR-0046).';

CREATE TABLE IF NOT EXISTS gigos.engagement_events (
  match_id VARCHAR(40) NOT NULL COMMENT 'The pair',
  seq INT NOT NULL COMMENT 'Order of the change for this pair (1, 2, …)',
  from_status VARCHAR(255) COMMENT 'Status before (NULL for the first event)',
  to_status VARCHAR(255) NOT NULL COMMENT 'Status after',
  actor VARCHAR(255) NOT NULL COMMENT 'Who changed it: matching, options, pricing, offer, expiry, manual, api',
  pipeline_run_id VARCHAR(40) COMMENT 'The run that changed it, if any',
  reason MEDIUMTEXT COMMENT 'Why',
  at VARCHAR(255) NOT NULL COMMENT 'UTC time of the change (the run''s as_of time for runs)',
  PRIMARY KEY (match_id, seq),
  FOREIGN KEY (match_id) REFERENCES gigos.engagements(match_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 5: append-only history of every status change of a pair (who changed it, in which run, why), for audit and the thesis.';

CREATE TABLE IF NOT EXISTS gigos.job_status (
  job_id VARCHAR(40) NOT NULL COMMENT 'The job (gigos.jobs); no row = new',
  status VARCHAR(255) NOT NULL COMMENT 'new, matched, options_ready, priced, negotiation, contracted, done, or a released status (no_options_found, no_price_found, rejected, expired, abandoned)',
  match_id VARCHAR(40) COMMENT 'The pair that set the status',
  pipeline_run_id VARCHAR(40) COMMENT 'The run that set it, if any',
  updated_at VARCHAR(255) NOT NULL COMMENT 'UTC time of the change',
  PRIMARY KEY (job_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 5: each job''s current engagement status, kept with its pair''s; matching uses only jobs whose status is new, no_options_found, no_price_found, rejected, expired or abandoned (never done).';

CREATE TABLE IF NOT EXISTS gigos.worker_status (
  worker_id VARCHAR(40) NOT NULL COMMENT 'The worker (gigos.workers); no row = new',
  status VARCHAR(255) NOT NULL COMMENT 'Status of the worker''s latest pair (busy while any pair is active)',
  active_pairs INT NOT NULL COMMENT 'Pairs in matched, options_ready, priced, negotiation or contracted',
  max_gigs INT NOT NULL COMMENT 'How many pairs the worker can hold at once (gigos.workers.max_gigs)',
  match_ids LONGTEXT NOT NULL COMMENT 'The active pairs',
  pipeline_run_id VARCHAR(40) COMMENT 'The run that last changed it, if any',
  updated_at VARCHAR(255) NOT NULL COMMENT 'UTC time of the change',
  PRIMARY KEY (worker_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 5: each worker''s current status and number of active pairs; a worker is free while active pairs < max_gigs (done, released and new workers are free).';

CREATE TABLE IF NOT EXISTS gigos.pricing_markets (
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The pricing run',
  options_run_id VARCHAR(40) NOT NULL COMMENT 'The options run it priced',
  matching_run_id VARCHAR(40) NOT NULL COMMENT 'The matching run behind it',
  epoch_id VARCHAR(40) NOT NULL COMMENT 'The epoch',
  as_of VARCHAR(255) NOT NULL COMMENT 'UTC time the run treats as now (expiry check, negotiation deadline); in the run parameters, so a replay is exact',
  rule VARCHAR(255) NOT NULL COMMENT 'Rate rule: fisher-nash (default) or fisher',
  select_rule VARCHAR(255) NOT NULL COMMENT 'How one option per pair is selected: ks (most balanced) or rank-sum',
  supply VARCHAR(255) NOT NULL COMMENT 'Worker supply in the market: demand-capped (default), demand-scaled, capacity',
  config LONGTEXT NOT NULL COMMENT 'Every Pricing Engine setting (revision hours factor, contingency rates, tolerances, negotiation days)',
  n_jobs INT NOT NULL COMMENT 'Jobs in the Fisher market (each brings a budget = posted rate × hours per week)',
  n_workers INT NOT NULL COMMENT 'Workers in the Fisher market',
  n_edges INT NOT NULL COMMENT 'Mutually acceptable (job, worker) edges with a positive utility',
  iterations INT NOT NULL COMMENT 'Proportional-response rounds to converge',
  converged TINYINT(1) NOT NULL COMMENT 'The solver converged',
  conditions_hold TINYINT(1) NOT NULL COMMENT 'Supply clearing, budget exhaustion and best value per € hold',
  problems LONGTEXT NOT NULL COMMENT 'The conditions that failed, if any',
  reference_price DOUBLE NOT NULL COMMENT 'p_ref: the market average €/h (all budgets over all hours on sale)',
  fisher_prices LONGTEXT NOT NULL COMMENT 'p_w: each worker''s Fisher price €/h',
  bargaining_power LONGTEXT NOT NULL COMMENT 'β_w = p_w / (p_w + p_ref) per worker',
  n_pairs INT NOT NULL COMMENT 'Pairs of the options run looked at',
  n_priced INT NOT NULL COMMENT 'Pairs with at least one priced option (status priced)',
  n_no_price INT NOT NULL COMMENT 'Pairs with no priced option (status no_price_found: released, may match again)',
  n_skipped INT NOT NULL COMMENT 'Pairs not priced because they were already past options_ready (priced or later); always 0, such pairs are not selected',
  pricing_doc LONGTEXT NOT NULL COMMENT 'The whole public result as one document (gigos.pricing/1): equilibrium, pairs, quotes, Draft SLA digests; no private number',
  pricing_doc_sha256 VARCHAR(255) NOT NULL COMMENT 'SHA-256 of the canonical JSON of pricing_doc',
  PRIMARY KEY (pipeline_run_id),
  FOREIGN KEY (pipeline_run_id) REFERENCES gigos.pipeline_runs(pipeline_run_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 5 (ADR-0043): one row per pricing run: the Fisher market over the epoch (sizes, convergence, prices, bargaining power), counts, and the whole public pricing document (gigos.pricing/1) with its SHA-256.';

CREATE TABLE IF NOT EXISTS gigos.priced_pairs (
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The pricing run',
  match_id VARCHAR(40) NOT NULL COMMENT 'The pair',
  options_run_id VARCHAR(40) NOT NULL COMMENT 'The options run its options come from',
  job_id VARCHAR(40) NOT NULL COMMENT 'The job',
  hirer_id VARCHAR(40) NOT NULL COMMENT 'The job''s hirer',
  worker_id VARCHAR(40) NOT NULL COMMENT 'The worker',
  status VARCHAR(255) NOT NULL COMMENT 'priced (at least one option has a price) or no_price_found (none has: every price empty)',
  reason MEDIUMTEXT COMMENT 'Why no_price_found (no option''s rate lies between the worker''s minimum and the hirer''s maximum); the limits are not named',
  fisher_price DOUBLE COMMENT 'The worker''s Fisher price €/h',
  beta DOUBLE COMMENT 'The worker''s bargaining power β',
  n_quotes INT NOT NULL COMMENT 'Options priced',
  n_cleared INT NOT NULL COMMENT 'Options whose rate clears',
  selected_option_id VARCHAR(40) COMMENT 'The most balanced clearing option (offered first; the Draft SLA of the pair)',
  selection_reason MEDIUMTEXT COMMENT 'Why it was selected (Kalai-Smorodinsky: the most even share of both sides'' gains)',
  offer_order LONGTEXT NOT NULL COMMENT 'Option ids in the order they are offered (selected first, then from most to least balanced)',
  negotiation_expires_at VARCHAR(255) COMMENT 'UTC deadline for an agreement (as_of + negotiation days)',
  PRIMARY KEY (pipeline_run_id, match_id),
  FOREIGN KEY (pipeline_run_id) REFERENCES gigos.pipeline_runs(pipeline_run_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 5: one row per pair a pricing run looked at: priced or no_price_found, the worker''s Fisher price and β, the selected (most balanced) option and why, the order the options are offered in, and the negotiation deadline.';

CREATE TABLE IF NOT EXISTS gigos.price_quotes (
  quote_id VARCHAR(40) NOT NULL COMMENT 'Q + hash of (pricing run, option)',
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The pricing run',
  match_id VARCHAR(40) NOT NULL COMMENT 'The pair',
  option_id VARCHAR(40) NOT NULL COMMENT 'The option (gigos.options)',
  label VARCHAR(255) NOT NULL COMMENT 'The option label (A, B, C)',
  rule VARCHAR(255) NOT NULL COMMENT 'Rule that set the rate: fisher-nash or fisher',
  hours DOUBLE NOT NULL COMMENT 'Hours = hours per week × posted due day / 7 × (1 + 0.15 × revision rounds) (MOCKED hours per week)',
  rate DOUBLE COMMENT 'Hourly rate €/h; NULL when the option has no price ZOPA',
  price DOUBLE COMMENT 'rate × hours, €',
  currency VARCHAR(255) NOT NULL COMMENT 'EUR',
  clears TINYINT(1) NOT NULL COMMENT 'The rate lies between the worker''s minimum and the hirer''s maximum for these terms',
  fisher_rate DOUBLE COMMENT 'Comparison: the worker''s Fisher price as the rate',
  fisher_clears TINYINT(1) NOT NULL COMMENT 'Whether the comparison rate would clear',
  offer_no INT COMMENT 'Position in the offer order (1 = offered first); NULL when it does not clear',
  reason_text MEDIUMTEXT NOT NULL COMMENT 'The reason in words: rule, formula and the numbers (β, hours, rate, price), assumptions marked MOCKED, imputed posted rates flagged',
  reason LONGTEXT NOT NULL COMMENT 'The same reason as data: rule, formula, inputs, assumptions, sources',
  draft_sla LONGTEXT COMMENT 'Draft SLA document (gigos.draft_sla/1) for this option if it clears: the exact input of contracting_engine.build_sla; NULL otherwise',
  draft_sla_sha256 VARCHAR(255) COMMENT 'SHA-256 of the canonical JSON of draft_sla (checked again at contracting and before chain registration)',
  PRIMARY KEY (quote_id),
  FOREIGN KEY (pipeline_run_id) REFERENCES gigos.pipeline_runs(pipeline_run_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 5: the price of every option: hours, rate, price, whether it clears, the Fisher-only comparison rate, the reason (which logic and numbers), its offer number, and the Draft SLA document (gigos.draft_sla/1) that Contracting turns into the signed SLA and the escrow registration.';

CREATE TABLE IF NOT EXISTS gigos.option_offers (
  match_id VARCHAR(40) NOT NULL COMMENT 'The pair',
  offer_no INT NOT NULL COMMENT '1, 2, 3: the order the options are offered in',
  pricing_run_id VARCHAR(40) NOT NULL COMMENT 'The pricing run that set the order',
  option_id VARCHAR(40) NOT NULL COMMENT 'The option offered',
  quote_id VARCHAR(40) NOT NULL COMMENT 'Its price quote and Draft SLA',
  status VARCHAR(255) NOT NULL COMMENT 'pending, open, accepted, rejected, expired, not_needed',
  opened_at VARCHAR(255) COMMENT 'UTC time it was offered',
  decided_at VARCHAR(255) COMMENT 'UTC time of the decision',
  decided_by VARCHAR(255) COMMENT 'hirer, worker, both, expiry, manual',
  reason MEDIUMTEXT COMMENT 'Free-text reason given, if any',
  hirer_decision VARCHAR(255) COMMENT 'Phase 6 (ADR-0049): the hirer''s decision on this offer: accept, reject, or silent (undecided at the deadline)',
  hirer_decided_at VARCHAR(255) COMMENT 'UTC time of the hirer''s decision',
  hirer_reason MEDIUMTEXT COMMENT 'The hirer''s public reason: for a rule-based decision the check that passed or failed (never the limit itself)',
  hirer_mode VARCHAR(255) COMMENT 'verify (the enclave checked its own limits) or manual (a person, CLI or API)',
  worker_decision VARCHAR(255) COMMENT 'The worker''s decision on this offer: accept, reject, or silent',
  worker_decided_at VARCHAR(255) COMMENT 'UTC time of the worker''s decision',
  worker_reason MEDIUMTEXT COMMENT 'The worker''s public reason (the check, never the limit)',
  worker_mode VARCHAR(255) COMMENT 'verify or manual',
  PRIMARY KEY (match_id, offer_no),
  FOREIGN KEY (match_id) REFERENCES gigos.engagements(match_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 5-6: the priced options of a pair in the order they will be offered (offer 1, 2, 3; written pending by pricing, opened one at a time in negotiation): pending, open, accepted, rejected, expired or not_needed, with who decided and when; from Phase 6 (ADR-0049) each side''s decision, time, public reason and mode (verify or manual).';

CREATE TABLE IF NOT EXISTS gigos.contracts (
  sla_id VARCHAR(255) NOT NULL COMMENT 'The escrow id: the document hash (0x + 64 hex)',
  match_id VARCHAR(40) NOT NULL COMMENT 'The pair',
  contracting_run_id VARCHAR(40) COMMENT 'The contracting run that locked it',
  pricing_run_id VARCHAR(40) NOT NULL COMMENT 'The pricing run of the Draft SLA',
  offer_no INT NOT NULL COMMENT 'The offer both sides accepted',
  option_id VARCHAR(40) NOT NULL COMMENT 'The contracted option',
  quote_id VARCHAR(40) NOT NULL COMMENT 'Its price quote and Draft SLA',
  job_id VARCHAR(40) NOT NULL COMMENT 'The job',
  hirer_id VARCHAR(40) NOT NULL COMMENT 'The hirer',
  worker_id VARCHAR(40) NOT NULL COMMENT 'The worker',
  hirer_address VARCHAR(255) NOT NULL COMMENT 'The hirer''s signing address (PROTOTYPE: the key that signed its Phase 2 vector)',
  worker_address VARCHAR(255) NOT NULL COMMENT 'The worker''s signing address',
  sla LONGTEXT NOT NULL COMMENT 'The platform-standard SLA gigos.sla/1: header, economic terms in integer cents, milestones with amounts and unix-second dates, contingency',
  doc_hash VARCHAR(255) NOT NULL COMMENT 'keccak-256 of the canonical SLA (sorted keys, no whitespace)',
  draft_sla_sha256 VARCHAR(255) NOT NULL COMMENT 'SHA-256 of the Draft SLA it was built from (checked against price_quotes)',
  typed_data LONGTEXT NOT NULL COMMENT 'The EIP-712 payload: domain (name, version, chain id, escrow contract) and the SLA message (docHash, amounts, deadlines, contingency, nonce)',
  eip712_digest VARCHAR(255) NOT NULL COMMENT 'The EIP-712 digest both parties signed',
  nonce INT NOT NULL COMMENT 'The hirer''s nonce on the ledger (replay protection)',
  sig_hirer VARCHAR(255) NOT NULL COMMENT 'The hirer''s signature (65 bytes, hex)',
  sig_worker VARCHAR(255) NOT NULL COMMENT 'The worker''s signature (65 bytes, hex)',
  ledger VARCHAR(255) NOT NULL COMMENT 'simulated (the Python twin, event-sourced), anvil or a public test network',
  chain_id INT NOT NULL COMMENT 'Chain id of the EIP-712 domain',
  escrow_address VARCHAR(255) NOT NULL COMMENT 'The escrow contract',
  tx VARCHAR(255) NOT NULL COMMENT 'The lock transaction',
  state VARCHAR(255) NOT NULL COMMENT 'Escrow state at lock: LOCKED (Phase 7 moves it on)',
  start VARCHAR(255) NOT NULL COMMENT 'Contract start: the second acceptance (UTC)',
  locked_at VARCHAR(255) NOT NULL COMMENT 'UTC time of the lock',
  created_at VARCHAR(255) NOT NULL COMMENT 'UTC time the row was written',
  PRIMARY KEY (sla_id),
  FOREIGN KEY (match_id) REFERENCES gigos.engagements(match_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 6 (ADR-0050): one row per signed SLA locked in escrow: the platform-standard SLA (gigos.sla/1, built from the pair''s accepted Draft SLA), its keccak-256 document hash (the escrow id, the Single Source of Truth), the EIP-712 payload and digest both parties signed, both signatures, the nonce, the lock transaction, the ledger and the escrow state at lock.';

CREATE TABLE IF NOT EXISTS gigos.contract_refusals (
  match_id VARCHAR(40) NOT NULL COMMENT 'The pair',
  contracting_run_id VARCHAR(40) COMMENT 'The run that tried',
  offer_no INT NOT NULL COMMENT 'The accepted offer',
  quote_id VARCHAR(40) NOT NULL COMMENT 'Its quote',
  ledger VARCHAR(255) NOT NULL COMMENT 'The ledger',
  at VARCHAR(255) NOT NULL COMMENT 'UTC time',
  reason MEDIUMTEXT NOT NULL COMMENT 'Why it was refused',
  PRIMARY KEY (match_id, offer_no, at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 6 (ADR-0050): an accepted offer the Contracting Engine or the Trust Bridge refused to lock (a Draft SLA that does not match its digest, a failed feasibility or signature check), with the reason; the pair stays in negotiation and the next run retries it.';

CREATE TABLE IF NOT EXISTS gigos.negotiation_bonds (
  match_id VARCHAR(40) NOT NULL COMMENT 'The pair',
  side VARCHAR(255) NOT NULL COMMENT 'hirer or worker',
  bond_id VARCHAR(255) NOT NULL COMMENT 'The bond on the ledger: keccak-256 of the pair and side',
  party_id VARCHAR(40) NOT NULL COMMENT 'The hirer or worker',
  address VARCHAR(255) NOT NULL COMMENT 'The payer''s address',
  counterparty_address VARCHAR(255) NOT NULL COMMENT 'The other side''s address (receives a forfeited bond)',
  cents INT NOT NULL COMMENT 'The bond: 2 % of offer 1''s price, in cents',
  state VARCHAR(255) NOT NULL COMMENT 'POSTED, APPLIED (at lock: to the hirer''s deposit or the worker''s stake), REFUNDED or FORFEITED',
  to_address VARCHAR(255) COMMENT 'Where the bond went when it closed',
  sla_id VARCHAR(255) COMMENT 'The escrow it was applied to (at lock)',
  posted_at VARCHAR(255) NOT NULL COMMENT 'UTC time posted (offer 1 opened)',
  closed_at VARCHAR(255) COMMENT 'UTC time closed',
  post_tx VARCHAR(255) NOT NULL COMMENT 'The postBond transaction',
  close_tx VARCHAR(255) COMMENT 'The applyBond, refundBond or forfeitBond transaction',
  ledger VARCHAR(255) NOT NULL COMMENT 'The ledger',
  PRIMARY KEY (match_id, side),
  FOREIGN KEY (match_id) REFERENCES gigos.engagements(match_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 6 (ADR-0051): each side''s negotiation bond, 2 % of offer 1''s price, posted when offer 1 opens: at lock each side''s counts towards what it locks (APPLIED): the hirer''s towards its escrow deposit, the worker''s towards its 2 % stake (ADR-0051 amendment); a rejected pair refunds both; at expiry a side that did not decide forfeits its bond to the other side (both silent: both refunded).';

CREATE TABLE IF NOT EXISTS gigos.chain_transactions (
  ledger VARCHAR(255) NOT NULL COMMENT 'simulated (the only ledger kept this way)',
  seq INT NOT NULL COMMENT 'Order of the call (1, 2, …)',
  at VARCHAR(255) NOT NULL COMMENT 'UTC time',
  time BIGINT NOT NULL COMMENT 'Ledger time (unix seconds)',
  caller VARCHAR(255) NOT NULL COMMENT 'The calling address (the Blockchain Gateway; "faucet" for funding)',
  method VARCHAR(255) NOT NULL COMMENT 'fund, commit, lock, post_bond, apply_bond, refund_bond or forfeit_bond (Phase 7 adds submit, accept, …)',
  args LONGTEXT NOT NULL COMMENT 'The arguments as sent (signatures as hex)',
  tx VARCHAR(255) COMMENT 'The transaction id (none for faucet funding on the simulated ledger)',
  chain_id INT COMMENT 'On a real chain: the chain id (ADR-0064)',
  block INT COMMENT 'On a real chain: the block that included the call',
  gas_used BIGINT COMMENT 'On a real chain: the receipt''s gas used',
  gas_price_wei BIGINT COMMENT 'On a real chain: the receipt''s effective gas price (wei)',
  fee_wei BIGINT COMMENT 'On a real chain: the fee paid (wei), including the L1 data fee on a rollup',
  l1_fee_wei BIGINT COMMENT 'On a rollup: the L1 data fee (wei)',
  parity VARCHAR(255) COMMENT 'On a real chain: ok, or how the twin and the chain disagreed after the call',
  credential BIGINT COMMENT 'On a real chain: the token ID of the credential this call minted, read from the escrow''s summary (the twin adopts it; ADR-0064 amendment)',
  PRIMARY KEY (ledger, seq)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 6 (ADR-0050): every call on the simulated ledger in order (faucet funding, round commitments, locks), with caller, method, arguments and ledger time; the ledger is rebuilt by replaying them (event sourcing). Only the Blockchain Gateway writes. On a real chain (ADR-0064) each call also carries its receipt (block, gas, fee) and the twin-versus-chain parity check.';

CREATE TABLE IF NOT EXISTS gigos.chain_ledgers (
  ledger VARCHAR(255) NOT NULL COMMENT 'The ledger name (for example base-sepolia)',
  chain_id INT NOT NULL COMMENT 'Chain id',
  deployment LONGTEXT NOT NULL COMMENT '{escrow_contract, token, verifier, credential, commitments_contract, bond_contract, gateway, oracle, arbiter, keeper, explorer}',
  registered_at VARCHAR(255) NOT NULL COMMENT 'UTC time of the first call on this ledger',
  PRIMARY KEY (ledger)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='ADR-0064: each ledger kept on a real chain (for example base-sepolia): its chain id and the deployment (contract and role addresses) the twin is built for, so the ledger can be rebuilt from the database alone.';

CREATE TABLE IF NOT EXISTS gigos.ledger_events (
  ledger VARCHAR(255) NOT NULL COMMENT 'The ledger',
  seq INT NOT NULL COMMENT 'Order of the event (1, 2, …)',
  tx VARCHAR(255) COMMENT 'The transaction that emitted it',
  block INT COMMENT 'Block number',
  time BIGINT NOT NULL COMMENT 'Ledger time (unix seconds)',
  at VARCHAR(255) NOT NULL COMMENT 'Ledger time (UTC)',
  event VARCHAR(255) NOT NULL COMMENT 'Event name, as the contract emits it',
  ref_id VARCHAR(255) NOT NULL COMMENT 'The escrow (docHash), bond or round it concerns',
  data LONGTEXT NOT NULL COMMENT 'The event''s other fields (amounts in cents, milestone index, who, …)',
  PRIMARY KEY (ledger, seq)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 6 (ADR-0052), payment journal: every event the escrow and bond contracts emitted on the ledger, in order (SLALocked, PaymentReleased, LatePenaltyApplied, EarlyBonusPaid, Slashed, Disputed, Resolved, CredentialMinted, Bond*, RoundCommitted); derived from chain_transactions and written in the same step.';

CREATE TABLE IF NOT EXISTS gigos.ledger_transfers (
  ledger VARCHAR(255) NOT NULL COMMENT 'The ledger',
  seq INT NOT NULL COMMENT 'Order of the transfer (1, 2, …)',
  tx VARCHAR(255) COMMENT 'The transaction (none for a faucet mint)',
  block INT COMMENT 'Block number',
  time BIGINT NOT NULL COMMENT 'Ledger time (unix seconds)',
  at VARCHAR(255) NOT NULL COMMENT 'Ledger time (UTC)',
  ref_id VARCHAR(255) COMMENT 'The escrow (docHash) or bond it belongs to; empty for a mint',
  from_address VARCHAR(255) NOT NULL COMMENT 'From (0x0…0 for a mint; the escrow or bond contract when it pays out)',
  to_address VARCHAR(255) NOT NULL COMMENT 'To',
  cents BIGINT NOT NULL COMMENT 'Amount in euro cents',
  purpose VARCHAR(255) NOT NULL COMMENT 'mint, deposit, stake, bond posted/applied/refunded/forfeited, milestone payment, late penalty, early bonus, extra revision round, extra rounds and stake, unused bonus reserve, dispute: hirer''s share, slashed: back to the hirer',
  PRIMARY KEY (ledger, seq)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 6 (ADR-0052), payment journal: every movement of the euro stablecoin (the token''s Transfer events on a chain): faucet mint, deposit and stake into escrow, bonds, milestone payments, penalty, bonus, refunds, with from, to, cents and purpose.';

CREATE TABLE IF NOT EXISTS gigos.escrow_accounts (
  sla_id VARCHAR(255) NOT NULL COMMENT 'The escrow (docHash)',
  ledger VARCHAR(255) NOT NULL COMMENT 'The ledger',
  state VARCHAR(255) NOT NULL COMMENT 'LOCKED, EVALUATE, DISPUTED, RESOLVED or SLASHED',
  hirer VARCHAR(255) NOT NULL COMMENT 'The hirer''s address',
  worker VARCHAR(255) NOT NULL COMMENT 'The worker''s address',
  price BIGINT NOT NULL COMMENT 'Price in cents',
  hirer_deposit BIGINT NOT NULL COMMENT 'Deposit locked (price + early-bonus cap), cents',
  worker_stake BIGINT NOT NULL COMMENT 'Stake locked, cents',
  balance BIGINT NOT NULL COMMENT 'Still held in escrow, cents',
  paid_worker BIGINT NOT NULL COMMENT 'Paid out to the worker so far, cents',
  paid_hirer BIGINT NOT NULL COMMENT 'Paid back to the hirer so far, cents',
  penalty BIGINT NOT NULL COMMENT 'Late penalty applied, cents',
  bonus BIGINT NOT NULL COMMENT 'Early bonus paid, cents',
  overage_paid BIGINT NOT NULL COMMENT 'Extra revision rounds the hirer paid, cents',
  rounds_used INT NOT NULL COMMENT 'Revision rounds used',
  next_milestone INT NOT NULL COMMENT 'Index of the next milestone',
  disputed TINYINT(1) NOT NULL COMMENT 'A milestone was disputed',
  credential INT COMMENT 'Soulbound credential token id (on RESOLVED)',
  updated_at VARCHAR(255) NOT NULL COMMENT 'Ledger time of the last event (UTC)',
  PRIMARY KEY (sla_id, ledger)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 6 (ADR-0052): one row per escrow, kept current: state, deposit, stake, balance, paid to the worker and to the hirer, late penalty, early bonus, paid extra revision rounds, next milestone.';

CREATE TABLE IF NOT EXISTS gigos.contract_milestones (
  sla_id VARCHAR(255) NOT NULL COMMENT 'The escrow (docHash)',
  idx INT NOT NULL COMMENT 'Milestone index (0, 1, …)',
  amount BIGINT NOT NULL COMMENT 'Amount, cents',
  due BIGINT NOT NULL COMMENT 'Due date (unix seconds)',
  due_at VARCHAR(255) NOT NULL COMMENT 'Due date (UTC)',
  state VARCHAR(255) NOT NULL COMMENT 'PENDING, SUBMITTED or RELEASED',
  first_submitted_at VARCHAR(255) COMMENT 'First submission (UTC); lateness counts from it',
  released_by VARCHAR(255) COMMENT 'hirer, oracle, timeout or arbiter',
  paid_worker BIGINT NOT NULL COMMENT 'Paid to the worker for it (after any penalty), cents',
  PRIMARY KEY (sla_id, idx)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 6 (ADR-0052): one row per milestone of each escrow: amount, due date, state (PENDING, SUBMITTED, RELEASED), first submission, who released it, paid to the worker.';

CREATE TABLE IF NOT EXISTS gigos.conduct_events (
  seq INT NOT NULL COMMENT 'Order (1, 2, …)',
  party_id VARCHAR(40) NOT NULL COMMENT 'The hirer or worker',
  side VARCHAR(255) NOT NULL COMMENT 'hirer or worker',
  match_id VARCHAR(40) NOT NULL COMMENT 'The pair',
  offer_no INT COMMENT 'The offer, if any',
  kind VARCHAR(255) NOT NULL COMMENT 'offer_received, decided_accept, decided_reject, silent_expiry, locked, on_time, late, disputed, slashed',
  at VARCHAR(255) COMMENT 'UTC time',
  detail VARCHAR(255) COMMENT 'Decision mode (verify / manual), the escrow id for locked, the worker''s share for disputed',
  PRIMARY KEY (seq)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 6 (ADR-0053): what each party did, rebuilt from the offers, contracts and the payment journal: offer received, decided in time (accept or reject), silent at the deadline, locked, and the worker''s delivery outcome once the escrow is final (on time, late, disputed with the arbiter''s split, slashed).';

CREATE TABLE IF NOT EXISTS gigos.reliability (
  party_id VARCHAR(40) NOT NULL COMMENT 'The worker',
  side VARCHAR(255) NOT NULL COMMENT 'worker (a hirer record is ADR-0031, future work)',
  successes DOUBLE NOT NULL COMMENT 'On time and undisputed, plus the worker''s share of disputed contracts',
  failures DOUBLE NOT NULL COMMENT 'Late, slashed, the hirer''s share of disputed contracts, silent expiries',
  mean DOUBLE NOT NULL COMMENT 'Posterior mean (Beta, prior at the market rate with strength 2)',
  estimate DOUBLE NOT NULL COMMENT 'mean + kappa × sd, capped at 1',
  factor DOUBLE NOT NULL COMMENT 'estimate / a newcomer''s estimate (ADR-0061; 1 = no history); in a returning round the hirer''s enclave rescales its candidates'' factors to average 1 per job and multiplies their feature values by them (ADR-0062)',
  market_rate DOUBLE NOT NULL COMMENT 'Pooled success rate m, clipped to [0.05, 0.95]',
  kappa DOUBLE NOT NULL COMMENT 'Exploration (ADR-0027 default 1)',
  offers INT NOT NULL COMMENT 'Offers received',
  accepted INT NOT NULL COMMENT 'Offers accepted',
  rejected INT NOT NULL COMMENT 'Offers rejected (never counted against the worker)',
  silent_expiries INT NOT NULL COMMENT 'Deadlines let pass without deciding',
  locked INT NOT NULL COMMENT 'Contracts locked',
  on_time INT NOT NULL COMMENT 'Escrows resolved on time and undisputed',
  late INT NOT NULL COMMENT 'Escrows resolved late',
  disputed INT NOT NULL COMMENT 'Escrows resolved after a dispute',
  slashed INT NOT NULL COMMENT 'Escrows slashed (abandoned)',
  as_of VARCHAR(255) NOT NULL COMMENT 'UTC time of the computation',
  PRIMARY KEY (party_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 6 (ADR-0027, ADR-0053): per worker, the outer MAPE-K loop''s public reliability record: a Beta estimate of delivering on time and undisputed (prior at the market rate, optimism kappa for newcomers) and the factor hirers'' rankings may multiply by (off by default); a silent expiry counts like an abandoned contract, a refusal never counts.';

CREATE TABLE IF NOT EXISTS gigos.mapek_gate_decisions (
  decision_id VARCHAR(40) NOT NULL COMMENT 'Hash of the decision (kind, proposal, settings, setup, time)',
  seq INT NOT NULL COMMENT 'Order of the decisions; the kappa in force is the latest accepted synthetic one',
  kind VARCHAR(255) NOT NULL COMMENT 'synthetic (held-out simulated markets) or database (two copies of the database)',
  proposal VARCHAR(255) NOT NULL COMMENT 'kappa (the exploration bonus of the reliability estimate) or returning_factor (the factor in the hirers'' scoring, off against on)',
  current_eta DOUBLE NOT NULL COMMENT 'Learning rate from picks in force (default; no picks on the database path)',
  current_kappa DOUBLE NOT NULL COMMENT 'kappa in force when the gate ran',
  proposed_eta DOUBLE NOT NULL COMMENT 'Proposed learning rate (the default)',
  proposed_kappa DOUBLE NOT NULL COMMENT 'Proposed kappa (database: the kappa in force)',
  accepted INT NOT NULL COMMENT '1 if both criteria hold',
  reasons LONGTEXT NOT NULL COMMENT 'Why it was rejected (empty when accepted)',
  criteria LONGTEXT NOT NULL COMMENT 'Current and proposed realised share, newcomers'' share, failed share, contracts and top-10 % share, and the tolerance',
  setup LONGTEXT NOT NULL COMMENT 'SIMULATED label, markets, rounds, shape, seeds and noise; or the database copies, epochs and runs',
  requested_by VARCHAR(255) NOT NULL COMMENT 'Who ran the gate',
  at VARCHAR(255) NOT NULL COMMENT 'UTC',
  PRIMARY KEY (decision_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='MAPE-K Assess (ADR-0060; Algorithm 12 line 19): every decision of the assessment gate. synthetic: a proposed kappa against the kappa in force on held-out SIMULATED markets; database: the next round with the reliability factor off and on, on two copies of the database (SIMULATED delivery). Accepted only if the realised share of the optimum does not fall and newcomers'' share does not fall by more than the tolerance. The kappa in force is the latest accepted synthetic one.';

CREATE TABLE IF NOT EXISTS gigos.skill_evidence (
  worker_id VARCHAR(40) NOT NULL COMMENT 'The worker',
  skill VARCHAR(255) NOT NULL COMMENT 'A skill the job required',
  sla_id VARCHAR(255) NOT NULL COMMENT 'The escrow that verified it (docHash)',
  job_id VARCHAR(40) NOT NULL COMMENT 'The job',
  credential INT NOT NULL COMMENT 'The soulbound credential token id',
  tier VARCHAR(255) NOT NULL COMMENT 'verified (stated and evidenced claims are in the knowledge graph of the file runner)',
  at VARCHAR(255) NOT NULL COMMENT 'UTC time recorded',
  PRIMARY KEY (worker_id, skill, sla_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 7 (ADR-0056; Alg. 10, ADR-0020): each skill a job required, verified for the worker by an undisputed RESOLVED escrow that minted the soulbound credential; recorded, not used in matching (ADR-0025).';

CREATE TABLE IF NOT EXISTS gigos.round_commitments (
  round_id VARCHAR(255) NOT NULL COMMENT 'keccak-256 of the pricing run id (the round)',
  ledger VARCHAR(255) NOT NULL COMMENT 'The ledger it was committed on',
  pricing_run_id VARCHAR(40) NOT NULL COMMENT 'The pricing run committed',
  salt VARCHAR(255) NOT NULL COMMENT 'The salt (derived on the simulated ledger; kept private on a public chain)',
  hashes LONGTEXT NOT NULL COMMENT '{inputs, matching, pricing}: salted keccak-256 of each document',
  chain_id INT NOT NULL COMMENT 'Chain id',
  tx VARCHAR(255) NOT NULL COMMENT 'The commit transaction',
  at VARCHAR(255) NOT NULL COMMENT 'UTC time',
  PRIMARY KEY (round_id, ledger)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 6 (ADR-0021, ADR-0050): per pricing run, the salted keccak-256 hashes of the matching input, the matching (pairs and certificate) and the pricing document, anchored on the ledger before the run''s first lock; the salt is derived on the simulated ledger (never public) and random on a public chain.';

CREATE TABLE IF NOT EXISTS gigos.capacity_ledger (
  party_id VARCHAR(40) NOT NULL COMMENT 'The worker or job',
  side VARCHAR(255) NOT NULL COMMENT 'worker or job',
  capacity_hours DOUBLE COMMENT 'Worker: hours per week it can work (elicited, or the last capacity_changed event); NULL for a job',
  hours_per_week DOUBLE COMMENT 'Job: hours per week (the listing, or the last hours_changed event); NULL for a worker',
  posted_rate DOUBLE COMMENT 'Job: posted EUR/h (the listing, or the last rate_changed event)',
  budget_per_week DOUBLE COMMENT 'Job: posted rate × hours per week (the Fisher budget m_j)',
  committed_hours DOUBLE NOT NULL COMMENT 'Worker: hours per week of the jobs of its active pairs (matched … contracted); job: its hours while its pair is active',
  contracted_hours DOUBLE NOT NULL COMMENT 'Worker: hours per week already contracted (not on sale in the market); job: its hours once contracted',
  remaining_hours DOUBLE COMMENT 'Worker: capacity − committed hours; a job needing more is not offered to it; NULL when the capacity is unknown',
  active_match_ids LONGTEXT NOT NULL COMMENT 'The active pairs counted',
  available TINYINT(1) NOT NULL COMMENT 'False after closed (job) or unavailable (worker)',
  source VARCHAR(255) NOT NULL COMMENT 'Where capacity, hours and rate come from: elicited / listing, or event',
  updated_at VARCHAR(255) NOT NULL COMMENT 'UTC time of the last refresh',
  last_event_seq INT COMMENT 'The last market event applied to this row',
  PRIMARY KEY (party_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 5b (ADR-0044): capacity in hours, kept current: per worker its capacity hours (elicited, or changed by an event), the hours committed by its active pairs and the hours left; per job its hours and posted rate per week (listing, or changed by an event), its budget and whether it is open. Matching and the market read it.';

CREATE TABLE IF NOT EXISTS gigos.market_events (
  seq INT NOT NULL COMMENT 'Order of the event (1, 2, …); the watcher''s cursor',
  at VARCHAR(255) NOT NULL COMMENT 'UTC time',
  source VARCHAR(255) NOT NULL COMMENT 'engagement, job or worker',
  subject_id VARCHAR(40) NOT NULL COMMENT 'The match, job or worker',
  kind VARCHAR(255) NOT NULL COMMENT 'A status (engagement) or hours_changed, rate_changed, closed, reopened (job), capacity_changed, unavailable, available (worker)',
  payload LONGTEXT NOT NULL COMMENT 'The change: {from, run} for a status; the new value for a job or worker event',
  actor VARCHAR(255) NOT NULL COMMENT 'Who: matching, options, pricing, offer, expiry, manual, api, feed',
  PRIMARY KEY (seq)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 5b: the market''s event outbox: every pair status change, job change (hours, rate, closed, reopened) and worker change (capacity, unavailable, available), in order; the market watcher re-solves the Fisher market after new events.';

CREATE TABLE IF NOT EXISTS gigos.market_snapshots (
  snapshot_id VARCHAR(40) NOT NULL COMMENT 'S + hash of (trigger, inputs)',
  created_at VARCHAR(255) NOT NULL COMMENT 'UTC time',
  epoch_id VARCHAR(40) NOT NULL COMMENT 'The epoch whose elicited utilities and limits the market uses',
  trigger_seq INT NOT NULL COMMENT 'The last market event included',
  pricing_run_id VARCHAR(40) COMMENT 'The pricing run that solved it; NULL for the watcher',
  warm_start TINYINT(1) NOT NULL COMMENT 'Solved from the previous snapshot''s prices (watcher) or from equal bids (pricing runs, for exact replay)',
  inputs_sha VARCHAR(255) NOT NULL COMMENT 'SHA-256 of the market inputs (jobs, workers, edges, budgets, supplies, utilities)',
  n_jobs INT NOT NULL COMMENT 'Jobs in the market (not contracted, done or closed)',
  n_workers INT NOT NULL COMMENT 'Workers with hours on sale (capacity − contracted hours > 0, available)',
  n_edges INT NOT NULL COMMENT 'Mutually acceptable (job, worker) edges with utility > 0, minus blocked pairs',
  iterations INT NOT NULL COMMENT 'Proportional-response rounds',
  converged TINYINT(1) NOT NULL COMMENT 'The solver converged',
  conditions_hold TINYINT(1) NOT NULL COMMENT 'Supply clearing, budget exhaustion and best value per € hold',
  problems LONGTEXT NOT NULL COMMENT 'The conditions that failed, if any',
  reference_price DOUBLE NOT NULL COMMENT 'p_ref: all budgets over all hours on sale',
  fisher_prices LONGTEXT NOT NULL COMMENT 'p_w per worker',
  bargaining_power LONGTEXT NOT NULL COMMENT 'β_w per worker',
  market LONGTEXT NOT NULL COMMENT '{jobs, workers, edges, worker_hours, job_terms}: the agents, edges and supplies it used',
  PRIMARY KEY (snapshot_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Phase 5b: the Fisher market solved over every active participant, after events (watcher, warm start) or by a pricing run: size, convergence, the three conditions, prices, bargaining power and the agents and edges it used.';

CREATE TABLE IF NOT EXISTS gigos_private.seat_private (
  run_id VARCHAR(40) NOT NULL COMMENT 'seat_id = hirer or worker id',
  seat_id VARCHAR(40) NOT NULL COMMENT 'seat_id = hirer or worker id',
  seat_role VARCHAR(255) NOT NULL COMMENT 'hirer or worker',
  reservation_value DOUBLE COMMENT 'Worker: the elicited min rate (EUR/h, ADR-0039). Hirer: NULL (a hirer can have several jobs; per job in hirer_job_private)',
  batna DOUBLE COMMENT 'Worker: utility of the outside option. Hirer: the lowest of its jobs'' BATNAs',
  constraints_json LONGTEXT NOT NULL COMMENT 'Hirer {jobs: [ids]}; worker {skills, min_rate, capacity_hours, max_revisions, accepts_unpaid_test, lead_days, turnaround_days}',
  belief_params LONGTEXT NOT NULL COMMENT 'Final Beta belief per aspect',
  private_inputs LONGTEXT NOT NULL COMMENT 'What the enclave uses: hirer {jobs: {id: {max_rate, latest_days, price_terms}}}; worker {min_rate, capacity_hours, max_revisions, accepts_unpaid_test, turnaround_days, price_terms}. RVs and steps are the setup answers',
  struct_importance LONGTEXT NOT NULL COMMENT 'Contract preferences (for the Option Generator)',
  synthetic_truth LONGTEXT NOT NULL COMMENT 'Hidden θ, the hidden limits the persona answers from (hirer jobs, worker private) and the worker''s delivery risk — evaluation only, would not exist with real people',
  turns INT NOT NULL COMMENT 'Interview questions asked',
  stop_reason VARCHAR(255) NOT NULL COMMENT 'converged… or turn budget reached…',
  elicitation_source VARCHAR(255) NOT NULL COMMENT 'How the answers were produced: synthetic-scripted (later human or an LLM persona)',
  ref_values LONGTEXT COMMENT 'Worker: the outside option''s feature values {skill_match, workload, pay} (for the truth evaluation, Q5); hirer: NULL (per job)',
  rv_truth DOUBLE COMMENT 'Worker: the hidden min rate and answer − hidden (ADR-0039); NULL for hirers and runs before mock version 3',
  rv_error DOUBLE COMMENT 'Worker: the hidden min rate and answer − hidden (ADR-0039); NULL for hirers and runs before mock version 3',
  rv_reasks INT COMMENT 'Worker: times the RV question was asked again',
  batna_rate DOUBLE COMMENT 'Worker: the BATNA in €/h, the reference job''s posted rate',
  PRIMARY KEY (run_id, seat_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='PRIVATE: what each seat''s enclave keeps: elicited RV, BATNA, limits, beliefs, contract-term importances, hidden truth (evaluation only).';

CREATE TABLE IF NOT EXISTS gigos_private.hirer_job_private (
  run_id VARCHAR(40) NOT NULL COMMENT 'The elicitation run',
  hirer_id VARCHAR(40) NOT NULL COMMENT 'The hirer that owns the job',
  job_id VARCHAR(40) NOT NULL COMMENT 'The job these private values belong to',
  max_rate DOUBLE NOT NULL COMMENT 'The job''s reservation value, EUR/h (same as reservation_value; kept for compatibility)',
  latest_days INT NOT NULL COMMENT 'Latest acceptable delivery (private)',
  price_terms LONGTEXT NOT NULL COMMENT 'Price-for-terms (ADR-0015)',
  batna DOUBLE NOT NULL COMMENT 'The job''s BATNA: utility of the outside option (a reference worker)',
  constraints_json LONGTEXT NOT NULL COMMENT 'Scoring context of the job {required_skills, deadline_days, max_rate}',
  ref_values LONGTEXT COMMENT 'The outside option''s feature values for this job (Q5)',
  reservation_value DOUBLE COMMENT 'The job''s elicited RV: the highest €/h the hirer can pay (ADR-0038, ADR-0039)',
  rv_truth DOUBLE COMMENT 'Hidden max rate, answer − hidden, re-asks',
  rv_error DOUBLE COMMENT 'Hidden max rate, answer − hidden, re-asks',
  rv_reasks INT COMMENT 'Hidden max rate, answer − hidden, re-asks',
  batna_rate DOUBLE COMMENT 'The job''s BATNA in €/h: the reference worker''s asking rate',
  PRIMARY KEY (run_id, job_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='PRIVATE: per job of a hirer: elicited RV (max EUR/h), latest day, price-for-terms steps, BATNA (ADR-0039).';

CREATE TABLE IF NOT EXISTS gigos_private.candidate_scores (
  run_id VARCHAR(40) NOT NULL COMMENT 'The elicitation run',
  seat_id VARCHAR(40) NOT NULL COMMENT 'The hirer or worker who scored',
  seat_role VARCHAR(255) NOT NULL COMMENT 'hirer or worker',
  counterpart_id VARCHAR(40) NOT NULL COMMENT 'Worker (for a hirer) or hirer (for a worker)',
  job_id VARCHAR(40) NOT NULL COMMENT 'The job the score is about',
  feature_values LONGTEXT COMMENT 'Hirer {skill_match, speed, cost}, worker {skill_match, workload, pay}; NULL when a hard filter rejected',
  utility DOUBLE COMMENT 'Weighted sum of the feature values',
  batna DOUBLE NOT NULL COMMENT 'The BATNA threshold used',
  decision VARCHAR(255) NOT NULL COMMENT 'accept or reject',
  reason VARCHAR(255) NOT NULL COMMENT '≥ BATNA, below BATNA, no skill overlap, scope: …, timeline: …, overcapacity (U = …), lead time … misses deadline, posted rate €x/h is more than 25% below your minimum €y/h (worker, ADR-0039 amendment B)',
  price_risk TINYINT(1) NOT NULL COMMENT 'Posted/asking rate already conflicts with the RV (a warning only)',
  pref_rank INT COMMENT 'Position on the list the row belongs to (NULL = not accepted): a hirer row on its job''s list, a worker row on the worker''s list of jobs (ADR-0066)',
  PRIMARY KEY (run_id, seat_id, counterpart_id, job_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='PRIVATE: every candidate each seat scored, accepted or not, with the reason; the ranked list is the accepted ones by utility.';

CREATE TABLE IF NOT EXISTS gigos_private.option_assessments (
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The options run',
  match_id VARCHAR(40) NOT NULL COMMENT 'The matched pair',
  template_id VARCHAR(40) NOT NULL COMMENT 'Template id within the pair (T1, T2, ...)',
  milestones LONGTEXT NOT NULL COMMENT 'The template''s milestones',
  revisions INT NOT NULL COMMENT 'The template''s revision rounds',
  due_days DOUBLE NOT NULL COMMENT 'The template''s due day',
  review_days INT NOT NULL COMMENT 'The template''s review days',
  worker_floor DOUBLE NOT NULL COMMENT 'The worker''s minimum €/h for this template (elicited RV and steps)',
  hirer_ceiling DOUBLE NOT NULL COMMENT 'The hirer''s maximum €/h for this template',
  meets_rv TINYINT(1) NOT NULL COMMENT 'R1: floor ≤ ceiling (the only bit that left)',
  hirer_rank INT COMMENT 'Private ranks among the R1 templates (NULL if dropped)',
  worker_rank INT COMMENT 'Private ranks among the R1 templates (NULL if dropped)',
  pareto_layer INT COMMENT 'Pareto layer among the R1 templates, 1 = the front; NULL if dropped by R1',
  chosen_label VARCHAR(255) COMMENT 'The option label, if chosen',
  PRIMARY KEY (pipeline_run_id, match_id, template_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='PRIVATE, evaluation only: every Phase 4 template with the worker floor, hirer ceiling, R1 bit, both ranks, Pareto layer and label.';

CREATE TABLE IF NOT EXISTS gigos_private.price_assessments (
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The pricing run',
  match_id VARCHAR(40) NOT NULL COMMENT 'The pair',
  option_id VARCHAR(40) NOT NULL COMMENT 'The option',
  worker_floor DOUBLE NOT NULL COMMENT 'The worker''s minimum €/h for these terms (elicited RV moved by its price-for-terms steps)',
  hirer_ceiling DOUBLE NOT NULL COMMENT 'The hirer''s maximum €/h for these terms (the job''s elicited RV moved by its steps)',
  rate DOUBLE COMMENT 'The quoted rate',
  surplus_share DOUBLE COMMENT 'Where the rate sits: 0 = worker minimum, 1 = hirer maximum (= β under fisher-nash)',
  hirer_utility DOUBLE COMMENT 'The hirer''s gain from the option, scaled 0..1 (selection)',
  worker_utility DOUBLE COMMENT 'The worker''s gain from the option, scaled 0..1 (selection)',
  ks_selected TINYINT(1) NOT NULL COMMENT 'The option the Kalai-Smorodinsky rule selected',
  explanation LONGTEXT COMMENT 'PRIVATE: the numbers behind the rate {text, worker_min, hirer_max, beta, rate}: each side''s limit for these terms from its RV and price-for-terms steps, then the rate (ADR-0043 amendment 2026-11-13)',
  PRIMARY KEY (pipeline_run_id, match_id, option_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='PRIVATE, evaluation only: for every priced option the worker minimum and hirer maximum for its terms (from the elicited RVs and price-for-terms steps), where the rate sits between them, and both sides'' utilities used to select the most balanced option.';

CREATE TABLE IF NOT EXISTS gigos_private.pricing_inputs (
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The pricing run',
  match_id VARCHAR(40) NOT NULL COMMENT 'The pair',
  inputs_sha VARCHAR(255) NOT NULL COMMENT 'SHA-256 of the pair''s pricing inputs (worker minimum and steps, job maximum and steps, posted rate, hours, due day, included rounds)',
  at VARCHAR(255) NOT NULL COMMENT 'UTC time',
  PRIMARY KEY (pipeline_run_id, match_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='PRIVATE (ADR-0045): a digest of the inputs each pair was priced with (both limits, their price-for-terms steps, the job terms); a no_price_found pair may be priced again only when it changed.';

CREATE TABLE IF NOT EXISTS gigos_private.pair_opposition (
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The pricing run',
  match_id VARCHAR(40) NOT NULL COMMENT 'The pair',
  opposition_legacy DOUBLE NOT NULL COMMENT 'Opposition with the posted terms and price as the only issue: always √0.5 ≈ 0.707 (the KS point is (0.5, 0.5))',
  n_templates INT NOT NULL COMMENT 'Phase 4 templates that meet both RVs (R1): the GigOS domain, each at 21 price levels',
  opposition_gigos DOUBLE COMMENT 'Opposition over that domain: distance of its Kalai-Smorodinsky point to (1, 1); NULL without a template',
  opposition_gigos_min DOUBLE COMMENT 'Smallest distance of any outcome of the domain to (1, 1)',
  selected_distance DOUBLE COMMENT 'Distance to (1, 1) of the selected contract (KS option at its rate) placed in the same domain; NULL for a pair without a price',
  selected_dominated TINYINT(1) COMMENT 'Some outcome of the domain is better for both sides (an upper bound: that outcome may not clear both RVs at its price level)',
  PRIMARY KEY (pipeline_run_id, match_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='PRIVATE, evaluation only (ADR-0048): the opposition of each priced pair''s negotiation scenario (Baarslag 2016): with price as the only issue (legacy), over the Phase 4 templates that meet both RVs (GigOS), and the selected contract''s distance to complete satisfaction (1, 1). Computed from enclave-held importances and limits; only run-level means are public (pipeline_runs.summary).';

CREATE TABLE IF NOT EXISTS gigos_private.delivery_schedule (
  sla_id VARCHAR(255) NOT NULL COMMENT 'The escrow (docHash)',
  step INT NOT NULL COMMENT 'Order in its plan (0, 1, …)',
  time BIGINT NOT NULL COMMENT 'Planned time (unix seconds)',
  at VARCHAR(255) NOT NULL COMMENT 'Planned time (UTC)',
  role VARCHAR(255) NOT NULL COMMENT 'worker, hirer, oracle, arbiter or keeper',
  method VARCHAR(255) NOT NULL COMMENT 'submit, request_revision, accept, dispute, attest, resolve or claim_timeout',
  args LONGTEXT NOT NULL COMMENT 'The call''s arguments (milestone index, proof, worker share)',
  risk DOUBLE NOT NULL COMMENT 'The worker''s MOCKED hidden delivery risk (late, abandoned and disputed are that many times as likely)',
  seed VARCHAR(255) NOT NULL COMMENT 'Seed of the plan (with the docHash)',
  status VARCHAR(255) NOT NULL COMMENT 'pending, done, refused (by the escrow) or skipped (the escrow was already final)',
  tx VARCHAR(255) COMMENT 'The transaction, if it ran',
  executed_at VARCHAR(255) COMMENT 'Ledger time it ran (UTC)',
  reason MEDIUMTEXT COMMENT 'Why it was refused or skipped',
  PRIMARY KEY (sla_id, step)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='PRIVATE, evaluation only (ADR-0055): the SIMULATED delivery plan of each locked escrow (contracting_engine.DeliveryModel, ADR-0018 assumptions, scaled by a MOCKED per-worker risk): each step''s time, role, call and arguments, and whether it ran, was refused by the escrow, or was skipped because the escrow was already final.';

CREATE TABLE IF NOT EXISTS gigos_private.limit_advice (
  pricing_run_id VARCHAR(40) NOT NULL COMMENT 'The round (a pricing run)',
  party_id VARCHAR(40) NOT NULL COMMENT 'The worker, or the hirer of the job',
  job_id VARCHAR(255) NOT NULL COMMENT 'The hirer''s job; empty for a worker',
  side VARCHAR(255) NOT NULL COMMENT 'worker or hirer',
  kind VARCHAR(255) NOT NULL COMMENT 'minimum_above_cleared or maximum_below_cleared',
  message MEDIUMTEXT NOT NULL COMMENT 'The fixed sentence shown to the party',
  n_comparable INT NOT NULL COMMENT 'How many cleared rates of comparable counterparts it was checked against',
  at VARCHAR(255) NOT NULL COMMENT 'UTC time written',
  PRIMARY KEY (pricing_run_id, party_id, job_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='PRIVATE (ADR-0058; MAPE-K Plan, Algorithm 12 lines 10-11): once a pricing run''s round is closed, each party of its market left without a contract whose own limit lay beyond every rate that cleared for comparable counterparts gets a fixed sentence; no number, no counterpart''s limit; the limit is never changed.';

CREATE TABLE IF NOT EXISTS gigos_private.rv_updates (
  party_id VARCHAR(40) NOT NULL COMMENT 'The worker, or the hirer of the job',
  job_id VARCHAR(255) NOT NULL COMMENT 'The hirer''s job; empty for a worker',
  seq INT NOT NULL COMMENT 'Version number for this party and job (1, 2, …)',
  run_id VARCHAR(40) NOT NULL COMMENT 'The elicitation run whose RV it refines',
  old_value DOUBLE COMMENT 'RV in force before (EUR/h)',
  new_value DOUBLE NOT NULL COMMENT 'Refined RV (EUR/h): a worker minimum or a hirer maximum',
  at VARCHAR(255) NOT NULL COMMENT 'UTC time it takes effect',
  source VARCHAR(255) NOT NULL COMMENT 'party, api or cli',
  reason MEDIUMTEXT COMMENT 'Free text, if given',
  PRIMARY KEY (party_id, job_id, seq)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='PRIVATE (ADR-0047): each refinement of a reservation value by its party after pricing feedback, checked like the setup question; append-only; every step reads the RV in force at its own time.';

CREATE TABLE IF NOT EXISTS gigos_private.interest_signals (
  seq INT NOT NULL COMMENT 'Order of the mark (1, 2, …; append-only)',
  party_id VARCHAR(40) NOT NULL COMMENT 'Who marked: the hirer (of the job) or the worker',
  side VARCHAR(255) NOT NULL COMMENT 'hirer or worker',
  job_id VARCHAR(40) NOT NULL COMMENT 'The job of the pair',
  worker_id VARCHAR(40) NOT NULL COMMENT 'The worker of the pair',
  mark VARCHAR(255) NOT NULL COMMENT 'interested, or withdrawn (cancels an earlier mark); the API calls it signal',
  at VARCHAR(255) NOT NULL COMMENT 'When the mark was made (UTC)',
  epoch_seen VARCHAR(40) COMMENT 'The latest epoch when the mark was made (the mark applies from the next round)',
  PRIMARY KEY (seq)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='PRIVATE (US-43/44): a hirer''s or a worker''s hidden mark on a candidate pair (interested, or withdrawn); append-only, the latest row per party, job and worker is in force; only the matching engine reads it, and only at the next round.';

CREATE TABLE IF NOT EXISTS gigos_private.match_evaluation_truth (
  pipeline_run_id VARCHAR(40) NOT NULL COMMENT 'The matching run evaluated',
  n_seats_with_truth INT NOT NULL COMMENT 'Seats with a hidden truth (synthetic seats)',
  n_true_matches INT NOT NULL COMMENT 'Matches when every seat submits its true list (same candidates and hard filters, ranked by true θ against the true BATNA)',
  true_pairs LONGTEXT NOT NULL COMMENT 'The pairs of the stable matching under the true preferences',
  blocking_true LONGTEXT NOT NULL COMMENT 'Pairs of the actual matching that block under the true preferences',
  n_blocking_true INT NOT NULL COMMENT 'Number of blocking pairs under the true preferences',
  partner_agreement DOUBLE NOT NULL COMMENT 'Share of agents with the same partners in both matchings',
  welfare_actual DOUBLE NOT NULL COMMENT 'Sum of both sides'' true utilities in each matching',
  welfare_true DOUBLE NOT NULL COMMENT 'Sum of both sides'' true utilities in each matching',
  PRIMARY KEY (pipeline_run_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='PRIVATE, evaluation only: a matching run judged against the hidden true preferences (Q5).';

CREATE TABLE IF NOT EXISTS gigos_private.elicitation_dialogue (
  run_id VARCHAR(40) NOT NULL COMMENT 'The elicitation run',
  seat_id VARCHAR(40) NOT NULL COMMENT 'The hirer or worker asked',
  block VARCHAR(255) NOT NULL COMMENT 'interview, contract, or setup (RV and price-for-terms, ADR-0039)',
  turn INT NOT NULL COMMENT 'Question number within the block',
  aspect VARCHAR(255) NOT NULL COMMENT 'Aspect asked about; setup: reservation_value or a price-for-terms key, with :<job_id> for a hirer''s job',
  question MEDIUMTEXT NOT NULL COMMENT 'The question as asked',
  answer_text MEDIUMTEXT COMMENT 'The answer as given',
  rating INT COMMENT 'Parsed rating 1-5 (NULL for numeric setup answers)',
  answer_source VARCHAR(255) NOT NULL COMMENT 'scripted, scripted-reask, parsed:llm:<model> (ADR-0065: LLM persona, LLM answer parser), or the replayed source',
  ratings LONGTEXT COMMENT 'ADR-0065: all ratings the parser read from a free-text answer, [[aspect, 1-5], ...] (NULL for scripted and numeric answers)',
  parse_attempts INT COMMENT 'ADR-0065: attempts of the parser''s repair loop (NULL for scripted and numeric answers)',
  parse_failed TINYINT(1) COMMENT 'ADR-0065: the parser found no valid reading after its attempts (the answer is skipped)',
  PRIMARY KEY (run_id, seat_id, block, turn)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='PRIVATE: every question and answer of each seat''s interview, contract-preference and setup (RV) blocks.';

CREATE TABLE IF NOT EXISTS gigos_private.llm_calls (
  run_id VARCHAR(40) NOT NULL COMMENT 'The elicitation run',
  seat_id VARCHAR(40) NOT NULL COMMENT 'The hirer or worker interviewed',
  seq INT NOT NULL COMMENT 'Order of the call within the seat',
  component VARCHAR(255) NOT NULL COMMENT 'persona (the LLM playing the seat) or parser (the LLM answer parser)',
  model VARCHAR(255) NOT NULL COMMENT 'Model name as served (Ollama or vLLM)',
  prompt_sha256 VARCHAR(255) NOT NULL COMMENT 'SHA-256 of the messages sent',
  reply_sha256 VARCHAR(255) NOT NULL COMMENT 'SHA-256 of the reply text',
  prompt_tokens INT COMMENT 'Tokens in, as the server reports them (NULL if it does not)',
  completion_tokens INT COMMENT 'Tokens out, as the server reports them',
  latency_ms INT NOT NULL COMMENT 'Time of the call (ms)',
  at VARCHAR(255) NOT NULL COMMENT 'UTC time',
  PRIMARY KEY (run_id, seat_id, seq)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='PRIVATE (ADR-0065): every call to the language model during a seat''s interview (the LLM persona and the answer parser): model, SHA-256 of the prompt and of the reply (no text; the answer itself is in elicitation_dialogue), tokens and latency.';

