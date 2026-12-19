# balance-snapshot

BalanceSnapshot records balances and freezes them into numbered snapshots so later claims can be checked against a stable block marker. The contract keeps a mutable working ledger, while `snapshot()` copies that ledger into a read-only record.

`balanceAt(address)` reads the latest snapshot and returns zero before the first snapshot exists.

Compile the single self-contained contract with:

```sh
./scripts/compile.sh
```

Deployment and RPC verification notes live in `docs/`.
