# GIG-OS pipeline analytics (20261207)

Source: mysql://…@127.0.0.1:3306, latest epoch upwork-2024:1.

Labels: real = recorded runs; mocked = elicited limits, importances or the hidden truth; SIMULATED = delivery outcomes; assumed = prices set on the command line.

## Research question: stable, equilibrium-based contracts end to end

### A1 Funnel from match to payment

*How many matched pairs reach options, a price, a signed contract and a delivered one, and why do the others stop?*

**Answer.** Of 81 matched pairs, 94 % were priced, 94 % signed a contract and 90 % were delivered; the rest stopped at no options found (5), abandoned (3).

Data: real. Sources: gigos.engagements, gigos.engagement_events, gigos.escrow_accounts.

| Figure | Value |
|---|---|
| matched | 81 |
| reached_options_ready | 76 |
| reached_priced | 76 |
| reached_contracted | 76 |
| reached_done | 73 |
| share_reached_options_ready | 0.9383 |
| share_reached_priced | 0.9383 |
| share_reached_contracted | 0.9383 |
| share_reached_done | 0.9012 |
| exits | no_options_found 5, abandoned 3 |
| still_active | 0 |
| escrow_states | RESOLVED 73, SLASHED 3 |

![A1](charts/C1_funnel.png)

### A2 Stability and equilibrium

*Are the matchings stable, does the Fisher market reach equilibrium, and how often would its price alone clear a contract?*

**Answer.** The 1 matchings had 0 blocking pairs on the elicited lists; under the hidden truth 0 of 1 were stable (partner agreement 95 %). The Fisher conditions held in 1 of 1 markets; the Fisher price alone would clear 46 % of the priced pairs, the Fisher-Nash rate 100 %: the equilibrium sets the split, not the price.

Data: real (elicited lists); mocked (hidden truth). Sources: gigos.matching_evaluations, gigos_private.match_evaluation_truth, gigos.market_snapshots, gigos.price_quotes.

| Figure | Value |
|---|---|
| matching_runs | 1 |
| blocking_elicited_total | 0 |
| runs_stable_under_truth | 0 |
| runs_with_truth | 1 |
| mean_partner_agreement | 0.9495 |
| fisher_snapshots | 1 |
| fisher_conditions_hold | 1 |
| priced_pairs | 76 |
| share_clear_fisher_nash | 1 |
| share_clear_fisher_alone | 0.4605 |

![A2](charts/C2_clearing.png)

### A3 Negotiation quality

*How opposed are the two sides when price is the only issue, compared with the deals GIG-OS could make, and how close is the signed contract to what both want?*

**Answer.** Over 76 priced pairs, opposition falls from 0.71 with price as the only issue to 0.40 over all deals GIG-OS could make (every template meeting both reservation values, at every price); the signed contract lies 0.46 from (1, 1), and 51 % of signed contracts are dominated by another deal (an upper bound).

Data: mocked (enclave importances and limits); run-level aggregates only. Sources: gigos_private.pair_opposition.

| Figure | Value |
|---|---|
| pairs | 76 |
| opposition_price_only | n 76, mean 0.7071, p25 0.7071, median 0.7071, p75 0.7071 |
| opposition_gigos | n 76, mean 0.3975, p25 0.3427, median 0.4009, p75 0.4415 |
| selected_distance | n 76, mean 0.4602, p25 0.4047, median 0.4575, p75 0.5152 |
| selected_dominated_share | 0.5132 |

![A3](charts/C3_opposition.png)

## Sub-question 1: strategic optimality vs computational feasibility

### A4 Computation time per step

*How long does each step take, against the size of its input?*

**Answer.** matching: up to 4 s for 732 seats (jobs + workers); options: up to 2 s for 81 pairs; pricing: up to 2 s for 76 pairs; contracting: up to 7 s for 76 offers, decisions and locks; delivery: up to 0 s for 676 ledger calls (wall clock, 1 s resolution).

Data: real (wall clock, 1 s resolution). Sources: gigos.pipeline_runs, gigos.matching_evaluations.

