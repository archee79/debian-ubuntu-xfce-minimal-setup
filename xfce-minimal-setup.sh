#!/usr/bin/env bash
set -e

# Helper function for interactive Y/n prompts (defaults to Yes on Enter)
ask_yes_no() {
    local prompt="$1"
    local reply
    while true; do
        read -r -p "$prompt [Y/n]: " reply
        case "${reply:-Y}" in
            [Yy]* ) return 0 ;;
            [Nn]* ) return 1 ;;
            * ) echo "Please answer y or n." ;;
        esac
    done
}

# Detect OS (Debian vs Ubuntu)
. /etc/os-release
DISTRO="$ID"

clear
echo "=========================================================="
echo "   Interactive Minimal Xfce & Post-Install Setup Script   "
echo "=========================================================="
echo "Detected OS: $PRETTY_NAME ($DISTRO)"
echo ""

if ! ask_yes_no "Do you want to proceed with the interactive setup?"; then
    echo "Setup cancelled."
    exit 0
fi

# --- 1. Repositories & System Update ---
echo ""
echo "=== 1. Repositories & System Update ==="
if ask_yes_no "Configure non-free/universe/multiverse repos and upgrade system?"; then
    if [ "$DISTRO" = "debian" ]; then
        if [ -f /etc/apt/sources.list ] && ! grep -q "non-free-firmware" /etc/apt/sources.list; then
            sudo sed -i 's/main$/main contrib non-free non-free-firmware/g' /etc/apt/sources.list
        fi
    elif [ "$DISTRO" = "ubuntu" ]; then
        sudo apt update
        sudo apt install -y software-properties-common
        sudo add-apt-repository -y universe
        sudo add-apt-repository -y multiverse
    fi
    sudo apt update && sudo apt upgrade -y
fi

# --- 2. Firmware, RAM Compression & Laptop Power Tools ---
echo ""
echo "=== 2. Firmware, RAM Compression & Laptop Power Tools ==="
if ask_yes_no "Install hardware firmware, Intel microcode, TLP, and ZRAM?"; then
    if [ "$DISTRO" = "debian" ]; then
        sudo apt install -y \
            firmware-mediatek \
            firmware-misc-nonfree \
            firmware-linux-nonfree \
            intel-microcode \
            tlp \
            tlp-rdw \
            zram-tools
    elif [ "$DISTRO" = "ubuntu" ]; then
        sudo apt install -y \
            linux-firmware \
            intel-microcode \
            tlp \
            tlp-rdw \
            zram-config
    fi
    sudo systemctl enable tlp
fi

# --- 3. Minimal Xfce Core, Themes & Essentials ---
echo ""
echo "=== 3. Minimal Xfce Core, Themes & Essentials ==="
if ask_yes_no "Install Minimal Xfce desktop, LightDM, PipeWire audio & essentials?"; then
    sudo apt install -y --no-install-recommends \
        xorg \
        xfce4 \
        xfce4-terminal \
        xfce4-whiskermenu-plugin \
        xfce4-pulseaudio-plugin \
        xfce4-weather-plugin \
        xfce4-power-manager-plugins \
        xfce4-power-manager \
        xfce4-notifyd \
        xfce4-screenshooter \
        xfce4-screensaver \
        lightdm \
        lightdm-gtk-greeter \
        lightdm-gtk-greeter-settings \
        network-manager-applet \
        pipewire-audio \
        pavucontrol \
        mate-polkit \
        xdg-user-dirs \
        xdg-utils \
        fonts-noto-core \
        fonts-noto-color-emoji \
        menulibre \
        mugshot
fi

# --- 4. Personal APT Apps ---
echo ""
echo "=== 4. Personal APT Apps ==="
if ask_yes_no "Install your personal CLI & GUI apps (mpv, git, geany, gparted, etc.)?"; then
    sudo apt install -y \
        7zip-rar \
        bleachbit \
        bsdmainutils \
        conky-all \
        curl \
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
        numlockx \
        redshift \
        thunar-volman \
        thunar-archive-plugin \
        tumbler \
        unzip \
        viewnior \
        xarchiver
fi

