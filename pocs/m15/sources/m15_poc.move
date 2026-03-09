module m15::m15_poc;

public struct Limiter has copy, drop, store {
    limit: u64,
    used: u64,
}

fun add_outflow(self: &mut Limiter, amount: u64) {
    assert!(self.used + amount <= self.limit, 0);
    self.used = self.used + amount;
}

fun admin_replace_limiter(limit: u64): Limiter {
    Limiter { limit, used: 0 }
}

#[test]
fun replacing_limiter_resets_usage_even_if_limit_is_unchanged() {
    let mut limiter = Limiter { limit: 1000, used: 0 };
    add_outflow(&mut limiter, 900);
    assert!(limiter.used == 900, 1);

    limiter = admin_replace_limiter(1000);
    assert!(limiter.used == 0, 2);

    add_outflow(&mut limiter, 1000);
    assert!(limiter.used == 1000, 3);
}

#[test]
#[expected_failure(abort_code = 0, location = m15::m15_poc)]
fun without_reset_same_extra_outflow_would_fail() {
    let mut limiter = Limiter { limit: 1000, used: 0 };
    add_outflow(&mut limiter, 900);
    add_outflow(&mut limiter, 200);
}
