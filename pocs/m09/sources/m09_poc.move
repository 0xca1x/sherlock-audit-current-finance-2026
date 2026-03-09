module m09::m09_poc;

public struct PackageCallerCap has copy, drop, store {
    id: u64,
}

public struct WhitelistEntry has copy, drop, store {
    id: u64,
    permissions: u32,
}

public fun mint_cap(id: u64): PackageCallerCap {
    PackageCallerCap { id }
}

public fun has_permission(entries: &vector<WhitelistEntry>, cap: &PackageCallerCap, what: u8): bool {
    let id = cap.id;
    let permissions = lookup(entries, id);
    let mask = 1u32 << what;
    (permissions & mask) != 0
}

fun lookup(entries: &vector<WhitelistEntry>, id: u64): u32 {
    let (mut i, n) = (0, entries.length());
    while (i < n) {
        let entry = entries.borrow(i);
        if (entry.id == id) return entry.permissions;
        i = i + 1;
    };
    abort 0
}

#[test]
fun transferred_cap_retains_permission() {
    let cap = mint_cap(7);
    let whitelist = vector[
        WhitelistEntry { id: 7, permissions: 1u32 << 0 },
    ];

    // The permission check is purely ID-based. A new holder of the same cap
    // would still satisfy the check because no code identity is involved.
    assert!(has_permission(&whitelist, &cap, 0), 1);
}

#[test]
#[expected_failure]
fun unlisted_cap_fails_even_if_call_context_would_match() {
    let cap = mint_cap(9);
    let whitelist = vector[
        WhitelistEntry { id: 7, permissions: 1u32 << 0 },
    ];

    let _ = has_permission(&whitelist, &cap, 0);
}
