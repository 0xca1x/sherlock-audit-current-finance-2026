module m04::m04_poc;

public struct PoolReward has copy, drop, store {
    end_time_ms: u64,
    num_obligation_reward_managers: u64,
}

public struct ObligationRewardManager has copy, drop, store {
    share: u64,
    last_update_time_ms: u64,
    has_reward_slot: bool,
}

public fun new_pool_reward(end_time_ms: u64): PoolReward {
    PoolReward {
        end_time_ms,
        num_obligation_reward_managers: 0,
    }
}

public fun new_obligation_reward_manager(
    pool_reward: &mut PoolReward,
    now_ms: u64,
): ObligationRewardManager {
    let mut manager = ObligationRewardManager {
        share: 0,
        last_update_time_ms: now_ms,
        has_reward_slot: false,
    };
    update_obligation_reward_manager(pool_reward, &mut manager, now_ms, true);
    manager
}

public fun change_share(
    pool_reward: &mut PoolReward,
    manager: &mut ObligationRewardManager,
    new_share: u64,
    now_ms: u64,
) {
    update_obligation_reward_manager(pool_reward, manager, now_ms, false);
    manager.share = new_share;
}

public fun claim_after_end(pool_reward: &mut PoolReward, manager: &mut ObligationRewardManager, now_ms: u64) {
    assert!(now_ms >= pool_reward.end_time_ms, 0);
    assert!(manager.has_reward_slot, 1);
    manager.has_reward_slot = false;
    pool_reward.num_obligation_reward_managers = pool_reward.num_obligation_reward_managers - 1;
}

public fun close_pool_reward(pool_reward: PoolReward, now_ms: u64) {
    assert!(now_ms >= pool_reward.end_time_ms, 2);
    assert!(pool_reward.num_obligation_reward_managers == 0, 3);
    let _ = pool_reward;
}

fun update_obligation_reward_manager(
    pool_reward: &mut PoolReward,
    manager: &mut ObligationRewardManager,
    now_ms: u64,
    new_manager: bool,
) {
    if (!new_manager && now_ms == manager.last_update_time_ms) return;

    if (!manager.has_reward_slot && manager.last_update_time_ms <= pool_reward.end_time_ms) {
        manager.has_reward_slot = true;
        pool_reward.num_obligation_reward_managers = pool_reward.num_obligation_reward_managers + 1;
    };

    manager.last_update_time_ms = now_ms;
}

#[test]
#[expected_failure]
fun exited_obligation_still_blocks_reward_close() {
    let mut reward = new_pool_reward(100);
    let mut obligation = new_obligation_reward_manager(&mut reward, 0);

    change_share(&mut reward, &mut obligation, 100, 1);
    change_share(&mut reward, &mut obligation, 0, 50);

    close_pool_reward(reward, 101);
}

#[test]
fun claim_then_close_works() {
    let mut reward = new_pool_reward(100);
    let mut obligation = new_obligation_reward_manager(&mut reward, 0);

    change_share(&mut reward, &mut obligation, 100, 1);
    change_share(&mut reward, &mut obligation, 0, 50);

    claim_after_end(&mut reward, &mut obligation, 101);
    close_pool_reward(reward, 101);
}
