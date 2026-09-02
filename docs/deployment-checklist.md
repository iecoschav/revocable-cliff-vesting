# Deployment checklist

## Before deployment

- Confirm the issuer address is the intended administrator.
- Decide whether default 90-day and 365-day schedule constants fit the grant policy.
- Verify that the contract will be funded with enough native value for all grants.
- Run the compiler against the target solc version, `0.8.20` or newer.

## Deployment

1. Deploy `RevocableCliffVesting` from the issuer account.
2. Record the deployed address and the constructor transaction.
3. Fund the contract through `receive` or a normal native transfer.
4. Create a small test grant and confirm `claimable` and `vestedAmount`.

## After deployment

- Publish the ABI and bytecode from `build/`.
- Confirm `issuer()` matches the expected administrator.
- Confirm `grantCount()` advances after each grant.
- Test `revoke` on a schedule that has not reached its cliff.
- Test `claim` before and after revocation.

## Operational limits

- The issuer cannot change the beneficiary of an existing grant.
- The issuer cannot recover funds already claimed.
- The contract has no upgrade path; deploy a new instance for policy changes.
