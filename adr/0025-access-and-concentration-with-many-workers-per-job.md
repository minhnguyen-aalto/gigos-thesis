# ADR-0025: Access to work is measured with many workers per job; credentials may weigh in the hirer's skill match

- **Status:** Accepted. Credentials are a switch (`make-market --unverified-credit`, default 1:
  off); the default system is unchanged.
- **Date:** 2026-11-05
- **Decided by:** M
- **Code:** `gigos_market_runner.py` (`configure_credentials`, `market_hirer_features`,
  `verified_skills`, `make-market --unverified-credit`), `benchmarks.py` (`reverse_auction(...,
  history, alpha, quality)`), `contracting_engine.py` (`MAX_OVERAGE_ROUNDS`), `scripts/simulate_access.py`,
  `test_simulate_access.py`

## Context

Studies of online labour platforms report that only a small share of registered workers ever
find work: about 11 % have obtained work at least once and about 4 % worked in the past 30 days
(Kässi, Lehdonvirta and Stephany 2021); one platform had 7,140 sign-ups for 281 jobs and 33
completed jobs in a year. That rate is set mostly by how many jobs there are per worker, which no
mechanism changes. What a mechanism does change is who gets the jobs that exist, at what pay, and
whether work piles up on workers who already have a record: hiring and evaluating inexperienced
workers improves their later employment (Pallais 2014), so a market that never gives newcomers a
first job leaves some of them inefficiently unemployed. The synthetic markets used so far had as
many workers as jobs, and the evaluation never looked at concentration.

## Decision

1. **Oversupplied markets.** One pool of workers meets new jobs every round, with 1, 3 or 10
   workers per job. Each round runs through the whole GIG-OS pipeline (interviews, matching,
   options, pricing, signing, simulated delivery) and, on the same jobs and lists, through the
   price-only reverse auction of ADR-0017.
2. **A track record on both sides.**
   - The price-only platform favours experience, as a rating-ranked platform does: a bid scores
     floor / (1 + α × past contracts), the lowest score wins and the winner is paid the price that
     would have tied the runner-up (a second-score auction, so truthful bidding stays dominant).
     α = 0 is the plain auction; α = 0.3 and 1 are assumptions, reported side by side.
   - A skill-aware price platform ("fit-first"): only the available bidders whose skills cover
     the job best compete on price, with or without the track-record bonus. Without it the
     comparison would credit GIG-OS for looking at skills at all.
   - GIG-OS can use its credentials (option b): a hirer counts a stated skill as `credit` of a skill
     verified by a delivered contract. Verified skills are public (each is backed by a soulbound
     credential) and come from the knowledge graph (ADR-0020); late, disputed or abandoned
     contracts verify nothing. The skill-match feature becomes overlap × (credit + (1 − credit) ×
     share of the job's required skills that are verified). Credit 1 is GIG-OS as before.
3. **Measures.** Per round: jobs filled; the hired worker's skill fit (share of the job's
   required skills it lists); how often the job went to the best-fitting worker willing to take
   it; the share of the full-information optimum; the worker's share of the zone of agreement.
   Over the rounds: the share of contracts held by the top 10 % of workers, the share never
   hired, distinct workers per contract, and the share of contracts (from round 2) that went to a
   worker with no contract yet.
4. **Assumptions.** Every auction contract counts as completed; GIG-OS's history comes from the
   simulated delivery. Workers keep their limits and skills. No underbidding out of desperation,
   no fake reviews. Synthetic markets.

## Results

### One round (30 markets per shape)

| Workers per job | Mechanism | Filled | Skill fit | Best fit hired | Share of optimum | Worker's share |
| --- | --- | --- | --- | --- | --- | --- |
| 1 (5 × 5) | GIG-OS | 33 % | 66 % | 84 % | 84 % | 52 % |
| 1 (5 × 5) | Auction | 31 % | 62 % | 81 % | 77 % | 74 %* |
| 1 (5 × 5) | Auction, fit-first | 32 % | 69 % | 94 % | 74 % | 90 %* |
| 3 (5 × 15) | GIG-OS | 44 % | 68 % | 82 % | 83 % | 53 % |
| 3 (5 × 15) | Auction | 45 % | 58 % | 61 % | 78 % | 55 % |
| 3 (5 × 15) | Auction, fit-first | 43 % | 68 % | 85 % | 72 % | 73 % |
| 10 (5 × 50) | GIG-OS | 67 % | 75 % | 80 % | 69 % | 59 % |
| 10 (5 × 50) | Auction | 65 % | 56 % | 40 % | 77 % | 35 % |
| 10 (5 × 50) | Auction, fit-first | 66 % | 78 % | 85 % | 64 % | 60 % |
| 10 (10 × 100) | GIG-OS | 69 % | 83 % | 81 % | 71 % | 60 % |
| 10 (10 × 100) | Auction | 70 % | 62 % | 44 % | 77 % | 27 % |
| 10 (10 × 100) | Auction, fit-first | 69 % | 86 % | 90 % | 68 % | 50 % |

