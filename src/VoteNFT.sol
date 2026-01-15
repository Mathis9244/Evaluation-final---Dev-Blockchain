// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title VoteNFT
 * @notice NFT émis à chaque votant pour empêcher le double vote
 * @dev Contrat ERC721 minimal avec minting contrôlé par le contrat Voting
 */
contract VoteNFT is ERC721, Ownable {
    uint256 private _tokenIdCounter;
    mapping(address => bool) public minters;
    
    event MinterAdded(address indexed minter);
    event MinterRemoved(address indexed minter);
    
    error NotMinter();
    error AlreadyMinted();
    error InvalidAddress();
    
    modifier onlyMinter() {
        if (!minters[msg.sender]) revert NotMinter();
        _;
    }
    
    constructor(string memory name, string memory symbol) ERC721(name, symbol) Ownable(msg.sender) {
        // Commencer à 1 pour les tokenIds
        _tokenIdCounter = 1;
    }
    
    /**
     * @notice Ajouter une adresse autorisée à minter (le contrat Voting)
     * @dev Seul le owner peut ajouter des minters
     * @param minter Adresse autorisée à minter
     */
    function addMinter(address minter) external onlyOwner {
        if (minter == address(0)) revert InvalidAddress();
        minters[minter] = true;
        emit MinterAdded(minter);
    }
    
    /**
     * @notice Retirer une adresse autorisée à minter
     * @dev Seul le owner peut retirer des minters
     * @param minter Adresse à retirer
     */
    function removeMinter(address minter) external onlyOwner {
        minters[minter] = false;
        emit MinterRemoved(minter);
    }
    
    /**
     * @notice Mint un NFT à un votant
     * @dev Seul un minter autorisé peut appeler cette fonction
     * @param to Adresse du votant qui recevra le NFT
     * @return tokenId L'ID du token minté
     */
    function mint(address to) external onlyMinter returns (uint256) {
        // Validations
        if (to == address(0)) revert InvalidAddress();
        if (balanceOf(to) > 0) revert AlreadyMinted();
        
        // Mint le NFT avec un ID unique
        uint256 tokenId = _tokenIdCounter;
        _tokenIdCounter++;
        _mint(to, tokenId);
        return tokenId;
    }
    
    /**
     * @notice Vérifier si une adresse possède déjà un NFT de vote
     * @param account Adresse à vérifier
     * @return true si l'adresse possède un NFT, false sinon
     */
    function hasVoted(address account) external view returns (bool) {
        return balanceOf(account) > 0;
    }
}