| Figure | Value |
|---|---|
| matching | runs 1, max_seconds 4, mean_seconds 4, max_size 732, unit seats (jobs + workers) |
| options | runs 1, max_seconds 2, mean_seconds 2, max_size 81, unit pairs |
| pricing | runs 1, max_seconds 2, mean_seconds 2, max_size 76, unit pairs |
| contracting | runs 1, max_seconds 7, mean_seconds 7, max_size 76, unit offers, decisions and locks |
| delivery | runs 1, max_seconds 0, mean_seconds 0, max_size 676, unit ledger calls |

![A4](charts/C4_compute_time.png)

### A5 On-chain cost per contract

*What does the ledger work of one contract cost on chain?*

**Answer.** A contract's ledger calls use 1,492,526 gas (20 % of it estimated, not measured): €4.48 at 1 gwei and €3,000/ETH, €0.022 at 0.005 gwei.

Data: real (calls); measured / estimated gas per call; assumed prices (1 gwei, €3,000/ETH). Sources: gigos.chain_transactions, gigos.contracts, ADR-0021 gas measurements.

| Figure | Value |
|---|---|
| contracts | 76 |
| ledgers | ['simulated'] |
| gas_per_contract | 1492526 |
| of_which_estimated_share | 0.2004 |
| eur_per_contract | 4.478 |
| eur_per_contract_low_gas_price | 0.02239 |
| assumptions | gas_gwei 1, gas_gwei_low 0.005, eth_eur 3000 |

### A6 Where optimality is given up

*How much joint surplus does choosing the balanced (Kalai-Smorodinsky) option give up against the surplus-maximising one?*

**Answer.** Choosing the Kalai-Smorodinsky option gives up 3.7 % of the best clearing option's joint surplus on average; it is the best option for 39 of 75 pairs.

Data: mocked (elicited limits); real (options and selection). Sources: gigos_private.price_assessments, gigos.price_quotes.

| Figure | Value |
|---|---|
| pairs | 75 |
| ks_share_of_best | n 75, mean 0.9628, p25 0.9475, median 1, p75 1 |
| pairs_where_ks_is_best | 39 |
| surplus_given_up_mean | 0.0372 |

![A6](charts/C6_price_of_balance.png)

## Sub-question 2: allocative efficiency and transaction costs vs legacy platforms

### A7 Efficiency against the optimum

*What share of the best possible money surplus does GIG-OS reach on the same market?*

**Answer.** GIG-OS's priced pairs reach 89 % of the full-information optimum's money surplus (€107,731 of €121,711).

Data: mocked (elicited limits); real (allocation and prices). Sources: gigos.pricing_markets (frozen market), gigos_private.hirer_job_private, gigos_private.seat_private, gigos.options, gigos_private.price_assessments, gigos.price_quotes, gigos_private.candidate_scores.

| Figure | Value |
|---|---|
| pricing_runs | 1 |
| optimum_eur | 1.217e+05 |
| gigos_surplus_eur | 1.077e+05 |
| gigos_share_of_optimum | 0.8851 |

### A8 Against a legacy platform on the same data

*How does GIG-OS compare with a price-only auction platform, and one that filters by skills first, on the same jobs, workers and limits?*

**Answer.** On the same market a price-only auction reaches 65 % and a fit-first auction 65 %, against GIG-OS's 89 %; the job gets its best-fitting worker in 93 % of GIG-OS contracts, 92 % and 96 % in the auctions.

Data: mocked (elicited limits); model of a platform (benchmarks.py). Sources: gigos.pricing_markets (frozen market), gigos_private.hirer_job_private, gigos_private.seat_private, gigos.options, gigos_private.price_assessments, gigos.price_quotes, gigos_private.candidate_scores, gigos.engagements.

| Figure             | Value                                                                               |
| ------------------ | ----------------------------------------------------------------------------------- |
| GIG-OS             | contracts 76, surplus_eur 1.077e+05, share_of_optimum 0.8851, best_fit_share 0.9342 |
| auction            | contracts 77, surplus_eur 7.917e+04, share_of_optimum 0.6505, best_fit_share 0.9221 |
| auction, fit-first | contracts 77, surplus_eur 7.88e+04, share_of_optimum 0.6474, best_fit_share 0.961   |

