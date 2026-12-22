#!/usr/bin/env bash
set -euo pipefail

# Prevent running as root so user configs (~/.config, ~/.bashrc) go to the right home directory
if [ "$EUID" -eq 0 ]; then
    echo "ERROR: Do not run this script with sudo or as root."
    echo "Run it as your normal user: bash $0"
    exit 1
fi

# Detect OS (debian vs ubuntu)
if [ -r /etc/os-release ]; then
    . /etc/os-release
    DISTRO="${ID:-}"
else
    echo "ERROR: Cannot detect OS (/etc/os-release missing)."
    exit 1
fi

if [ "$DISTRO" != "debian" ] && [ "$DISTRO" != "ubuntu" ]; then
    echo "ERROR: Unsupported distribution '$DISTRO'. This script supports Debian and Ubuntu."
    exit 1
fi

echo "=== Detected OS: $PRETTY_NAME ==="

# --- Upfront Interactive Prompts ---
echo ""
echo "Select which browser(s) you want to install (space-separated, e.g. '1' or '1 3'):"
echo "  1) LibreWolf (via extrepo)"
echo "  2) Firefox ESR"
echo "  3) Firefox (.deb from Mozilla's official APT repo)"
echo "  4) None / Skip"
read -rp "Enter choice(s) [default: 1]: " BROWSER_CHOICES
BROWSER_CHOICES="${BROWSER_CHOICES:-1}"

echo ""
read -rp "Do you want minimal plug-and-play printer support (CUPS + driverless/USB drivers)? [y/N]: " INSTALL_PRINTER
INSTALL_PRINTER="${INSTALL_PRINTER:-N}"

# Keep sudo session alive until the script finishes
sudo -v
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

echo "=== 1. Configuring Repositories & Updating System ==="
if [ "$DISTRO" = "debian" ]; then
    if [ -f /etc/apt/sources.list ] && ! grep -q "non-free-firmware" /etc/apt/sources.list; then
        sudo sed -i -E 's/\bmain[[:space:]]*$/main contrib non-free non-free-firmware/g' /etc/apt/sources.list
    fi
    if [ -f /etc/apt/sources.list.d/debian.sources ] && ! grep -q "non-free-firmware" /etc/apt/sources.list.d/debian.sources; then
        sudo sed -i -E 's/^Components:.*$/Components: main contrib non-free non-free-firmware/g' /etc/apt/sources.list.d/debian.sources
    fi
elif [ "$DISTRO" = "ubuntu" ]; then
    sudo apt-get update
    sudo apt-get install -y software-properties-common
    sudo add-apt-repository -y universe
    sudo add-apt-repository -y multiverse
fi

sudo apt-get update && sudo apt-get upgrade -y

echo "=== 2. Installing Plug-and-Play Hardware Firmware, GPU, Microcode & Power Tools ==="
if [ "$DISTRO" = "debian" ]; then
    sudo apt-get install -y \
        firmware-linux \
        firmware-linux-nonfree \
        firmware-misc-nonfree \
        firmware-iwlwifi \
        firmware-realtek \
        firmware-atheros \
        firmware-mediatek \
        firmware-sof-signed \
        intel-microcode \
        amd64-microcode \
        tlp \
        tlp-rdw \
        zram-tools
elif [ "$DISTRO" = "ubuntu" ]; then
    sudo apt-get install -y \
        linux-firmware \
        firmware-sof-signed \
        intel-microcode \
        amd64-microcode \
        tlp \
        tlp-rdw \
        zram-config
fi

# Plug-and-play GPU / Vulkan / Hardware Video Acceleration (Intel, AMD, Nouveau)
sudo apt-get install -y \
    mesa-vulkan-drivers \
    mesa-va-drivers \
    vainfo

sudo apt-get install -y intel-media-va-driver-non-free 2>/dev/null || sudo apt-get install -y intel-media-va-driver 2>/dev/null || true

sudo systemctl enable --now tlp
sudo systemctl mask systemd-rfkill.service systemd-rfkill.socket 2>/dev/null || true

