// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title RevocableCliffVesting
/// @notice Issuer-funded grants with a cliff, linear unlock, and issuer revocation.
/// @dev Single-file implementation with no external imports.
contract RevocableCliffVesting {
    struct Grant {
        address beneficiary;
        uint64 start;
        uint64 cliff;
        uint64 duration;
        uint128 total;
        uint128 withdrawn;
        bool revoked;
    }

    address public immutable issuer;
    uint256 public grantCount;

    uint64 public constant DEFAULT_CLIFF = 90 days;
    uint64 public constant DEFAULT_DURATION = 365 days;

    mapping(uint256 => Grant) private _grants;
    mapping(address => uint256[]) private _grantIdsByBeneficiary;

    event GrantCreated(
        uint256 indexed grantId,
        address indexed beneficiary,
        uint256 amount,
        uint64 start,
        uint64 cliff,
        uint64 duration
    );
    event GrantRevoked(uint256 indexed grantId, uint256 unvestedReturned);
    event Claimed(uint256 indexed grantId, address indexed beneficiary, uint256 amount);
    event Funded(address indexed from, uint256 amount);

    error NotIssuer();
    error NotBeneficiary();
    error InvalidBeneficiary();
    error InvalidAmount();
    error AmountTooLarge();
    error InvalidSchedule();
    error UnknownGrant();
    error AlreadyRevoked();
    error NothingToClaim();
    error TransferFailed();
    error LengthMismatch();

    modifier onlyIssuer() {
        if (msg.sender != issuer) revert NotIssuer();
        _;
    }

    constructor() {
        issuer = msg.sender;
    }

    receive() external payable {
        emit Funded(msg.sender, msg.value);
    }

    /// @notice Creates a grant with the default 90-day cliff and 365-day duration.
    function grant(address beneficiary, uint256 amount) external onlyIssuer returns (uint256 grantId) {
        uint64 start = uint64(block.timestamp);
        grantId = _createGrant(beneficiary, amount, start, start + DEFAULT_CLIFF, DEFAULT_DURATION);
    }

    /// @notice Creates a grant with an explicit schedule.
    function grantWithSchedule(
        address beneficiary,
        uint256 amount,
        uint64 start,
        uint64 cliff,
        uint64 duration
    ) external onlyIssuer returns (uint256 grantId) {
        grantId = _createGrant(beneficiary, amount, start, cliff, duration);
    }

    /// @notice Creates several default-schedule grants in one transaction.
    function batchGrant(
        address[] calldata beneficiaries,
        uint256[] calldata amounts
    ) external onlyIssuer returns (uint256[] memory grantIds) {
        if (beneficiaries.length != amounts.length) revert LengthMismatch();
        grantIds = new uint256[](beneficiaries.length);
        uint64 start = uint64(block.timestamp);
        uint64 cliff = start + DEFAULT_CLIFF;
        for (uint256 i = 0; i < beneficiaries.length; i++) {
            grantIds[i] = _createGrant(beneficiaries[i], amounts[i], start, cliff, DEFAULT_DURATION);
        }
    }

    /// @notice Revokes a grant and removes the unvested portion from the obligation.
    function revoke(uint256 grantId) external onlyIssuer returns (uint256 unvestedReturned) {
        Grant storage grantRecord = _requireGrant(grantId);
        if (grantRecord.revoked) revert AlreadyRevoked();
        uint256 vested = _vested(grantRecord, block.timestamp);
        unvestedReturned = uint256(grantRecord.total) - vested;
        grantRecord.total = _toUint128(vested);
        grantRecord.revoked = true;
        emit GrantRevoked(grantId, unvestedReturned);
    }

    /// @notice Claims the vested and not-yet-withdrawn amount for the caller.
    function claim(uint256 grantId) external returns (uint256 amount) {
        Grant storage grantRecord = _requireGrant(grantId);
        if (grantRecord.beneficiary != msg.sender) revert NotBeneficiary();
        amount = _claimable(grantRecord);
        if (amount == 0) revert NothingToClaim();
        grantRecord.withdrawn = _toUint128(uint256(grantRecord.withdrawn) + amount);
        (bool ok, ) = msg.sender.call{value: amount}('');
        if (!ok) revert TransferFailed();
        emit Claimed(grantId, msg.sender, amount);
    }

    function claimable(uint256 grantId) external view returns (uint256) {
        return _claimable(_requireGrant(grantId));
    }

    function vestedAmount(uint256 grantId) external view returns (uint256) {
        return _vested(_requireGrant(grantId), block.timestamp);
    }

    function getGrant(uint256 grantId) external view returns (Grant memory) {
        Grant storage grantRecord = _requireGrant(grantId);
        return grantRecord;
    }

    function grantsFor(address beneficiary) external view returns (uint256[] memory) {
        return _grantIdsByBeneficiary[beneficiary];
    }

    function _createGrant(
        address beneficiary,
        uint256 amount,
        uint64 start,
        uint64 cliff,
        uint64 duration
    ) private returns (uint256 grantId) {
        if (beneficiary == address(0)) revert InvalidBeneficiary();
        if (amount == 0) revert InvalidAmount();
        if (duration == 0) revert InvalidSchedule();
        uint256 end = uint256(start) + uint256(duration);
        if (cliff < start || uint256(cliff) > end) revert InvalidSchedule();
        grantId = ++grantCount;
        _grants[grantId] = Grant({
            beneficiary: beneficiary,
            start: start,
            cliff: cliff,
            duration: duration,
            total: _toUint128(amount),
            withdrawn: 0,
            revoked: false
        });
        _grantIdsByBeneficiary[beneficiary].push(grantId);
        emit GrantCreated(grantId, beneficiary, amount, start, cliff, duration);
    }

    function _requireGrant(uint256 grantId) private view returns (Grant storage grantRecord) {
        if (grantId == 0 || grantId > grantCount) revert UnknownGrant();
        grantRecord = _grants[grantId];
    }

    function _claimable(Grant storage grantRecord) private view returns (uint256) {
        uint256 vested = _vested(grantRecord, block.timestamp);
        if (vested <= grantRecord.withdrawn) return 0;
        return vested - grantRecord.withdrawn;
    }

    function _vested(Grant storage grantRecord, uint256 timestamp) private view returns (uint256) {
        if (timestamp < grantRecord.cliff) return 0;
        uint256 start = uint256(grantRecord.start);
        uint256 duration = uint256(grantRecord.duration);
        if (timestamp >= start + duration) return grantRecord.total;
        return (uint256(grantRecord.total) * (timestamp - start)) / duration;
    }

    function _toUint128(uint256 value) private pure returns (uint128) {
        if (value > type(uint128).max) revert AmountTooLarge();
        return uint128(value);
    }
}
