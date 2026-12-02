#!/data/data/com.termux/files/usr/bin/bash
set -Eeuo pipefail

REPO="git@github.com:GenXdbX/GenX_FX.git"
BRANCH="indexing/Auto-pip-lots-trading-power-by-TXZ-W09"
KEY="$HOME/.ssh/genx_github_ed25519_2026"
PROJECT="$HOME/GenX_FX"

echo "===== GENX_FX BRANCH DEPLOYMENT ====="

# Verify SSH key
if [ ! -f "$KEY" ] || [ ! -f "$KEY.pub" ]; then
    echo "ERROR: SSH key not found: $KEY"
    exit 1
fi

mkdir -p ~/.ssh
chmod 700 ~/.ssh
chmod 600 "$KEY"

# Configure GitHub SSH
cat > ~/.ssh/config <<EOF
Host github.com
    HostName github.com
    User git
    IdentityFile $KEY
    IdentitiesOnly yes
EOF
chmod 600 ~/.ssh/config

# Verify GitHub access before changing anything
echo "[1/5] Testing GitHub SSH..."
ssh -o BatchMode=yes -T git@github.com || {
    echo "SSH authentication failed."
    echo "Register your public key at https://github.com/settings/keys"
    exit 1
}

# Prepare repository without overwriting an existing workspace
echo "[2/5] Preparing repository..."

if [ -d "$PROJECT/.git" ]; then
    cd "$PROJECT"
elif [ ! -e "$PROJECT" ] || [ -z "$(ls -A "$PROJECT" 2>/dev/null)" ]; then
    rmdir "$PROJECT" 2>/dev/null || true
    git clone "$REPO" "$PROJECT"
    cd "$PROJECT"
else
    PROJECT="$HOME/GenX_FX-repo"
    if [ ! -d "$PROJECT/.git" ]; then
        git clone "$REPO" "$PROJECT"
    fi
    cd "$PROJECT"
    echo "Existing non-Git workspace preserved at ~/GenX_FX"
    echo "Using separate repository at $PROJECT"
fi

# Fetch latest main
echo "[3/5] Fetching origin..."
git fetch origin

git show-ref --verify --quiet refs/remotes/origin/main || {
    echo "ERROR: origin/main not found. No branch pushed."
    exit 1
}

# Create or reuse requested branch
echo "[4/5] Creating branch..."
if git show-ref --verify --quiet "refs/heads/$BRANCH"; then
    git switch "$BRANCH"
elif git ls-remote --exit-code --heads origin "$BRANCH" >/dev/null 2>&1; then
    git switch --track "origin/$BRANCH"
else
    git switch -c "$BRANCH" origin/main
fi

# Push branch
echo "[5/5] Pushing branch..."
git push -u origin "$BRANCH"

echo
echo "===== DEPLOYMENT COMPLETE ====="
git status -sb
echo "Branch: $BRANCH"
echo "Repository: $REPO"
echo "Local path: $PROJECT"
echo "URL: https://github.com/GenXdbX/GenX_FX/tree/$BRANCH"
