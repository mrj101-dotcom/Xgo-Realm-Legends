import { expect } from "chai";
import { ethers } from "hardhat";
import { time } from "@nomicfoundation/hardhat-network-helpers";

describe("GameItems Partial-Fail Crafting & Supply Caps", function () {
  const RECIPE_ID = 1n,
    IRON_ID = 10n,
    FEATHER_ID = 11n,
    CATALYST_ID = 12n,
    SWORD_ID = 100n;
  const INPUT_IDS = [IRON_ID, FEATHER_ID, CATALYST_ID];
  const INPUT_AMOUNTS = [4n, 1n, 1n];
  const FAIL_BURN_AMOUNTS = [2n, 0n, 1n];
  const OUTPUT_AMOUNT = 1n,
    COOLDOWN = 600n,
    MAX_SUPPLY = 2n;

  let contract: any, admin: any, minter: any, rngSigner: any, player: any, otherUser: any, chainId: bigint;

  async function signVoucher(signer: any, voucher: any) {
    return signer.signTypedData(
      {
        name: "RealmLegendsCrafting",
        version: "1",
        chainId,
        verifyingContract: await contract.getAddress(),
      },
      {
        CraftVoucher: [
          { name: "player", type: "address" },
          { name: "recipeId", type: "uint256" },
          { name: "success", type: "bool" },
          { name: "nonce", type: "uint256" },
          { name: "deadline", type: "uint256" },
        ],
      },
      voucher
    );
  }

  beforeEach(async function () {
    [admin, minter, rngSigner, player, otherUser] = await ethers.getSigners();
    chainId = (await ethers.provider.getNetwork()).chainId;
    const Factory = await ethers.getContractFactory("GameItems");
    contract = await Factory.deploy(
      "Realm Legends Items",
      "RLI",
      "https://example.com/metadata/",
      admin.address,
      minter.address,
      rngSigner.address
    );
    await contract.waitForDeployment();
    await contract.connect(admin).setMaxSupply(SWORD_ID, MAX_SUPPLY);
    await contract
      .connect(admin)
      .setRecipe(
        RECIPE_ID,
        INPUT_IDS,
        INPUT_AMOUNTS,
        FAIL_BURN_AMOUNTS,
        SWORD_ID,
        OUTPUT_AMOUNT,
        COOLDOWN,
        true,
        true
      );
    await contract
      .connect(minter)
      .mintBatchItems(player.address, INPUT_IDS, [12n, 3n, 3n], "0x");
  });

  it("burns partial inputs on failure", async function () {
    const v = {
      player: player.address,
      recipeId: RECIPE_ID,
      success: false,
      nonce: 1n,
      deadline: BigInt(await time.latest()) + 300n,
    };
    await expect(contract.connect(player).craftWithVoucher(v, await signVoucher(rngSigner, v)))
      .to.emit(contract, "CraftResolved")
      .withArgs(player.address, RECIPE_ID, 1n, false, SWORD_ID, 0n);
    expect(await contract.balanceOf(player.address, IRON_ID)).to.equal(10n);
    expect(await contract.balanceOf(player.address, FEATHER_ID)).to.equal(3n);
    expect(await contract.balanceOf(player.address, CATALYST_ID)).to.equal(2n);
  });

  it("mints output and enforces maxSupply", async function () {
    const v1 = {
      player: player.address,
      recipeId: RECIPE_ID,
      success: true,
      nonce: 10n,
      deadline: BigInt(await time.latest()) + 300n,
    };
    await contract.connect(player).craftWithVoucher(v1, await signVoucher(rngSigner, v1));
    await time.increase(COOLDOWN + 1n);
    const v2 = {
      player: player.address,
      recipeId: RECIPE_ID,
      success: true,
      nonce: 11n,
      deadline: BigInt(await time.latest()) + 300n,
    };
    await contract.connect(player).craftWithVoucher(v2, await signVoucher(rngSigner, v2));
    await time.increase(COOLDOWN + 1n);
    const v3 = {
      player: player.address,
      recipeId: RECIPE_ID,
      success: true,
      nonce: 12n,
      deadline: BigInt(await time.latest()) + 300n,
    };
    await expect(contract.connect(player).craftWithVoucher(v3, await signVoucher(rngSigner, v3))).to.be.revertedWithCustomError(
      contract,
      "ExceedsMaxSupply"
    );
  });

  it("rejects expired vouchers and wrong signer", async function () {
    const exp = {
      player: player.address,
      recipeId: RECIPE_ID,
      success: true,
      nonce: 30n,
      deadline: BigInt(await time.latest()) + 60n,
    };
    const sig = await signVoucher(rngSigner, exp);
    await time.increase(61n);
    await expect(contract.connect(player).craftWithVoucher(exp, sig)).to.be.revertedWithCustomError(
      contract,
      "VoucherExpired"
    );
    const bad = {
      player: player.address,
      recipeId: RECIPE_ID,
      success: true,
      nonce: 33n,
      deadline: BigInt(await time.latest()) + 300n,
    };
    await expect(
      contract.connect(player).craftWithVoucher(bad, await signVoucher(otherUser, bad))
    ).to.be.revertedWithCustomError(contract, "InvalidVoucher");
  });
});
