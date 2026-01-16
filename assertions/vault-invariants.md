# Vault V2 Invariant Map

## Scope
- Contract: VaultV2 (core vault).
- External dependencies: adapters, adapter registry, gates, asset ERC20.
- Assets: underlying `asset` token and vault share token (ERC20 + ERC4626).

## Protocol map
- Roles:
  - Owner: sets owner/curator/sentinels/name/symbol.
  - Curator: timelocked config changes (adapters, caps, gates, fees, timelocks).
  - Allocator: moves funds across adapters, sets liquidity adapter, sets maxRate.
  - Sentinel: can deallocate and reduce caps, can revoke pending actions.
- Entrypoints:
  - User: `deposit`, `mint`, `withdraw`, `redeem`, `transfer`, `transferFrom`, `permit`.
  - Allocation: `allocate`, `deallocate`, `forceDeallocate`.
  - Interest: `accrueInterest`.
  - Timelock: `submit`, `revoke`, `increaseTimelock`, `decreaseTimelock`, `abdicate`.
  - Config setters: `set*`, `addAdapter`, `removeAdapter`, `increaseAbsoluteCap`, `decreaseAbsoluteCap`,
    `increaseRelativeCap`, `decreaseRelativeCap`.
- Critical state:
  - Accounting: `_totalAssets`, `totalSupply`, `firstTotalAssets`, `lastUpdate`.
  - Caps: `allocation[id]`, `absoluteCap[id]`, `relativeCap[id]`.
  - Adapters: `adapters[]`, `isAdapter`, `adapterRegistry`, `liquidityAdapter`, `liquidityData`.
  - Risk/fees: `maxRate`, `performanceFee`, `managementFee`, fee recipients.
  - Governance: `timelock[selector]`, `executableAt[data]`, `abdicated[selector]`.
  - Gates: `receiveSharesGate`, `sendSharesGate`, `receiveAssetsGate`, `sendAssetsGate`.

## Assumptions and exceptions
- Adapters are assumed to return accurate `realAssets()` and unique ids on allocate/deallocate.
- Caps are soft in these cases: interest, donations, and cap decreases can push allocation above caps.
- Relative caps are only enforced on allocate (not on deallocate/withdraw), and are measured vs `firstTotalAssets`.
- Share price can decrease because of losses or management fees.
- Adapter registry containment is only guaranteed at the time `setAdapterRegistry`/`addAdapter` executes.
- ERC20 asset must be standard (no fee-on-transfer, no reentrancy on transfer/transferFrom).

