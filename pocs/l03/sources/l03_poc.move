module l03::l03_poc;

public struct RewardManager has copy, drop, store {
    has_entry: bool,
    share: u64,
    reward_slots_cleared: bool,
}

public fun new_manager(): RewardManager {
    RewardManager {
        has_entry: true,
        share: 0,
        reward_slots_cleared: true,
    }
}

public fun can_remove_entry(_manager: &RewardManager): bool {
    false
}

#[test]
fun reward_manager_entry_persists_even_when_empty() {
    let manager = new_manager();
    assert!(manager.has_entry, 0);
    assert!(manager.share == 0, 1);
    assert!(manager.reward_slots_cleared, 2);
    assert!(!can_remove_entry(&manager), 3);
}
