const hre = require("hardhat");
async function main() {
  const [admin, minter, rng, player] = await hre.ethers.getSigners();
  const F = await hre.ethers.getContractFactory("GameItems");
  const c = await F.deploy("Realm Legends Items","RLI","https://example.com/metadata/",admin.address,minter.address,rng.address);
  await c.waitForDeployment();
  console.log("name:", await c.name(), "symbol:", await c.symbol());
  console.log("uri(1):", await c.uri(1));
  console.log("royaltyInfo(1, 1 ETH):", await c.royaltyInfo(1, hre.ethers.parseEther("1")));
  console.log("contractURI:", JSON.stringify(await c.contractURI()));
  await (await c.configureToken(1,100,1,0)).wait();
  await (await c.configureToken(2,1000,2,0)).wait();
  await (await c.configureToken(3,500,32,0)).wait();
  await (await c.configureToken(4,500,4,0)).wait();
  await (await c.setListing(1, hre.ethers.parseEther("0.05"), true)).wait();
  // buy
  await (await c.connect(player).buyItem(1,1,{value: hre.ethers.parseEther("0.05")})).wait();
  console.log("player sword balance after buy:", await c.balanceOf(player.address,1));
  // overpay refund check via buy potion
  await (await c.setListing(2, hre.ethers.parseEther("0.01"), true)).wait();
  await (await c.connect(player).buyItem(2,1,{value: hre.ethers.parseEther("0.05")})).wait();
  console.log("player potion balance after overpay buy:", await c.balanceOf(player.address,2));
  // transfer + burn
  await (await c.connect(player).safeTransferFrom(player.address, admin.address, 2, 1, "0x")).wait();
  console.log("admin potion after transfer:", await c.balanceOf(admin.address,2));
  await (await c.connect(player).burn(player.address, 1, 1)).wait();
  console.log("player sword after burn:", await c.balanceOf(player.address,1));
  // unpack: mint crate to player, configure bundle, unpack
  await (await c.mintBatchItems(player.address,[3],[1],"0x")).wait();
  await (await c.configureBundle(3,[{tokenId:2,amount:2},{tokenId:4,amount:1}],0)).wait();
  await (await c.connect(player).unpackToken(3)).wait();
  console.log("after unpack potion/scale:", await c.balanceOf(player.address,2), await c.balanceOf(player.address,4));
  console.log("E2E OK");
}
main().catch(e=>{console.error(e);process.exit(1)});
