#!/data/data/com.termux/files/usr/bin/bash
set -Eeuo pipefail

echo "===== GENX GITHUB BASH INSTALLER ====="

pkg update -y
pkg install -y git openssh gh curl jq nano bash-completion

# Git identity
git config --global user.name "GenXdbX"
git config --global user.email "genxdbxfx3@gmail.com"
git config --global init.defaultBranch main
git config --global pull.ff only

# SSH identity
KEY="$HOME/.ssh/genx_github_ed25519_2026"

if [ ! -f "$KEY" ] || [ ! -f "$KEY.pub" ]; then
    echo "ERROR: New SSH key not found."
    exit 1
fi

mkdir -p ~/.ssh
chmod 700 ~/.ssh

cat > ~/.ssh/config <<SSH
Host github.com
    HostName github.com
    User git
    IdentityFile $KEY
    IdentitiesOnly yes
SSH
chmod 600 ~/.ssh/config

# Project shortcuts
cat > ~/.github_aliases <<'ALIASES'
alias ghme='gh api user --jq .login'
alias ghrepo='gh repo view'
alias ghstatus='gh auth status'
alias ghpr='gh pr list'
alias ghissue='gh issue list'
alias ghrelease='gh release list'
alias ghsync='git fetch origin'
alias gs='git status -sb'
alias gx='cd ~/GenX_FX'
ALIASES

grep -q 'github_aliases' ~/.bashrc 2>/dev/null ||
echo '[ -f "$HOME/.github_aliases" ] && source "$HOME/.github_aliases"' >> ~/.bashrc

# Project directory
mkdir -p ~/GenX_FX

echo
echo "===== INSTALLED VERSIONS ====="
git --version
gh --version
ssh -V

echo
echo "===== PUBLIC SSH KEY ====="
cat "$KEY.pub"

echo
echo "===== NEXT ACTION ====="
echo "Run: source ~/.bashrc"
echo "Then: gh auth login"
echo "Choose GitHub.com, SSH, and browser authentication."
echo
echo "===== GENX_FX READY FOR AUTHENTICATION ====="
