# Gas and storage notes

BalanceSnapshot separates mutable accounting from claim-time reads.

## Storage layout

- `_workingBalances` stores the current ledger.
- `_snapshots` stores one mapping per snapshot id.
- `_accounts` keeps the tracked account list used by `snapshot()`.
- `totalWorkingBalance` is maintained on every update.

## Cost drivers

- `recordBalance` writes one balance slot plus tracking slots on first use.
- `recordBalances` amortises transaction overhead across up to 200 accounts.
- `snapshot()` copies every tracked account into the new snapshot.
- View helpers such as `balanceAt` and `balanceAtMany` do not write state.

## Practical limits

- Keep the tracked account set small enough that `snapshot()` fits the block gas limit.
- Batch reads are capped at 200 accounts.
- Prefer one snapshot after a completed reconciliation rather than many partial snapshots.
- Store snapshot ids off-chain alongside the block marker so claim tools can query a stable record.
