// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {Script, console} from "forge-std/Script.sol";
import {VoteNFT} from "../src/VoteNFT.sol";
import {Voting} from "../src/Voting.sol";

/**
 * @title Deploy
 * @notice Script de déploiement pour Sepolia
 * @dev Déploie VoteNFT puis Voting, configure les rôles
 */
contract Deploy is Script {
    function run() external returns (VoteNFT voteNft, Voting voting) {
        // Récupérer les variables d'environnement ou utiliser des valeurs par défaut
        address admin;
        string memory nftName;
        string memory nftSymbol;
        
        try vm.envAddress("ADMIN_ADDRESS") returns (address _admin) {
            admin = _admin;
        } catch {
            admin = msg.sender; // Fallback sur le déployeur
        }
        
        try vm.envString("NFT_NAME") returns (string memory _name) {
            nftName = _name;
        } catch {
            nftName = "Vote Participation NFT";
        }
        
        try vm.envString("NFT_SYMBOL") returns (string memory _symbol) {
            nftSymbol = _symbol;
        } catch {
            nftSymbol = "VOTE";
        }
        
        console.log("Starting deployment...");
        console.log("Admin address:", admin);
        console.log("NFT Name:", nftName);
        console.log("NFT Symbol:", nftSymbol);
        
        vm.startBroadcast();
        
        // Étape 1: Déployer VoteNFT (le owner est msg.sender, donc le déployeur)
        voteNft = new VoteNFT(nftName, nftSymbol);
        console.log("VoteNFT deployed at:", address(voteNft));
        
        // Étape 2: Déployer Voting avec l'adresse du VoteNFT
        voting = new Voting(address(voteNft), admin);
        console.log("Voting deployed at:", address(voting));
        
        // Étape 3: Autoriser le contrat Voting à minter des NFTs
        // (doit être fait par le owner de VoteNFT, qui est msg.sender)
        voteNft.addMinter(address(voting));
        console.log("Voting contract authorized to mint NFTs");
        
        vm.stopBroadcast();
        
        console.log("Deployment completed!");
        console.log("=== DEPLOYMENT SUMMARY ===");
        console.log("VoteNFT:", address(voteNft));
        console.log("Voting:", address(voting));
        console.log("Admin:", admin);
        
        return (voteNft, voting);
    }
}
