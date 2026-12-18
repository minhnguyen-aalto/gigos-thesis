# ADR-0003: LLM inference stays on the user's device

- **Status:** Accepted
- **Date:** 2026-10-17
- **Decided by:** M
- **Code:** `llm_elicitation_enclave_v3.py` (`OpenAICompatBackend`, `is_local_url`,
  `--allow-remote-llm`)

## Context

The trust boundary in both L3 diagrams says raw reservation values never leave the enclave, and
the external LLM provider receives "de-identified prompts only". Free-text answers routinely
contain the very values the enclave protects ("I'd go a bit over budget…"), and reliable
de-identification of free text is itself an unsolved problem.

## Decision

The consultant talks to an OpenAI-compatible chat endpoint, by default Ollama at
`http://localhost:11434/v1`. Any endpoint that is not on the local machine is refused unless the
user passes `--allow-remote-llm`. Local endpoints bypass any HTTP proxy configured in the
environment. The client uses only the Python standard library.

## Consequences

- Raw answers and job descriptions stay inside the trust boundary. That is a cleaner argument
  than de-identification and matches what the diagrams promise.
- The "LLM Provider" box in the diagrams describes a remote provider. Under this decision it is a
  local model, or the diagram should note that a remote provider is an opt-in override.
- Model size is limited by the device. A 31B model makes two calls per elicitation turn in
  persona simulations, so LLM-driven runs are slow; scripted personas cover the large evaluations.
- Servers that do not support JSON mode are detected (HTTP 400) and the client falls back to
  prompt-only JSON, still validated by the schema in ADR-0002.
