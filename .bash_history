  exit 1
}

rclone version
rclone listremotes

if rclone listremotes | grep -qx 'G:'; then
  echo "Google Drive remote G detected"
  rclone about G:
  rclone lsd G:
else
  echo "Remote G not configured. Run: rclone config"
  exit 1
fi

echo "=== CHECK COMPLETE ==="
EOF

chmod +x ~/genx-rclone-check.sh
~/genx-rclone-check.sh
pkg update -y && pkg upgrade -y && pkg install rclone -y
( set -e; echo "=== GENX TERMUX DNS / MIRROR REPAIR ===";  echo "[1] Testing network"; ping -c 1 1.1.1.1 || true;  echo "[2] Switching to official Cloudflare mirror"; mkdir -p "$PREFIX/etc/apt/sources.list.d";  printf '%s\n' 'deb https://packages-cf.termux.dev/apt/termux-main stable main' > "$PREFIX/etc/apt/sources.list";  echo "[3] Refreshing package indexes"; apt-get clean; apt-get update;  echo "[4] Installing rclone"; pkg install rclone -y;  echo "[5] Verifying"; rclone version;  echo "=== INSTALLATION COMPLETE ==="; )
( set -u;  echo "=== GENX REPOSITORY RECOVERY ==="; 
echo "--- DNS ---"; getprop net.dns1; getprop net.dns2; 
mkdir -p "$PREFIX/etc/apt"
cat > "$PREFIX/etc/apt/sources.list" <<'EOF'
deb https://packages.termux.dev/apt/termux-main stable main
EOF
 
for f in "$PREFIX"/etc/apt/sources.list.d/*.list; do   [ -f "$f" ] && mv "$f" "$f.disabled"; done; 
apt-get clean; rm -rf "$PREFIX/var/lib/apt/lists/"*; 
echo "--- NETWORK TEST ---"; curl -I --connect-timeout 10 https://packages.termux.dev/apt/termux-main/;  echo "--- PACKAGE UPDATE ---"; apt-get update;  echo "--- INSTALL RCLONE ---"; pkg install rclone -y;  echo "--- VERIFY ---"; rclone version; )
pkg install rclone
rclone authorize "drive" "eyJzY29wZSI6ImRyaXZlIn0"
termux-wake-lock
bash <<'GENX_PUSH'
set -Eeuo pipefail

REPO="$HOME/GenX_FX"
REMOTE="git@github.com:GenXdbX/GenX_FX.git"

echo "=== GenX_FX | Termux GitHub Push ==="

# Install required tools if missing
if ! command -v git >/dev/null 2>&1; then
  pkg install -y git
fi
if ! command -v ssh >/dev/null 2>&1; then
  pkg install -y openssh
fi

mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"

# Select an existing SSH identity
KEY=""
for candidate in \
  "$HOME/.ssh/genx_github_ed25519_2026" \
  "$HOME/.ssh/genx_github_ed25519" \
  "$HOME/.ssh/id_ed25519"; do
  if [ -f "$candidate" ]; then
    KEY="$candidate"
    break
  fi
done

if [ -n "$KEY" ]; then
  chmod 600 "$KEY"
  export GIT_SSH_COMMAND="ssh -i \"$KEY\" -o IdentitiesOnly=yes"
  echo "SSH identity selected: $KEY"
else
  echo "No recognized private key found."
  echo "Using your existing SSH configuration."
fi

# Clone if necessary
if [ ! -d "$REPO" ]; then
  git clone "$REMOTE" "$REPO"
fi

cd "$REPO"

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "ERROR: Not a Git repository: $REPO"
  exit 1
fi

# Configure the correct remote
if git remote get-url origin >/dev/null 2>&1; then
  git remote set-url origin "$REMOTE"
else
  git remote add origin "$REMOTE"
fi

# Configure commit identity only if missing
git config user.name >/dev/null 2>&1 || \
  git config user.name "GenXdbX"

git config user.email >/dev/null 2>&1 || \
  git config user.email "genxdbxfx3@gmail.com"

# Stage repository changes
git add -A

# Remove common sensitive files from the staged changes
SENSITIVE="$(git diff --cached --name-only | grep -Ei \
  '(^|/)(\.env([./]|$)|\.ssh(/|$)|id_(rsa|ed25519)(\.pub)?$|[^/]*(credentials|secrets?|tokens?)[^/]*\.(json|ya?ml|toml|txt)$)|\.(pem|p12|pfx|key)$' || true)"

if [ -n "$SENSITIVE" ]; then
  echo "WARNING: Sensitive files excluded from this push:"
  printf '%s\n' "$SENSITIVE"
  while IFS= read -r file; do
    [ -z "$file" ] || git reset -q -- "$file"
  done <<< "$SENSITIVE"
fi

# Commit only when there are staged changes
if ! git diff --cached --quiet; then
  git commit -m "chore: sync GenX_FX from Termux"
else
  echo "No new changes to commit."
fi

# Ensure a valid local branch
if ! BRANCH="$(git symbolic-ref --quiet --short HEAD)"; then
  BRANCH="termux-sync-$(date +%Y%m%d-%H%M%S)"
  git switch -c "$BRANCH"
fi

echo "Repository: $(git remote get-url origin)"
echo "Branch: $BRANCH"

# Push current branch; never force-push
git push -u origin "$BRANCH"

echo
echo "=== GENX_FX PUSH SUCCESSFUL ==="
git status --short --branch
git log -1 --oneline
GENX_PUSH

bash -c '
set -e
cd "$HOME/GenX_FX"
KEY=""
for f in "$HOME"/.ssh/*; do
  [ -f "$f" ] && [ -f "$f.pub" ] || continue
  FP=$(ssh-keygen -lf "$f.pub" 2>/dev/null | awk "{print \$2}")
  if [ "$FP" = "SHA256:eVHS3xVoNlc5BBG4R80aCNqiBKHKa1yz5Qn9rRePaxs" ]; then KEY="$f"; break; fi
done
[ -n "$KEY" ] || { echo "ERROR: Matching SSH key not found"; exit 1; }
chmod 600 "$KEY"
export GIT_SSH_COMMAND="ssh -i $KEY -o IdentitiesOnly=yes"
ssh -T git@github.com || true
git remote set-url origin git@github.com:GenXdbX/GenX_FX.git
git add -A
if ! git diff --cached --quiet; then
  git commit -m "chore: sync GenX_FX from Termux"
fi
git push -u origin HEAD
echo "SUCCESS: GenX_FX pushed to GitHub"
'
mkdir -p ~/.ssh && chmod 700 ~/.ssh
echo "=== ALL TERMUX SSH PUBLIC KEY FINGERPRINTS ==="
for f in ~/.ssh/*.pub; do   [ -f "$f" ] || continue;   echo "FILE: $f";   ssh-keygen -lf "$f"; done
echo "=== SSH DIRECTORY ==="
ls -la ~/.ssh
mkdir -p ~/.ssh
chmod 700 ~/.ssh
cat > ~/.ssh/config <<'EOF'
Host github.com
    HostName github.com
    User git
    IdentityFile ~/.ssh/genx_github_ed25519
    IdentitiesOnly yes
    AddKeysToAgent yes
EOF

chmod 600 ~/.ssh/config
chmod 600 ~/.ssh/genx_github_ed25519
ssh -T git@github.com
[200~Hi GenXdbX! You've successfully authenticated,
but GitHub does not provide shell access.~
[200~
set -e
KEY="$HOME/.ssh/genxdbxfx3_ed25519"
if [ ! -f "$KEY" ] || [ ! -f "$KEY.pub" ]; then     echo "ERROR: New key not found.";     echo "Generate it first with:";     echo "ssh-keygen -t ed25519 -C 'GenXdbXfx3@gmail.com' -f $KEY";     exit 1; fi
[200~
set -e
KEY="$HOME/.ssh/genxdbxfx3_ed25519"
if [ ! -f "$KEY" ] || [ ! -f "$KEY.pub" ]; then     echo "ERROR: New key not found.";     echo "Generate it first with:";     echo "ssh-keygen -t ed25519 -C 'GenXdbXfx3@gmail.com' -f $KEY";     exit 1; fi
cat > ~/genx_to_cloudshell.sh <<'SCRIPT'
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
SCRIPT

chmod +x ~/genx_to_cloudshell.sh
bash ~/genx_to_cloudshell.sh
[200~
cat > ~/genx_cloud_upload.sh <<'SCRIPT'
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
SCRIPT

chmod +x ~/genx_cloud_upload.sh
bash ~/genx_cloud_upload.sh
~
pkg update -y && pkg install -y openssh tar gzip coreutils curl
cd "$HOME" || exit 1
tar -czf "$HOME/GenX_FX_upload.tar.gz"   --exclude='GenX_FX/.git'   --exclude='GenX_FX/node_modules'   --exclude='GenX_FX/.venv'   --exclude='GenX_FX/venv'   --exclude='GenX_FX/.env'   --exclude='GenX_FX/.env.*'   --exclude='GenX_FX/.ssh'   --exclude='GenX_FX/vault'   GenX_FX
sha256sum "$HOME/GenX_FX_upload.tar.gz"
echo "===== GENX V1 PRE-FLIGHT ====="
echo "--- RCLONE ---"
command -v rclone || echo "RCLONE_NOT_INSTALLED"
rclone listremotes 2>/dev/null || true
echo "--- DRIVE ROOT ---"
if command -v rclone >/dev/null; then   rclone lsd G: 2>/dev/null || true; fi
echo "--- TERMUX SSH KEY ---"
if [ -f ~/.ssh/genxdbxfx3_ed25519 ]; then   ssh-keygen -lf ~/.ssh/genxdbxfx3_ed25519.pub; else   echo "New Termux SSH key not found."; fi
echo "--- GITHUB AUTHENTICATION ---"
ssh -T github-genx 2>&1 || true
echo "--- LOCAL REPOSITORY ---"
git -C ~/GenX_FX status -sb 2>&1 || true
echo "--- CLOUD SHELL ARCHIVE ---"
ls -lh ~/GenX_FX_upload.tar.gz 2>/dev/null || true
echo "===== END DIAGNOSTIC ====="
mkdir -p ~/.ssh
chmod 700 ~/.ssh
cat > ~/.ssh/config <<'EOF'
Host github-genx
    HostName github.com
    User git
    IdentityFile ~/.ssh/termius_ecdsa
    IdentitiesOnly yes
EOF

chmod 600 ~/.ssh/config
chmod 600 ~/.ssh/termius_ecdsa
ssh -T github-genx
[200~
pkg update -y
pkg install -y openssh
mkdir -p ~/.ssh
chmod 700 ~/.ssh
# Register the Termius public key for Termux login
cat >> ~/.ssh/authorized_keys <<'EOF'
sk-ecdsa-sha2-nistp256@openssh.com AAAAInNrLWVjZHNhLXNoYTItbmlzdHAyNTZAb3BlbnNzaC5jb20AAAAIbmlzdHAyNTYAAABBBCAitl8+ZlvfXxvMLu0ts4ZtFcWjnWDixrlIX9/QAr1BY8NbWmBzbGz0LTGKh2ylcWNFtQ0PAkraaCZB1KB/7h8AAAALdGVybWl1cy5jb20=
EOF

chmod 600 ~/.ssh/authorized_keys
# Start SSH server
sshd
echo "=== TERMUX SSH CONNECTION DETAILS ==="
echo "Username: $(whoami)"
echo "Port: 8022"
echo "Device IP addresses:"
ip -4 addr show | grep 'inet ' || true
echo "Authorized key:"
ssh-keygen -lf <(echo 'sk-ecdsa-sha2-nistp256@openssh.com AAAAInNrLWVjZHNhLXNoYTItbmlzdHAyNTZAb3BlbnNzaC5jb20AAAAIbmlzdHAyNTYAAABBBCAitl8+ZlvfXxvMLu0ts4ZtFcWjnWDixrlIX9/QAr1BY8NbWmBzbGz0LTGKh2ylcWNFtQ0PAkraaCZB1KB/7h8AAAALdGVybWl1cy5jb20=')
~
gcloud cloud-shell ss
pkg update -y
pkg install -y openssh
mkdir -p ~/.ssh
chmod 700 ~/.ssh
# Register the Termius public key for Termux login
cat >> ~/.ssh/authorized_keys <<'EOF'
sk-ecdsa-sha2-nistp256@openssh.com AAAAInNrLWVjZHNhLXNoYTItbmlzdHAyNTZAb3BlbnNzaC5jb20AAAAIbmlzdHAyNTYAAABBBCAitl8+ZlvfXxvMLu0ts4ZtFcWjnWDixrlIX9/QAr1BY8NbWmBzbGz0LTGKh2ylcWNFtQ0PAkraaCZB1KB/7h8AAAALdGVybWl1cy5jb20=
EOF

chmod 600 ~/.ssh/authorized_keys
# Start SSH server
sshd
echo "=== TERMUX SSH CONNECTION DETAILS ==="
echo "Username: $(whoami)"
echo "Port: 8022"
echo "Device IP addresses:"
ip -4 addr show | grep 'inet ' || true
echo "Authorized key:"
ssh-keygen -lf <(echo 'sk-ecdsa-sha2-nistp256@openssh.com AAAAInNrLWVjZHNhLXNoYTItbmlzdHAyNTZAb3BlbnNzaC5jb20AAAAIbmlzdHAyNTYAAABBBCAitl8+ZlvfXxvMLu0ts4ZtFcWjnWDixrlIX9/QAr1BY8NbWmBzbGz0LTGKh2ylcWNFtQ0PAkraaCZB1KB/7h8AAAALdGVybWl1cy5jb20=')
pkg install -y net-tools
ifconfig
pkg install -y unzip
termux-setup-storage
cd ~/storage/downloads
unzip -o GenX_FX_github_config.zip
cd GenX_FX_github_config
bash install_genx_github_config.sh
termux-setup-storage
find ~/storage/shared -type f -iname 'GenX_FX_github_config.zip' 2>/dev/null
pkg install -y unzip
termux-setup-storage
ZIP="$(find ~/storage/shared -type f -iname 'GenX_FX_github_config.zip' 2>/dev/null | head -n 1)"
if [ -z "$ZIP" ]; then     echo "ZIP NOT FOUND.";     echo "Download GenX_FX_github_config.zip first.";     exit 1; fi
ssh myserver
pkg update && pkg upgrade -y
pkg install -y openssh termux-api
termux-setup-storage
mkdir -p ~/.ssh
chmod 700 ~/.ssh
chmod 600 ~/.ssh/id_ed25519 2>/dev/null || true
chmod 644 ~/.ssh/id_ed25519.pub 2>/dev/null || true
chmod 600 ~/.ssh/config 2>/dev/null || true
ssh -p 22 root@187.77.140.66
[200~pkg update && pkg upgrade -y
pkg install -y python git
pip install --upgrade pip~cd ~/GenXdbX
pip install -r requirements.txt
ssh-copy-id -i ~/.ssh/id_ed25519.pub root@187.77.140.66
ls -l ~/.ssh/id_ed25519.pub
ssh-copy-id -i ~/.ssh/id_ed25519.pub root@187.77.140.66
cat ~/.ssh/id_ed25519.pub | ssh root@187.77.140.66 'mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys'
