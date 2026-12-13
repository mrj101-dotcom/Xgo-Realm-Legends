/**
 * Realm Legends — deploy script (Hardhat)
 *
 * Deploys GameItems with the 6-arg constructor, then sets up the 5 items
 * from assets/manifest.json, listings, the Realm Crate bundle and a
 * crafting recipe — so the result is a full working ERC-1155 NFT token,
 * ready to use on a local Hardhat network or a testnet.
 *
 * Usage:
 *   npx hardhat run scripts/deploy.js                 # local Hardhat network
 *   npx hardhat run scripts/deploy.js --network localhost
 *   npx hardhat run scripts/deploy.js --network sepolia   # testnet only, see hardhat.config.ts
 *
 * UNAUDITED / EDUCATIONAL ONLY. Testnet before any real funds.
 * No mainnet deployment. No real sale. The deployer is used as the RNG
 * signer here for local testing only — on a testnet, use a separate
 * server key and call setRngSigner() with it.
 */
const fs = require("fs");
const path = require("path");
const hre = require("hardhat");

const ROLE_BY_TYPE = {
  Weapon: 1,
  Consumable: 2,
  "Crafting Material": 4,
  "Quest Item": 8,
  Cosmetic: 16,
  Bundle: 32,
};

// Demo / testnet prices only — change before any real use.
const PRICE_ETH = { 1: "0.05", 2: "0.01", 3: "0.03", 4: "0.02", 5: "0.02" };
const MAX_SUPPLY = { 1: 100, 2: 1000, 3: 500, 4: 500, 5: 500 };

async function main() {
  const [deployer] = await hre.ethers.getSigners();
  const network = await hre.ethers.provider.getNetwork();
  console.log(`Deploying with ${deployer.address} on chain ${network.chainId}`);

  const manifest = JSON.parse(
    fs.readFileSync(path.join(__dirname, "..", "assets", "manifest.json"), "utf8")
  );

  const Factory = await hre.ethers.getContractFactory("GameItems");
  const contract = await Factory.deploy(
    "Realm Legends Items",
    "RLI",
    "https://example.com/metadata/",
    deployer.address,
    deployer.address,
    deployer.address // RNG signer — local demo only, see header
  );
  await contract.waitForDeployment();
  const address = await contract.getAddress();
  console.log(`GameItems deployed to: ${address}`);

  // 1. Configure the 5 manifest items + listings.
  for (const item of manifest.items) {
    const role = ROLE_BY_TYPE[item.type] || 0;
    await (await contract.configureToken(item.token_id, MAX_SUPPLY[item.token_id] || 0, role, 0)).wait();
    const price = hre.ethers.parseEther(PRICE_ETH[item.token_id] || "0.01");
    await (await contract.setListing(item.token_id, price, true)).wait();
    console.log(`  #${item.token_id} ${item.name} — role ${role}, max ${MAX_SUPPLY[item.token_id]}, ${PRICE_ETH[item.token_id]} ETH`);
  }

  // 2. Realm Crate bundle: unpacks to 2x Potion + 1x Dragon Scale.
  const crate = manifest.items.find((i) => i.bundle_children);
  if (crate) {
    await (
      await contract.configureBundle(
        crate.token_id,
        crate.bundle_children.map((c) => ({ tokenId: c.token_id, amount: c.amount })),
        3600
      )
    ).wait();
    console.log(`  Bundle configured for #${crate.token_id} ${crate.name}`);
  }

  // 3. Crafting recipe 1: 2x Dragon Scale + 1x Phoenix Feather -> 1x Ember Sword.
  //    On failure only 1x Dragon Scale is burned (partial-fail).
  await (
    await contract.setRecipe(1, [4, 5], [2, 1], [1, 0], 1, 1, 600, true, true)
  ).wait();
  console.log("  Recipe 1 set: 2x Dragon Scale + 1x Phoenix Feather -> Ember Sword");

  // 4. Starter items for the deployer (demo / testing only).
  await (
    await contract.mintBatchItems(deployer.address, [2, 3, 4, 5], [10, 2, 5, 5], "0x")
  ).wait();
  console.log("  Starter items minted to deployer: 10x Potion, 2x Crate, 5x Scale, 5x Feather");

  // 5. Save the deployment for the web page.
  const outDir = path.join(__dirname, "..", "out");
  fs.mkdirSync(outDir, { recursive: true });
  const deployment = {
    address,
    chainId: Number(network.chainId),
    name: "Realm Legends Items",
    symbol: "RLI",
    deployer: deployer.address,
    network: hre.network.name,
    note: "Unaudited / educational only. Testnet before any real funds.",
  };
  fs.writeFileSync(path.join(outDir, "deployment.json"), JSON.stringify(deployment, null, 2) + "\n");
  console.log(`\nDeployment saved to out/deployment.json`);
  console.log(`\nNext steps:`);
  console.log(`  1. Copy the address into web/index.html (or paste it in the page).`);
  console.log(`  2. Generate + pin metadata: node scripts/generate-metadata.js`);
  console.log(`     then setBaseURI("ipfs://<cid>/{id}.json") and setContractURI("ipfs://<cid>/contract.json").`);
  console.log(`  3. Open web/index.html in a browser with MetaMask, connect, and mint / buy / unpack.`);
  console.log(`  4. Crafting needs a voucher signed by the RNG signer — see README.md.`);
}

main().catch((err) => {
  console.error(err);
  process.exitCode = 1;
});
