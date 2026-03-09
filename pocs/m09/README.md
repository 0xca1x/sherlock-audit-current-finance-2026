# M09 PoC Validation Report

## Finding

Privileged integrations are capability-holder based rather than package-bound, so transferred caps retain full flash-loan/liquidation/ADL permissions

Related issue file:
- [`findings/M-09-issue-whitelist-is-capability-holder-based-not-package-bound.md`](../../findings/M-09-issue-whitelist-is-capability-holder-based-not-package-bound.md)

## Conclusion

This harness models the whitelist as capability-holder based. One test transfers the capability and proves the permission still works for the new holder, while the control test shows that a caller without the capability still fails even if the surrounding call context would otherwise look acceptable.

Key implementation details:
- The harness models the whitelist check as pure capability-ID matching.
- The test `transferred_cap_retains_permission` proves permission follows the capability itself, not the original package context.
- The test `unlisted_cap_fails_even_if_call_context_would_match` acts as the control case and shows that only possession of the listed capability matters.

## Target Code Paths

The whitelist design checks possession of the capability rather than binding the authorization to a specific package identity or immutable caller context.

## Reproduction

1. Run the following command:
```bash
cd pocs/m09 && sui move test m09_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

m09_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING m09
Running Move unit tests
[ PASS    ] m09::m09_poc::transferred_cap_retains_permission
[ PASS    ] m09::m09_poc::unlisted_cap_fails_even_if_call_context_would_match
Test result: OK. Total tests: 2; passed: 2; failed: 0
```
