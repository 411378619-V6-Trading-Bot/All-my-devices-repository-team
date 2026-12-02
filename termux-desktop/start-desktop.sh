#!/data/data/com.termux/files/usr/bin/bash
termux-x11 :1 >/dev/null 2>&1 &
sleep 3
proot-distro login ubuntu:24.04 --shared-tmp -- bash -lc '
export DISPLAY=:1
export XDG_RUNTIME_DIR=/tmp
apt update && apt install -y xfce4 xfce4-terminal dbus-x11
dbus-launch --exit-with-session xfce4-session
'