## Invariant matrix
| ID | Invariant | Priority | Category | Notes / exceptions |
| --- | --- | --- | --- | --- |
| INV-AC-01 | Only `owner` can call `setOwner`, `setCurator`, `setIsSentinel`, `setName`, `setSymbol`. | P1 | Access control | Direct control-plane protection. |
| INV-AC-02 | Only `curator` can `submit`; only `curator` or `sentinel` can `revoke`. | P1 | Access control | Timelock control. |
| INV-TL-01 | Timelocked functions execute only if `executableAt[msg.data] != 0`, `block.timestamp >= executableAt`, and `abdicated[selector] == false`; execution clears `executableAt[msg.data]`. | P0 | Timelock | Enforced by `timelocked()`. |
| INV-TL-02 | `submit(data)` only succeeds when `executableAt[data] == 0` and records `executableAt[data] = block.timestamp + timelock`, using `timelock[bytes4(data[4:8])]` for `decreaseTimelock`. | P0 | Timelock | Captures special-cased timelock source. |
| INV-TL-03 | `revoke(data)` clears `executableAt[data]` (pending action is removed). | P1 | Timelock | Requires existing submission. |
| INV-ALLOC-01 | `allocate`/`deallocate` only target adapters where `isAdapter == true`; only allocators can allocate; only allocators or sentinels can deallocate. | P0 | Access control | Protects asset movement. |
| INV-ALLOC-02 | Allocator-only config: `setMaxRate`, `setLiquidityAdapterAndData` are allocator-only; `maxRate <= MAX_MAX_RATE`. | P1 | Access control | Prevents unsafe config changes. |
| INV-CAPS-01 | On `allocate`, for every returned id: `absoluteCap > 0`, `allocation <= absoluteCap`, and if `relativeCap != WAD` then `allocation <= firstTotalAssets * relativeCap / WAD`. | P0 | Limits | Exceptions in assumptions section. |
| INV-CAPS-02 | Cap setters are monotonic and bounded: absolute caps only increase/decrease in the expected direction; relative caps stay `<= WAD` and move monotonically in the expected direction. Decreases require curator or sentinel. | P1 | Limits | Uses `keccak256(idData)` ids. |
| INV-SOLV-01 | `_totalAssets` never exceeds real assets (`asset.balanceOf(vault)` + sum of `adapter.realAssets()`). | P0 | Solvency | Holds after `accrueInterest` and user actions that adjust `_totalAssets`. |
| INV-RATE-01 | `accrueInterest` enforces max rate: `newTotalAssets <= oldTotalAssets + oldTotalAssets * elapsed * maxRate / WAD`. | P0 | Pricing | Share price can still decrease. |
| INV-INT-01 | `accrueInterest` updates `lastUpdate` to `block.timestamp`, and `firstTotalAssets` is only set once (remains constant after non-zero). | P2 | Accounting | Liveness/consistency check. |
| INV-GATE-01 | Shares and assets move only when gates allow: deposits require `canSendAssets(sender)` and `canReceiveShares(onBehalf)`; withdrawals require `canSendShares(onBehalf)` and `canReceiveAssets(receiver)`; transfers require `canSendShares(from)` and `canReceiveShares(to)`. | P1 | Access control | `receiveAssetsGate` always allows the vault itself. |
| INV-FEE-01 | Fee recipients are non-zero when their fee is non-zero; fees are bounded by protocol maxima. | P1 | Accounting | Uses `MAX_*` constants. |
| INV-LIQ-01 | If `liquidityAdapter != 0`, deposits allocate into it and withdrawals deallocate from it when idle assets are insufficient. | P1 | Liquidity | Subject to caps; may revert on cap violations. |
| INV-REG-01 | When `adapterRegistry != 0`, `addAdapter` requires registry membership; `setAdapterRegistry` rejects non-member adapters. | P2 | Config | Registry may later remove adapters. |
| INV-FD-01 | `forceDeallocate` burns penalty shares and reduces `_totalAssets` by `penaltyAssets` while leaving vault asset balance unchanged (penalty is paid back to the vault). | P2 | Accounting | Relies on `withdraw` to self. |
| INV-SUP-01 | `totalSupply` only changes via share mint/burn paths (deposit/mint/withdraw/redeem/fees), with matching `Transfer` events from/to `address(0)`. | P2 | Accounting | Sum-of-balances check is optional. |
| INV-TOKEN-01 | Allowances decrease by the exact share amount on `withdraw`, `redeem`, and `transferFrom` when `caller != owner` and allowance is not `type(uint256).max`. | P2 | Token | Skips if allowance is max or caller is owner. |
| INV-TOKEN-02 | `permit` increments nonce by 1 and sets allowance to the signed value. | P2 | Token | Requires valid signature. |

## Trigger map
- Global postconditions: `deposit`, `mint`, `withdraw`, `redeem`, `transfer`, `transferFrom`, `allocate`,
  `deallocate`, `forceDeallocate`, `accrueInterest` (solvency, gates, supply).
- Timelock and access control: `submit`, `revoke`, `increaseTimelock`, `decreaseTimelock`, `abdicate`, `set*`.
- Cap checks: `allocate`, `setLiquidityAdapterAndData`, cap setters.
- Rate/fee bounds: `accrueInterest`, `setMaxRate`, fee setters.
- Token allowance/permit: `withdraw`, `redeem`, `transferFrom`, `permit`, `approve`.

## Observation plan (data sources)
- State reads: `IVaultV2._totalAssets`, `totalSupply`, `firstTotalAssets`, `lastUpdate`,
  `allocation`, `absoluteCap`, `relativeCap`, `maxRate`, fee fields, gates, role mappings.
- External reads: `IERC20(asset).balanceOf(vault)`, each `adapter.realAssets()`.
- Events: `Allocate`, `Deallocate`, `ForceDeallocate`, `Deposit`, `Withdraw`, `Transfer`, `AccrueInterest`.

## Test plan ideas
- Fuzz allocations vs caps and relative cap window (`firstTotalAssets`).
- Fuzz accrueInterest timing to enforce maxRate bound.
- Property: `_totalAssets <= realAssets` after any state-changing call.
- Negative tests for gate denials and timelock/abdication bypass.
