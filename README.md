# Sherlock Audit: Current Finance (March 2026)

This repository is my personal audit workspace for the **Current Finance** contest on [Sherlock](https://sherlock.xyz/).
It is maintained by **Callum** ([`@0xca1x`](https://github.com/0xca1x)).
It is not the target protocol repository itself. The actual target codebase under review is stored in `target_repo/` as a submodule snapshot, while this root repository stores my audit notes, PoCs, and finding writeups.

## Contest Overview
- **Protocol:** Current Finance
- **Network:** Sui
- **Total Pot:** 41,500 USDC
- **Dates:** March 6, 2026 to March 16, 2026
- **Status:** Active / Auditing

## Audit Focus
Particular focus areas in this review include:
- flash loan abuse paths
- liquidation pricing and seizure logic
- `emode` restrictions and fee routing
- borrow / withdraw / liquidation state-machine safety
- oracle-dependent solvency checks
- gas-driven denial of service on obligation-heavy paths

Core invariants under review:
1. Users cannot switch `emode` after obligation state is established unless the protocol explicitly supports and safely handles that transition.
2. Obligations must only borrow assets allowed by their effective market / `emode` constraints.
3. Flash loan fees must be derived from trusted protocol state rather than attacker-controlled routing inputs.
4. The system must remain solvent under flash-loan-assisted PTBs and other multi-step state transitions.

## Repository Role
- This root repository: personal working repository used to organize the audit process, validation artifacts, and finding documents.
- `target_repo/`: target repository under review. This is the codebase referenced by the findings and the code locations cited in PoCs.
- `notes/`: audit checklist, scoping notes, and supporting documentation.
- `pocs/`: per-finding PoC packages, scripts, source code, and recorded outputs.
- `findings/`: flattened English finding set, including both submission-ready issue files and extended analysis files.

## Directory Layout
- `target_repo/`
  - contest target repository
  - includes `sui-move-contract/`, which is the codebase used for all file references in the findings
- `notes/`
  - audit planning notes
  - checklist and coverage tracking
- `pocs/`
  - one directory per finding
  - includes local Move harnesses, shell runners, and recorded outputs
- `findings/`
  - `*-issue.md`: submission-ready English issue writeups
  - `*-analysis.md`: extended English analysis writeups with fuller validation detail
  - `README.md`: finding index

## Submission Boundary
The repository intended for external issue submission is the target repository referenced by the contest workflow, not this personal workspace repository.
Within this workspace:
- `findings/*-issue.md` are the final issue bodies
- `findings/*-analysis.md` are the longer analyst versions retained for review
- `pocs/` contains the supporting reproduction material referenced by the findings

## Target Codebase
Primary audited codebase:
- `target_repo/sui-move-contract/`

All source links inside findings and PoCs point into that directory tree.

## Current State
- PoCs are split by finding under `pocs/`
- Findings are flattened under `findings/`
- Each finding has both an `issue` version and an `analysis` version
- Relative links are aligned to this workspace layout

## Author
- **Name:** Callum
- **GitHub:** [`@0xca1x`](https://github.com/0xca1x)
- **X / Twitter:** [`@0xca1x`](https://x.com/0xca1x)

## Contest Privacy
This workspace should remain private during the contest and judging period to stay aligned with Sherlock contest rules. It can be made public after the official reporting process is complete.

## License
This workspace is released under the [MIT License](./LICENSE) for the original materials contained in this repository, including notes, PoCs, and finding writeups.

The `target_repo/` submodule is third-party source code and remains subject to its own upstream license and contest terms.
