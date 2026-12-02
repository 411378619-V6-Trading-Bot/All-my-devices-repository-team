#!/data/data/com.termux/files/usr/bin/bash
set -Eeuo pipefail

SOURCE="$HOME/GenX_FX"
VENV="$HOME/.venvs/google-cloud-cli"
ARCHIVE="$TMPDIR/GenX_FX_$(date +%Y%m%d_%H%M%S).tar.gz"
DEST="cloudshell:~/uploads/GenX_FX"

echo "======================================"
echo " GENX TERMUX → GOOGLE CLOUD SHELL"
echo "======================================"

# 1. Install Termux dependencies
echo "[1/6] Installing Termux dependencies..."
pkg update -y
pkg install -y python git tar gzip coreutils curl

# 2. Check Python and install Google Cloud CLI
echo "[2/6] Preparing Google Cloud CLI..."
python --version
python -m venv "$VENV"

"$VENV/bin/pip" install --upgrade pip setuptools wheel

# Google's CLI package distribution
"$VENV/bin/pip" install --upgrade google-cloud-cli

export PATH="$VENV/bin:$PATH"

if ! command -v gcloud >/dev/null 2>&1; then
    echo "ERROR: gcloud was not installed successfully."
    echo "See Google's installation guide:"
    echo "https://cloud.google.com/sdk/docs/install"
    exit 1
fi

gcloud --version

# 3. Check repository
echo "[3/6] Checking GenX_FX..."
[[ -d "$SOURCE" ]] || {
    echo "ERROR: $SOURCE not found."
    exit 1
}

# 4. Authenticate if needed
echo "[4/6] Checking Google Cloud authentication..."
if ! gcloud auth list --filter=status:ACTIVE --format='value(account)' | grep -q .; then
    echo "Sign in to your Google account:"
    gcloud auth login
fi

# 5. Create archive
echo "[5/6] Packaging repository..."
tar -czf "$ARCHIVE" \
    --exclude='.git' \
    --exclude='node_modules' \
    --exclude='.venv' \
    --exclude='venv' \
    --exclude='__pycache__' \
    --exclude='.env' \
    --exclude='.env.*' \
    --exclude='vault' \
    --exclude='.ssh' \
    --exclude='*.pem' \
    --exclude='*.key' \
    -C "$HOME" GenX_FX

LOCAL_HASH="$(sha256sum "$ARCHIVE" | awk '{print $1}')"

# 6. Upload and verify
echo "[6/6] Connecting to Cloud Shell..."
gcloud cloud-shell ssh --command="mkdir -p ~/uploads/GenX_FX"

gcloud cloud-shell scp \
    "localhost:$ARCHIVE" \
    "$DEST/"

FILENAME="$(basename "$ARCHIVE")"

REMOTE_HASH="$(
    gcloud cloud-shell ssh \
      --command="sha256sum ~/uploads/GenX_FX/$FILENAME" |
      awk 'NF {print $1; exit}'
)"

if [[ "$LOCAL_HASH" != "$REMOTE_HASH" ]]; then
    echo "ERROR: SHA256 mismatch."
    exit 1
fi

echo ""
echo "======================================"
echo " GENX UPLOAD VERIFIED"
echo "======================================"
echo "Cloud Shell: ~/uploads/GenX_FX/$FILENAME"
echo "SHA256: $REMOTE_HASH"
echo ""
echo "Extract inside Cloud Shell:"
echo "mkdir -p ~/workspace"
echo "tar -xzf ~/uploads/GenX_FX/$FILENAME -C ~/workspace"