echo "=== 3. Installing Minimal Xfce Core, Bluetooth, Audio & Themes ==="
sudo apt-get install -y --no-install-recommends \
    xorg \
    dbus-x11 \
    xfce4 \
    xfce4-terminal \
    xfce4-whiskermenu-plugin \
    xfce4-pulseaudio-plugin \
    xfce4-weather-plugin \
    xfce4-power-manager \
    xfce4-power-manager-plugins \
    xfce4-notifyd \
    xfce4-screenshooter \
    lightdm \
    lightdm-gtk-greeter \
    lightdm-gtk-greeter-settings \
    network-manager \
    network-manager-gnome \
    bluez \
    blueman \
    pavucontrol \
    lxpolkit \
    udisks2 \
    xdg-user-dirs \
    xdg-utils \
    fonts-noto-core \
    fonts-noto-color-emoji \
    arc-theme \
    papirus-icon-theme

if [ "$DISTRO" = "debian" ]; then
    sudo apt-get install -y --no-install-recommends pipewire-audio libspa-0.2-bluetooth
elif [ "$DISTRO" = "ubuntu" ]; then
    sudo apt-get install -y --no-install-recommends pipewire pipewire-pulse wireplumber libspa-0.2-bluetooth
fi

sudo systemctl enable bluetooth

echo "=== 4. Installing Personal APT Apps & Plug-and-Play Filesystem/USB Tools ==="
sudo apt-get install -y \
    7zip \
    bleachbit \
    bsdmainutils \
    conky-all \
    curl \
    dosfstools \
    exfatprogs \
    extrepo \
    flatpak \
    fzf \
    galculator \
    geany \
    gh \
    git \
    gparted \
    gvfs \
    gvfs-backends \
    gvfs-fuse \
    htop \
    synaptic \
    jq \
    make \
    mpv \
    mtp-tools \
    ntfs-3g \
    numlockx \
    redshift \
    thunar-volman \
    thunar-archive-plugin \
    tumbler \
    unzip \
    usbutils \
    pciutils \
    viewnior \
    xarchiver

sudo apt-get install -y 7zip-rar 2>/dev/null || sudo apt-get install -y p7zip-rar 2>/dev/null || true

echo "=== 5. Installing Selected Browser(s) ==="
install_librewolf() {
    echo "-> Installing LibreWolf via extrepo..."
    sudo extrepo enable librewolf
    sudo apt-get update && sudo apt-get install -y librewolf
}

install_firefox_esr() {
    echo "-> Installing Firefox ESR..."
    if [ "$DISTRO" = "ubuntu" ]; then
        sudo add-apt-repository -y ppa:mozillateam/ppa
        sudo apt-get update
    fi
    sudo apt-get install -y firefox-esr
}

install_firefox_deb() {
    echo "-> Installing Firefox (.deb) from Mozilla APT repository..."
    sudo install -d -m 0755 /etc/apt/keyrings
    curl -fsSL https://packages.mozilla.org/apt/repo-signing-key.gpg | sudo tee /etc/apt/keyrings/packages.mozilla.org.asc > /dev/null
    echo "deb [signed-by=/etc/apt/keyrings/packages.mozilla.org.asc] https://packages.mozilla.org/apt mozilla main" | sudo tee /etc/apt/sources.list.d/mozilla.list > /dev/null
    sudo tee /etc/apt/preferences.d/mozilla > /dev/null << 'EOF'
Package: *
Pin: origin packages.mozilla.org
Pin-Priority: 1000

Package: firefox*
Pin: release o=Ubuntu
Pin-Priority: -1
EOF
    if [ "$DISTRO" = "ubuntu" ] && command -v snap >/dev/null 2>&1; then
        sudo snap remove firefox 2>/dev/null || true
    fi
    sudo apt-get update && sudo apt-get install -y firefox
}

for choice in $BROWSER_CHOICES; do
    case "$choice" in
        1) install_librewolf ;;
        2) install_firefox_esr ;;
        3) install_firefox_deb ;;
        4) echo "-> Skipping browser installation." ;;
        *) echo "-> Warning: Invalid browser choice '$choice', skipping." ;;
    esac
done

echo "=== 6. Installing GitHub Tools (pfetch & pmrp-ng) ==="
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

git clone --depth 1 https://github.com/dylanaraps/pfetch.git "$TMP_DIR/pfetch"
sudo make -C "$TMP_DIR/pfetch" install

touch "$HOME/.bashrc"
if ! grep -qxF "pfetch" "$HOME/.bashrc"; then
    echo "pfetch" >> "$HOME/.bashrc"
fi

git clone --depth 1 https://github.com/hakerdefo/pmrp-ng.git "$TMP_DIR/pmrp-ng"
sudo install -m 755 "$TMP_DIR/pmrp-ng/pmrp-ng" /usr/local/bin/pmrp-ng