\* Most thin-market auctions have one bidder, paid the hirer's full reserve (ADR-0017); filtering
by fit leaves fewer bidders, so it happens more often there.

### Ten rounds (10 markets per shape, 10 jobs per round)

| Workers per job | Mechanism | Skill fit | Best fit hired | Top 10 % hold | Never hired | To newcomers | Worker's share |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 3 (10 × 30) | GIG-OS | 76 % | 78 % | 50 % | 48 % | 23 % | 56 % |
| 3 (10 × 30) | GIG-OS, credit 0.8 | 74 % | 75 % | 51 % | 50 % | 21 % | 57 % |
| 3 (10 × 30) | GIG-OS, credit 0.6 | 73 % | 72 % | 52 % | 53 % | 19 % | 57 % |
| 3 (10 × 30) | Auction, α = 0 | 61 % | 51 % | 54 % | 57 % | 17 % | 41 % |
| 3 (10 × 30) | Auction, α = 0.3 | 60 % | 50 % | 62 % | 64 % | 13 % | 65 % |
| 3 (10 × 30) | Auction, α = 1 | 61 % | 50 % | 65 % | 65 % | 13 % | 74 % |
| 3 (10 × 30) | Auction, fit-first, α = 0 | 79 % | 87 % | 44 % | 45 % | 25 % | 68 % |
| 3 (10 × 30) | Auction, fit-first, α = 0.3 | 79 % | 87 % | 49 % | 47 % | 23 % | 82 % |
| 10 (10 × 100) | GIG-OS | 84 % | 84 % | 73 % | 75 % | 28 % | 60 % |
| 10 (10 × 100) | GIG-OS, credit 0.8 | 82 % | 79 % | 79 % | 78 % | 22 % | 61 % |
| 10 (10 × 100) | GIG-OS, credit 0.6 | 79 % | 73 % | 83 % | 80 % | 19 % | 62 % |
| 10 (10 × 100) | Auction, α = 0 | 61 % | 38 % | 84 % | 81 % | 20 % | 23 % |
| 10 (10 × 100) | Auction, α = 0.3 | 61 % | 36 % | 91 % | 85 % | 14 % | 52 % |
| 10 (10 × 100) | Auction, α = 1 | 61 % | 37 % | 92 % | 85 % | 14 % | 63 % |
| 10 (10 × 100) | Auction, fit-first, α = 0 | 87 % | 92 % | 67 % | 72 % | 32 % | 48 % |
| 10 (10 × 100) | Auction, fit-first, α = 0.3 | 87 % | 92 % | 74 % | 75 % | 27 % | 65 % |

With as many workers as jobs (10 × 10) the mechanisms differ little on concentration (top 10 %
hold 35-36 % under GIG-OS, 37-42 % under the auction); the full table is in
`results/access_simulation.json`.

- **No mechanism creates jobs.** Every mechanism fills about the same share of jobs; the share of
  workers who find work is set by jobs per worker.
- **Against a price-only auction that ignores skills, GIG-OS looks far better**: with 10 workers
  per job it hires the best-fitting willing worker 84 % of the time against 38 %, pays 60 % of the
  zone of agreement against 23 %, and the top 10 % of workers hold 73 % of contracts against 84 %.
- **Against a skill-aware auction most of that advantage disappears.** The fit-first auction hires
  better-fitting workers than GIG-OS (best fit 92 % against 84 %), spreads work at least as well
  (top 10 % hold 67 % against 73 %; 32 % of contracts to newcomers against 28 %) and, with 3
  workers per job, pays more (68 % against 56 %, because filtering leaves few bidders and a single
  bidder is paid the reserve). GIG-OS's fit advantage over the plain auction came from that
  auction ignoring skills; GIG-OS itself ranks on speed and cost as well as skill, and stability
  limits whom it can pair.
- **What stays with GIG-OS:** more of the money surplus than the fit-first auction (72-75 % of the
  optimum against 65-66 %; the options and the per-option prices let more deals clear on terms
  that suit both sides), and a pay share that holds near 60 % as competition grows, where the
  fit-first auction's falls from 68 % to 48 % between 3 and 10 workers per job.
