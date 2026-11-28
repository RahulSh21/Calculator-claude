# Security

> Stub. The full threat model is written in M4 (see `docs/MILESTONES.md`) and
> reviewed externally before any money flows (M9).

## Reporting a vulnerability

Please do **not** open a public issue. Use GitHub's private
[security advisory](../../security/advisories/new) form for this repository.
We aim to reply within 72 hours.

## Scope summary

See `docs/ARCHITECTURE.md` §7 (security architecture) and §16 (threat model summary).

- Zero-knowledge: the server only ever holds ciphertext and wrapped keys.
- Protects against: casual access to the phone, phone theft, server breach, network interception.
- Does not protect against: a compromised / rooted phone while the vault is open, photographing the screen, a shared PIN, forced unlock (the decoy vault reduces this).

## To be written in M4

- [ ] Assets and adversaries
- [ ] Key hierarchy and wrap formats (with parameters)
- [ ] Unlock, reset and recovery flows
- [ ] Platform protections and their limits
- [ ] Backend trust boundaries (RLS, Edge Functions, RevenueCat webhook)
- [ ] Incident response (CERT-In reporting)
