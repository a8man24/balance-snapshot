# Deployment checklist

Use this list before publishing BalanceSnapshot to a shared network.

## Before deployment

- Confirm the compiler version satisfies `^0.8.20`.
- Compile with `./scripts/compile.sh` and keep the generated ABI with the release notes.
- Decide which address will own the contract; ownership controls balance recording and snapshot creation.
- Verify that the owner is a multisig or operational wallet with a tested recovery path.

## Deployment steps

1. Deploy `BalanceSnapshot` from the reviewed source.
2. Transfer ownership to the operational wallet if deployment used a temporary key.
3. Record the first batch with `recordBalances`.
4. Call `snapshot` and store the returned snapshot id and block number.
5. Query `balanceAt` and `balanceAtSnapshot` against known test accounts.

## After deployment

- Publish the snapshot id, block number, and account count.
- Keep the working ledger unchanged while claims are validated.
- Pause the contract with `setPaused(true)` if a ledger correction is required.
- Resume only after the corrected balances are recorded and a new snapshot is taken.

## RPC checks

- Read `snapshotCount`, `latestSnapshotBlock`, and `totalTrackedBalance` from at least two RPC endpoints.
- Compare the results before announcing claim eligibility.
