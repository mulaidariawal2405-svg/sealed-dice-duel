# Sealed Dice Duel

A confidential dice game on the Zama Protocol (FHEVM, Sepolia testnet).

**Zama Developer Program, Mainnet Season 5: Confidential Gaming.**
Program page: https://www.zama.org/post/zama-developer-program-mainnet-season-5-confidential-gaming
Submission form: https://forms.zama.org/zama-developer-program-mainnet-season-5-confidential-gaming
Prize pool: 5,000 cUSDT (1st 2,500 / 2nd 1,500 / 3rd 1,000). Deadline: **14 Dec 2026, 23:59 AOE**.

## The game

You duel the house with dice. Both dice are drawn **on-chain, encrypted**, and sealed in a
single transaction. Nobody can see either die, not even you, until the duel is revealed.
The winner is decided **while everything is still encrypted**. Then the dice are revealed
through the Zama Relayer and the result is verified on-chain with a KMS proof.

Why this only works with FHE: on a fully transparent chain both dice would be visible the
moment they are drawn, so a player who sees the house roll a 6 could refuse to play, and
the house could re-roll after seeing the player's die. Here the dice are fixed and
encrypted atomically, and the outcome is decided before anything is revealed.

## How a duel plays

1. **Roll** — `rollDuel()`. The contract draws your die and the house die with
   `FHE.randEuint8()` (on-chain encrypted randomness) and stores both as `euint8`
   ciphertexts. It computes the outcome on encrypted data with `FHE.gt` / `FHE.eq` /
   `FHE.select` (2 = win, 1 = tie, 0 = lose). Free to play, no stake.
2. **Reveal** — `revealDuel(duelId)`. Calls `FHE.makePubliclyDecryptable()` on both dice
   and the outcome. Only now can anyone decrypt them through the Zama Relayer.
3. **Finalize** — the frontend decrypts off-chain with the Relayer SDK (`publicDecrypt`)
   and calls `finalizeDuel(duelId, playerDie, houseDie, outcome, proof)`. The contract
   verifies the KMS proof with `FHE.checkSignatures()`, stores the plaintext result,
   and updates your on-chain stats (wins / losses / ties). A tampered value fails
   verification and the transaction reverts.

Your stats and the full duel history are readable on-chain (`playerStats`, `duels`,
`totalDuels`).

## Live deployment (Sepolia)

| Item | Value |
| --- | --- |
| Network | Sepolia testnet (chainId 11155111) |
| Contract | `SealedDiceDuel` — address: **TODO after deploy** |
| Frontend | https://mulaidariawal2405-svg.github.io/sealed-dice-duel/ (GitHub Pages, `gh-pages` branch) |
| Repo | https://github.com/mulaidariawal2405-svg/sealed-dice-duel |
| Deployer | fresh wallet created for this program only (see `keys/`, never committed) |

## Run it

### Prerequisites

- Node.js 20+, npm
- A wallet with Sepolia ETH for playing (testnet only, use a faucet)

### Install, compile, test

```bash
npm install
npx hardhat compile
npx hardhat test        # 7 tests, mock FHEVM: full round + proof-tamper rejection
```

### Deploy to Sepolia

```bash
# 1. Fund the deployer wallet with Sepolia ETH (faucet, e.g. https://faucets.chain.link/sepolia)
#    Deployer address: see keys/deployer.json (keep it secret)
# 2. Set the deployer mnemonic (stored in hardhat vars, not in the repo):
npx hardhat vars set MNEMONIC
# 3. Deploy (uses a public Sepolia RPC, no API key needed):
npx hardhat deploy --network sepolia
# 4. Put the deployed address into frontend/index.html (CONTRACT_ADDRESS),
#    then host the frontend/ folder (e.g. GitHub Pages).
```

### Play

Open the hosted frontend, connect a wallet on Sepolia, and play: **Roll → Reveal → Finalize**.
Reads use a public RPC, so the page loads stats and recent duels even before connecting.

## Project structure

```
.
├── contracts/SealedDiceDuel.sol   # the game contract (FHEVM, @fhevm/solidity 0.11)
├── test/SealedDiceDuel.ts         # 7 Hardhat tests (mock FHEVM)
├── deploy/deploy.ts               # hardhat-deploy script
├── frontend/
│   ├── index.html                 # static dApp: connect, roll, reveal, finalize, stats
│   └── abi.js                     # contract ABI (generated from artifacts)
├── docs/
│   ├── VIDEO_SCRIPT.md            # 3-minute video pitch script (for the human presenter)
│   └── X_POST.md                  # X post draft
├── hardhat.config.ts              # Sepolia via public RPC, no Infura key needed
└── keys/                          # deployer wallet (gitignored, never published)
```

## Honest limits

- Testnet game for points / bragging rights. No ETH or cUSDT is escrowed; duels are free.
- Dice are 1..6 via `FHE.rem(randEuint8(), 6) + 1`, the documented Zama pattern (the
  bounded form `randEuint8(6)` reverts because the bound must be a power of two).
  This introduces a tiny modulo bias: faces 1-4 have probability 43/256, faces 5-6
  have 42/256.
- `FHE.randEuint8()` is the Zama-provided on-chain randomness source. A host-supplied
  die would let the host know (and choose) the answer.

## Submission checklist (Season 5)

- [x] Smart contract (FHEVM, Sepolia)
- [x] Frontend (working dApp)
- [x] Clear documentation (this README)
- [ ] Deployed contract address on Sepolia (needs Sepolia ETH for the deployer)
- [ ] Frontend hosted on a public URL
- [ ] 3-minute video pitch (real person only, AI video/voice not accepted) — see `docs/VIDEO_SCRIPT.md`
- [ ] X post introducing the project — see `docs/X_POST.md`
- [ ] Submit via https://forms.zama.org/zama-developer-program-mainnet-season-5-confidential-gaming

## Resources

- Zama Protocol docs: https://docs.zama.org/protocol
- FHEVM Hardhat template: https://github.com/zama-ai/fhevm-hardhat-template
- Relayer SDK: https://www.npmjs.com/package/@zama-fhe/relayer-sdk

## License

MIT. See [LICENSE](LICENSE).
