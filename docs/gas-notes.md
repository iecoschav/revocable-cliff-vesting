# Gas and storage notes

The contract keeps one `Grant` struct per grant id in a mapping. The struct is ordered to keep the address and three uint64 fields together in one 256-bit slot where possible.

## Layout

- `beneficiary` (20 bytes)
- `start` (8 bytes)
- `cliff` (8 bytes)
- `duration` (8 bytes)
- `total` (16 bytes)
- `withdrawn` (16 bytes)
- `revoked` (1 byte)

The compiler packs `beneficiary`, `start`, `cliff`, and `duration` into one slot. `total` and `withdrawn` share the next slot. `revoked` starts a new slot.

## Claim path

`claim` reads the grant once, updates `withdrawn`, then transfers native value. The transfer is the largest cost and is unavoidable. The `claimable` view is intended for off-chain checks and does not write storage.

## Batch grants

`batchGrant` writes one grant per beneficiary plus one index entry. The index entry is needed for `grantsFor`; remove it if beneficiary-side enumeration is not required.

## Revocation

`revoke` reads the current vested amount and overwrites `total` with that value. It does not delete the grant, so the beneficiary can still claim the vested remainder.
