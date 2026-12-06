# X post draft — Sealed Dice Duel

Post from @junethyurimbhi after the contract is deployed and the video is recorded.
Replace the [placeholders] with the real links first.

---

## Option A — single post

🎲 Sealed Dice Duel is live on Sepolia!

A confidential dice game built on @zama_fhe FHEVM: both dice are drawn on-chain, encrypted, and sealed. Nobody can see them until the duel is revealed, and the winner is decided while everything is still encrypted.

Play it: https://mulaidariawal2405-svg.github.io/sealed-dice-duel/
Code: https://github.com/mulaidariawal2405-svg/sealed-dice-duel
Video: [YOUTUBE URL]

Built for the Zama Developer Program Season 5: Confidential Gaming. 5,000 cUSDT prize pool, submissions close Dec 14.

## Option B — short thread (if you prefer a thread)

1/ 🎲 I built Sealed Dice Duel, a confidential dice game on @zama_fhe FHEVM for the Zama Developer Program Season 5.

On a transparent chain, a sealed dice duel is impossible: both dice would be visible the moment they are drawn. So I sealed them with FHE.

2/ How it plays:
→ Roll: the contract draws your die and the house die with on-chain encrypted randomness. Both are ciphertexts. Nobody can see them.
→ The winner is computed on encrypted data.
→ Reveal: the dice become decryptable only after the round is settled.
→ Finalize: the KMS proof is verified on-chain. Lie about the dice and the tx reverts.

3/ Live on Sepolia testnet, free to play. Try it, read the code, check the contract on Etherscan:
🎮 Demo: https://mulaidariawal2405-svg.github.io/sealed-dice-duel/
💻 Code: https://github.com/mulaidariawal2405-svg/sealed-dice-duel
🎥 Video: [YOUTUBE URL]

---

## Checklist before posting

- [ ] Contract deployed on Sepolia (fill the real address in the demo + repo README)
- [ ] Frontend hosted on a public URL (fill [DEMO URL])
- [ ] Repo pushed to GitHub (fill [GITHUB REPO URL])
- [ ] Video uploaded (fill [YOUTUBE URL])
