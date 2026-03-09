module l01::l01_poc;

public struct Reserve has copy, drop, store {
    cash: u64,
    cash_reserve: u64,
}

public fun new_reserve(cash: u64, cash_reserve: u64): Reserve {
    Reserve { cash, cash_reserve }
}

public fun borrow_amount(self: &Reserve, amount: u64) {
    assert!(self.cash - self.cash_reserve > amount, 0);
}

public fun flash_loan(self: &Reserve, amount: u64) {
    assert!(amount < self.cash, 1);
}

#[test]
#[expected_failure]
fun cannot_borrow_exactly_all_available_cash() {
    let reserve = new_reserve(100, 0);
    borrow_amount(&reserve, 100);
}

#[test]
#[expected_failure]
fun cannot_flash_loan_exactly_all_cash() {
    let reserve = new_reserve(100, 0);
    flash_loan(&reserve, 100);
}

#[test]
fun one_unit_less_still_works() {
    let reserve = new_reserve(100, 0);
    borrow_amount(&reserve, 99);
    flash_loan(&reserve, 99);
}
