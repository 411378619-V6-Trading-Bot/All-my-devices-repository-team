#!/data/data/com.termux/files/usr/bin/bash
set -u

echo "===== GENX_FX LIVE RECOVERY AUDIT ====="
date
echo

for DIR in "$HOME/GenX_FX" "$HOME/GenX_FX-repo"; do
    echo "===== $DIR ====="
    if [ -d "$DIR" ]; then
        if git -C "$DIR" rev-parse --is-inside-work-tree 2>/dev/null; then
            git -C "$DIR" status -sb
            git -C "$DIR" remote -v
            git -C "$DIR" branch -vv
        else
            echo "Not a Git repository"
        fi
    else
        echo "Directory not found"
    fi
    echo
done

echo "===== TRADING CONFIGURATION ====="
for FILE in "$HOME/GenX_FX-repo/.env" "$HOME/GenX_FX/.env"; do
    if [ -f "$FILE" ]; then
        echo "Found: $FILE"
        grep -E '^(GENX_MODE|GENX_LIVE_TRADING|GENX_FAIL_CLOSED)=' "$FILE" \
            || echo "Trading variables not found"
    fi
done

echo
echo "===== RUNNING GENX PROCESSES ====="
pgrep -af 'genx|mt5|metatrader|trading' || true

echo
echo "===== TMUX ====="
tmux ls 2>/dev/null || true

echo
echo "===== SSH ====="
ssh-add -l 2>/dev/null || true

echo
echo "===== AUDIT COMPLETE ====="
