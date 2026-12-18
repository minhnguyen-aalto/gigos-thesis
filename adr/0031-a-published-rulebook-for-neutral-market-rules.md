# ADR-0031: Market rules come from a published, versioned rulebook

- **Status:** Proposed (deferred to future work; nothing built).
- **Date:** 2026-11-10
- **Decided by:** M
- **Code:** none yet. It would change `gigos_market_runner.py` (rules loaded from a rulebook file
  instead of flags and constants; the rules' hash in each round's commitment),
  `GigosCommitments.sol` (one more hash per round), `knowledge_graph.py` and the outer loop (a
  reliability record for hirers).
- **Reference:** [`docs/architecture/market-rules.md`](../architecture/market-rules.md)

## Context

GIG-OS claims a neutral market: everyone is treated by the same published rules, which no
participant can change and which favour no individual and not the operator. The prototype already
keeps the rules market-wide, fixes them before a round and binds each signed preference vector to
them (ADR-0028). It is not neutral yet in five ways (details in `market-rules.md`):

1. **The developer sets the rules.** `skill_model`, `scope_stage`, `timeline_stage` and the credit for
   unverified skills are command-line choices; the market reference is a constant in the code. There
   is no process for changing them and no record of who changed what.
2. **Hirers propose by default.** Deferred acceptance gives the proposing side its best stable
   matching and the receiving side its worst.
3. **Only workers have a reliability record.** A hirer's conduct is not tracked (ADR-0027).
4. **The references are fixed assumptions** of different strength for the two sides.
5. **The rules are not in the on-chain commitment.** The round commitment (ADR-0021) covers the
   matching input, matching and pricing; the rules are bound only through the seats' signatures,
   whose keys are stand-ins derived from the market in the prototype.

This is acceptable for experiments run by one researcher. A live market where the operator can
change the rules unseen would bring back the centralised control the thesis argues against.

## Decision (proposed)

1. **A rulebook file.** Every market rule (skill model, scope and timeline stages, credit for
   unverified skills, proposing side, the reference formula, the outer loop's settings) lives in one
   versioned, published file. A market names the rulebook version it uses; nothing is set per
   command.
2. **Rules committed with each round.** The rulebook's hash goes into the round commitment next to
   the matching input, matching and pricing; `audit` checks that the round used the committed rules.
3. **Changes only between rounds, announced in advance.** A new version applies from a stated round
   onwards and is published before it. This also serves the Platform Work Directive's duty to inform
   workers about the automated systems that affect them.
4. **People decide changes; the loop may propose them.** A governing body (for a pilot: the
   employment area, worker and hirer representatives, and the research partner) accepts or rejects
   each new version. The outer MAPE-K loop may propose a change, which the assessment gate tests on
   held-out markets before the body decides (as ADR-0027 does for η and κ).
5. **References from a formula, not chosen numbers.** Each side's reference is computed by a
   published formula from recent rounds (for example the median listing of the last few rounds), so
   the body agrees on the formula, not on the values.
6. **The proposing side is a published choice.** The rulebook states which side proposes and why.
   Options to compare: hirers, workers, alternating by round, or a stable matching between the two
   extremes.
7. **Hirers get a reliability record too,** from the same public outcomes (late acceptance, disputes
   lost), shown to workers the way workers' records are shown to hirers.

## Consequences

- No code changes now; all numbers and tests stay valid. The thesis states the prototype's rules as
  set by the developer, and discusses rule governance as future work.
- The README's known issues point here.
- Before real users join, at least points 1-3 are built and this ADR is accepted.

## Test (when built)

- A round whose `market.json` rules differ from the committed rulebook fails `audit`.
- Changing the rulebook mid-round is refused; a new version takes effect only from its stated round.
- The same market run with each proposing side reports both sides' outcomes, so the choice in the
  rulebook rests on measured effects.
