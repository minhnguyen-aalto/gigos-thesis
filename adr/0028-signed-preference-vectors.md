# ADR-0028: Each Consultant AI signs its preference vector; collect and the audit check the signatures

- **Status:** Accepted (built).
- **Date:** 2026-11-05
- **Decided by:** M
- **Code:** `gigos_market_runner.py` (`vector_digest`, `sign_vector`, `vector_signature_error`;
  `finalize_seat` signs, `collect` verifies, `audit` re-checks), `eth_primitives.py` (faster
  curve arithmetic, same results), `test_market_runner.py`

## Context

The public preference vector (`vectors/<id>.json`: weights, ranked list, capacity, public
profile) is the only thing that leaves a person's enclave, and the matching inputs are built from
it. Today nothing shows who wrote it: `collect` checks its shape and ids, not its origin, so
whoever can write the market folder can change a person's list before matching, and the audit
(ADR-0021) can show that the committed inputs were matched correctly but not that they are the
lists the people sent. The README lists this as a known issue.

Each seat already has a signing key: the one that signs the contract (EIP-712, ADR-0018). In the
prototype it is derived from the market and the seat (`seat_key`); a person would use their own
wallet.

## Decision

1. **Sign at egress.** When the enclave emits a vector, it signs it with the seat's key: an
   Ethereum personal-message signature (EIP-191) over the keccak hash of the canonical JSON of
   `{"domain": "GIG-OS preference vector v1", "market": <market fingerprint>, "vector": <vector>}`.
   The market fingerprint binds the signature to one round, so a vector cannot be replayed into
   another market. The signature goes to `vectors/<id>.sig` (signer address, digest, signature);
   the vector file itself is unchanged, so the egress set stays what the tests pin. Returning
   seats (ADR-0027) sign the same way, since they emit through the same function.
2. **Verify at collect.** For each vector, the signature must recover to that seat's address.
   A missing, malformed or non-matching signature rejects the vector, with the reason, as an
   invalid vector is rejected now; nothing is matched. `collect --allow-unsigned` accepts
   unsigned vectors only for market folders made before this change, prints a warning, and
   records the seats in `matching_input.json` (`unsigned`), so the audit shows it.
3. **Re-check in the audit.** A new audit check: every list and capacity in the committed
   matching inputs equals a vector its seat signed. Vectors and signatures are public files, so
   anyone who can run the audit can run this check. With item 2 the round's chain of evidence
   becomes: the person signed the list → the list was committed before any lock → the matching
   re-derives from it → each escrow is an SLA rebuilt from the committed pricing.

## How it is tested

- A signed vector verifies; changing any field (a rank, a weight, the capacity, the profile) or
  replacing the signature with another seat's makes `collect` refuse it, naming the seat.
- A vector signed for one market is refused in another (the fingerprint differs).
- `--allow-unsigned` accepts a folder without signatures, warns, and lists the seats.
- The audit passes on a normal round and fails when a committed list differs from the signed
  vector, or a signature file is missing.
- The full pipeline, `evaluate` and the simulations give the same numbers as before (signing
  changes no list).

## What stays out

- Signing the engine envelope: the engine runs in the platform's own process after `collect`
  has verified every vector, so a second signature there adds no evidence. It stays with
  verification off, now with the reason stated.
- Real identities: the seat key stands in for a person's wallet; binding a key to a person (DIDs)
  stays future work.
- Encrypting the private state at rest and any attestation that the enclave ran honestly (a TEE
  quote or a proof): the signature shows who sent the list, not that it was computed honestly.
- Signing the choice-stage picks and refusals: they stay inside each enclave and already end in
  an EIP-712 signature (or no signature) on the contract.

## As built and checked

- The seat key is `seat_key(market fingerprint, seat)`, the key that signs the seat's contract;
  `collect` recomputes the address from the market and compares it with the recovered signer.
- A refused vector is reported with its other problems (an unknown id, say) in one list, and
  `collect` writes no `matching_input.json`.
- The elliptic-curve multiplication in `eth_primitives.py` now runs in Jacobian coordinates (one
  inversion per multiplication instead of one per step). The results are the same (the published
  test vectors pass: the address of key 1 and the EIP-712 example signature); signing plus
  recovery takes about 9 ms instead of about 28 ms, and the market fingerprint is cached, so the
  full test suite runs in about 45 s, slightly faster than before the change.
- Same numbers as before: on the same seeds, `evaluate` (40 markets, all stages), the adaptation
  simulation and the misreport simulation give identical reports before and after the change.
- Eight new tests: a signed vector verifies with the seat's contract key; changing the ranked
  list, a weight, the capacity or the profile is refused; another seat's signature and a vector
  signed for another market are refused; `--allow-unsigned` accepts only missing signatures and
  records them; the audit fails when a signature is missing or a committed list differs from the
  signed vector.

## Consequences

- The known issue "elicited vectors are not signed" closes; the audit covers the inputs' origin.
- No measurable cost: about 9 ms per seat for signing and checking, offset by the faster curve
  arithmetic.
- Existing market folders need `--allow-unsigned` or a new `elicit`.
