#!/usr/bin/env bash
# ChesOS: Debian 13 (trixie) + KDE Plasma, live ISO s instalerom.
# Pokretanje na Debianu 13:  sudo bash build-chesos.sh
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Pokreni sa: sudo bash $0"; exit 1; }

apt-get update
apt-get install -y live-build

# Uvijek nova mapa, da se ne dira ništa postojeće
DIR="$(mktemp -d "$PWD/chesos-build.XXXXXX")"
chmod 755 "$DIR"
cd "$DIR"

lb config \
  --distribution trixie \
  --architectures amd64 \
  --archive-areas "main contrib non-free-firmware" \
  --debian-installer none \
  --image-name chesos \
  --iso-application "ChesOS" \
  --iso-volume "CHESOS" \
  --bootappend-live "boot=live components hostname=chesos username=ches locales=hr_HR.UTF-8 keyboard-layouts=hr timezone=Europe/Zagreb"

# Programi u sustavu
mkdir -p config/package-lists
cat > config/package-lists/chesos.list.chroot <<'EOF'
kde-plasma-desktop
sddm
plasma-nm
plasma-pa
konsole
dolphin
kate
ark
gwenview
okular
firefox-esr
firefox-esr-l10n-hr
vlc
calamares
calamares-settings-debian
locales
firmware-linux
firmware-iwlwifi
firmware-realtek
firmware-atheros
EOF

# Ime sustava
mkdir -p config/hooks/normal
cat > config/hooks/normal/9000-chesos.hook.chroot <<'EOF'
#!/bin/sh
set -e
# divert: da ažuriranja Debiana ne vrate staro ime
dpkg-divert --local --rename --add /usr/lib/os-release
cat > /usr/lib/os-release <<'OS'
PRETTY_NAME="ChesOS 1.0"
NAME="ChesOS"
VERSION_ID="13"
VERSION="1.0"
VERSION_CODENAME=trixie
ID=debian
OS
echo "ChesOS 1.0 \\n \\l" > /etc/issue
EOF
chmod +x config/hooks/normal/9000-chesos.hook.chroot

lb build

echo
echo "Gotovo! ISO je ovdje:"
ls -lh "$DIR"/*.iso