| Concentration | Gini contracts | Gini earnings | Top 10 % earnings | Workers with none |
|---|---|---|---|---|
| GIG-OS | 0.396 | 0.5964 | 0.3657 | 24 of 84 |
| auction | 0.3987 | 0.6024 | 0.3893 | 24 of 84 |
| auction, fit-first | 0.4117 | 0.5993 | 0.383 | 25 of 84 |

![A8](charts/C7_efficiency.png)

![A8](charts/C10_concentration.png)

### A9 Who gets the surplus

*With price, deadline, revisions and milestones negotiated together, how much does each side gain, compared with the posted terms and with an auction?*

**Answer.** With price, deadline, revisions and milestones priced in, a GIG-OS contract leaves the worker €777 and the hirer €640 of surplus (55 % to the worker); in the price-only auction €694 and €334 (68 %), because 48 of 77 auction jobs had one bidder and paid the hirer's maximum. Against the posted terms at the same split, the options add 14 % to the joint surplus (worker +€94, hirer +€76 per contract; 55 % of it to the worker). In utility over all four issues the hirer gains 0.46 and the worker 0.39 from the posted terms at its own limit (0.47 and 0.39 with the hidden true importances). The rate's position in the chosen option's gap, 47 %, only restates the worker's bargaining power.

Data: mocked (elicited limits and price-for-terms steps; importances; hidden truth); real (GIG-OS prices). Sources: gigos.pricing_markets (frozen market), gigos_private.hirer_job_private, gigos_private.seat_private, gigos.options, gigos_private.price_assessments, gigos.price_quotes, gigos_private.candidate_scores, gigos_private.seat_private (truth).

| Figure | Value |
|---|---|
| money | GIG-OS contracts 76, worker_eur_per_contract 777.5, hirer_eur_per_contract 640, worker_share_of_money 0.5485, price_position_in_gap 0.4744, worker_share_contested_mean 0.4744, single_bidder 0, auction contracts 77, worker_eur_per_contract 694.5, hirer_eur_per_contract 333.7, worker_share_of_money 0.6754, price_position_in_gap 0.7328, worker_share_contested_mean 0.2997, single_bidder 48, auction, fit-first contracts 77, worker_eur_per_contract 713, hirer_eur_per_contract 310.3, worker_share_of_money 0.6968, price_position_in_gap 0.7588, worker_share_contested_mean 0.3211, single_bidder 50 |
| value_created_by_options | pairs 76, worker_eur_on_posted_terms 683.9, hirer_eur_on_posted_terms 564.3, worker_gain_eur 93.58, hirer_gain_eur 75.68, value_created_share 0.1356, worker_share_of_created 0.5529, pairs_without_posted_deal 1 |
| utility_gain | elicited hirer_gain 0.4635, worker_gain 0.3851, worker_minus_hirer -0.07837, pairs_worse_than_posted hirer 1, worker 0, true hirer_gain 0.4667, worker_gain 0.3875, worker_minus_hirer -0.07918, pairs_worse_than_posted hirer 2, worker 1 |

Note: money figures are each side's surplus in euros, with deadline, revisions and milestones priced in through its price-for-terms answers; 'price_position_in_gap' equals the worker's bargaining power under the Fisher-Nash rule (and 1 for an auction job with a single bidder); utility gains are from the posted terms at the side's own limit to the chosen contract, on a 0-1 issue scale weighted by its importances.

![A9](charts/C8_worker_share.png)

### A10 Transaction costs

*What does a contract cost in fees on a legacy platform against GIG-OS's gas, and how much money does GIG-OS lock while it runs?*

**Answer.** On 76 contracts (mean €1,622) the legacy platforms' fees range from 9.6 % (PeoplePerHour) to 40.0 % (Toptal) of the price, against 0.28 % in gas for GIG-OS; GIG-OS instead locks the hirer's deposit (105 % of the price) and the worker's stake (2 %) while the contract runs.

