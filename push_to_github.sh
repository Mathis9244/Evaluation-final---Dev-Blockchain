#!/bin/bash
# Script pour push vers GitHub

set -e

echo "🚀 Push vers GitHub"
echo "==================="
echo ""

# Vérifier que .env n'est pas commité
if git ls-files | grep -q "\.env"; then
    echo "❌ ERREUR: .env est dans les fichiers à commiter !"
    echo "Retirez-le avec: git rm --cached .env"
    exit 1
fi

# Initialiser Git si nécessaire
if [ ! -d .git ]; then
    echo "📦 Initialisation de Git..."
    git init
fi

# Ajouter les fichiers (en excluant les dossiers problématiques)
echo "📝 Ajout des fichiers..."
git add src/ script/ test/ README.md foundry.toml remappings.txt .gitignore
git add lib/forge-std lib/openzeppelin-contracts 2>/dev/null || true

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

# Ajouter le remote (ou le mettre à jour)
echo ""
echo "🔗 Configuration du remote..."
git remote remove origin 2>/dev/null || true
git remote add origin https://github.com/Mathis9244/Evaluation-final---Dev-Blockchain.git

# Changer la branche en main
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
echo ""
echo "📧 N'oubliez pas d'envoyer l'email à gb.palmera.it@gmail.com"
