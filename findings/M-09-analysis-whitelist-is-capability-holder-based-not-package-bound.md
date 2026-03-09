# M-09 The so-called "package whitelist" is not bound to code identity, only to a transferable capability

## Severity
Medium

## Proposed Title
Capability holders will retain privileged protocol access when whitelist trust is bound to the cap instead of the package

## Summary
The code and comments describe this mechanism as a "package whitelist", but the implementation never verifies the identity of the calling package. It only checks whether the object ID of `PackageCallerCap` is present in the whitelist. Because this capability is a normal `key, store` object and can be transferred by its holder, the permission is effectively bound to the cap holder, not to specific package code.

## Root Cause
- In [`app.move:22-24`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/app.move#L22), `PackageCallerCap` is just a regular object.
- In [`app.move:147-158`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/app.move#L147), the permission check only uses the bitmask associated with `object::id(cap)`.
- In [`whitelist.move:12-24`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/whitelist.move#L12), the admin mints a capability, not proof bound to a package address or package hash.

## Internal Pre-conditions
1. An address already holds a whitelist capability that can call protected entry points.
2. The protocol checks only capability possession, not package identity.

## External Pre-conditions
1. No special external protocol conditions are required; capability transfer or reuse is enough.

## Attack Path
1. A trusted integrator receives a whitelist capability.
2. That capability is transferred, reused, or used in an unintended context.
3. The protected entry point still allows access solely because the capability exists.
4. The permission boundary degrades from "trusted package" to "any capability holder".

## Impact
- Once an integrator leaks, transfers, or loses a capability, the recipient directly gains the full protected permission set.
- This differs from the security expectation of "only this package may call".
- For high-privilege entry points such as flash loan, liquidation, and ADL, the permission boundary is weaker than the comments imply.

## Evidence
- Capability definition: [`app.move:22-24`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/app.move#L22)
- Permission check only looks at cap ID: [`app.move:147-158`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/app.move#L147)
- Whitelist minting: [`whitelist.move:12-24`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/whitelist.move#L12)

## PoC
### Single-Finding PoC Materials
- [`pocs/m09/README.md`](../pocs/m09/README.md)
- [`pocs/m09/run.sh`](../pocs/m09/run.sh)
- [`pocs/m09/results/m09_poc.output.txt`](../pocs/m09/results/m09_poc.output.txt)
- [`pocs/m09/sources/m09_poc.move`](../pocs/m09/sources/m09_poc.move)

### Local Validation

```bash
cd pocs/m09
./run.sh
```

Local validation results:
- `m09::m09_poc::transferred_cap_retains_permission` passed
- `m09::m09_poc::unlisted_cap_fails_even_if_call_context_would_match` passed

### What the PoC Proves
- The permission check depends only on whether the cap ID is present in the whitelist
- The check does not verify the calling code identity
- Therefore the real permission boundary is the capability holder, not the package itself

## Validation Status
Verified.

- Verification method: standalone Move harness + raw terminal output
- Reproduction materials directory: [`pocs/m09`](../pocs/m09)

## Detailed Reproduction Chain
The complete reproduction materials are:

- [`README.md`](../pocs/m09/README.md)
- [`Move.toml`](../pocs/m09/Move.toml)
- [`run.sh`](../pocs/m09/run.sh)
- [`results/m09_poc.output.txt`](../pocs/m09/results/m09_poc.output.txt)
- [`sources/m09_poc.move`](../pocs/m09/sources/m09_poc.move)

The following is excerpted from the corresponding PoC validation report, including the local environment, executed commands, raw output, and conclusion:

### Conclusion

The code paths and minimal Move harness confirm that:

- The permission check only reads the object ID of `PackageCallerCap`
- It does not read package address, module identity, or upgrade capability
- Therefore the model is bound to the cap holder rather than to a specific code package

### Target Code Paths

- [`sui-move-contract/contracts/protocol/sources/internal/app.move#L25`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/app.move#L25)
- [`sui-move-contract/contracts/protocol/sources/internal/app.move#L71`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/app.move#L71)
- [`sui-move-contract/contracts/protocol/sources/internal/app.move#L146`](../target_repo/sui-move-contract/contracts/protocol/sources/internal/app.move#L146)
- [`sui-move-contract/contracts/protocol/sources/entry_points/admin/whitelist.move#L12`](../target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/whitelist.move#L12)

Harness code:
- [`./sources/m09_poc.move`](../pocs/m09/sources/m09_poc.move)

### Local Reproduction

Script executed:
- [`run.sh`](../pocs/m09/run.sh)

Raw output:
- [`results/m09_poc.output.txt`](../pocs/m09/results/m09_poc.output.txt)

Command run:

```bash
cd pocs/m09
sui move test m09_poc --gas-limit 200000000
```

### Actual Output

```text
Running Move unit tests
[ PASS    ] m09::m09_poc::transferred_cap_retains_permission
[ PASS    ] m09::m09_poc::unlisted_cap_fails_even_if_call_context_would_match
Test result: OK. Total tests: 2; passed: 2; failed: 0
```

### What the Harness Proves

- As long as the cap ID is in the whitelist, the permission check passes
- A cap that is not in the whitelist fails
- The check is unrelated to which package the caller actually is

This is why the current model is not a package-bound whitelist, but a capability-holder-based whitelist.

## Loss Estimation and Impact Amplification
This is not a typical direct fund-theft bug. The problem is that the permission boundary is weaker than the comments and naming imply. What is really whitelisted is the capability holder, not package identity. Once the capability moves to an unintended party, protected entry points can be called outside the original integration context, expanding privilege and distorting the audit boundary.

## Mitigation
- If the real goal is a package whitelist, bind permissions to package address, upgrade capability, or module identity instead of a plain capability object.
- If the capability model is retained, explicitly document that permissions are bound to the holder rather than to code, and treat transfer or custody as high risk.
