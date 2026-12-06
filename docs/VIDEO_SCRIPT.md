# Video pitch script — Sealed Dice Duel (3 minutes, real-person pitch)

For the Zama Developer Program Season 5 submission. Record yourself presenting (phone
camera is fine). Do NOT use AI-generated video or voice — Zama rejects it.
Target length: ~2:45–3:00. Read at a natural pace, show the demo on screen while you talk.

---

## 0:00–0:20 — Hook

"Every on-chain game has the same problem: everything is public. Every hand, every bet,
every roll, every winner is visible to anyone who looks.

I built Sealed Dice Duel, a dice game on the Zama Protocol where that problem disappears.
Both dice are sealed, encrypted, until the duel is over."

## 0:20–1:00 — The game (show the frontend)

"This is the game. I connect my wallet on Sepolia, and I roll. In one transaction the
contract draws two dice with on-chain encrypted randomness: one for me, one for the house.

Look: both dice show question marks. Nobody can see them. Not me, not the house, not
anyone reading the chain. They are FHE ciphertexts, stored encrypted on-chain.

And here is the key part: the winner is already decided. The contract compares the two
dice while everything is still encrypted, using FHE greater-than and equals. The outcome
is an encrypted value too. The contract never sees a plaintext die."

## 1:00–1:40 — Reveal and verify (click Reveal, then Finalize on screen)

"Now I reveal. The contract marks the dice publicly decryptable, and only now can the
Relayer decrypt them. My browser decrypts them off-chain and submits the values back
with a KMS proof.

The contract verifies that proof on-chain. If I tried to lie about the dice, the
transaction would revert. So the result you see here is cryptographically guaranteed:
I rolled a [X], the house rolled a [Y], and I [won / lost / tied].

My stats update on-chain: wins, losses, ties, and the full duel history is public."

## 1:40–2:20 — Why FHE matters

"Why does this need FHE? On a transparent chain, a sealed dice duel is impossible.
Both dice would be visible the moment they are drawn. A player who sees the house roll
a six could just refuse to play. The house could re-roll after seeing the player's die.

Here, both dice are drawn in one atomic transaction, fixed and encrypted immediately,
and the outcome is decided before anything is revealed. The reveal is a separate step
that only happens after the round is settled. That is the whole game, and it only works
because the state stays encrypted."

## 2:20–2:50 — What is built, and the ask

"The game is live on Sepolia testnet: a smart contract, a working frontend, and an
on-chain leaderboard. It is free to play, no real money involved, just points and
bragging rights.

Links are in the description: play it yourself, read the code, and check the contract
on Etherscan. Thank you."

---

## Recording checklist

- [ ] Show your face on camera at the start (real-person pitch)
- [ ] Screen-record the live demo: connect wallet, Roll, Reveal, Finalize
- [ ] Say the actual dice values when they reveal (replace [X] / [Y] with what you rolled)
- [ ] Keep it under 3 minutes
- [ ] Upload to YouTube (unlisted is fine) and put the link in the submission form
