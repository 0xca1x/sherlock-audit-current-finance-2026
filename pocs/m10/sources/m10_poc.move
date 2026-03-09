module m10::m10_poc;

public struct Asset has copy, drop, store {
    deposit_paused: bool,
    decimals_registered: bool,
    oracle_ready: bool,
    total_deposits: u64,
}

public fun onboard_asset(): Asset {
    Asset {
        deposit_paused: false,
        decimals_registered: false,
        oracle_ready: false,
        total_deposits: 0,
    }
}

public fun register_decimals(asset: &mut Asset) {
    asset.decimals_registered = true;
}

public fun set_oracle_ready(asset: &mut Asset) {
    asset.oracle_ready = true;
}

public fun deposit(asset: &mut Asset, amount: u64) {
    assert!(!asset.deposit_paused, 0);
    asset.total_deposits = asset.total_deposits + amount;
}

public fun withdraw(asset: &Asset, amount: u64) {
    assert!(asset.decimals_registered, 1);
    assert!(asset.oracle_ready, 2);
    assert!(asset.total_deposits >= amount, 3);
}

#[test]
fun deposit_can_happen_before_dependencies_are_ready() {
    let mut asset = onboard_asset();
    deposit(&mut asset, 100);
    assert!(asset.total_deposits == 100, 4);
}

#[test]
#[expected_failure]
fun withdraw_aborts_until_decimals_and_oracle_are_ready() {
    let mut asset = onboard_asset();
    deposit(&mut asset, 100);
    withdraw(&asset, 100);
}

#[test]
fun withdraw_works_after_dependencies_are_ready() {
    let mut asset = onboard_asset();
    deposit(&mut asset, 100);
    register_decimals(&mut asset);
    set_oracle_ready(&mut asset);
    withdraw(&asset, 100);
}
