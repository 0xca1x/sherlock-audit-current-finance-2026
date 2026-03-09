# M13 PoC Validation Report

## Finding

Whitelisted integrators can permanently hijack a user's first referral binding by injecting their own referral code during flash loan repayment

Related issue file:
- [`findings/M-13-issue-first-referral-binding-can-be-permanently-hijacked-by-whitelisted-integrators.md`](../../findings/M-13-issue-first-referral-binding-can-be-permanently-hijacked-by-whitelisted-integrators.md)

## Conclusion

This harness models the first-binding behavior of referrals. The first test shows that a whitelisted integrator can permanently claim the first binding for itself, and the second test shows that later calls without any new referral still keep using the hijacked code.

Key implementation details:
- The harness function `try_map_referral_code(...)` permanently stores the first available referral binding in `bound_code`.
- The test `first_integrator_can_permanently_hijack_referral_binding` proves the first integrator-supplied code wins and survives a later honest code.
- The test `later_calls_without_referral_still_reuse_hijacked_code` proves later transactions continue to use that first hijacked code even when no new referral is supplied.

## Target Code Paths

The referral system permanently records the first binding and does not allow later correction, while a whitelisted integrator can control that first binding context.

## Reproduction

1. Run the following command:
```bash
cd pocs/m13 && sui move test m13_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

m13_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m13
Running Move unit tests
[ PASS    ] m13::m13_poc::first_integrator_can_permanently_hijack_referral_binding
[ PASS    ] m13::m13_poc::later_calls_without_referral_still_reuse_hijacked_code
Test result: OK. Total tests: 2; passed: 2; failed: 0
```
