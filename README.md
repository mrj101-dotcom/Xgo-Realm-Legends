© 2026 Joel Garland / Xgo — All rights reserved. Do not copy, redistribute or use commercially without permission.

# Realm Legends — Upgraded Sale-Ready Contract, Multitask Token & 3D Automation Guide

A new, separate Xgo project. Original code and guides only — no plasma
contracts, smart-contracts library or the public plasma-contracts fork
were touched.

**Status: unaudited / educational only. Test on a testnet before any real
funds. No security or audit claims. No deployment, no real NFT sale.**
Full working ERC-1155 NFT: it mints, sells, transfers, burns, unpacks
and crafts on a local Hardhat network (verified end-to-end, see below)
and is ready for a testnet deploy. No mainnet deployment is configured.

## What is in here

| Path | What it is |
|---|---|
| `contracts/GameItems.sol` | ERC-1155 game-items contract — royalties, contract metadata, direct primary sales, bundles, multitask actions, partial-fail crafting |
| `test/GameItems.crafting.test.ts` | Hardhat test: partial-fail crafting & supply caps — **3 passing** |
| `scripts/deploy.js` | Hardhat deploy script: deploys, sets up all 5 items, listings, bundle, recipe |
| `scripts/e2e-check.js` | Local end-to-end check: buy, overpay refund, transfer, burn, unpack, royalties, uri |
| `web/index.html` | Single-file MetaMask mint/demo page (no build step) |
| `hardhat.config.ts` / `tsconfig.json` | Hardhat 2 + Toolbox setup (Solidity 0.8.26) |
| `examples/1.json`, `examples/3.json` | Metadata templates (image + looping `animation_url`, structured attributes, rarity framing) |
| `examples/contract.json` | Collection-level metadata template (ERC-7572) |
| `assets/manifest.json` | Single source of truth for the 5 example items |
| `scripts/generate-metadata.js` | Node script: manifest → `<tokenId>.json` + `contract.json` |
| `docs/3d-automation-guide.md` | Meshes → headless rendering → metadata → IPFS → contract sync |
| `docs/where-to-sell.md` | Where to sell, and the pre-listing checklist |
| `package.json` | OpenZeppelin contracts dependency (imported, not copied) |

## The contract — `contracts/GameItems.sol`

Solidity ^0.8.20, built on imported OpenZeppelin 5.4 contracts
(ERC-1155, ERC-1155 Supply / Burnable / Pausable, ERC-2981,
AccessControl, ReentrancyGuard). It compiles cleanly with solc 0.8.26
(`--bin --optimize`, exit 0, no errors or warnings; bytecode 33,582 bytes).

- **ERC-2981 royalties** — `_setDefaultRoyalty` in the constructor (5% to
  the treasury by default) plus public `setDefaultRoyalty`,
  `setTokenRoyalty`, `resetTokenRoyalty`, and `supportsInterface`.
- **ERC-7572 / OpenSea contract metadata** — `contractURI()` and
  `setContractURI`, emitting `ContractURIUpdated`.
- **Direct primary sales** — `SaleListing` struct, `setListing`, and
  `buyItem(uint256 id, uint256 amount)` with `whenNotPaused`,
  `nonReentrant`, `maxSupply` checks and overpayment refunds. Payment
  goes to the treasury.
- **Multi-complex tokens** — multi-ID ERC-1155 items, bundle/crate
  unpacking, stateful/evolving attributes (level / XP / charges per token
  id, `addXp`, `grantCharges`) and multi-utility roles (bitmask: weapon,
  consumable, crafting material, quest item, cosmetic, bundle).
- **`unpackToken(uint256 tokenId)`** — burns one bundle token if
  configured, mints/distributes child reward items, respecting each
  child's `maxSupply` and a per-user cooldown.
- **`executeTokenTask(uint256 tokenId, uint256 actionId)`** — consumes
  token copies and/or charges, enforces cooldowns, level and role gates,
  and emits `TokenTaskExecuted` so an off-chain game server can grant the
  perk or quest reward. No perk is granted on-chain.
- **Partial-fail crafting** — `setRecipe`, `craftWithVoucher` with an
  EIP-712 voucher (`RealmLegendsCrafting` v1, `CraftVoucher` struct)
  signed by the RNG signer. On success the full inputs are burned and
  the output is minted; on failure only the fail-burn amounts are
  burned. Enforces `maxSupply` (`ExceedsMaxSupply`), per-player
  cooldowns, nonce replay protection, expired vouchers
  (`VoucherExpired`) and wrong signers (`InvalidVoucher`), and emits
  `CraftResolved`. Constructor is now the 6-arg form the test uses:
  `(name, symbol, uri, admin, minter, rngSigner)`; the contract stores
  `name` / `symbol` and `rngSigner`, and the treasury defaults to the
  admin. `setMaxSupply` and `mintBatchItems` are public entry points.