# --- 5. Web Browsers ---
echo ""
echo "=== 5. Web Browsers ==="
echo "Select which browser(s) you would like to install:"
if [ "$DISTRO" = "debian" ]; then
    echo "  1) LibreWolf only (via extrepo)"
    echo "  2) Firefox ESR only (from Debian repo)"
    echo "  3) Firefox Release only (.deb from official Mozilla repo)"
    echo "  4) LibreWolf + Firefox ESR"
    echo "  5) LibreWolf + Firefox Release (Mozilla repo)"
    echo "  6) Skip browser installation"
    read -r -p "Enter your choice [1-6] (default: 4): " BROWSER_CHOICE
    BROWSER_CHOICE="${BROWSER_CHOICE:-4}"
else
    echo "  1) LibreWolf only (via extrepo)"
    echo "  2) Firefox Release only (.deb from official Mozilla repo)"
    echo "  3) Both LibreWolf and Firefox Release"
    echo "  4) Skip browser installation"
    read -r -p "Enter your choice [1-4] (default: 3): " BROWSER_CHOICE
    BROWSER_CHOICE="${BROWSER_CHOICE:-3}"
fi

install_librewolf() {
    echo "-> Installing LibreWolf via extrepo..."
    if ! command -v extrepo >/dev/null 2>&1; then
        sudo apt update && sudo apt install -y extrepo
    fi
    sudo extrepo enable librewolf
    sudo apt update && sudo apt install -y librewolf
}

install_firefox_esr() {
    echo "-> Installing Firefox ESR from Debian repository..."
    sudo apt update && sudo apt install -y firefox-esr
}

install_firefox_mozilla() {
    echo "-> Installing official Mozilla Firefox (.deb) from packages.mozilla.org..."
    if ! command -v curl >/dev/null 2>&1; then
        sudo apt update && sudo apt install -y curl
    fi

    # Remove Ubuntu Snap Firefox if present
    if [ "$DISTRO" = "ubuntu" ] && command -v snap >/dev/null 2>&1 && snap list firefox >/dev/null 2>&1; then
        sudo snap remove firefox
    fi

    # Add Mozilla APT signing key and repository
    sudo install -d -m 0755 /etc/apt/keyrings
    curl -fsSL https://packages.mozilla.org/apt/repo-signing-key.gpg | \
        sudo tee /etc/apt/keyrings/packages.mozilla.org.asc > /dev/null
    echo "deb [signed-by=/etc/apt/keyrings/packages.mozilla.org.asc] https://packages.mozilla.org/apt mozilla main" | \
        sudo tee /etc/apt/sources.list.d/mozilla.list > /dev/null

    # Pin Mozilla APT repository priority
    sudo bash -c 'cat > /etc/apt/preferences.d/mozilla << EOF
Package: *
Pin: origin packages.mozilla.org
Pin-Priority: 1000
EOF'

    if [ "$DISTRO" = "ubuntu" ]; then
        sudo bash -c 'cat >> /etc/apt/preferences.d/mozilla << EOF

Package: firefox*
Pin: release o=Ubuntu
Pin-Priority: -1
EOF'
    fi

    sudo apt update && sudo apt install -y firefox
}

if [ "$DISTRO" = "debian" ]; then
    case "$BROWSER_CHOICE" in
        1) install_librewolf ;;
        2) install_firefox_esr ;;
        3) install_firefox_mozilla ;;
        4) install_librewolf; install_firefox_esr ;;
        5) install_librewolf; install_firefox_mozilla ;;
        6) echo "Skipping browser installation." ;;
        *) echo "Invalid choice. Skipping browser installation." ;;
    esac
else
    case "$BROWSER_CHOICE" in
        1) install_librewolf ;;
        2) install_firefox_mozilla ;;
        3) install_librewolf; install_firefox_mozilla ;;
        4) echo "Skipping browser installation." ;;
        *) echo "Invalid choice. Skipping browser installation." ;;
    esac
fi

