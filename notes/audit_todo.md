# 🧠 Master Audit Checklist: Current Finance

## 🎯 Phase 1: Business Flow & Invariants Deep Dive

### 🔴 High Priority (Core Assets & Leverage)
- [x] **Flashloan Mechanics:** Audit `flash_loan.move` to `market.move` state synchronization. Specifically test for intra-PTB reentrancy vulnerabilities.
- [x] **Emode (Efficiency Mode):** Validate `emode` transition logic. Ensure obligations cannot be illicitly altered post-creation and fee calculations cannot be bypassed.
- [x] **Borrow/Deposit:** Verify interest rate math, CToken minting ratios, and check if the `limiter` is susceptible to malicious runs/DoS.

### 🟡 Medium Priority (Liquidations & Oracles)
- [x] **Liquidation Engine:** Simulate bad debt scenarios. Verify that liquidation reward calculations do not trigger arithmetic underflows causing a denial of service.
- [x] **Oracle Integration:** Audit the `x_oracle` and Pyth adaptor. Assess fault tolerance, stale price handling, and precision (decimal) scaling logic.

### 🟢 Low Priority (Access Control & Peripherals)
- [x] **Admin & Whitelist:** Review the security of Cap transfers and whitelist authorization bypasses.
- [x] **Liquidity Mining:** Ensure yield settlement logic cannot be manipulated for inflated rewards.

---

## 🗺️ Phase 2: Comprehensive Code Coverage Tracker

### 🏛️ Entry Points (User-Facing)
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/deposit.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/borrow.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/repay.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/withdraw.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/flash_loan.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/liquidate.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/enter_market.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/lending/liquidity_mining.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/market_query.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/obligation_query.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/query/types.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/referral.move`

### 👑 Entry Points (Admin-Facing)
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/adl.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/asset.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/decimal.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/emode.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/liquidity_mining.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/market.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/referral.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/revenue.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/version.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/entry_points/admin/whitelist.move`

### ⚙️ Internal - Market Core (Highly Critical)
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/market.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/emode.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/obligation.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/reserve.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/debt.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/borrow_index.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/interest.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/limiter.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/adl.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/asset.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market/ctoken_table.move`

### 🛠️ Internal - App & Base Infrastructure
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/app.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/ctoken.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/coin_decimals_registry.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/error.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/market_type.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/referral.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/value.move`

### 📦 Internal - Store & Liquidity
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/store/generic_store.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/store/wit_table.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/liquidity_miner.move`
- [x] `target_repo/sui-move-contract/contracts/protocol/sources/internal/liquidity/reward_manager.move`

### 🔮 Oracle System
- [x] `target_repo/sui-move-contract/contracts/x_oracle/sources/internal/x_oracle.move`
- [x] `target_repo/sui-move-contract/contracts/x_oracle/sources/internal/pyth_adaptor.move`
- [x] `target_repo/sui-move-contract/contracts/x_oracle/sources/internal/price_feed.move`
- [x] `target_repo/sui-move-contract/contracts/x_oracle/sources/internal/error.move`
- [x] `target_repo/sui-move-contract/contracts/x_oracle/sources/entry_points/user.move`
- [x] `target_repo/sui-move-contract/contracts/x_oracle/sources/entry_points/admin.move`

### 🧮 Math (Overflow/Underflow Focus)
- [x] `target_repo/sui-move-contract/contracts/math/sources/u64.move`
- [x] `target_repo/sui-move-contract/contracts/math/sources/u128.move`
- [x] `target_repo/sui-move-contract/contracts/math/sources/float.move`
- [x] `target_repo/sui-move-contract/contracts/math/sources/error.move`
