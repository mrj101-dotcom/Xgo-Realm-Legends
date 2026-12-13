© 2026 Joel Garland / Xgo — All rights reserved. Do not copy, redistribute or use commercially without permission.

# Realm Legends — Index

New separate project in `~/workspace/realm-legends/`. Original Xgo code.
Unaudited / educational only. Testnet before any real funds. No deployment,
no real NFT sale.

## Contract

- `contracts/GameItems.sol` — ERC-1155, ERC-2981 royalties, ERC-7572
  `contractURI`, direct primary sales (`setListing`, `buyItem`), bundle
  unpacking (`unpackToken`), multitask actions (`executeTokenTask`),
  stateful attributes (level / XP / charges), multi-utility roles,
  pause, roles, events, plus partial-fail crafting (`setRecipe`,
  `craftWithVoucher`, EIP-712 `CraftVoucher`, `ExceedsMaxSupply` /
  `VoucherExpired` / `InvalidVoucher`). 6-arg constructor
  `(name, symbol, uri, admin, minter, rngSigner)`. Solidity ^0.8.20,
  OpenZeppelin 5.4 imports. Compile: Hardhat, Solidity 0.8.26, 33 files.

## Tests — 3 passing

- `test/GameItems.crafting.test.ts` — "GameItems Partial-Fail Crafting
  & Supply Caps" (Joel's test, only `mport` → `import` fixed):
  partial-fail burn, maxSupply enforcement, expired/wrong-signer
  vouchers. Run: `npx hardhat test`.
- `scripts/e2e-check.js` — local end-to-end check: buy, overpay refund,
  transfer, burn, unpack, royalties, `uri`. Run:
  `npx hardhat run scripts/e2e-check.js`.

## Deploy + web demo (full working NFT)

- `scripts/deploy.js` — deploys with the 6-arg constructor, configures
  all 5 manifest items, listings (0.05 / 0.01 / 0.03 / 0.02 / 0.02 ETH
  demo prices), the Realm Crate bundle, crafting recipe 1 (2× Dragon
  Scale + 1× Phoenix Feather → Ember Sword), starter items, and writes
  `out/deployment.json`. Run: `npx hardhat run scripts/deploy.js`.
  Local deploy verified at 0x5FbDB2315678afecb367f032d93F642f64180aa3
  (chain 31337; fresh runs give a new address).
- `web/index.html` — single-file MetaMask mint/demo page (no build
  step): connect, paste the deployed address, view the 5 items and
  balances, buy, unpack a crate, craft with a pasted signed voucher.
  Needs a deployed contract + MetaMask; testnet only, no mainnet.
- `hardhat.config.ts`, `tsconfig.json` — Hardhat 2 + Toolbox setup.
- `.gitignore` — node_modules / artifacts / cache / deployment output.

## Metadata & assets

- `examples/1.json` — Ember Sword metadata template (image + looping
  `animation_url`, structured attributes, Epic rarity framing).
- `examples/3.json` — Realm Crate metadata template (bundle children listed).
- `examples/contract.json` — Collection-level metadata template.
- `assets/manifest.json` — 5 items (ids 1–5), the single source of truth.
- `out/metadata/` — Generated output from `scripts/generate-metadata.js`
  (5 token files + `contract.json`); regenerate after editing the manifest.

## Scripts

- `scripts/generate-metadata.js` — Node, no dependencies. Reads
  `assets/manifest.json`, writes `<tokenId>.json` + `contract.json`.
  Usage: `node scripts/generate-metadata.js [manifest] [outDir] [baseUri]`.
  No IPFS upload — prints the pin commands to run.

## Docs

- `docs/3d-automation-guide.md` — Meshes + manifest → headless Blender
  batch rendering → metadata generation → IPFS pinning → contract sync.
- `docs/where-to-sell.md` — Multi-chain/EVM marketplaces (OpenSea,
  Rarible, Blur), gaming/specialised platforms, pre-listing checklist
  (chain ID, `uri(id)`, IPFS/Arweave metadata, `setApprovalForAll`,
  URLs/approvals).

## Example items

1. Ember Sword — Epic weapon. 2. Healing Potion — Common consumable.
3. Realm Crate — Rare bundle (2× Potion + 1× Dragon Scale).
4. Dragon Scale — Legendary crafting material.
5. Phoenix Feather — Legendary quest item.