# --- 6. GitHub CLI Tools (pfetch & pmrp-ng) ---
echo ""
echo "=== 6. GitHub CLI Tools (pfetch & pmrp-ng) ==="
if ask_yes_no "Install pfetch and pmrp-ng from GitHub?"; then
    TMP_DIR=$(mktemp -d)
    cd "$TMP_DIR"

    if ask_yes_no "  -> Install pfetch and add it to ~/.bashrc?"; then
        git clone https://github.com/dylanaraps/pfetch.git
        sudo make -C pfetch install
        if ! grep -q "^pfetch$" ~/.bashrc 2>/dev/null; then
            echo "pfetch" >> ~/.bashrc
        fi
    fi

    if ask_yes_no "  -> Install pmrp-ng (terminal internet radio)?"; then
        git clone https://github.com/hakerdefo/pmrp-ng.git
        sudo install -m 755 pmrp-ng/pmrp-ng /usr/local/bin/pmrp-ng
    fi

    cd ~
    rm -rf "$TMP_DIR"
fi

# --- 7. mpv Enhancements (uosc & thumbfast) ---
echo ""
echo "=== 7. mpv Enhancements (uosc & thumbfast) ==="
if ask_yes_no "Install uosc UI and thumbfast thumbnailer for mpv?"; then
    mkdir -p ~/.config/mpv/scripts ~/.config/mpv/script-opts
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/tomasklaen/uosc/HEAD/installers/unix.sh)"
    curl -fsSL https://raw.githubusercontent.com/po5/thumbfast/master/thumbfast.lua -o ~/.config/mpv/scripts/thumbfast.lua
    curl -fsSL https://raw.githubusercontent.com/po5/thumbfast/master/thumbfast.conf -o ~/.config/mpv/script-opts/thumbfast.conf

    if ! grep -q "osd-bar=no" ~/.config/mpv/mpv.conf 2>/dev/null; then
        cat >> ~/.config/mpv/mpv.conf << 'EOF'
# uosc integration
osd-bar=no
border=no
EOF
    fi
fi

# --- 8. NetworkManager Configuration ---
echo ""
echo "=== 8. NetworkManager Configuration ==="
if ask_yes_no "Hand over networking to NetworkManager and disable Wi-Fi powersave?"; then
    if [ "$DISTRO" = "debian" ] && [ -f /etc/network/interfaces ]; then
        sudo cp /etc/network/interfaces /etc/network/interfaces.bak
        sudo bash -c 'cat > /etc/network/interfaces << EOF
source /etc/network/interfaces.d/*

auto lo
iface lo inet loopback
EOF'
    elif [ "$DISTRO" = "ubuntu" ] && [ -d /etc/netplan ]; then
        # Hand over Ubuntu Server Netplan interfaces to NetworkManager
        sudo mkdir -p /etc/netplan/backup
        sudo mv /etc/netplan/*.yaml /etc/netplan/backup/ 2>/dev/null || true
        sudo bash -c 'cat > /etc/netplan/01-network-manager-all.yaml << EOF
network:
  version: 2
  renderer: NetworkManager
EOF'
        sudo chmod 600 /etc/netplan/01-network-manager-all.yaml
        sudo netplan apply || true
    fi

    sudo mkdir -p /etc/NetworkManager/conf.d
    sudo bash -c 'cat > /etc/NetworkManager/conf.d/10-custom-modules.conf << EOF
[main]
plugins=ifupdown,keyfile

[ifupdown]
managed=true

[device]
wifi.scan-rand-mac-address=no
wifi.powersave=2
EOF'
    sudo systemctl enable NetworkManager
fi

# --- 9. LightDM & NumLock Configuration ---
echo ""
echo "=== 9. LightDM, NumLock & User Directories ==="
if ask_yes_no "Enable LightDM display manager, greeter NumLock, and XDG user dirs?"; then
    sudo mkdir -p /etc/lightdm/lightdm.conf.d
    sudo bash -c 'cat > /etc/lightdm/lightdm.conf.d/50-numlock.conf << EOF
[Seat:*]
greeter-setup-script=/usr/bin/numlockx on
EOF'
    xdg-user-dirs-update
    sudo systemctl enable lightdm
fi

# --- 10. System Cleanup ---
echo ""
echo "=== 10. Cleanup ==="
if ask_yes_no "Clean up unused packages and APT cache?"; then
    sudo apt autoremove -y && sudo apt autoclean && sudo apt clean
fi

# --- Final Reboot Prompt ---
echo ""
echo "=========================================================="
echo "                    Setup Complete!                       "
echo "=========================================================="
if ask_yes_no "Would you like to reboot now to enter your Minimal Xfce desktop?"; then
    sudo reboot
else
    echo "Please remember to run 'sudo reboot' when you are ready."
fi
