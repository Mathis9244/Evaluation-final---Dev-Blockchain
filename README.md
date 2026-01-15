# Système de Vote avec Workflow et NFT

Système de vote décentralisé avec gestion des rôles, workflow à 4 états, délai de vote, NFT anti-double vote, funding des candidats et retrait des fonds.

## 📋 Fonctionnalités

- **Rôles OpenZeppelin** : ADMIN, FOUNDER, WITHDRAWER
- **Workflow à 4 états** : REGISTER_CANDIDATES → FOUND_CANDIDATES → VOTE → COMPLETED
- **Délai de 1h** : Vote possible uniquement 1h après activation
- **NFT anti-double vote** : Un NFT est minté à chaque votant
- **Funding** : Les FOUNDER peuvent financer les candidats
- **Winner** : Détermination automatique du gagnant
- **Withdraw** : Retrait sécurisé des fonds restants

## 🏗️ Structure du Projet

```
simple-fund-me/
├── src/
│   ├── VoteNFT.sol          # Contrat NFT pour anti-double vote
│   └── Voting.sol            # Contrat principal
├── script/
│   └── Deploy.s.sol          # Script de déploiement
├── test/
│   └── Voting.t.sol          # Tests Foundry (45 tests)
├── foundry.toml
└── remappings.txt
```

## 🚀 Installation

### Prérequis

- [Foundry](https://book.getfoundry.sh/getting-started/installation)
- Node.js (optionnel)

### Installation des dépendances

```bash
# Installer OpenZeppelin Contracts
forge install OpenZeppelin/openzeppelin-contracts
```

## 🧪 Tests

Lancer tous les tests :

```bash
forge test
```

Avec verbosité :

```bash
forge test -vv
```

Très verbeux (pour debug) :

```bash
forge test -vvv
```

### Couverture des tests

45 tests couvrant :
- ✅ Initialisation
- ✅ Rôles (ADMIN, FOUNDER, WITHDRAWER)
- ✅ Workflow (4 états)
- ✅ Délai de 1h
- ✅ NFT anti-double vote
- ✅ Funding des candidats
- ✅ Détermination du winner
- ✅ Withdraw sécurisé
- ✅ Validations
- ✅ Scénarios complets

## 📦 Compilation

```bash
forge build
```

## 🚀 Déploiement sur Sepolia

### 1. Configuration

Créer un fichier `.env` :

```bash
SEPOLIA_RPC_URL=https://sepolia.infura.io/v3/VOTRE_CLE
PRIVATE_KEY=votre_cle_privee_sans_0x
ADMIN_ADDRESS=0xVotreAdresse
NFT_NAME="Vote Participation NFT"
NFT_SYMBOL="VOTE"
```

### 2. Déploiement

```bash
source .env

forge script script/Deploy.s.sol:Deploy \
  --rpc-url "$SEPOLIA_RPC_URL" \
  --private-key "$PRIVATE_KEY" \
  --broadcast \
  --verify \
  -vvvv
```


## 📍 Déploiement Sepolia

### Contrats déployés

- **VoteNFT** : `0xeBb1EeA3892012402185e95a6A6cB3D6D73399b2` ([Etherscan](https://sepolia.etherscan.io/address/0xeBb1EeA3892012402185e95a6A6cB3D6D73399b2))
- **Voting** : `0x2E2cFE0F14EF3680a35Db87d9CD9df32cc9cf8B2` ([Etherscan](https://sepolia.etherscan.io/address/0x2E2cFE0F14EF3680a35Db87d9CD9df32cc9cf8B2))
- **Admin** : `0x5e60D8e6a77617AAF210f7E850686C4450B195d5`

### Transactions de déploiement

- **Déploiement VoteNFT** : [0x1858d44240eb94253d96bb09b1bb9a77f33679fc3152db0e457b399315bd7545](https://sepolia.etherscan.io/tx/0x1858d44240eb94253d96bb09b1bb9a77f33679fc3152db0e457b399315bd7545)
- **Configuration addMinter** : [0x63665e853ea01841590fe17b6a5312576a66a615a05daf705aed8ef561ed261c](https://sepolia.etherscan.io/tx/0x63665e853ea01841590fe17b6a5312576a66a615a05daf705aed8ef561ed261c)
- **Déploiement Voting** : [0xc46f500d66f1c440cb99460a0bb4bcc06aa870c058819c24c5a6128de02ea56d](https://sepolia.etherscan.io/tx/0xc46f500d66f1c440cb99460a0bb4bcc06aa870c058819c24c5a6128de02ea56d)

### Vérification

Les contrats ont été vérifiés sur [Sourcify](https://sourcify.dev/) avec le statut `exact_match`.

- VoteNFT : [Vérification Sourcify](https://sourcify.dev/#/lookup/0xeBb1EeA3892012402185e95a6A6cB3D6D73399b2)
- Voting : [Vérification Sourcify](https://sourcify.dev/#/lookup/0x2E2cFE0F14EF3680a35Db87d9CD9df32cc9cf8B2)

## 📖 Utilisation

### 1. Enregistrer des candidats (ADMIN)

```solidity
voting.registerCandidate("Alice", payable(candidateWallet));
```

### 2. Passer en phase de financement (ADMIN)

```solidity
voting.setWorkflowStatus(Voting.WorkflowStatus.FOUND_CANDIDATES);
```

### 3. Financer un candidat (FOUNDER)

```solidity
voting.fundCandidate{value: 1 ether}(candidateId);
```

### 4. Activer le vote (ADMIN)

```solidity
voting.setWorkflowStatus(Voting.WorkflowStatus.VOTE);
```

### 5. Voter (après 1h)

```solidity
voting.vote(candidateId);
```

### 6. Terminer le vote (ADMIN)

```solidity
voting.setWorkflowStatus(Voting.WorkflowStatus.COMPLETED);
```

### 7. Déterminer le gagnant

```solidity
(uint256 winnerId, string memory winnerName, uint256 voteCount) = voting.getWinner();
```

### 8. Retirer les fonds (WITHDRAWER)

```solidity
voting.withdraw(payable(recipient));
```

## 🔐 Rôles

- **ADMIN_ROLE** : Enregistre les candidats et change le workflow
- **FOUNDER_ROLE** : Finance les candidats
- **WITHDRAWER_ROLE** : Retire les fonds (uniquement en COMPLETED)

## 🛡️ Sécurité

- Utilisation d'OpenZeppelin AccessControl pour les rôles
- ReentrancyGuard pour le withdraw
- Utilisation de `call` pour les transfers ETH (sécurisé)
- Validations complètes (address(0), montants, etc.)
- NFT anti-double vote


## 📝 License

MIT

## 👤 Auteur

Développé dans le cadre d'une évaluation de Master 2.
