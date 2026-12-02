#!/data/data/com.termux/files/usr/bin/bash
set -e

echo "=== GENX RCLONE GOOGLE DRIVE CHECK ==="

command -v rclone >/dev/null || {
  echo "ERROR: Install rclone first"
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
