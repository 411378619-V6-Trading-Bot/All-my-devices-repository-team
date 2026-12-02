#!/data/data/com.termux/files/usr/bin/bash

set -euo pipefail

ROOT="$HOME/GenX_FX"
ENV_FILE="$ROOT/.env"
SECRET_DIR="$ROOT/.env.d"
BACKUP_DIR="$ROOT/.secrets/backups"
LOG_DIR="$ROOT/logs"

mkdir -p "$SECRET_DIR" "$BACKUP_DIR" "$LOG_DIR"

timestamp="$(date '+%Y%m%d_%H%M%S')"

# Backup current .env before rotation
if [ -f "$ENV_FILE" ]; then
    cp "$ENV_FILE" "$BACKUP_DIR/.env.$timestamp.bak"
    chmod 600 "$BACKUP_DIR/.env.$timestamp.bak"
fi

# Secure random generator
gen_secret() {
    openssl rand -hex 32
}

# Generate local application secrets
GENX_APP_SECRET="$(gen_secret)"
GENX_JWT_SECRET="$(gen_secret)"
GENX_WEBHOOK_SECRET="$(gen_secret)"
GENX_ENCRYPTION_KEY="$(gen_secret)"

# Store individual secrets
printf '%s\n' "$GENX_APP_SECRET" > "$SECRET_DIR/GENX_APP_SECRET"
printf '%s\n' "$GENX_JWT_SECRET" > "$SECRET_DIR/GENX_JWT_SECRET"
printf '%s\n' "$GENX_WEBHOOK_SECRET" > "$SECRET_DIR/GENX_WEBHOOK_SECRET"
printf '%s\n' "$GENX_ENCRYPTION_KEY" > "$SECRET_DIR/GENX_ENCRYPTION_KEY"

chmod 600 "$SECRET_DIR"/*

# Rebuild .env from secret files
cat > "$ENV_FILE" <<EOF2
# GENX_FX local environment
# Generated: $timestamp
# DO NOT COMMIT THIS FILE

GENX_APP_SECRET=$(cat "$SECRET_DIR/GENX_APP_SECRET")
GENX_JWT_SECRET=$(cat "$SECRET_DIR/GENX_JWT_SECRET")
GENX_WEBHOOK_SECRET=$(cat "$SECRET_DIR/GENX_WEBHOOK_SECRET")
GENX_ENCRYPTION_KEY=$(cat "$SECRET_DIR/GENX_ENCRYPTION_KEY")

# MT5/Broker credentials:
# Add these manually or load them from your secure credential store.
# MT5_LOGIN=
# MT5_PASSWORD=
# MT5_SERVER=

GENX_ENV=development
GENX_NODE=termux
GENX_SECRET_ROTATED_AT=$timestamp
EOF2

chmod 600 "$ENV_FILE"

printf '[%s] GENX secrets rotated successfully\n' \
    "$(date '+%Y-%m-%d %H:%M:%S')" >> "$LOG_DIR/secret_rotation.log"

echo "======================================"
echo " GENX_FX Secret Rotation Complete"
echo "======================================"
echo "Environment : $ENV_FILE"
echo "Secrets     : $SECRET_DIR"
echo "Backup      : $BACKUP_DIR"
echo "Log         : $LOG_DIR/secret_rotation.log"
echo
echo "Broker credentials were NOT changed."
