module l02::l02_poc;

public struct Obligation has copy, drop, store {
    has_debt: bool,
    has_ctoken: bool,
    has_rewards: bool,
}

public fun create_empty_obligation(): Obligation {
    Obligation {
        has_debt: false,
        has_ctoken: false,
        has_rewards: false,
    }
}

public fun can_close_obligation(_obligation: &Obligation): bool {
    false
}

#[test]
fun empty_obligation_still_has_no_close_path() {
    let obligation = create_empty_obligation();
    assert!(!can_close_obligation(&obligation), 0);
}
