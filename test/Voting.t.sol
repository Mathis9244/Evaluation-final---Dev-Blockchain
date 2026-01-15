// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {Test, console} from "forge-std/Test.sol";
import {Voting} from "../src/Voting.sol";
import {VoteNFT} from "../src/VoteNFT.sol";

contract VotingTest is Test {
    Voting public voting;
    VoteNFT public voteNft;
    
    // Adresses de test
    address public admin = address(0x1);
    address public founder = address(0x2);
    address public withdrawer = address(0x3);
    address public voter1 = address(0x4);
    address public voter2 = address(0x5);
    address public voter3 = address(0x6);
    address public nonAdmin = address(0x7);
    address public candidate1Wallet = address(0x100);
    address public candidate2Wallet = address(0x200);
    address public candidate3Wallet = address(0x300);
    
    // Helpers
    function setUp() public {
        // Déployer VoteNFT (le owner est msg.sender, donc ce contrat de test)
        voteNft = new VoteNFT("Vote Participation NFT", "VOTE");
        
        // Déployer Voting (le constructor assigne DEFAULT_ADMIN_ROLE et ADMIN_ROLE à admin)
        voting = new Voting(address(voteNft), admin);
        
        // Autoriser le contrat Voting à minter des NFTs (doit être fait par le owner de VoteNFT)
        voteNft.addMinter(address(voting));
        
        // Assigner les rôles pour les tests (admin peut grantRole car il a DEFAULT_ADMIN_ROLE)
        vm.startPrank(admin);
        voting.grantRole(voting.FOUNDER_ROLE(), founder);
        voting.grantRole(voting.WITHDRAWER_ROLE(), withdrawer);
        // Admin a aussi besoin de ces rôles pour certains tests
        voting.grantRole(voting.FOUNDER_ROLE(), admin);
        voting.grantRole(voting.WITHDRAWER_ROLE(), admin);
        vm.stopPrank();
    }
    
    // ============ HELPERS ============
    
    function _registerCandidates() internal {
        vm.startPrank(admin);
        voting.registerCandidate("Alice", payable(candidate1Wallet));
        voting.registerCandidate("Bob", payable(candidate2Wallet));
        voting.registerCandidate("Charlie", payable(candidate3Wallet));
        vm.stopPrank();
    }
    
    function _moveToFoundCandidates() internal {
        _registerCandidates();
        vm.prank(admin);
        voting.setWorkflowStatus(Voting.WorkflowStatus.FOUND_CANDIDATES);
    }
    
    function _moveToVotePhase() internal {
        _moveToFoundCandidates();
        vm.prank(admin);
        voting.setWorkflowStatus(Voting.WorkflowStatus.VOTE);
    }
    
    function _moveToCompleted() internal {
        _moveToVotePhase();
        vm.warp(block.timestamp + 1 hours);
        vm.prank(voter1);
        voting.vote(1);
        vm.prank(admin);
        voting.setWorkflowStatus(Voting.WorkflowStatus.COMPLETED);
    }
    
    // ============ TESTS : INITIALISATION ============
    
    function testInitialState() public view {
        assertEq(uint256(voting.status()), 0); // REGISTER_CANDIDATES
        assertTrue(voting.hasRole(voting.DEFAULT_ADMIN_ROLE(), admin));
        assertTrue(voting.hasRole(voting.ADMIN_ROLE(), admin));
        assertTrue(voting.hasRole(voting.FOUNDER_ROLE(), admin));
        assertTrue(voting.hasRole(voting.WITHDRAWER_ROLE(), admin));
        assertEq(voting.candidateCount(), 0);
    }
    
    // ============ TESTS : RÔLES ============
    
    function testRegisterCandidateOnlyAdmin() public {
        _registerCandidates();
        
        vm.prank(nonAdmin);
        vm.expectRevert();
        voting.registerCandidate("Test", payable(address(0x100)));
    }
    
    function testSetWorkflowStatusOnlyAdmin() public {
        vm.prank(nonAdmin);
        vm.expectRevert();
        voting.setWorkflowStatus(Voting.WorkflowStatus.FOUND_CANDIDATES);
    }
    
    function testFundCandidateOnlyFounder() public {
        _moveToFoundCandidates();
        
        // Donner des fonds à nonAdmin pour qu'il puisse tenter le transfert
        vm.deal(nonAdmin, 1 ether);
        vm.prank(nonAdmin);
        vm.expectRevert();
        voting.fundCandidate{value: 1 ether}(1);
    }
    
    function testWithdrawOnlyWithdrawer() public {
        _moveToCompleted();
        
        vm.deal(address(voting), 1 ether);
        
        vm.prank(nonAdmin);
        vm.expectRevert();
        voting.withdraw(payable(admin));
    }
    
    // ============ TESTS : WORKFLOW ============
    
    function testRegisterCandidateInCorrectPhase() public {
        vm.prank(admin);
        voting.registerCandidate("Alice", payable(candidate1Wallet));
        
        assertEq(voting.candidateCount(), 1);
        Voting.Candidate memory candidate = voting.getCandidate(1);
        assertEq(candidate.name, "Alice");
        assertEq(candidate.wallet, candidate1Wallet);
    }
    
    function testRegisterCandidateRevertsInWrongPhase() public {
        _moveToFoundCandidates();
        
        vm.prank(admin);
        vm.expectRevert("Bad workflow status");
        voting.registerCandidate("Test", payable(address(0x100)));
    }
    
    function testFundCandidateInCorrectPhase() public {
        _moveToFoundCandidates();
        
        vm.deal(founder, 1 ether);
        vm.prank(founder);
        voting.fundCandidate{value: 1 ether}(1);
        
        assertEq(candidate1Wallet.balance, 1 ether);
    }
    
    function testFundCandidateRevertsInWrongPhase() public {
        _registerCandidates();
        
        vm.deal(founder, 1 ether);
        vm.prank(founder);
        vm.expectRevert("Bad workflow status");
        voting.fundCandidate{value: 1 ether}(1);
    }
    
    function testVoteInCorrectPhase() public {
        _moveToVotePhase();
        vm.warp(block.timestamp + 1 hours);
        
        vm.prank(voter1);
        voting.vote(1);
        
        assertEq(voting.getCandidate(1).voteCount, 1);
        assertEq(voteNft.balanceOf(voter1), 1);
    }
    
    function testVoteRevertsInWrongPhase() public {
        _registerCandidates();
        
        vm.prank(voter1);
        vm.expectRevert("Bad workflow status");
        voting.vote(1);
    }
    
    function testGetWinnerInCorrectPhase() public {
        _moveToCompleted();
        
        (uint256 winnerId, string memory winnerName, uint256 voteCount) = voting.getWinner();
        assertEq(winnerId, 1);
        assertEq(winnerName, "Alice");
        assertEq(voteCount, 1);
    }
    
    function testGetWinnerRevertsInWrongPhase() public {
        _moveToVotePhase();
        
        vm.expectRevert("Bad workflow status");
        voting.getWinner();
    }
    
    function testWithdrawInCorrectPhase() public {
        _moveToCompleted();
        
        vm.deal(address(voting), 1 ether);
        
        uint256 initialBalance = admin.balance;
        vm.prank(withdrawer);
        voting.withdraw(payable(admin));
        
        assertEq(admin.balance, initialBalance + 1 ether);
    }
    
    function testWithdrawRevertsInWrongPhase() public {
        _moveToVotePhase();
        
        vm.deal(address(voting), 1 ether);
        
        vm.prank(withdrawer);
        vm.expectRevert("Bad workflow status");
        voting.withdraw(payable(admin));
    }
    
    function testWorkflowTransitions() public {
        // REGISTER_CANDIDATES -> FOUND_CANDIDATES
        _registerCandidates();
        vm.prank(admin);
        voting.setWorkflowStatus(Voting.WorkflowStatus.FOUND_CANDIDATES);
        assertEq(uint256(voting.status()), 1);
        
        // FOUND_CANDIDATES -> VOTE
        vm.prank(admin);
        voting.setWorkflowStatus(Voting.WorkflowStatus.VOTE);
        assertEq(uint256(voting.status()), 2);
        assertGt(voting.voteStartAt(), 0);
        
        // VOTE -> COMPLETED
        vm.warp(block.timestamp + 1 hours);
        vm.prank(voter1);
        voting.vote(1);
        vm.prank(admin);
        voting.setWorkflowStatus(Voting.WorkflowStatus.COMPLETED);
        assertEq(uint256(voting.status()), 3);
    }
    
    // ============ TESTS : DÉLAI DE 1H ============
    
    function testVoteRevertsBefore1Hour() public {
        _moveToVotePhase();
        
        vm.prank(voter1);
        vm.expectRevert(Voting.VotingNotStarted.selector);
        voting.vote(1);
    }
    
    function testVoteSucceedsAfter1Hour() public {
        _moveToVotePhase();
        vm.warp(block.timestamp + 1 hours);
        
        vm.prank(voter1);
        voting.vote(1);
        
        assertEq(voting.getCandidate(1).voteCount, 1);
    }
    
    function testVoteStartAtIsSet() public {
        _moveToVotePhase();
        
        assertGt(voting.voteStartAt(), 0);
        assertLe(voting.voteStartAt(), block.timestamp);
    }
    
    function testVoteExactlyAfter1Hour() public {
        _moveToVotePhase();
        vm.warp(voting.voteStartAt() + 1 hours);
        
        vm.prank(voter1);
        voting.vote(1);
        
        assertEq(voting.getCandidate(1).voteCount, 1);
    }
    
    // ============ TESTS : NFT ANTI-DOUBLE VOTE ============
    
    function testFirstVoteMintsNFT() public {
        _moveToVotePhase();
        vm.warp(block.timestamp + 1 hours);
        
        vm.prank(voter1);
        voting.vote(1);
        
        assertEq(voteNft.balanceOf(voter1), 1);
    }
    
    function testVoteNFTBalanceIncreases() public {
        _moveToVotePhase();
        vm.warp(block.timestamp + 1 hours);
        
        assertEq(voteNft.balanceOf(voter1), 0);
        
        vm.prank(voter1);
        voting.vote(1);
        
        assertEq(voteNft.balanceOf(voter1), 1);
    }
    
    function testSecondVoteReverts() public {
        _moveToVotePhase();
        vm.warp(block.timestamp + 1 hours);
        
        vm.prank(voter1);
        voting.vote(1);
        
        vm.prank(voter1);
        vm.expectRevert(Voting.AlreadyVoted.selector);
        voting.vote(2);
    }
    
    function testHasVotedReturnsTrue() public {
        _moveToVotePhase();
        vm.warp(block.timestamp + 1 hours);
        
        assertFalse(voteNft.hasVoted(voter1));
        
        vm.prank(voter1);
        voting.vote(1);
        
        assertTrue(voteNft.hasVoted(voter1));
    }
    
    function testMultipleVotersGetNFTs() public {
        _moveToVotePhase();
        vm.warp(block.timestamp + 1 hours);
        
        vm.prank(voter1);
        voting.vote(1);
        
        vm.prank(voter2);
        voting.vote(2);
        
        vm.prank(voter3);
        voting.vote(1);
        
        assertEq(voteNft.balanceOf(voter1), 1);
        assertEq(voteNft.balanceOf(voter2), 1);
        assertEq(voteNft.balanceOf(voter3), 1);
    }
    
    // ============ TESTS : FUNDING ============
    
    function testFundCandidateTransfersETH() public {
        _moveToFoundCandidates();
        
        vm.deal(founder, 2 ether);
        vm.prank(founder);
        voting.fundCandidate{value: 1 ether}(1);
        
        assertEq(candidate1Wallet.balance, 1 ether);
    }
    
    function testFundCandidateEvent() public {
        _moveToFoundCandidates();
        
        vm.deal(founder, 1 ether);
        vm.prank(founder);
        
        vm.expectEmit(true, true, false, true);
        emit Voting.CandidateFunded(1, founder, 1 ether);
        
        voting.fundCandidate{value: 1 ether}(1);
    }
    
    function testFundCandidateWithDifferentAmounts() public {
        _moveToFoundCandidates();
        
        vm.deal(founder, 5 ether);
        
        vm.startPrank(founder);
        voting.fundCandidate{value: 1 ether}(1);
        voting.fundCandidate{value: 2 ether}(2);
        voting.fundCandidate{value: 0.5 ether}(3);
        vm.stopPrank();
        
        assertEq(candidate1Wallet.balance, 1 ether);
        assertEq(candidate2Wallet.balance, 2 ether);
        assertEq(candidate3Wallet.balance, 0.5 ether);
    }
    
    function testFundCandidateRevertsIfNotExists() public {
        _moveToFoundCandidates();
        
        vm.deal(founder, 1 ether);
        vm.prank(founder);
        vm.expectRevert(Voting.CandidateNotFound.selector);
        voting.fundCandidate{value: 1 ether}(999);
    }
    
    // ============ TESTS : WINNER ============
    
    function testGetWinnerReturnsCorrectCandidate() public {
        _moveToVotePhase();
        vm.warp(block.timestamp + 1 hours);
        
        vm.prank(voter1);
        voting.vote(1); // Alice
        
        vm.prank(voter2);
        voting.vote(2); // Bob
        
        vm.prank(voter3);
        voting.vote(1); // Alice (2 votes)
        
        vm.prank(admin);
        voting.setWorkflowStatus(Voting.WorkflowStatus.COMPLETED);
        
        (uint256 winnerId, string memory winnerName, uint256 voteCount) = voting.getWinner();
        assertEq(winnerId, 1);
        assertEq(winnerName, "Alice");
        assertEq(voteCount, 2);
    }
    
    function testGetWinnerWithTie() public {
        _moveToVotePhase();
        vm.warp(block.timestamp + 1 hours);
        
        vm.prank(voter1);
        voting.vote(1);
        
        vm.prank(voter2);
        voting.vote(2);
        
        vm.prank(voter3);
        voting.vote(3);
        
        vm.prank(admin);
        voting.setWorkflowStatus(Voting.WorkflowStatus.COMPLETED);
        
        (uint256 winnerId, , uint256 voteCount) = voting.getWinner();
        assertEq(voteCount, 1);
        assertTrue(winnerId >= 1 && winnerId <= 3);
    }
    
    // ============ TESTS : WITHDRAW ============
    
    function testWithdrawTransfersBalance() public {
        _moveToCompleted();
        
        vm.deal(address(voting), 2 ether);
        
        uint256 initialBalance = admin.balance;
        vm.prank(withdrawer);
        voting.withdraw(payable(admin));
        
        assertEq(admin.balance, initialBalance + 2 ether);
        assertEq(address(voting).balance, 0);
    }
    
    function testWithdrawEvent() public {
        _moveToCompleted();
        
        vm.deal(address(voting), 1 ether);
        
        vm.prank(withdrawer);
        vm.expectEmit(true, false, false, true);
        emit Voting.Withdraw(admin, 1 ether);
        
        voting.withdraw(payable(admin));
    }
    
    function testWithdrawRevertsIfNoFunds() public {
        _moveToCompleted();
        
        vm.prank(withdrawer);
        vm.expectRevert("No funds to withdraw");
        voting.withdraw(payable(admin));
    }
    
    function testWithdrawRevertsIfInvalidAddress() public {
        _moveToCompleted();
        
        vm.deal(address(voting), 1 ether);
        
        vm.prank(withdrawer);
        vm.expectRevert(Voting.InvalidAddress.selector);
        voting.withdraw(payable(address(0)));
    }
    
    // ============ TESTS : VALIDATIONS ============
    
    function testRegisterCandidateWithEmptyName() public {
        vm.prank(admin);
        vm.expectRevert(Voting.InvalidAddress.selector);
        voting.registerCandidate("", payable(candidate1Wallet));
    }
    
    function testRegisterCandidateWithZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert(Voting.InvalidAddress.selector);
        voting.registerCandidate("Alice", payable(address(0)));
    }
    
    function testVoteWithInvalidCandidateId() public {
        _moveToVotePhase();
        vm.warp(block.timestamp + 1 hours);
        
        vm.prank(voter1);
        vm.expectRevert(Voting.CandidateNotFound.selector);
        voting.vote(999);
    }
    
    // ============ TESTS : VIEW FUNCTIONS ============
    
    function testGetCandidate() public {
        _registerCandidates();
        
        Voting.Candidate memory candidate = voting.getCandidate(1);
        assertEq(candidate.name, "Alice");
        assertEq(candidate.wallet, candidate1Wallet);
        assertEq(candidate.voteCount, 0);
        assertTrue(candidate.exists);
    }
    
    function testGetTotalVotes() public {
        _moveToVotePhase();
        vm.warp(block.timestamp + 1 hours);
        
        vm.prank(voter1);
        voting.vote(1);
        
        vm.prank(voter2);
        voting.vote(2);
        
        vm.prank(voter3);
        voting.vote(1);
        
        assertEq(voting.getTotalVotes(), 3);
    }
    
    function testGetCandidateRevertsIfNotFound() public {
        vm.expectRevert(Voting.CandidateNotFound.selector);
        voting.getCandidate(999);
    }
    
    // ============ TESTS : SCÉNARIOS COMPLETS ============
    
    function testCompleteVotingFlow() public {
        // 1. Enregistrer candidats
        vm.startPrank(admin);
        voting.registerCandidate("Alice", payable(candidate1Wallet));
        voting.registerCandidate("Bob", payable(candidate2Wallet));
        vm.stopPrank();
        
        assertEq(voting.candidateCount(), 2);
        
        // 2. Passer en FOUND_CANDIDATES
        vm.prank(admin);
        voting.setWorkflowStatus(Voting.WorkflowStatus.FOUND_CANDIDATES);
        
        // 3. Financer candidats
        vm.deal(founder, 5 ether);
        vm.startPrank(founder);
        voting.fundCandidate{value: 2 ether}(1);
        voting.fundCandidate{value: 1 ether}(2);
        vm.stopPrank();
        
        assertEq(candidate1Wallet.balance, 2 ether);
        assertEq(candidate2Wallet.balance, 1 ether);
        
        // 4. Passer en VOTE
        vm.prank(admin);
        voting.setWorkflowStatus(Voting.WorkflowStatus.VOTE);
        
        // 5. Attendre 1h et voter
        vm.warp(block.timestamp + 1 hours);
        
        vm.prank(voter1);
        voting.vote(1);
        
        vm.prank(voter2);
        voting.vote(1);
        
        vm.prank(voter3);
        voting.vote(2);
        
        assertEq(voting.getCandidate(1).voteCount, 2);
        assertEq(voting.getCandidate(2).voteCount, 1);
        
        // 6. Passer en COMPLETED
        vm.prank(admin);
        voting.setWorkflowStatus(Voting.WorkflowStatus.COMPLETED);
        
        // 7. Déterminer le gagnant
        (uint256 winnerId, string memory winnerName, uint256 voteCount) = voting.getWinner();
        assertEq(winnerId, 1);
        assertEq(winnerName, "Alice");
        assertEq(voteCount, 2);
        
        // 8. Retirer les fonds
        vm.deal(address(voting), 0.5 ether);
        uint256 initialBalance = admin.balance;
        
        vm.prank(withdrawer);
        voting.withdraw(payable(admin));
        
        assertEq(admin.balance, initialBalance + 0.5 ether);
    }
    
    // ============ TESTS : EVENTS ============
    
    function testCandidateRegisteredEvent() public {
        vm.prank(admin);
        vm.expectEmit(true, false, false, true);
        emit Voting.CandidateRegistered(1, "Alice", candidate1Wallet);
        voting.registerCandidate("Alice", payable(candidate1Wallet));
    }
    
    function testVotedEvent() public {
        _moveToVotePhase();
        vm.warp(block.timestamp + 1 hours);
        
        vm.prank(voter1);
        vm.expectEmit(true, true, false, true);
        emit Voting.Voted(voter1, 1);
        voting.vote(1);
    }
    
    function testWorkflowStatusChangedEvent() public {
        _registerCandidates();
        
        vm.prank(admin);
        vm.expectEmit(true, false, false, false);
        emit Voting.WorkflowStatusChanged(
            Voting.WorkflowStatus.REGISTER_CANDIDATES,
            Voting.WorkflowStatus.FOUND_CANDIDATES
        );
        voting.setWorkflowStatus(Voting.WorkflowStatus.FOUND_CANDIDATES);
    }
}
