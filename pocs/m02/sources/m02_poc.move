module m02::m02_poc;

public struct Reserve has copy, drop, store {
    cash: u64,
    underlying_balance: u64,
    flash_loan_ongoing: bool,
}

public struct Loan has copy, drop, store {
    amount: u64,
}

public fun new_reserve(cash: u64): Reserve {
    Reserve {
        cash,
        underlying_balance: cash,
        flash_loan_ongoing: false,
    }
}

public fun borrow_flash_loan(self: &mut Reserve, amount: u64): Loan {
    assert!(!self.flash_loan_ongoing, 0);
    assert!(amount < self.cash, 1);
    self.flash_loan_ongoing = true;
    self.underlying_balance = self.underlying_balance - amount;
    Loan { amount }
}

public fun repay_flash_loan(self: &mut Reserve, loan: Loan, fee: u64) {
    let Loan { amount } = loan;
    assert!(self.flash_loan_ongoing, 2);
    self.flash_loan_ongoing = false;
    self.underlying_balance = self.underlying_balance + amount + fee;
    self.cash = self.cash + fee;
}

public fun cash(self: &Reserve): u64 { self.cash }
public fun underlying_balance(self: &Reserve): u64 { self.underlying_balance }

#[test]
fun flash_loan_creates_intermediate_accounting_mismatch() {
    let mut reserve = new_reserve(1000);
    let loan = reserve.borrow_flash_loan(400);

    assert!(reserve.cash() == 1000, 3);
    assert!(reserve.underlying_balance() == 600, 4);
    assert!(reserve.cash() != reserve.underlying_balance(), 5);

    reserve.repay_flash_loan(loan, 10);
    assert!(reserve.cash() == 1010, 6);
    assert!(reserve.underlying_balance() == 1010, 7);
}
