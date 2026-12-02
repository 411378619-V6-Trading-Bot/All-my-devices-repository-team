#!/data/data/com.termux/files/usr/bin/bash
set -e

LOG="$HOME/trading_remote_setup.log"
MT5_PKG="net.metaquotes.metatrader5"

echo "[$(date)] Starting Termux trading-remote setup" | tee "$LOG"

echo "[1/6] Updating Termux..."
pkg update -y >> "$LOG" 2>&1
pkg upgrade -y >> "$LOG" 2>&1

echo "[2/6] Installing remote-control packages..."
pkg install -y openssh termux-api tmux nano >> "$LOG" 2>&1

echo "[3/6] Requesting storage permission..."
termux-setup-storage || true

echo "[4/6] Creating MT5 launcher..."
cat > "$HOME/start_mt5.sh" <<'MT5_EOF'
#!/data/data/com.termux/files/usr/bin/bash
termux-toast "Launching MetaTrader 5..."
am start --user 0 -n net.metaquotes.metatrader5/net.metaquotes.metatrader5.gui.StartActivity 2>/dev/null ||
monkey -p net.metaquotes.metatrader5 -c android.intent.category.LAUNCHER 1 ||
termux-open-url "market://details?id=net.metaquotes.metatrader5"
MT5_EOF
chmod +x "$HOME/start_mt5.sh"

echo "[5/6] Creating boot startup..."
mkdir -p "$HOME/.termux/boot"
cat > "$HOME/.termux/boot/start_remote_access" <<'BOOT_EOF'
#!/data/data/com.termux/files/usr/bin/bash
sshd
termux-notification --title "Trading remote access" --content "SSH server started on port 8022"
BOOT_EOF
chmod +x "$HOME/.termux/boot/start_remote_access"

echo "[6/6] Starting SSH server..."
sshd

cat <<INFO

=========================================================
 DEPLOYMENT COMPLETE
=========================================================
MT5 launcher: ~/start_mt5.sh
SSH port:     8022
Find phone IP: ifconfig wlan0

Open MT5 manually and log in to:
Server: Exness-MT5Real8
Login:  411534497

Never store your MT5 master password in Termux.
=========================================================
INFO

termux-toast "Trading remote setup complete"
