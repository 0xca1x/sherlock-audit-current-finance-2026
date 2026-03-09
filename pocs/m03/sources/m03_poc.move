module m03::m03_poc;

use std::string::String;

public fun generate_code_once(existing: &vector<String>, candidate: String): String {
    assert!(!contains(existing, &candidate), 0);
    candidate
}

fun contains(existing: &vector<String>, candidate: &String): bool {
    let (mut i, n) = (0, existing.length());
    while (i < n) {
        if (vector::borrow(existing, i) == candidate) return true;
        i = i + 1;
    };
    false
}

#[test]
fun unique_candidate_works() {
    let existing = vector[std::string::utf8(b"ABC123")];
    let out = generate_code_once(&existing, std::string::utf8(b"XYZ789"));
    assert!(out == std::string::utf8(b"XYZ789"), 1);
}

#[test]
#[expected_failure]
fun collision_aborts_instead_of_retrying() {
    let existing = vector[std::string::utf8(b"ABC123")];
    let _ = generate_code_once(&existing, std::string::utf8(b"ABC123"));
}
