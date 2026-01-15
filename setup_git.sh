#!/bin/bash
# Script pour initialiser Git et préparer le push

echo "🔧 Configuration Git pour le projet"
echo "===================================="
echo ""

# Initialiser Git
if [ ! -d .git ]; then
    echo "📦 Initialisation de Git..."
    git init
    echo "✅ Git initialisé"
else
    echo "✅ Git déjà initialisé"
fi

echo ""

# Vérifier .gitignore
if [ -f .gitignore ]; then
    echo "✅ .gitignore présent"
    if grep -q "\.env" .gitignore; then
        echo "✅ .env est bien dans .gitignore"
    else
        echo "⚠️  Ajout de .env dans .gitignore"
        echo ".env" >> .gitignore
    fi
else
    echo "📝 Création de .gitignore"
    cat > .gitignore << EOF
# Compiler files
cache/
out/

# Ignores development broadcast logs
!/broadcast
/broadcast/*/31337/
/broadcast/**/dry-run/

# Dotenv file
.env
EOF
fi

echo ""
echo "📋 Fichiers à ajouter :"
git status --short 2>/dev/null || echo "Git pas encore configuré"

echo ""
echo "✅ Prêt pour le commit !"
echo ""
echo "Prochaines étapes :"
echo "1. git add ."
echo "2. git commit -m 'Système de vote avec workflow et NFT'"
echo "3. Créer un repo PUBLIC sur GitHub"
echo "4. git remote add origin https://github.com/USERNAME/REPO.git"
echo "5. git push -u origin main"
