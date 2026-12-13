# Realm Legends — Where to Sell NFT Tokens

Where a Realm Legends ERC-1155 collection can be listed, and what to check
before you list it. This is general guidance in our own words, not
affiliation with any marketplace, and not financial advice. Always check a
marketplace's current chain and token-standard support before you rely on
it — support changes, and a listing on the wrong chain will not sell.

## 1. Multi-chain and EVM marketplaces (ERC-721 / ERC-1155)

The large general marketplaces that support ERC-1155 tokens are the first
place most collections are listed. The well-known examples are OpenSea,
Rarible and Blur. Which of them works for you depends on the chain you
deployed on and whether that marketplace supports ERC-1155 on that chain —
do not assume a marketplace that lists ERC-721 on a chain also lists
ERC-1155 there. Check the marketplace's supported-chains page for your
chain first, and confirm the token standard it accepts.

GameItems is an ERC-1155 contract, so it fits marketplaces that accept
ERC-1155. If a marketplace only accepts ERC-721, this contract does not
fit it as-is.

## 2. Gaming and specialised platforms

Beyond the general marketplaces, there are game-focused hubs, layer-2
marketplaces and direct storefronts:

- **Game hubs** — marketplaces built around games, where players expect
  items, bundles and consumables rather than one-off art.
- **Layer-2 marketplaces** — marketplaces on the layer-2 network your
  game actually runs on, where fees are lower and players already hold
  funds. List where your players are, not where the headline volume is.
- **Direct in-game / web storefronts** — selling from your own site or
  inside the game, using the contract's own `buyItem` primary sale. This
  keeps the most control, but you have to bring the players yourself.

A mix is normal: primary sales from your own storefront, secondary sales
on a general marketplace.

## 3. Checklist before listing

Work through this for every marketplace, every time — a missed step is
the usual reason a listing shows a broken image or cannot be bought.

- [ ] **Chain ID matches.** The contract is deployed on the chain you
  are listing on, and the marketplace is set to that same chain.
- [ ] **`uri(id)` resolves.** Call `uri()` for every token id and open
  the result. Every id must return valid JSON.
- [ ] **Metadata is pinned.** Images and `animation_url` files live on
  IPFS or Arweave under a stable CID, not on a personal computer or a
  link that can expire. Re-pin after any metadata change.
- [ ] **Royalties are set.** `royaltyInfo` returns the recipient and
  percentage you expect (default in GameItems is 5% to the treasury).
  Confirm the marketplace honours ERC-2981 royalties — not all of them do.
- [ ] **Contract metadata is set.** `contractURI()` returns the pinned
  `contract.json` (ERC-7572), so the collection page shows the right
  name, image and description.
- [ ] **Approvals are correct.** If the marketplace needs to move tokens
  on a seller's behalf, the seller must call `setApprovalForAll` for
  that marketplace's conduit / transfer contract — and only for the
  marketplace they actually use. Check the approval address on the
  marketplace's own documentation, never from a random link.
- [ ] **URLs and approvals verified.** Open every URL the listing shows
  and confirm it is yours. Revoke approvals you no longer use.
- [ ] **Listings match the contract.** Price, max supply, bundle
  contents and action costs on the listing match `listings`,
  `tokenConfigs` and `bundleChildren` on-chain.
- [ ] **Testnet first.** List a test item on the testnet version of the
  marketplace before any real listing, and buy it yourself to prove the
  whole flow works.

## What not to do

- Do not list on a marketplace you have not verified supports your chain
  and ERC-1155.
- Do not promise a perk, quest reward or future item the contract and
  game do not actually deliver.
- Do not share a private key or a seed phrase with any marketplace, buyer
  or "support" account — a real marketplace never asks for one.
