# Evidence pack

This directory holds the proof for the live showcase.

## Layout

```text
evidence/
  screenshots/    Raw PNG captures named from docs/two-vps-showcase-plan.md
  runs/           Redacted command output and checksums from capture-evidence.sh
  index.md        Claim-to-evidence index, created during live acceptance
  annotated/      Optional annotated copies; originals stay unchanged
```

## Index columns

Create `index.md` with one row per screenshot:

| Claim | Screenshot | Raw log | UTC time | Git commit | Pipeline ID | Reviewer note |
|---|---|---|---|---|---|---|

## Rules

- Capture secrets after they are hidden, not before.
- Never include tokens, passwords, private keys, kubeconfigs, registration secrets, or real Terraform variable files.
- Keep the original PNG and record the command that produced the adjacent evidence.
- A screenshot without a command result is decoration, not evidence.
- The screenshot register and capture timing are in `docs/two-vps-showcase-plan.md`.