- **Credentials work like a reputation system.** Counting stated skills at 0.8 or 0.6 of verified
  ones raises concentration (73 % to 79 % and 83 %), lowers newcomers' share (28 % to 22 % and
  19 %) and lowers fit (best fit 84 % to 79 % and 73 %), because a verified worker now beats a
  better-fitting newcomer.
- **The money benchmark favours the cheapest worker.** With 10 workers per job the plain auction
  reaches 77 % of the full-information optimum against about 70 % for GIG-OS. The optimum is joint
  money surplus (ceiling − floor), and a hirer's ceiling does not depend on whom it hires, so the
  cheapest acceptable worker always maximises it and skill fit has no money value in the model.
  ADR-0017's welfare advantage of GIG-OS over the plain auction holds in balanced markets only.

### Why GIG-OS fits and spreads less than the fit-first auction

GIG-OS hirers rank workers on skill match, speed (the worker's lead time) and cost (the worker's
asking rate). Speed and cost are fixed per worker and the same for every job, so hirers agree on
the same fast, cheap workers. Over ten rounds at 10 × 100 the contracts a worker won correlate
with its lead time at −0.32 under GIG-OS and −0.21 under the fit-first auction (with the asking
rate at −0.38 and −0.42). The test: every hirer weights skill match 0.95 and speed and cost
0.05 each (`--hirer-skill-only`), same markets otherwise.

| Workers per job | Mechanism | Skill fit | Best fit hired | Top 10 % hold | To newcomers | Worker's share | Share of optimum |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 3 (10 × 30) | GIG-OS | 83 % | 91 % | 44 % | 25 % | 54 % | 76 % |
| 3 (10 × 30) | Auction, fit-first | 81 % | 88 % | 43 % | 26 % | 68 % | 64 % |
| 10 (10 × 100) | GIG-OS | 89 % | 92 % | 72 % | 31 % | 61 % | 76 % |
| 10 (10 × 100) | Auction, fit-first | 89 % | 93 % | 68 % | 32 % | 52 % | 69 % |

With skill-only hirers GIG-OS matches the fit-first auction on fit and newcomers, comes within a
few points on concentration, and keeps more of the surplus. The fit gap therefore came from what
the hirers want, not from the mechanism: GIG-OS hires the workers its hirers prefer, and when
they prefer speed and price they converge on the same workers; the fit-first auction puts skill
first whatever the hirer wants. Most of the remaining concentration is set by jobs per worker
and by price, which both mechanisms reward.

## Consequences

- Access is not GIG-OS's distinctive result. Against a price platform that ignores skills it
  wins on fit, pay and spread; against one that filters by fit it is about level on spread, behind
  on fit, ahead on money surplus and on keeping pay up as competition grows. The thesis should
  report it as such, and should not claim that GIG-OS raises the share of workers who find work.
- The access comparison should be reported with the preferences behind it: GIG-OS gives hirers
  the workers they rank highest. A platform that wants to spread work, or to give newcomers a
  first contract, has to do so deliberately (an exploration bonus, routing first jobs to
  newcomers), whatever the mechanism.
- Using credentials in matching is a trade-off, not a free gain: it rewards proven skill at the
  cost of newcomers and fit. The default stays credit 1 (credentials as evidence in the knowledge
  graph, not in the ranking). A mild credit, or one that applies only once a worker has had a first
  contract, is a design question for M; the newcomer measure shows its cost.
- The welfare benchmark values only money. A benchmark that gives skill fit a money value (for
  example, a ceiling that rises with coverage) would be needed to compare allocations on quality.
- Found while running: the delivery simulation could ask a hirer for more extra revision rounds
  than its wallet was funded for (each submission is sent back with p = 0.35, without limit), and
  the escrow then refused. A hirer now asks for at most the included rounds plus
  `MAX_OVERAGE_ROUNDS` (10), the rounds it is funded for. Earlier results are unchanged: the cap
  binds only where the run used to stop with an error.
- Re-create: `python3 scripts/simulate_access.py --markets 30 --rounds 1 --shape 5x5 5x15 5x50
  10x100 --credit 1 --alpha 0` (about 2 minutes) and `--markets 10 --rounds 10 --shape 10x10
  10x30 10x100 --credit 1 0.8 0.6 --alpha 0 0.3 1 --fit-first-alpha 0 0.3` (about 15
  minutes). The fit-first auction runs by default at α = 0 (`--fit-first-alpha`).
