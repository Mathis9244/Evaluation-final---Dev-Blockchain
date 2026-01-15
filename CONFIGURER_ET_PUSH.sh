#!/bin/bash
# Script complet pour configurer Git et push

set -e

echo "🔧 Configuration Git et Push vers GitHub"
echo "========================================="
echo ""

# Configurer Git (remplacer par vos informations)
echo "📝 Configuration de Git..."
read -p "Votre nom: " GIT_NAME
read -p "Votre email: " GIT_EMAIL

git config user.name "$GIT_NAME"
git config user.email "$GIT_EMAIL"

echo "✅ Git configuré"
echo ""

# Ajouter les fichiers
echo "📝 Ajout des fichiers..."
git add src/ script/ test/ README.md foundry.toml remappings.txt .gitignore
git add lib/forge-std lib/openzeppelin-contracts

# Vérifier le statut
echo ""
echo "📋 Fichiers à commiter:"
git status --short

echo ""
read -p "Continuer le commit ? (y/n) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Annulé"
    exit 1
fi

# Commit
echo ""
echo "💾 Commit..."
git commit -m "Système de vote avec workflow et NFT - Évaluation finale"

# Remote
echo ""
echo "🔗 Configuration du remote..."
git remote remove origin 2>/dev/null || true
git remote add origin https://github.com/Mathis9244/Evaluation-final---Dev-Blockchain.git

# Branche
echo ""
echo "🌿 Configuration de la branche..."
git branch -M main

# Push
echo ""
echo "⬆️  Push vers GitHub..."
git push -u origin main

echo ""
echo "✅ Push réussi !"
echo ""
echo "Votre repo est disponible sur :"
echo "https://github.com/Mathis9244/Evaluation-final---Dev-Blockchain"

