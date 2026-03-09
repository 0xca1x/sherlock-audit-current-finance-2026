module m13::m13_poc;

use std::string::String;

public fun try_map_referral_code(
    bound_code: &mut Option<String>,
    user: address,
    code_owner: address,
    maybe_referral: Option<String>,
): Option<String> {
    if (bound_code.is_some()) {
        return option::some(*bound_code.borrow())
    };

    if (maybe_referral.is_none()) {
        return maybe_referral
    };

    assert!(code_owner != user, 0);

    let code = *maybe_referral.borrow();
    *bound_code = option::some(code);
    maybe_referral
}

#[test]
fun first_integrator_can_permanently_hijack_referral_binding() {
    let user = @0xCAFE;
    let attacker = @0xBEEF;
    let honest_referrer = @0xF00D;

    let mut linked_code = option::none<String>();

    let attacker_code = std::string::utf8(b"ATTACK");
    let result = try_map_referral_code(
        &mut linked_code,
        user,
        attacker,
        option::some(attacker_code),
    );
    assert!(result.is_some(), 1);

    let honest_code = std::string::utf8(b"HONEST");
    let second = try_map_referral_code(
        &mut linked_code,
        user,
        honest_referrer,
        option::some(honest_code),
    );

    assert!(second.is_some(), 2);
    assert!(*second.borrow() == std::string::utf8(b"ATTACK"), 3);
    assert!(*linked_code.borrow() == std::string::utf8(b"ATTACK"), 4);
}

#[test]
fun later_calls_without_referral_still_reuse_hijacked_code() {
    let user = @0xCAFE;
    let attacker = @0xBEEF;
    let mut linked_code = option::none<String>();

    let attacker_code = std::string::utf8(b"ATTACK");
    let _ = try_map_referral_code(
        &mut linked_code,
        user,
        attacker,
        option::some(attacker_code),
    );

    let reused = try_map_referral_code(
        &mut linked_code,
        user,
        @0xABCD,
        option::none<String>(),
    );

    assert!(reused.is_some(), 5);
    assert!(*reused.borrow() == std::string::utf8(b"ATTACK"), 6);
}
