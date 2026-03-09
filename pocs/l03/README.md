# L03 PoC Validation Report

## Finding

Liquidity mining obligation reward manager records only grow and are never removed

Related issue file:
- [`findings/L-03-issue-obligation-reward-managers-only-grow.md`](../../findings/L-03-issue-obligation-reward-managers-only-grow.md)

## Conclusion

This harness attaches a reward-manager entry, clears its economic contents, and verifies that the entry still remains attached. The test demonstrates monotonic growth of reward-manager state even after it becomes empty.

Key implementation details:
- The harness keeps a `RewardManager` entry with zero share and cleared reward slots.
- The test `reward_manager_entry_persists_even_when_empty` proves the entry remains attached even after its economic contents are gone.

## Target Code Paths

The reward-manager attachment model adds managers over time but does not remove inactive or obsolete ones once their economic role is finished.

## Reproduction

1. Run the following command:
```bash
cd pocs/l03 && sui move test l03_poc --gas-limit 200000000
```

## Expected Result

The output below is the expected result of the reproduction.

## Raw Output

l03_poc.output.txt:
```text
INCLUDING DEPENDENCY MoveStdlib
INCLUDING DEPENDENCY Sui
INCLUDING DEPENDENCY math
BUILDING l03
Running Move unit tests
[ PASS    ] l03::l03_poc::reward_manager_entry_persists_even_when_empty
Test result: OK. Total tests: 1; passed: 1; failed: 0
```
