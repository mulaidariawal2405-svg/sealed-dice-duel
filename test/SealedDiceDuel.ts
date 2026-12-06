import { HardhatEthersSigner } from "@nomicfoundation/hardhat-ethers/signers";
import { ethers, fhevm } from "hardhat";
import { SealedDiceDuel, SealedDiceDuel__factory } from "../types";
import { expect } from "chai";

type Signers = {
  deployer: HardhatEthersSigner;
  alice: HardhatEthersSigner;
  bob: HardhatEthersSigner;
};

async function deployFixture() {
  const factory = (await ethers.getContractFactory("SealedDiceDuel")) as SealedDiceDuel__factory;
  const contract = (await factory.deploy()) as SealedDiceDuel;
  const contractAddress = await contract.getAddress();
  return { contract, contractAddress };
}

describe("SealedDiceDuel", function () {
  let signers: Signers;
  let contract: SealedDiceDuel;
  let contractAddress: string;

  before(async function () {
    const ethSigners: HardhatEthersSigner[] = await ethers.getSigners();
    signers = { deployer: ethSigners[0], alice: ethSigners[1], bob: ethSigners[2] };
  });

  beforeEach(async function () {
    if (!fhevm.isMock) {
      console.warn(`This test suite cannot run on Sepolia Testnet`);
      this.skip();
    }
    ({ contract, contractAddress } = await deployFixture());
  });

  it("rolls a duel: dice sealed, outcome computed on encrypted data", async function () {
    const tx = await contract.connect(signers.alice).rollDuel();
    const receipt = await tx.wait();
    expect(receipt).to.not.be.null;

    const duelId = 0;
    const duel = await contract.duels(duelId);
    expect(duel.player).to.eq(signers.alice.address);
    expect(duel.state).to.eq(0); // Rolled
    expect(duel.playerDie).to.eq(0); // not revealed yet
    expect(duel.houseDie).to.eq(0);
    expect(duel.outcome).to.eq(0);
    expect(await contract.totalDuels()).to.eq(1);

    // The handles exist but reveal nothing (ciphertexts, not numbers).
    const playerDieHandle = await contract.getPlayerDie(duelId);
    const houseDieHandle = await contract.getHouseDie(duelId);
    const outcomeHandle = await contract.getOutcome(duelId);
    expect(playerDieHandle).to.not.eq(ethers.ZeroHash);
    expect(houseDieHandle).to.not.eq(ethers.ZeroHash);
    expect(outcomeHandle).to.not.eq(ethers.ZeroHash);
  });

  it("full round: roll -> reveal -> publicDecrypt -> finalize, stats updated", async function () {
    await (await contract.connect(signers.alice).rollDuel()).wait();
    const duelId = 0;

    const txReveal = await contract.connect(signers.bob).revealDuel(duelId);
    await txReveal.wait();
    expect((await contract.duels(duelId)).state).to.eq(1); // Revealed

    const playerDieHandle = await contract.getPlayerDie(duelId);
    const houseDieHandle = await contract.getHouseDie(duelId);
    const outcomeHandle = await contract.getOutcome(duelId);

    const results = await fhevm.publicDecrypt([playerDieHandle, houseDieHandle, outcomeHandle]);
    const playerDie = Number(results.clearValues[playerDieHandle]);
    const houseDie = Number(results.clearValues[houseDieHandle]);
    const outcome = Number(results.clearValues[outcomeHandle]);

    expect(playerDie).to.be.within(1, 6);
    expect(houseDie).to.be.within(1, 6);
    expect(outcome).to.be.within(0, 2);
    // Outcome must match the dice.
    const expected = playerDie > houseDie ? 2 : playerDie === houseDie ? 1 : 0;
    expect(outcome).to.eq(expected);

    const txFinalize = await contract
      .connect(signers.bob)
      .finalizeDuel(duelId, playerDie, houseDie, outcome, results.decryptionProof);
    await txFinalize.wait();

    const duel = await contract.duels(duelId);
    expect(duel.state).to.eq(2); // Finalized
    expect(duel.playerDie).to.eq(playerDie);
    expect(duel.houseDie).to.eq(houseDie);
    expect(duel.outcome).to.eq(outcome);

    const stats = await contract.playerStats(signers.alice.address);
    expect(stats.played).to.eq(1);
    expect(stats.wins + stats.losses + stats.ties).to.eq(1);
    if (outcome === 2) expect(stats.wins).to.eq(1);
    if (outcome === 1) expect(stats.ties).to.eq(1);
    if (outcome === 0) expect(stats.losses).to.eq(1);
  });

  it("reveal of a nonexistent duel reverts", async function () {
    await expect(contract.revealDuel(99)).to.be.revertedWith("Duel does not exist");
  });

  it("finalize before reveal reverts", async function () {
    await (await contract.connect(signers.alice).rollDuel()).wait();
    await expect(
      contract.finalizeDuel(0, 3, 4, 0, "0x"),
    ).to.be.revertedWith("Duel not revealed");
  });

  it("double reveal reverts", async function () {
    await (await contract.connect(signers.alice).rollDuel()).wait();
    await (await contract.revealDuel(0)).wait();
    await expect(contract.revealDuel(0)).to.be.revertedWith("Duel not in Rolled state");
  });

  it("finalize with tampered values reverts (bad proof)", async function () {
    await (await contract.connect(signers.alice).rollDuel()).wait();
    await (await contract.revealDuel(0)).wait();

    const playerDieHandle = await contract.getPlayerDie(0);
    const houseDieHandle = await contract.getHouseDie(0);
    const outcomeHandle = await contract.getOutcome(0);
    const results = await fhevm.publicDecrypt([playerDieHandle, houseDieHandle, outcomeHandle]);
    const playerDie = Number(results.clearValues[playerDieHandle]);
    const houseDie = Number(results.clearValues[houseDieHandle]);
    const outcome = Number(results.clearValues[outcomeHandle]);

    // Tamper with one die: the KMS proof must not verify.
    const tamperedDie = playerDie === 6 ? 1 : playerDie + 1;
    await expect(
      contract.finalizeDuel(0, tamperedDie, houseDie, outcome, results.decryptionProof),
    ).to.be.reverted;
  });

  it("two players can duel independently", async function () {
    await (await contract.connect(signers.alice).rollDuel()).wait();
    await (await contract.connect(signers.bob).rollDuel()).wait();
    expect(await contract.totalDuels()).to.eq(2);
    expect((await contract.duels(0)).player).to.eq(signers.alice.address);
    expect((await contract.duels(1)).player).to.eq(signers.bob.address);
    const players = await contract.getPlayers();
    expect(players).to.have.lengthOf(2);
  });
});