- **Controls** — admin / operator / minter roles, pause/unpause, treasury
  setting, events for every action.

## Partial-fail crafting — test

```bash
npm install
npx hardhat test   # GameItems Partial-Fail Crafting & Supply Caps — 3 passing
```

- Burns partial inputs on failure (iron 12→10, feather 3→3, catalyst 3→2).
- Mints output and enforces maxSupply (2 swords max; the 3rd craft reverts `ExceedsMaxSupply`).
- Rejects expired vouchers (`VoucherExpired`) and wrong signers (`InvalidVoucher`).

## Full working NFT — deploy + web demo

```bash
# 1. Install + test
npm install
npx hardhat test

# 2. Deploy on the local Hardhat network (deploys + sets up everything)
npx hardhat run scripts/deploy.js
#    Deployed to 0x5FbDB2315678afecb367f032d93F642f64180aa3 on chain 31337
#    (fresh runs on a new network give a new address; see out/deployment.json)
#    For a testnet, add the network in hardhat.config.ts first — no mainnet.

# 3. End-to-end check (buy, overpay refund, transfer, burn, unpack, royalties, uri)
npx hardhat run scripts/e2e-check.js

# 4. Web demo: open web/index.html in a browser with MetaMask, paste the
#    deployed address, connect, and mint / buy / unpack. Crafting needs a
#    voucher signed by the RNG signer — paste voucher JSON + signature in the page.
```

End-to-end check verified on the local network: `name`/`symbol` read
back, `uri(1)` returns the base URI (clients substitute `{id}` as usual
for ERC-1155), `royaltyInfo(1, 1 ETH)` returns 5% to the treasury,
`buyItem` mints and refunds overpayment, `safeTransferFrom` moves items,
`burn` burns, and `unpackToken` on a Realm Crate mints 2× Potion + 1×
Dragon Scale. The deploy script also mints starter items to the deployer
and writes `out/deployment.json`.

## Example items (token ids)

| Id | Item | Rarity | Type |
|---|---|---|---|
| 1 | Ember Sword | Epic | Weapon |
| 2 | Healing Potion | Common | Consumable |
| 3 | Realm Crate | Rare | Bundle (unpacks to 2× Potion + 1× Dragon Scale) |
| 4 | Dragon Scale | Legendary | Crafting Material |
| 5 | Phoenix Feather | Legendary | Quest Item |

## Quick start

```bash
# 1. Install dependencies (OpenZeppelin, imported by the contract)
npm install

# 2. Run the tests
npx hardhat test

# 3. Deploy locally (full working NFT, all 5 items + listings + bundle + recipe)
npx hardhat run scripts/deploy.js

# 4. Generate metadata from the manifest
node scripts/generate-metadata.js
#    then: node scripts/generate-metadata.js assets/manifest.json out/metadata ipfs://YOUR_CID

# 5. Deploy on a TESTNET first (add the network in hardhat.config.ts), then:
#    setBaseURI("ipfs://<cid>/{id}.json")
#    setContractURI("ipfs://<cid>/contract.json")
#    configureToken / setListing / configureBundle / configureAction per item
```

See `docs/3d-automation-guide.md` for the full mesh → render → metadata
→ IPFS → sync pipeline, and `docs/where-to-sell.md` for where to list and
the checklist to run before you list anything.

## Limits — read before you use this

- Unaudited, educational only. Get an independent audit and test on a
  testnet before any real funds or real sale.
- Metadata uses `ipfs://REPLACE_WITH_CID` placeholders and
  `https://example.com` links — replace them with your real pinned CID
  and domain before use. The fee recipient in `examples/contract.json`
  is the zero address — replace it.
- `executeTokenTask` records an action on-chain; the game server grants
  the perk. The contract alone does not deliver game rewards.
- Crafting needs a voucher signed by the RNG signer. The deploy script
  uses the deployer as the RNG signer for local testing only — on a
  testnet use a separate server key and call `setRngSigner()`.
- No deployment, no real NFT sale, and no marketplace affiliation is
  included or implied.

## Contribute

Want to help add to this project? See [CONTRIBUTING.md](CONTRIBUTING.md). Contributions are welcome via pull request and are licensed to Joel Garland / Xgo — see CONTRIBUTING.md for details.
