#!/data/data/com.termux/files/usr/bin/bash
set -Eeuo pipefail

echo "=== GENX_FX SHELL INSTALLER ==="

pkg update -y
pkg install -y bash git openssh nano tmux python curl wget jq

mkdir -p ~/GenX_FX ~/.ssh
chmod 700 ~/.ssh

KEY="$HOME/.ssh/genx_github_ed25519_2026"

if [ ! -f "$KEY" ] || [ ! -f "$KEY.pub" ]; then
    echo "ERROR: New SSH key not found: $KEY"
    exit 1
fi

chmod 600 "$KEY"
chmod 644 "$KEY.pub"

# Git identity
git config --global user.name "GenXdbX"
git config --global user.email "genxdbxfx3@gmail.com"
git config --global init.defaultBranch main
git config --global pull.ff only

# SSH configuration
touch ~/.ssh/config
if ! grep -q "Host github.com" ~/.ssh/config; then
cat >> ~/.ssh/config <<EOF

Host github.com
    HostName github.com
    User git
    IdentityFile $KEY
    IdentitiesOnly yes
EOF
fi

chmod 600 ~/.ssh/config

# Shell aliases
cat > ~/.genx_aliases <<'EOF'
alias gx='cd ~/GenX_FX'
alias gs='git status -sb'
alias gl='git log --oneline -10'
alias gp='git pull --ff-only'
alias gsync='git fetch origin'
alias gssh='ssh -T git@github.com'
alias gxt='tmux attach -t genx || tmux new -s genx'
alias py='python'
alias ll='ls -lah'
EOF

# Bash startup
if ! grep -q '.genx_aliases' ~/.bashrc 2>/dev/null; then
    echo '[ -f "$HOME/.genx_aliases" ] && source "$HOME/.genx_aliases"' >> ~/.bashrc
fi

# Safe project defaults
cat > ~/GenX_FX/.env.example <<'EOF'
GENX_MODE=demo
GENX_LIVE_TRADING=false
GENX_FAIL_CLOSED=true
EOF

# Project launcher
cat > ~/genx <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash
cd "$HOME/GenX_FX" || exit 1
exec bash -i
EOF
chmod +x ~/genx

echo
echo "=== INSTALLATION COMPLETE ==="
echo "Shell: Bash"
echo "Git identity: GenXdbX"
echo "SSH identity: genx_github_ed25519_2026"
echo "Workspace: ~/GenX_FX"
echo "Trading: DEMO ONLY"
echo
echo "Public SSH key:"
cat "$KEY.pub"
echo
echo "Next: source ~/.bashrc"
