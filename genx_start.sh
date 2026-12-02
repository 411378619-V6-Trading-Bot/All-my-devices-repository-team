#!/data/data/com.termux/files/usr/bin/bash
set -Eeuo pipefail

# ==========================================
# GENX_FX | TERMUX REMOTE CONTROLLER
# Owner: NUNA
# GitHub: GenXdbX
# ==========================================

REPO="https://github.com/GenXdbX/GenX_FX.git"
PROJECT="$HOME/GenX_FX"
KEY="$HOME/.ssh/genx_github_ed25519_2026"
EMAIL="genxdbxfx3@gmail.com"

echo
echo "======================================"
echo "       GENX_FX TERMUX BOOTSTRAP"
echo "======================================"

# 1. Update Termux packages
echo "[1/9] Updating Termux..."
pkg update -y
pkg upgrade -y

# 2. Install development tools
echo "[2/9] Installing development tools..."
pkg install -y \
  git openssh python clang make cmake \
  curl wget nano vim tmux jq \
  openssl tar unzip zip rsync

# 3. Android shared storage permission
echo "[3/9] Requesting storage permission..."
termux-setup-storage || true

# 4. Create workspace
echo "[4/9] Creating GenX workspace..."
mkdir -p "$PROJECT"/{core,agents,skills,scripts,config,data,logs,vault,workspace,docs}
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"

# 5. Configure Git identity
echo "[5/9] Configuring Git..."
git config --global user.name "GenXdbX"
git config --global user.email "$EMAIL"
git config --global init.defaultBranch main
git config --global pull.ff only

# 6. Generate a NEW SSH key
# Existing older key is preserved and not reused.
echo "[6/9] Preparing GitHub SSH key..."
if [ ! -f "$KEY" ]; then
  echo "Create a passphrase for your new SSH key."
  ssh-keygen -t ed25519 -a 64 -f "$KEY" \
    -C "GenXdbX-Termux-Android-2026"
else
  echo "New key already exists; keeping it."
fi
chmod 600 "$KEY"
chmod 644 "$KEY.pub"

# Configure GitHub SSH
touch "$HOME/.ssh/config"
if ! grep -q "IdentityFile $KEY" "$HOME/.ssh/config"; then
  cat >> "$HOME/.ssh/config" <<EOF

Host github.com
    HostName github.com
    User git
    IdentityFile $KEY
    IdentitiesOnly yes
EOF
fi
chmod 600 "$HOME/.ssh/config"

# Add GitHub host fingerprint to known_hosts
touch "$HOME/.ssh/known_hosts"
ssh-keyscan -H github.com 2>/dev/null >> "$HOME/.ssh/known_hosts" || true

# 7. Clone or inspect repository
echo "[7/9] Preparing GenX_FX repository..."
if [ ! -d "$PROJECT/.git" ]; then
  if [ -d "$PROJECT" ] && [ "$(find "$PROJECT" -mindepth 1 -maxdepth 1 | wc -l)" -gt 0 ]; then
    echo "WARNING: $PROJECT exists and is not a Git repository."
    echo "Keeping existing files; no clone performed."
  else
    rmdir "$PROJECT" 2>/dev/null || true
    if git clone "$REPO" "$PROJECT"; then
      echo "Repository cloned successfully."
    else
      echo "Clone failed. Check network access and repository visibility."
      mkdir -p "$PROJECT"
    fi
  fi
else
  echo "Repository already exists. Fetching remote updates..."
  git -C "$PROJECT" fetch origin || true
fi

# 8. Python environment and safe trading defaults
echo "[8/9] Preparing Python environment..."
cd "$PROJECT"

if [ ! -d ".venv" ]; then
  python -m venv .venv
fi

cat > .env.example <<'EOF'
# GenX_FX SAFE DEFAULTS
GENX_MODE=demo
GENX_LIVE_TRADING=false
GENX_FAIL_CLOSED=true
EOF

if [ ! -f ".gitignore" ]; then
  cat > .gitignore <<'EOF'
.env
.env.*
!.env.example
.venv/
__pycache__/
*.pyc
logs/
*.log
vault/
EOF
fi

# Never overwrite an existing local environment file.
if [ ! -f ".env" ]; then
  cp .env.example .env
fi

# 9. Display setup results
echo "[9/9] Setup summary..."
echo
echo "PROJECT: $PROJECT"
echo "PYTHON:  $(python --version)"
echo "GIT:     $(git --version)"
echo "SSH KEY: $KEY"
echo
echo "======================================"
echo " NEW GITHUB PUBLIC KEY"
echo "======================================"
cat "$KEY.pub"
echo
echo "======================================"
echo " NEXT ACTIONS"
echo "======================================"
echo "1. Add the public key to GitHub > Settings > SSH keys."
echo "2. Test: ssh -T git@github.com"
echo "3. Activate Python: source .venv/bin/activate"
echo "4. Open project: cd ~/GenX_FX"
echo
echo "LIVE TRADING: DISABLED"
echo "FAIL CLOSED:  ENABLED"
echo "======================================"

# Open persistent development session
if [ -n "${TMUX:-}" ]; then
  echo "Already inside tmux. Setup complete."
else
  exec tmux new-session -A -s genx -c "$PROJECT"
fi
