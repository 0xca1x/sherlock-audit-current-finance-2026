# 🧠 Master Audit Checklist: Current Finance

## 🎯 Phase 1: Business Flow & Invariants Deep Dive

### 🔴 High Priority (Core Assets & Leverage)
- [ ] **Flashloan Mechanics:** Audit `flash_loan.move` to `market.move` state synchronization. Specifically test for intra-PTB reentrancy vulnerabilities.
- [ ] **Emode (Efficiency Mode):** Validate `emode` transition logic. Ensure obligations cannot be illicitly altered post-creation and fee calculations cannot be bypassed.
- [ ] **Borrow/Deposit:** Verify interest rate math, CToken minting ratios, and check if the `limiter` is susceptible to malicious runs/DoS.

### 🟡 Medium Priority (Liquidations & Oracles)
- [ ] **Liquidation Engine:** Simulate bad debt scenarios. Verify that liquidation reward calculations do not trigger arithmetic underflows causing a denial of service.
- [ ] **Oracle Integration:** Audit the `x_oracle` and Pyth adaptor. Assess fault tolerance, stale price handling, and precision (decimal) scaling logic.

### 🟢 Low Priority (Access Control & Peripherals)
- [ ] **Admin & Whitelist:** Review the security of Cap transfers and whitelist authorization bypasses.
- [ ] **Liquidity Mining:** Ensure yield settlement logic cannot be manipulated for inflated rewards.

---

## 🗺️ Phase 2: Comprehensive Code Coverage Tracker

### 🏛️ Entry Points (User-Facing)
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/deposit.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/borrow.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/repay.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/withdraw.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/liquidate.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/enter_market.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/liquidity_mining.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/types.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/referral.move`

### 👑 Entry Points (Admin-Facing)
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/adl.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/asset.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/decimal.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/emode.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/liquidity_mining.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/market.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/referral.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/revenue.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/version.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/whitelist.move`

### ⚙️ Internal - Market Core (Highly Critical)
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/emode.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/obligation.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/debt.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/borrow_index.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/interest.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/limiter.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/adl.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/asset.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/ctoken_table.move`

### 🛠️ Internal - App & Base Infrastructure
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/app.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/ctoken.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/coin_decimals_registry.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/error.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market_type.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/value.move`

### 📦 Internal - Store & Liquidity
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/store/generic_store.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/store/wit_table.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/liquidity_miner.move`
- [ ] `target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move`

### 🔮 Oracle System
- [ ] `target_repo/sui-move-contract/contracts/x_oracle/sources/internal/x_oracle.move`
- [ ] `target_repo/sui-move-contract/contracts/x_oracle/sources/internal/pyth_adaptor.move`
- [ ] `target_repo/sui-move-contract/contracts/x_oracle/sources/internal/price_feed.move`
- [ ] `target_repo/sui-move-contract/contracts/x_oracle/sources/internal/error.move`
- [ ] `target_repo/sui-move-contract/contracts/x_oracle/sources/entry_points/user.move`
- [ ] `target_repo/sui-move-contract/contracts/x_oracle/sources/entry_points/admin.move`

### 🧮 Math (Overflow/Underflow Focus)
- [ ] `target_repo/sui-move-contract/contracts/math/sources/u64.move`
- [ ] `target_repo/sui-move-contract/contracts/math/sources/u128.move`
- [ ] `target_repo/sui-move-contract/contracts/math/sources/float.move`
- [ ] `target_repo/sui-move-contract/contracts/math/sources/error.move`
