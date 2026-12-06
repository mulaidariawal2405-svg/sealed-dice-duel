// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { FHE, euint8, ebool } from "@fhevm/solidity/lib/FHE.sol";
import { ZamaEthereumConfig } from "@fhevm/solidity/config/ZamaConfig.sol";

/// @title Sealed Dice Duel - a confidential dice game on Zama FHEVM
/// @author davinci (sukro)
/// @notice Zama Developer Program Mainnet Season 5 - Confidential Gaming.
///
/// HOW A DUEL PLAYS
/// ----------------
/// 1. Anyone calls rollDuel(). The contract draws TWO dice on-chain with
///    FHE.randEuint8() - one for the player, one for the house - and stores
///    both as euint8 ciphertexts. Nobody can see either die: not the player,
///    not the house, not anyone reading the chain. The dice are sealed.
/// 2. The winner is computed ON ENCRYPTED DATA, inside the contract, with
///    FHE.gt / FHE.eq / FHE.select. The outcome (0 = lose, 1 = tie, 2 = win)
///    is itself an euint8 ciphertext. The contract never branches on a
///    plaintext die, so no information leaks through gas, events, or return
///    values.
/// 3. Anyone calls revealDuel(duelId). That calls FHE.makePubliclyDecryptable()
///    on the two dice and the outcome. Only now - and only now - can anyone
///    decrypt them through the Zama Relayer.
/// 4. The frontend decrypts them off-chain with the Relayer SDK
///    (publicDecrypt) and calls finalizeDuel(duelId, playerDie, houseDie,
///    outcome, proof). The contract verifies the KMS proof with
///    FHE.checkSignatures(), stores the plaintext result, and updates the
///    player's on-chain stats (wins / losses / ties) and the leaderboard.
///
/// WHY THIS ONLY WORKS WITH FHE
/// -----------------------------
/// On a fully transparent chain, a sealed dice duel is impossible: both dice
/// would be visible in storage the moment they are drawn, so a player who
/// sees the house roll a 6 could simply not play, and the house could
/// re-roll after seeing the player's die. Here both dice are drawn in one
/// atomic transaction, fixed and encrypted immediately, and the winner is
/// decided while everything is still encrypted. The reveal is a separate,
/// voluntary step that happens only after the round is settled.
///
/// NOTES / HONEST LIMITS
/// ----------------------
/// - Testnet game for points / bragging rights. No ETH or cUSDT is escrowed
///   in this contract; duels are free to play.
/// - Dice are 1..6 via FHE.rem(randEuint8(), 6) + 1, the documented Zama
///   pattern (the bounded form randEuint8(6) reverts: the bound must be a
///   power of two). This introduces a tiny modulo bias: faces 1-4 have
///   probability 43/256, faces 5-6 have 42/256. Documented, not hidden.
/// - FHE.randEuint8() is the Zama-provided on-chain randomness source. A
///   host-supplied die would let the host know (and choose) the answer.
contract SealedDiceDuel is ZamaEthereumConfig {
    /// @notice Outcome codes, stored as plaintext only after finalize.
    uint8 public constant OUTCOME_LOSE = 0;
    uint8 public constant OUTCOME_TIE = 1;
    uint8 public constant OUTCOME_WIN = 2;

    /// @notice Lifecycle of a duel.
    enum DuelState {
        Rolled,
        Revealed,
        Finalized
    }

    /// @notice Public (plaintext) part of a duel. Dice and outcome are 0
    /// until the duel is finalized.
    struct Duel {
        address player;
        uint256 createdAt;
        DuelState state;
        uint8 playerDie;
        uint8 houseDie;
        uint8 outcome;
    }

    /// @notice On-chain leaderboard stats per player.
    struct PlayerStats {
        uint256 wins;
        uint256 losses;
        uint256 ties;
        uint256 played;
    }

    uint256 public nextDuelId;
    uint256 public totalDuels;
    uint256 public totalWins;
    uint256 public totalTies;
    uint256 public totalLosses;

    mapping(uint256 => Duel) public duels;

    /// @dev duelId => encrypted player die (1..6). NEVER plaintext before reveal.
    mapping(uint256 => euint8) private _playerDice;
    /// @dev duelId => encrypted house die (1..6). NEVER plaintext before reveal.
    mapping(uint256 => euint8) private _houseDice;
    /// @dev duelId => encrypted outcome (0 lose, 1 tie, 2 win).
    mapping(uint256 => euint8) private _outcomes;

    mapping(address => PlayerStats) public playerStats;
    /// @dev All players, so the frontend can build a leaderboard.
    address[] public players;
    mapping(address => bool) private _isKnownPlayer;

    event DuelRolled(uint256 indexed duelId, address indexed player);
    event DuelRevealed(
        uint256 indexed duelId,
        bytes32 playerDieHandle,
        bytes32 houseDieHandle,
        bytes32 outcomeHandle
    );
    event DuelFinalized(
        uint256 indexed duelId,
        address indexed player,
        uint8 playerDie,
        uint8 houseDie,
        uint8 outcome
    );

    /// @notice Start a new duel. Both dice are drawn on-chain, encrypted,
    /// and fixed immediately; the winner is computed on encrypted data.
    /// @return duelId The id of the new duel.
    function rollDuel() external returns (uint256 duelId) {
        duelId = nextDuelId++;

        // Dice are 1..6: FHE.rem(rand, 6) + 1. The result is never plaintext.
        euint8 playerDie = FHE.add(FHE.rem(FHE.randEuint8(), 6), FHE.asEuint8(1));
        euint8 houseDie = FHE.add(FHE.rem(FHE.randEuint8(), 6), FHE.asEuint8(1));
        _playerDice[duelId] = playerDie;
        _houseDice[duelId] = houseDie;
        FHE.allowThis(playerDie);
        FHE.allowThis(houseDie);

        // Winner computed while everything is still encrypted.
        // outcome: 2 = player wins, 1 = tie, 0 = player loses.
        ebool playerWins = FHE.gt(playerDie, houseDie);
        ebool isTie = FHE.eq(playerDie, houseDie);
        euint8 outcome = FHE.select(
            playerWins,
            FHE.asEuint8(OUTCOME_WIN),
            FHE.select(isTie, FHE.asEuint8(OUTCOME_TIE), FHE.asEuint8(OUTCOME_LOSE))
        );
        _outcomes[duelId] = outcome;
        FHE.allowThis(outcome);

        duels[duelId] = Duel({
            player: msg.sender,
            createdAt: block.timestamp,
            state: DuelState.Rolled,
            playerDie: 0,
            houseDie: 0,
            outcome: 0
        });
        totalDuels++;

        if (!_isKnownPlayer[msg.sender]) {
            _isKnownPlayer[msg.sender] = true;
            players.push(msg.sender);
        }

        emit DuelRolled(duelId, msg.sender);
    }

    /// @notice Reveal a duel. This is the ONLY moment anything becomes
    /// decryptable. After this call the two dice and the outcome can be
    /// publicly decrypted through the Zama Relayer. Before reveal, public
    /// decryption is impossible - not even the player can see the dice.
    /// @param duelId The duel to reveal.
    function revealDuel(uint256 duelId) external {
        Duel storage duel = duels[duelId];
        require(duel.player != address(0), "Duel does not exist");
        require(duel.state == DuelState.Rolled, "Duel not in Rolled state");

        duel.state = DuelState.Revealed;

        FHE.makePubliclyDecryptable(_playerDice[duelId]);
        FHE.makePubliclyDecryptable(_houseDice[duelId]);
        FHE.makePubliclyDecryptable(_outcomes[duelId]);

        emit DuelRevealed(
            duelId,
            FHE.toBytes32(_playerDice[duelId]),
            FHE.toBytes32(_houseDice[duelId]),
            FHE.toBytes32(_outcomes[duelId])
        );
    }

    /// @notice Finalize a revealed duel with the off-chain decrypted values
    /// and the KMS decryption proof. The proof is verified on-chain with
    /// FHE.checkSignatures(), so the submitted clear values are guaranteed
    /// to be the authentic decryption of the sealed dice.
    /// @param duelId The duel to finalize.
    /// @param playerDie The decrypted player die (1..6).
    /// @param houseDie The decrypted house die (1..6).
    /// @param outcome The decrypted outcome (0 lose, 1 tie, 2 win).
    /// @param proof The Zama KMS public-decryption proof, computed for the
    /// handle order [playerDie, houseDie, outcome].
    function finalizeDuel(
        uint256 duelId,
        uint8 playerDie,
        uint8 houseDie,
        uint8 outcome,
        bytes calldata proof
    ) external {
        Duel storage duel = duels[duelId];
        require(duel.player != address(0), "Duel does not exist");
        require(duel.state == DuelState.Revealed, "Duel not revealed");
        require(playerDie >= 1 && playerDie <= 6, "Bad player die");
        require(houseDie >= 1 && houseDie <= 6, "Bad house die");
        require(outcome <= OUTCOME_WIN, "Bad outcome");

        // The proof is cryptographically bound to this exact handle ORDER.
        // It must match the order used in the off-chain publicDecrypt call:
        // [playerDie, houseDie, outcome].
        bytes32[] memory handles = new bytes32[](3);
        handles[0] = FHE.toBytes32(_playerDice[duelId]);
        handles[1] = FHE.toBytes32(_houseDice[duelId]);
        handles[2] = FHE.toBytes32(_outcomes[duelId]);

        FHE.checkSignatures(handles, abi.encode(playerDie, houseDie, outcome), proof);

        duel.state = DuelState.Finalized;
        duel.playerDie = playerDie;
        duel.houseDie = houseDie;
        duel.outcome = outcome;

        PlayerStats storage stats = playerStats[duel.player];
        stats.played += 1;
        if (outcome == OUTCOME_WIN) {
            stats.wins += 1;
            totalWins += 1;
        } else if (outcome == OUTCOME_TIE) {
            stats.ties += 1;
            totalTies += 1;
        } else {
            stats.losses += 1;
            totalLosses += 1;
        }

        emit DuelFinalized(duelId, duel.player, playerDie, houseDie, outcome);
    }

    /// @notice Encrypted player die for a duel (a handle, not a number).
    /// Only decryptable after reveal.
    function getPlayerDie(uint256 duelId) external view returns (euint8) {
        return _playerDice[duelId];
    }

    /// @notice Encrypted house die for a duel (a handle, not a number).
    /// Only decryptable after reveal.
    function getHouseDie(uint256 duelId) external view returns (euint8) {
        return _houseDice[duelId];
    }

    /// @notice Encrypted outcome for a duel (a handle, not a number).
    /// Only decryptable after reveal.
    function getOutcome(uint256 duelId) external view returns (euint8) {
        return _outcomes[duelId];
    }

    /// @notice All players who ever rolled, for leaderboard building.
    function getPlayers() external view returns (address[] memory) {
        return players;
    }
}
