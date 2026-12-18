# Market rules and neutrality

A neutral market treats every participant by the same published rules: no participant can set or
change them, they are fixed before a round starts, and they favour no individual and not the
operator. This document separates what each participant decides from what the market decides,
lists every market rule with its current value and who sets it, and states where the prototype is
neutral and where it is not yet. The governance a real service needs is proposed in ADR-0031.

## Listings and rules in `market.json`

`market.json` holds two kinds of content:

| Kind | Fields | Decided by | Applies to |
|---|---|---|---|
| Listings | `jobs[]` (required skills, hours, deadline, posted rate, `scope`, `timeline`), `workers[]` (skills, asking rate, lead time, maximum gigs) | each participant, for their own listing | that participant |
| Market rules | `market_reference`, `skill_model`, `scope_stage`, `timeline_stage`, and `credentials` when set | whoever creates the market (today: the developer) | every participant in the round |

A job's `scope` and `timeline` are the hirer's own choices (how many revision rounds are included,
whether an unpaid test is asked for, review days, due date). The market rules decide how the market
treats those choices for everyone. A rule is never a field of a listing, for three reasons:

1. **One rule for every comparison.** A worker ranks all jobs against each other and the matching
   compares every pair. Scores built under different rules cannot be compared, and stability is
   only meaningful when all preference lists are built under the same rules.
2. **Checks that protect one side cannot be switched off by the other.** The scope and timeline
   checks enforce workers' private limits. If a job could turn them off, a hirer could remove the
   protection meant for the people it hires.
3. **Experiments switch a rule for the whole market.** The evaluation compares the same market with
   a stage on and off (ADR-0026), which needs one switch for all listings.

## The rules

| Rule | Current value | Set by today | Effect |
|---|---|---|---|
| `skill_model` | `exact` in the example; default `auto` | `make-market --skills` | How a job's required skills and a worker's skills become an overlap: `exact` counts identical names (ignoring case); `ontology` also counts the broader skills a listed skill implies in `ontology.json`; `auto` uses the ontology when the `matching-engine/` folder is present, else `exact`. |
| `scope_stage` | `on` (default) | `make-market --scope` | `on`: a job whose included revision rounds exceed a worker's private maximum, or that asks for an unpaid test the worker refuses, never reaches that worker's list; the job's scope is part of the hirer's public profile. `off`: scope is ignored (the baseline). |
| `timeline_stage` | `on` (default) | `make-market --timeline` | `on`: a job reaches a worker's list only if its whole schedule fits its due date: lead time + revision rounds × turnaround + (revision rounds + 1) × review days ≤ due days. `off`: timing is ignored (the baseline). |
| `market_reference` | see below | fixed in the code (`MARKET_REFERENCE` in `gigos_market_runner.py`) | Each side's outside option (BATNA). |
| `credentials.unverified_credit` | absent (= 1, no difference) | `make-market --unverified-credit` | Stored only when below 1: a hirer's skill score then counts a stated skill only partly against one verified by a delivered contract (ADR-0025). |

Two other market-wide settings are chosen per command rather than stored in `market.json`:

| Setting | Default | Set by | Effect |
|---|---|---|---|
| Proposing side | hirers | `match --proposer`, `evaluate --proposer` | Which side proposes in deferred acceptance (see Neutrality). |
| Reliability and exploration | applied only after the outer loop runs | `adapt --reliability` (default `on`), `--kappa` | Hirers' scores of a worker are multiplied by the worker's public reliability factor in the next round (ADR-0027). |

The stored rules are written once by `make-market`, and every later command reads them back, so
`elicit`, `collect`, `match` and `price` cannot run with different rules by accident.

### The market reference (BATNA)

The reference is not computed from the listings: both are fixed numbers in the code, copied into
`market.json`. Each is an imaginary listing for the other side, shaped like a real one and used
only as a yardstick, never matched:

| | Hirer's reference: a typical worker | Worker's reference: a typical job |
|---|---|---|
| Skill overlap | 0.5 | 0.4 |
| Timing or load | lead time 10 days | 10 h per week |
| Rate | asking €70/h | posted €45/h |

Each Consultant AI scores the reference with the person's own weights and private limits, exactly
as it scores a real listing. That score is the BATNA, and a real listing scoring below it is left
off the person's preference list:

- hirer: skill match 0.5; speed 1 − 10 / deadline days; cost 1 − 70 / maximum rate (kept in [0, 1]);
- worker: skill match 0.4; workload 10 / capacity hours; pay (45 − minimum rate) / minimum rate
  (kept in [0, 1]).

Edge cases: a job due in under 10 days has no BATNA (the reference worker misses the deadline, so
the BATNA is 0); a hirer whose maximum is €70/h or less, or a worker whose minimum is €45/h or more,
gets a price score of 0 from the reference. The reference has no scope or timeline, so those checks
apply only to real listings. The values were chosen to be modest so that small synthetic markets
still match; they are modelling assumptions, not market estimates.

### Skill overlap is a property of a pair

For job h and worker w, with R_h the job's required skills and S_w the worker's skills (under the
ontology model, with the skills they imply):

    s(h, w) = |R_h ∩ S_w| / |R_h|

Both sides use the same number for the same pair: the hirer reads it as "how much of my job can
this worker do", the worker as "how much of this job can I do". They differ only in the weight each
gives it. The references' 0.5 and 0.4 are this overlap against an imaginary partner, fixed by
assumption. With `--unverified-credit` below 1 or reliability on, the hirer's value is further
discounted or scaled; the worker's stays the plain overlap.

## Neutrality

### What the prototype guarantees

- **Rules are market-wide.** No listing carries a rule, and no participant can change one.
- **Rules are fixed for the round.** They are written into `market.json` before any interview and
  read back by every later command.
- **Signatures bind each list to the rules.** Each seat signs its preference vector together with
  the market's fingerprint, the hash of the whole `market.json` including its rules (ADR-0028). A
  vector signed under one set of rules is refused under another.
- **The reference is the same for everyone** on each side.
- **The round can be audited.** The matching input, the matching and the pricing are committed on
  chain before contracts are signed, and `audit` re-checks them (ADR-0021).

### Where it is not neutral yet

| Issue | Who it favours | Status |
|---|---|---|
| The developer sets the rules and the reference values; there is no process for changing them | the operator | ADR-0031 (proposed) |
| Hirers propose by default. Deferred acceptance gives the proposing side its best stable matching and the receiving side its worst | hirers | `--proposer workers` reverses it; the rulebook should choose and publish the side (ADR-0031) |
| Reliability is tracked for workers only; a hirer's conduct (late acceptance, disputes it loses) is not | hirers | ADR-0031 proposes the same record for hirers |
| The two references differ in strength (overlap 0.5 against 0.4; the rates are not mirror images) | depends on the market | fixed assumptions; ADR-0031 proposes a published formula from recent rounds |
| The on-chain commitment covers the matching input, matching and pricing, not `market.json`; the rules are bound only through the seats' signatures, whose keys are stand-ins derived from the market in the prototype | the operator, in principle | ADR-0031 proposes committing the rules' hash with each round |
| Exploration (κ > 0) lifts newcomers' scores | newcomers | deliberate, for access to work (ADR-0027); neutral only if published |

Both sides' own limits are enforced, at different stages: a worker's scope, timing and capacity when
lists are built, and minimum rate when options are priced; a hirer's deadline when lists are built,
and maximum rate when options are priced. Before matching, posted and asking rates are only a soft
signal in the scores, for both sides alike.
