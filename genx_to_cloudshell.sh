#!/data/data/com.termux/files/usr/bin/bash
set -Eeuo pipefail

SOURCE="${1:-$HOME/GenX_FX}"
DEST="cloudshell:~/uploads/GenX_FX"
ARCHIVE="$TMPDIR/GenX_FX_$(date +%Y%m%d_%H%M%S).tar.gz"
FILENAME="$(basename "$ARCHIVE")"

echo "=== GenX Device → Google Cloud Shell ==="

# Validate source and tools
[[ -d "$SOURCE" ]] || {
  echo "ERROR: Source directory not found: $SOURCE"
  exit 1
}

command -v gcloud >/dev/null || {
  echo "ERROR: gcloud CLI is not installed on this device."
  echo "Install/configure Google Cloud CLI on a supported local computer,"
  echo "or use Cloud Shell's Upload Files interface."
  exit 1
}

command -v tar >/dev/null || {
  echo "ERROR: tar is missing. Install it with: pkg install tar"
  exit 1
}

command -v sha256sum >/dev/null || {
  echo "ERROR: sha256sum is missing. Install coreutils."
  exit 1
}

# Verify Cloud Shell access
echo "[1/5] Checking Cloud Shell connection..."
gcloud cloud-shell ssh --command="echo CLOUD_SHELL_CONNECTED"

# Create safe archive
echo "[2/5] Packaging: $SOURCE"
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
  --exclude='id_rsa' \
  --exclude='id_ed25519' \
  -C "$(dirname "$SOURCE")" "$(basename "$SOURCE")"

LOCAL_HASH="$(sha256sum "$ARCHIVE" | awk '{print $1}')"
echo "Archive: $ARCHIVE"
echo "SHA256:  $LOCAL_HASH"

# Prepare Cloud Shell destination
echo "[3/5] Preparing Cloud Shell directory..."
gcloud cloud-shell ssh \
  --command="mkdir -p ~/uploads/GenX_FX"

# Upload archive
echo "[4/5] Uploading archive..."
gcloud cloud-shell scp \
  "localhost:$ARCHIVE" \
  "$DEST/"

# Verify remote checksum
echo "[5/5] Verifying uploaded archive..."
REMOTE_HASH="$(
  gcloud cloud-shell ssh \
    --command="sha256sum ~/uploads/GenX_FX/$FILENAME" |
    awk 'NF {print $1; exit}'
)"

if [[ "$LOCAL_HASH" != "$REMOTE_HASH" ]]; then
  echo "ERROR: SHA256 verification failed."
  echo "Local:  $LOCAL_HASH"
  echo "Remote: $REMOTE_HASH"
  exit 1
fi

echo "=== UPLOAD VERIFIED ==="
echo "Cloud Shell: ~/uploads/GenX_FX/$FILENAME"
echo "SHA256: $REMOTE_HASH"
echo ""
echo "To extract inside Cloud Shell, run:"
echo "mkdir -p ~/workspace && tar -xzf ~/uploads/GenX_FX/$FILENAME -C ~/workspace"
