#!/usr/bin/env bash
# ChesOS live ISO with installer (KDE Plasma).
# Run as root on the build system:  sudo bash build-chesos.sh
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Run with: sudo bash $0"; exit 1; }

apt-get update
apt-get install -y live-build librsvg2-bin fonts-dejavu-core

DIR="$(mktemp -d "$PWD/chesos-build.XXXXXX")"
chmod 755 "$DIR"
cd "$DIR"

lb config \
  --distribution trixie \
  --architectures amd64 \
  --archive-areas "main contrib non-free-firmware" \
  --debian-installer none \
  --uefi-secure-boot disable \
  --image-name chesos \
  --iso-application "ChesOS" \
  --iso-publisher "ChesOS" \
  --iso-volume "CHESOS" \
  --bootappend-live "boot=live components hostname=chesos username=ches user-fullname=Ches locales=hr_HR.UTF-8 keyboard-layouts=hr timezone=Europe/Zagreb"

mkdir -p config/package-lists
cat > config/package-lists/chesos.list.chroot <<'EOF'
kde-plasma-desktop
sddm
desktop-base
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

# ---------- Artwork ----------
ART=config/includes.chroot_after_packages/usr/share/chesos
mkdir -p "$ART"

cat > "$ART/wallpaper.svg" <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080">
  <rect width="1920" height="1080" fill="#14182b"/>
  <text x="960" y="575" font-family="DejaVu Sans" font-size="120" font-weight="bold" fill="#f4c95d" text-anchor="middle">ChesOS</text>
</svg>
EOF
cat > "$ART/logo.svg" <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256">
  <rect width="256" height="256" rx="48" fill="#14182b"/>
  <text x="128" y="180" font-family="DejaVu Sans" font-size="150" font-weight="bold" fill="#f4c95d" text-anchor="middle">C</text>
</svg>
EOF
rsvg-convert "$ART/wallpaper.svg" -o "$ART/wallpaper.png"
rsvg-convert "$ART/logo.svg" -o "$ART/logo.png"

# ---------- Boot menu ----------
mkdir -p config/bootloaders
cp -a /usr/share/live/build/bootloaders/. config/bootloaders/
find config/bootloaders -name 'splash*' -delete
for d in isolinux syslinux_common grub-pc; do
  mkdir -p "config/bootloaders/$d"
  rsvg-convert -w 640 -h 480 --keep-aspect-ratio=false "$ART/wallpaper.svg" -o "config/bootloaders/$d/splash.png"
done
find config/bootloaders -type f \( -name '*.cfg' -o -name '*.txt' \) \
  -exec sed -i 's/Debian GNU\/Linux/ChesOS/g; s/Debian/ChesOS/g' {} +

# ---------- System rebrand ----------
mkdir -p config/hooks/normal
cat > config/hooks/normal/9000-chesos.hook.chroot <<'EOF'
#!/bin/sh
set -e
A=/usr/share/chesos

# System name
dpkg-divert --local --rename --add /usr/lib/os-release
cat > /usr/lib/os-release <<'OS'
PRETTY_NAME="ChesOS 1.0"
NAME="ChesOS"
VERSION_ID="1.0"
VERSION="1.0"
VERSION_CODENAME=trixie
ID=chesos
ID_LIKE=debian
LOGO=distributor-logo
OS
echo 'ChesOS 1.0 \n \l' > /etc/issue
echo 'ChesOS 1.0' > /etc/issue.net
: > /etc/motd

# Wallpaper, login screen and logos
find /usr/share/desktop-base -type f -name '*.svg' -exec cp "$A/wallpaper.svg" {} \;
find /usr/share/desktop-base -type f -name '*.png' -exec cp "$A/wallpaper.png" {} \;
mkdir -p /usr/share/icons/hicolor/scalable/apps /usr/share/pixmaps
cp "$A/logo.svg" /usr/share/icons/hicolor/scalable/apps/distributor-logo.svg
cp "$A/logo.png" /usr/share/pixmaps/distributor-logo.png
cp "$A/logo.png" /usr/share/pixmaps/debian-logo.png

# KDE "About this System"
mkdir -p /etc/xdg
cat > /etc/xdg/kcm-about-distrorc <<'KDE'
[General]
Name=ChesOS
LogoPath=/usr/share/chesos/logo.png
Website=
KDE

# Boot menu of the installed system
mkdir -p /etc/default/grub.d
cat > /etc/default/grub.d/99-chesos.cfg <<'GRUB'
GRUB_DISTRIBUTOR="ChesOS"
GRUB_BACKGROUND="/usr/share/chesos/wallpaper.png"
GRUB_THEME=""
GRUB

# Installer
B=/etc/calamares/branding
cp -r "$B/debian" "$B/chesos"
find "$B/chesos" -type f \( -name '*.desc' -o -name '*.qml' \) \
  -exec sed -i 's/Debian GNU\/Linux/ChesOS/g; s/Debian/ChesOS/g' {} +
sed -i 's/^componentName:.*/componentName: chesos/; s#https\?://[^" ]*debian\.org[^" ]*##g' "$B/chesos/branding.desc"
find "$B/chesos" -type f -name '*.png' -exec cp "$A/logo.png" {} \;
find "$B/chesos" -type f -name '*.svg' -exec cp "$A/logo.svg" {} \;
sed -i 's/^branding:.*/branding: chesos/' /etc/calamares/settings.conf

for f in /usr/share/applications/*calamares*.desktop /usr/share/applications/*install-debian*.desktop; do
  [ -f "$f" ] || continue
  sed -i '/^Name\[/d; /^GenericName\[/d; /^Comment\[/d' "$f"
  sed -i 's/^Name=.*/Name=Install ChesOS/; s/^Icon=.*/Icon=distributor-logo/; s/Debian/ChesOS/g' "$f"
done

# Firefox without the distro bookmarks
mkdir -p /etc/firefox-esr/policies
cat > /etc/firefox-esr/policies/policies.json <<'FF'
{ "policies": { "NoDefaultBookmarks": true, "Homepage": { "URL": "about:home" } } }
FF
EOF
chmod +x config/hooks/normal/9000-chesos.hook.chroot

lb build

echo
echo "Done! Your ISO:"
ls -lh "$DIR"/*.iso
