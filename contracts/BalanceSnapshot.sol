// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title BalanceSnapshot
/// @notice Records account balances and freezes them into numbered snapshots.
/// @dev The contract keeps a mutable working ledger. Calling snapshot() copies
///      the current ledger into an immutable snapshot that claims can query.
interface IBalanceSnapshot {
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event PausedSet(bool paused);
    event AccountTracked(address indexed account);
    event BalanceUpdated(address indexed account, uint256 previousAmount, uint256 newAmount);
    event SnapshotTaken(uint256 indexed snapshotId, uint256 indexed blockNumber, uint256 accountCount);

    function snapshot() external returns (uint256 snapshotId);
    function balanceAt(address account) external view returns (uint256);
}

contract BalanceSnapshot is IBalanceSnapshot {
    struct Snapshot {
        uint256 blockNumber;
        uint256 recordedAt;
        uint256 accountCount;
        mapping(address => uint256) balances;
    }

    uint256 public constant MAX_BATCH_SIZE = 200;

    address public owner;
    bool public paused;
    uint256 public snapshotCount;
    uint256 public totalWorkingBalance;

    mapping(address => uint256) private _workingBalances;
    mapping(address => bool) private _tracked;
    address[] private _accounts;
    mapping(uint256 => Snapshot) private _snapshots;

    error NotOwner(address caller);
    error ZeroAddress();
    error EmptyBatch();
    error LengthMismatch(uint256 accountsLength, uint256 amountsLength);
    error BatchTooLarge(uint256 length, uint256 maximum);
    error ContractPaused();
    error SnapshotMissing(uint256 snapshotId);

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner(msg.sender);
        _;
    }

    modifier whenActive() {
        if (paused) revert ContractPaused();
        _;
    }

    constructor() {
        owner = msg.sender;
        emit OwnershipTransferred(address(0), msg.sender);
    }

    /// @notice Transfers administrative control to a new owner.
    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert ZeroAddress();
        address previous = owner;
        owner = newOwner;
        emit OwnershipTransferred(previous, newOwner);
    }

    /// @notice Pauses or resumes ledger updates. Snapshot creation also pauses.
    function setPaused(bool value) external onlyOwner {
        paused = value;
        emit PausedSet(value);
    }

    /// @notice Records a working balance for one account.
    function recordBalance(address account, uint256 amount) external onlyOwner whenActive {
        if (account == address(0)) revert ZeroAddress();
        _setWorkingBalance(account, amount);
    }

    /// @notice Records working balances for many accounts in one call.
    function recordBalances(address[] calldata accounts, uint256[] calldata amounts)
        external
        onlyOwner
        whenActive
    {
        uint256 length = accounts.length;
        if (length == 0) revert EmptyBatch();
        if (length != amounts.length) revert LengthMismatch(length, amounts.length);
        if (length > MAX_BATCH_SIZE) revert BatchTooLarge(length, MAX_BATCH_SIZE);

        for (uint256 i = 0; i < length; ) {
            address account = accounts[i];
            if (account == address(0)) revert ZeroAddress();
            _setWorkingBalance(account, amounts[i]);
            unchecked {
                ++i;
            }
        }
    }

    /// @notice Freezes the current working ledger into the next numbered snapshot.
    function snapshot() external override onlyOwner whenActive returns (uint256 snapshotId) {
        snapshotId = ++snapshotCount;
        Snapshot storage snap = _snapshots[snapshotId];
        snap.blockNumber = block.number;
        snap.recordedAt = block.timestamp;
        snap.accountCount = _accounts.length;

        uint256 length = _accounts.length;
        for (uint256 i = 0; i < length; ) {
            address account = _accounts[i];
            snap.balances[account] = _workingBalances[account];
            unchecked {
                ++i;
            }
        }

        emit SnapshotTaken(snapshotId, block.number, length);
    }

    /// @notice Returns the balance in the latest snapshot.
    function balanceAt(address account) external view override returns (uint256) {
        if (snapshotCount == 0) return 0;
        return _snapshots[snapshotCount].balances[account];
    }

    /// @notice Returns the balance in a specific snapshot.
    function balanceAtSnapshot(uint256 snapshotId, address account) external view returns (uint256) {
        _requireSnapshot(snapshotId);
        return _snapshots[snapshotId].balances[account];
    }

    /// @notice Returns latest snapshot balances for a batch of accounts.
    function balanceAtMany(address[] calldata accounts) external view returns (uint256[] memory result) {
        uint256 length = accounts.length;
        if (length == 0) revert EmptyBatch();
        if (length > MAX_BATCH_SIZE) revert BatchTooLarge(length, MAX_BATCH_SIZE);
        result = new uint256[](length);
        if (snapshotCount == 0) return result;
        Snapshot storage snap = _snapshots[snapshotCount];
        for (uint256 i = 0; i < length; ) {
            result[i] = snap.balances[accounts[i]];
            unchecked {
                ++i;
            }
        }
    }

    /// @notice Returns snapshot balances for a batch at a specific snapshot.
    function balanceAtSnapshotMany(uint256 snapshotId, address[] calldata accounts)
        external
        view
        returns (uint256[] memory result)
    {
        _requireSnapshot(snapshotId);
        uint256 length = accounts.length;
        if (length == 0) revert EmptyBatch();
        if (length > MAX_BATCH_SIZE) revert BatchTooLarge(length, MAX_BATCH_SIZE);
        result = new uint256[](length);
        Snapshot storage snap = _snapshots[snapshotId];
        for (uint256 i = 0; i < length; ) {
            result[i] = snap.balances[accounts[i]];
            unchecked {
                ++i;
            }
        }
    }

    /// @notice Returns the block number recorded for a snapshot.
    function snapshotBlock(uint256 snapshotId) external view returns (uint256) {
        _requireSnapshot(snapshotId);
        return _snapshots[snapshotId].blockNumber;
    }

    /// @notice Returns the latest snapshot block number, or zero when none exists.
    function latestSnapshotBlock() external view returns (uint256) {
        if (snapshotCount == 0) return 0;
        return _snapshots[snapshotCount].blockNumber;
    }

    /// @notice Returns the number of accounts included in a snapshot.
    function snapshotAccountCount(uint256 snapshotId) external view returns (uint256) {
        _requireSnapshot(snapshotId);
        return _snapshots[snapshotId].accountCount;
    }

    /// @notice Returns the mutable working balance for an account.
    function workingBalance(address account) external view returns (uint256) {
        return _workingBalances[account];
    }

    /// @notice Returns whether an account has ever been recorded.
    function isTracked(address account) external view returns (bool) {
        return _tracked[account];
    }

    /// @notice Returns all tracked accounts.
    function trackedAccounts() external view returns (address[] memory) {
        return _accounts;
    }

    /// @notice Returns the sum of all working balances.
    function totalTrackedBalance() external view returns (uint256) {
        return totalWorkingBalance;
    }

    /// @dev Internal ledger update that keeps the tracked account list and total.
    function _setWorkingBalance(address account, uint256 amount) private {
        if (!_tracked[account]) {
            _tracked[account] = true;
            _accounts.push(account);
            emit AccountTracked(account);
        }
        uint256 previous = _workingBalances[account];
        _workingBalances[account] = amount;
        totalWorkingBalance = totalWorkingBalance - previous + amount;
        emit BalanceUpdated(account, previous, amount);
    }

    /// @dev Reverts when a snapshot id has not been created.
    function _requireSnapshot(uint256 snapshotId) private view {
        if (snapshotId == 0 || snapshotId > snapshotCount) revert SnapshotMissing(snapshotId);
    }
}
