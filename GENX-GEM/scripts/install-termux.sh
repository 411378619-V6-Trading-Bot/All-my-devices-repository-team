#!/data/data/com.termux/files/usr/bin/bash
set -e
pkg update -y
pkg install -y python git gh openssh
cd "$HOME/GenX/GENX-GEM"
python -m pip install .
genx-gem scan . --out reports
