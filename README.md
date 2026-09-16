# revocable-cliff-vesting

A compact Solidity vesting contract for issuer-funded grants that unlock after a cliff and can be revoked without taking already vested value from the beneficiary.

## Motivation

Token and equity grants often need a simple rule set: a fixed cliff, linear unlock after that cliff, and a way for the issuer to stop future exposure. This contract keeps that logic in one storage layout and one file, with no imports or external dependencies.

## Behavior

- `grant(beneficiary, amount)` creates a grant with a 90-day cliff and a 365-day linear schedule.
- `grantWithSchedule(...)` accepts explicit `start`, `cliff`, and `duration` values.
- `batchGrant(...)` creates several default grants in one transaction.
- `revoke(id)` returns the unvested amount to the issuer's accounting and leaves vested funds claimable.
- `claim(id)` pays only the vested, unclaimed amount to the beneficiary.
- `claimable(id)` and `vestedAmount(id)` are read-only helpers.
- The contract tracks grants in a mapping and indexes grant ids by beneficiary.
- The issuer is fixed at deployment and receives all administrative rights.

## Usage

```solidity
RevocableCliffVesting vesting = new RevocableCliffVesting();
vesting.grant(alice, 1_000 ether);
uint256 id = vesting.grantCount();
uint256 unlocked = vesting.claimable(id);
```

Fund the contract before claims are made. The default schedule uses `block.timestamp` at grant creation.

## Caveats

- The contract does not mint tokens or manage ERC-20 balances; it holds native value.
- Revocation does not claw back funds already withdrawn.
- A revoked grant keeps its vested remainder claimable by the beneficiary.
- Schedule validation requires `cliff >= start` and `cliff <= start + duration`.
- Beneficiaries must call `claim` themselves; there is no delegated claim path.

## Tests

```sh
./scripts/compile.sh
solc --bin --abi contracts/RevocableCliffVesting.sol
```
