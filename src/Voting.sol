// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {VoteNFT} from "./VoteNFT.sol";

/**
 * @title Voting
 * @notice Système de vote avec workflow, rôles, délai, NFT anti-double vote, funding et withdraw
 * @dev Utilise OpenZeppelin AccessControl pour la gestion des rôles
 */
contract Voting is AccessControl, ReentrancyGuard {
    // -----------------------
    // Roles (OpenZeppelin AccessControl)
    // -----------------------
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant FOUNDER_ROLE = keccak256("FOUNDER_ROLE");
    bytes32 public constant WITHDRAWER_ROLE = keccak256("WITHDRAWER_ROLE");

    // -----------------------
    // Workflow (4 états)
    // -----------------------
    enum WorkflowStatus {
        REGISTER_CANDIDATES,  // 0: Enregistrement des candidats
        FOUND_CANDIDATES,     // 1: Financement des candidats
        VOTE,                 // 2: Phase de vote
        COMPLETED             // 3: Vote terminé
    }
    
    WorkflowStatus public status;
    uint256 public voteStartAt; // Timestamp au moment du passage en VOTE

    // -----------------------
    // Candidate model
    // -----------------------
    struct Candidate {
        string name;
        address payable wallet;  // Adresse où envoyer les fonds
        uint256 voteCount;
        bool exists;
    }

    mapping(uint256 => Candidate) public candidates;
    uint256 public candidateCount;
    VoteNFT public voteNft;

    // -----------------------
    // Events
    // -----------------------
    event WorkflowStatusChanged(WorkflowStatus previousStatus, WorkflowStatus newStatus);
    event CandidateRegistered(uint256 indexed candidateId, string name, address wallet);
    event Voted(address indexed voter, uint256 indexed candidateId);
    event CandidateFunded(uint256 indexed candidateId, address indexed founder, uint256 amount);
    event WinnerDetermined(uint256 indexed winnerId, string winnerName, uint256 voteCount);
    event Withdraw(address indexed to, uint256 amount);

    // -----------------------
    // Errors
    // -----------------------
    error InvalidWorkflowTransition();
    error CandidateNotFound();
    error VotingNotStarted();
    error AlreadyVoted();
    error InvalidAddress();
    error NoCandidates();
    error NoWinner();

    // -----------------------
    // Modifiers
    // -----------------------
    modifier onlyStatus(WorkflowStatus s) {
        require(status == s, "Bad workflow status");
        _;
    }

    // -----------------------
    // Constructor
    // -----------------------
    constructor(address voteNftAddress, address admin) {
        // Initialisation des rôles - admin a DEFAULT_ADMIN_ROLE et ADMIN_ROLE
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(ADMIN_ROLE, admin);
        // Les autres rôles peuvent être assignés après le déploiement si nécessaire
        
        // On commence en phase d'enregistrement
        status = WorkflowStatus.REGISTER_CANDIDATES;
        
        // Référence au contrat NFT
        voteNft = VoteNFT(voteNftAddress);
        
        // Note: addMinter doit être appelé par le owner de VoteNFT après le déploiement
    }

    // -----------------------
    // ADMIN: register candidates
    // -----------------------
    /**
     * @notice Enregistrer un candidat (uniquement en phase REGISTER_CANDIDATES)
     * @param name Nom du candidat
     * @param wallet Adresse payable du candidat (pour recevoir les fonds)
     */
    function registerCandidate(string calldata name, address payable wallet)
        external
        onlyRole(ADMIN_ROLE)
        onlyStatus(WorkflowStatus.REGISTER_CANDIDATES)
    {
        // Validations basiques
        if (bytes(name).length == 0) revert InvalidAddress();
        if (wallet == address(0)) revert InvalidAddress();
        
        // Incrémenter le compteur et créer le candidat
        candidateCount++;
        candidates[candidateCount] = Candidate({
            name: name,
            wallet: wallet,
            voteCount: 0,
            exists: true
        });
        
        emit CandidateRegistered(candidateCount, name, wallet);
    }

    // -----------------------
    // ADMIN: move workflow
    // -----------------------
    /**
     * @notice Changer l'état du workflow (uniquement par ADMIN)
     * @param newStatus Nouvel état du workflow
     * @dev Quand on passe en VOTE, enregistrer voteStartAt = block.timestamp
     */
    function setWorkflowStatus(WorkflowStatus newStatus)
        external
        onlyRole(ADMIN_ROLE)
    {
        // Vérifier les transitions valides (on ne peut pas sauter d'étapes)
        if (newStatus == WorkflowStatus.VOTE && status != WorkflowStatus.FOUND_CANDIDATES) {
            revert InvalidWorkflowTransition();
        }
        if (newStatus == WorkflowStatus.COMPLETED && status != WorkflowStatus.VOTE) {
            revert InvalidWorkflowTransition();
        }
        
        // Enregistrer le timestamp quand on passe en phase de vote
        if (newStatus == WorkflowStatus.VOTE) {
            voteStartAt = block.timestamp;
        }
        
        WorkflowStatus previousStatus = status;
        status = newStatus;
        emit WorkflowStatusChanged(previousStatus, newStatus);
    }

    // -----------------------
    // Vote (public) + 1h delay + NFT gating
    // -----------------------
    /**
     * @notice Voter pour un candidat
     * @param candidateId ID du candidat
     * @dev Vérifie: délai de 1h, pas de NFT déjà possédé, candidat existe
     */
    function vote(uint256 candidateId)
        external
        onlyStatus(WorkflowStatus.VOTE)
    {
        // Vérifier le délai de 1h avant de pouvoir voter
        if (block.timestamp < voteStartAt + 1 hours) revert VotingNotStarted();
        
        // Vérifier que le votant n'a pas déjà voté (via le NFT)
        if (voteNft.balanceOf(msg.sender) > 0) revert AlreadyVoted();
        
        // Vérifier que le candidat existe
        if (!candidates[candidateId].exists) revert CandidateNotFound();
        
        // Incrémenter les votes et mint le NFT
        candidates[candidateId].voteCount++;
        voteNft.mint(msg.sender);
        
        emit Voted(msg.sender, candidateId);
    }

    // -----------------------
    // FOUNDER: fund candidate
    // -----------------------
    /**
     * @notice Financer un candidat (uniquement par FOUNDER, en phase FOUND_CANDIDATES)
     * @param candidateId ID du candidat à financer
     * @dev Transfère msg.value au wallet du candidat via call (sécurisé)
     */
    function fundCandidate(uint256 candidateId)
        external
        payable
        onlyRole(FOUNDER_ROLE)
        onlyStatus(WorkflowStatus.FOUND_CANDIDATES)
    {
        if (!candidates[candidateId].exists) revert CandidateNotFound();
        if (msg.value == 0) revert InvalidAddress();
        
        // Transférer les fonds au wallet du candidat (utilisation de call pour sécurité)
        (bool success, ) = candidates[candidateId].wallet.call{value: msg.value}("");
        require(success, "Transfer failed");
        
        emit CandidateFunded(candidateId, msg.sender, msg.value);
    }

    // -----------------------
    // Winner (workflow-gated)
    // -----------------------
    /**
     * @notice Déterminer le gagnant (uniquement en phase COMPLETED)
     * @return winnerId ID du candidat gagnant
     * @return winnerName Nom du candidat gagnant
     * @return voteCount Nombre de votes du gagnant
     */
    function getWinner()
        external
        view
        onlyStatus(WorkflowStatus.COMPLETED)
        returns (uint256 winnerId, string memory winnerName, uint256 voteCount)
    {
        if (candidateCount == 0) revert NoCandidates();
        
        // Parcourir tous les candidats pour trouver celui avec le plus de votes
        uint256 maxVotes = 0;
        uint256 winner = 0;
        for (uint256 i = 1; i <= candidateCount; i++) {
            if (candidates[i].exists && candidates[i].voteCount > maxVotes) {
                maxVotes = candidates[i].voteCount;
                winner = i;
            }
        }
        if (winner == 0) revert NoWinner();
        
        return (winner, candidates[winner].name, maxVotes);
    }

    // -----------------------
    // WITHDRAWER: withdraw remaining funds after completed
    // -----------------------
    /**
     * @notice Retirer les fonds restants du contrat (uniquement par WITHDRAWER, en phase COMPLETED)
     * @param to Adresse payable où envoyer les fonds
     * @dev Utilise call pour le transfert (sécurisé) + nonReentrant
     */
    function withdraw(address payable to)
        external
        onlyRole(WITHDRAWER_ROLE)
        onlyStatus(WorkflowStatus.COMPLETED)
        nonReentrant
    {
        if (to == address(0)) revert InvalidAddress();
        
        uint256 balance = address(this).balance;
        require(balance > 0, "No funds to withdraw");
        
        (bool success, ) = to.call{value: balance}("");
        require(success, "Transfer failed");
        
        emit Withdraw(to, balance);
    }

    // -----------------------
    // View functions
    // -----------------------
    /**
     * @notice Récupérer les informations d'un candidat
     * @param candidateId ID du candidat
     * @return Candidate struct
     */
    function getCandidate(uint256 candidateId) external view returns (Candidate memory) {
        if (!candidates[candidateId].exists) revert CandidateNotFound();
        return candidates[candidateId];
    }
    
    /**
     * @notice Récupérer le nombre total de votes
     * @return total Nombre total de votes
     */
    function getTotalVotes() external view returns (uint256 total) {
        uint256 sum = 0;
        for (uint256 i = 1; i <= candidateCount; i++) {
            if (candidates[i].exists) {
                sum += candidates[i].voteCount;
            }
        }
        return sum;
    }

    // -----------------------
    // Receive function
    // -----------------------
    receive() external payable {}
}
