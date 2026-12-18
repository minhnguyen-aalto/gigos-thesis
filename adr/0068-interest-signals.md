# ADR-0068: Interest signals

- **Status:** Accepted (built). Amends ADR-0059 (the returning round) and ADR-0066 (the lists).
- **Date:** 2026-11-14
- **Decided by:** M (US-43/44, plan `interest-signals-plan`): signals are hidden, act at the next round only, never break the rate rule or a capacity, both sides; boost rules (a) top and (b) up_k, not (c).
- **Code:** `elicitation_mock/signals.py` (marks in force, hard limits, `boost`, `apply`); `elicitation_mock/returning.py` (`load`, `returning_config`, `run_round` take `signal_boost`, `signal_k`); `elicitation_mock/workers.py`, `hirers.py` (`job_vector_rows`) apply them before signing; CLI `--signal-boost top|up_k --signal-k K` with `--returning`; `gigos_api` `POST /elicitation/runs {returning, signal_boost, signal_k}`; `admin_console/signals.py` (`GET /signals/{party}`, `POST /signals`); table `gigos_private.interest_signals`; tests `test_signals.py`, `test_signals_apply.py`.

## Context

A hirer or a worker may see a counterpart it would like to be matched with but its Consultant AI ranked low, or not at all. The interest should count without being shown to the other side (no public signal, no strategy around it) and without letting a party leave the market's rules.

## Decision

1. **A mark** is a row of `gigos_private.interest_signals` (append-only): party, side (`hirer` for a job's hirer, `worker`), job, worker, `interested` or `withdrawn`, time, the epoch it was made in. The latest row per (party, job, worker) is in force. It is recorded by the admin console only when the party owns its side of the pair and the pair is a candidate: on the job's signed list, on the worker's, or with skill overlap > 0 (the Phase 1 rule).
2. **Hidden.** No public route, vector or summary shows a mark. `elicitation_runs.returning_round` records only the rule and k.
3. **When.** Marks act once, in the returning round that follows the epoch they were made in (`epoch_seen` = the latest epoch when the round starts); `interested` acts, `withdrawn` cancels.
4. **Hard limits.** A mark is ignored unless the pair is inside the Phase 1 rate rule (the job's posted rate inside `rate_filter_eur`, `market_eligibility = "ok"`, and the worker `within_rate_band`: asking rate ≤ `rate_band` (1.5) × the median posted rate) and inside capacity (the job not matched, negotiating, contracted or done; the worker's active pairs below its max gigs). The same public rules give the API's `can_signal` / `reason`.
5. **Where.** Inside the enclave's list building, after the Consultant AI's ranking and before the vector is signed (ADR-0028): a worker's marks act on its list of jobs, a hirer's on the job's list of workers (ADR-0066). An entry not on the list **joins it at the end first** (in mark order), then gets the boost.
6. **The boost rule** is a setting of the returning round, `signal_boost` (default `top`) and `signal_k` (default 2):
   - **top:** the marks of a list are applied in mark order (oldest first); each moves the marked entry to the first place, so the newest mark ends first and the marks stand, newest to oldest, ahead of the rest.
   - **up_k:** each marked entry moves up k places from its place in the base order (after the joins), independently: every entry gets the key `base index − k` if marked, `base index` otherwise; the list is the stable sort by (key, marked before unmarked, base index), so a marked entry lands just ahead of the entry whose place it reaches, and two marks keep their base order when their keys tie.
7. **The pick limit.** A worker's list keeps at most `select_worker` (25) jobs: when a joined mark would make it longer, the unmarked entries at the end make room (the marked job replaces the last pick); a marked entry is never cut, even if the rule would leave it beyond the limit. Job lists have no length limit.
8. **Replayable.** The rule, k, the marks in force and the capacity state they were checked against enter the returning round's digest, and so its run id (ADR-0034): the same database state and settings give the same run and the same signed vectors; a different rule is a different run.

## Consequences

- The lists stay the parties' own (signed by their seats); matching, stability and the audit are unchanged.
- With the Phase 1 rate rule, a worker outside the rate band cannot mark (on the real data: 52 of 132 workers are within the band).
- The marks' effect can be measured: the same round without them (the digest differs) is a copy away.