echo "=== 7. Installing uosc & thumbfast for mpv ==="
mkdir -p "$HOME/.config/mpv/scripts" "$HOME/.config/mpv/script-opts"
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/tomasklaen/uosc/HEAD/installers/unix.sh)" </dev/null
curl -fsSL https://raw.githubusercontent.com/po5/thumbfast/master/thumbfast.lua -o "$HOME/.config/mpv/scripts/thumbfast.lua"
curl -fsSL https://raw.githubusercontent.com/po5/thumbfast/master/thumbfast.conf -o "$HOME/.config/mpv/script-opts/thumbfast.conf"

touch "$HOME/.config/mpv/mpv.conf"
if ! grep -q "osd-bar=no" "$HOME/.config/mpv/mpv.conf"; then
    cat >> "$HOME/.config/mpv/mpv.conf" << 'EOF'

# uosc integration
osd-bar=no
border=no
EOF
fi

echo "=== 8. Setting up Flatpak & Flatpak Apps ==="
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
sudo flatpak install -y flathub com.wps.Office org.gnome.Boxes

echo "=== 9. Configuring NetworkManager (Debian & Ubuntu Compatible) ==="
if [ "$DISTRO" = "debian" ] && [ -f /etc/network/interfaces ]; then
    sudo cp -n /etc/network/interfaces /etc/network/interfaces.bak
    sudo tee /etc/network/interfaces > /dev/null << 'EOF'
source /etc/network/interfaces.d/*
auto lo
iface lo inet loopback
EOF
elif [ "$DISTRO" = "ubuntu" ] && [ -d /etc/netplan ]; then
    sudo mkdir -p /etc/netplan/backup
    sudo mv /etc/netplan/*.yaml /etc/netplan/backup/ 2>/dev/null || true
    sudo tee /etc/netplan/01-network-manager-all.yaml > /dev/null << 'EOF'
network:
  version: 2
  renderer: NetworkManager
EOF
    sudo chmod 600 /etc/netplan/01-network-manager-all.yaml
    sudo netplan apply || true
fi

sudo mkdir -p /etc/NetworkManager/conf.d
sudo tee /etc/NetworkManager/conf.d/10-custom-modules.conf > /dev/null << 'EOF'
[main]
plugins=ifupdown,keyfile

[ifupdown]
managed=true

[device]
wifi.scan-rand-mac-address=no
wifi.powersave=2
EOF

sudo systemctl enable NetworkManager

echo "=== 10. Configuring LightDM, NumLock & Dark Theme ==="
sudo mkdir -p /etc/lightdm/lightdm.conf.d
sudo tee /etc/lightdm/lightdm.conf.d/50-numlock.conf > /dev/null << 'EOF'
[Seat:*]
greeter-setup-script=/usr/bin/numlockx on
EOF

sudo tee /etc/lightdm/lightdm-gtk-greeter.conf > /dev/null << 'EOF'
[greeter]
theme-name = Arc-Dark
icon-theme-name = Papirus-Dark
font-name = Noto Sans 10
EOF

mkdir -p "$HOME/.config/xfce4/xfconf/xfce-perchannel-xml"
cat > "$HOME/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="Arc-Dark"/>
    <property name="IconThemeName" type="string" value="Papirus-Dark"/>
  </property>
  <property name="Gtk" type="empty">
    <property name="FontName" type="string" value="Noto Sans 10"/>
  </property>
</channel>
EOF

xdg-user-dirs-update
sudo systemctl enable lightdm

echo "=== 11. Minimal Printer Support (Optional) ==="
if [[ "$INSTALL_PRINTER" =~ ^[Yy]$ ]]; then
    echo "-> Installing minimal CUPS and plug-and-play printer drivers..."
    sudo apt-get install -y --no-install-recommends \
        cups \
        cups-browsed \
        avahi-daemon \
        system-config-printer \
        printer-driver-gutenprint \
        printer-driver-escpr \
        printer-driver-brlaser \
        hplip
    sudo usermod -aG lpadmin "$USER"
    sudo systemctl enable --now avahi-daemon cups cups-browsed
else
    echo "-> Skipping printer support."
fi

echo "=== 12. Cleaning Up ==="
sudo apt-get autoremove -y && sudo apt-get autoclean && sudo apt-get clean

echo "=== All Done! Run 'sudo reboot' to enter your configured Minimal Xfce desktop. ==="