Data: real (contract prices); assumed fees (M's table, Nov 2026; $1 = €0.93, £1 = €1.16) and gas prices. Sources: gigos.contracts, gigos.escrow_accounts, gigos.negotiation_bonds, A5.

| Figure | Value |
|---|---|
| contracts | 76 |
| mean_price_eur | 1622 |
| Upwork | fee_eur_mean 250.7, share 0.1546 |
| Fiverr | fee_eur_mean 413.7, share 0.2551 |
| Freelancer.com | fee_eur_mean 211.1, share 0.1302 |
| PeoplePerHour | fee_eur_mean 156.3, share 0.09637 |
| Toptal | fee_eur_mean 648.7, share 0.4 |
| GIG-OS (gas) | fee_eur_mean 4.48, share 0.002761 |
| money_locked | hirer_deposit_over_price 1.05, worker_stake_over_price 0.02 |

| Platform | Mean fee per contract | Share of price (low–high) | Fees |
|---|---|---|---|
| Upwork | €250.69 | 15.46% (3.06%–20.86%) | client 5 % (3 % US ACH) + $0.99-14.99 initiation; freelancer 0-15 % (main 10 %) |
| Fiverr | €413.67 | 25.51% (25.51%–25.51%) | buyer 5.5 % (+$3.50 under $200); seller 20 % |
| Freelancer.com | €211.08 | 13.02% (13.02%–13.02%) | client 3 % per milestone (min $3); freelancer 10 % (min $5) |
| PeoplePerHour | €156.29 | 9.64% (9.64%–9.64%) | freelancer 20 % / 7.5 % / 3.5 % by £ tier; client fee varies (not counted) |
| Toptal | €648.69 | 40.00% (30.00%–50.00%) | 30-50 % markup on the talent's rate (main 40 %) |
| GIG-OS (gas) | €4.48 | 0.28% (0.00%–0.33%) | measured gas per call x recorded calls; high: +20 % gas |

Note: hidden frictions (Connects, FX markups, memberships) are not counted; Jobbers.io is left out: it offers no escrow or enforcement.

![A10](charts/C5_costs.png)

### A11 Time to capital

*How long does a worker wait for the money: from submitting a milestone to being paid, and from signing to the end of the contract?*

**Answer.** A worker is paid a median of 3 days after submitting a milestone (mean 4.0); a contract is final a median of 23.0 days after signing. Payments were released by arbiter 3, hirer 157, oracle 54, timeout 11.

Data: SIMULATED (delivery plans, ADR-0055; MOCKED per-worker risk); real ledger rules. Sources: gigos.ledger_events.

| Figure | Value |
|---|---|
| milestones_paid | 225 |
| submission_to_payment_days | n 225, mean 4.018, p25 1, median 3, p75 4 |
| contracts_resolved | 73 |
| lock_to_resolved_days | n 73, mean 23.5, p25 17, median 23, p75 28 |
| released_by | arbiter 3, hirer 157, oracle 54, timeout 11 |
| contracts_slashed | 3 |

![A11](charts/C9_time_to_capital.png)

### A12 Access and reliability

*Does work spread across workers and reach newcomers, how do contracts end, and what does the reliability record learn?*

**Answer.** Of 76 final contracts, 3 disputed, 34 late, 36 on time, 3 slashed (8 % failed). Among the 60 contracted workers the Gini of earnings is 0.43; newcomers' share by round: 100 %.

Data: SIMULATED (delivery plans, ADR-0055; MOCKED per-worker risk) (delivery outcomes); real (contracts, records, decisions). Sources: gigos.contracts, gigos.conduct_events, gigos.reliability, gigos_private.limit_advice, gigos.mapek_gate_decisions.

| Figure | Value |
|---|---|
| contracts | 76 |
| workers_with_contracts | 60 |
| gini_contracts_among_contracted | 0.1544 |
| gini_earnings_among_contracted | 0.435 |
| top10_share_earnings_among_contracted | 0.3009 |
| to_newcomers_by_round | [1.0] |
| outcomes | disputed 3, late 34, on_time 36, slashed 3 |
| failed_share | 0.07895 |
| reliability_factors | n 60, mean 0.9206, p25 0.7195, median 0.8259, p75 1.165 |
| limit_advice | maximum_below_cleared 1 |

![A12](charts/C11_reliability.png)

### A14 Contract values

*What are the contracts of a round worth: how many priced below, at or above the posted rate, how much does each side gain and what share of the pair's surplus, and how does it look per worker?*

**Answer.** Of 76 signed contracts (median price €1,273.34, median rate €28.18/h), the agreed rate was below the job's posted rate in 58, equal in 0 and above in 18 (median gap -14 %); against the worker's stated rate it was below in 12, equal in 1 and above in 63. The agreed rate lay between the worker's stated and the job's posted rate in 53 contracts (above the posted 11, below the stated 5, stated above posted 7). At their elicited limits the worker gained in 75 contracts and the hirer in 75 (zero: 1 and 1; negative: 0 and 0); the worker's share of a pair's surplus has median 44 % (quartiles 35 %-60 %). 60 workers hold the contracts: 44 with one, 16 with two and 0 with three or more; 42 of the 102 workers in the round got none. A contracted worker's median contract value is €1,406.42.

Data: real (signed contracts, posted and stated rates); mocked (elicited limits, aggregates only). Sources: gigos.contracts, gigos.jobs, gigos.workers, gigos_private.price_assessments.

| Figure | Value |
|---|---|
| contracts | 76 |
| ledgers | ['simulated'] |
| price_eur | n 76, mean 1622, p25 520.5, median 1273, p75 2156 |
| rate_eur_per_hour | n 76, mean 31.07, p25 19.42, median 28.18, p75 38.86 |
| hours | n 76, mean 50.03, p25 29.74, median 45.99, p75 67.42 |
| rate_vs_posted | below 58, equal 0, above 18 |
| rate_minus_posted_eur | n 76, mean -5.424, p25 -7.777, median -3.31, p75 -0.445 |
| rate_minus_posted_pct | n 76, mean -0.1605, p25 -0.2818, median -0.1448, p75 -0.02519 |
| rate_vs_worker_stated | below 12, equal 1, above 63 |
| rate_vs_stated_and_posted | between 53, above posted 11, below stated 5, stated above posted 7 |
| surplus_at_elicited_limit | worker positive 75, zero 1, negative 0, hirer positive 75, zero 1, negative 0 |
| worker_surplus_eur | n 76, mean 777.5, p25 138.6, median 407.7, p75 857.7 |
| hirer_surplus_eur | n 76, mean 640, p25 219.4, median 410.8, p75 827.8 |
| worker_share | n 75, mean 0.4744, p25 0.3455, median 0.4433, p75 0.6045 |
| hirer_share | n 75, mean 0.5256, p25 0.3955, median 0.5567, p75 0.6545 |
| per_worker | workers 60, workers_by_contracts 1 44, 2 16, 3 or more 0, workers_in_round 102, workers_in_round_without_contract 42, contracts n 60, mean 1.267, p25 1, median 1, p75 2, price_eur n 60, mean 2054, p25 868.9, median 1406, p75 2855, surplus_eur n 60, mean 984.8, p25 212.4, median 496.8, p75 1107, mean_rate_vs_stated below 10, above 49, equal 1 |

Note: 'equal' means within €0.01 per hour; surplus and shares at each side's elicited limit for the contracted terms (price-for-terms steps included), as counts and quartiles only; every signed contract counts, whatever its delivery.

![A14](charts/C13_contract_values.png)

## Neuro side: the Consultant AI's interview (ADR-0065)

### A13 Elicitation by the Consultant AI

*How well does the interview recover what each person cares about, with scripted answers and with the LLM persona and parser?*

**Answer.** Interviews recover the hidden importances as follows: scripted (732 seats): weights off by 0.13 (L1) from the hidden truth, top aspect recovered for 85 %.

Data: SIMULATED (synthetic personas with a hidden truth). Sources: gigos_private.seat_private, gigos_private.elicitation_dialogue, gigos_private.llm_calls, gigos.hirer_vectors, gigos.worker_vectors.

| Figure | Value |
|---|---|
| seats | scripted 732 |
| scripted | weight_l1_error_mean 0.1323, top_aspect_recovered 0.8525, struct_abs_error_mean 0.1015, turns_mean 8.1 |
