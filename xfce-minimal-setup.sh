#!/usr/bin/env bash
set -e

# Detect OS (debian vs ubuntu)
. /etc/os-release
DISTRO=$ID

echo "=== Detected OS: $PRETTY_NAME ==="

echo "=== 1. Configuring Repositories & Updating System ==="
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

echo "=== 2. Installing Firmware, RAM Compression & Laptop Power Tools ==="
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

echo "=== 3. Installing Minimal Xfce Core, Themes & Essentials ==="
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
    lightdm \
    lightdm-gtk-greeter \
    lightdm-gtk-greeter-settings \
    network-manager-applet \
    pipewire-audio \
    pavucontrol \
    lxpolkit \
    xdg-user-dirs \
    xdg-utils \
    fonts-noto-core \
    fonts-noto-color-emoji

echo "=== 4. Installing Your Personal APT Apps ==="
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

echo "=== 5. Enabling LibreWolf via Extrepo ==="
sudo extrepo enable librewolf
sudo apt update && sudo apt install -y librewolf

echo "=== 6. Installing GitHub Tools (pfetch & pmrp-ng) ==="
TMP_DIR=$(mktemp -d)
cd "$TMP_DIR"

git clone https://github.com/dylanaraps/pfetch.git
sudo make -C pfetch install
echo "pfetch" >> ~/.bashrc

git clone https://github.com/hakerdefo/pmrp-ng.git
sudo install -m 755 pmrp-ng/pmrp-ng /usr/local/bin/pmrp-ng

cd ~
rm -rf "$TMP_DIR"

echo "=== 7. Installing uosc & thumbfast for mpv ==="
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

echo "=== 8. Setting up Flatpak & Your Flatpak Apps ==="
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
sudo flatpak install -y flathub com.wps.Office org.gnome.Boxes

echo "=== 9. Configuring NetworkManager (Debian & Ubuntu Compatible) ==="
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

echo "=== 10. Configuring LightDM, NumLock & Dark Theme ==="
sudo mkdir -p /etc/lightdm/lightdm.conf.d
sudo bash -c 'cat > /etc/lightdm/lightdm.conf.d/50-numlock.conf << EOF
[Seat:*]
greeter-setup-script=/usr/bin/numlockx on
EOF'

sudo bash -c 'cat > /etc/lightdm/lightdm-gtk-greeter.conf << EOF
[greeter]
theme-name = Arc-Dark
icon-theme-name = Papirus-Dark
font-name = Noto Sans 10
EOF'

mkdir -p ~/.config/xfce4/xfconf/xfce-perchannel-xml
cat > ~/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml << 'EOF'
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

echo "=== 11. Cleaning Up ==="
sudo apt autoremove -y && sudo apt autoclean && sudo apt clean

echo "=== All Done! Run 'sudo reboot' to enter your configured Minimal Xfce desktop. ==="
