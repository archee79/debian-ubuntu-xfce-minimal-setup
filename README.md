# xfce-minimal-setup

A lightweight setup script to install and configure a minimal XFCE desktop environment from a fresh Debian netinstall or Ubuntu Server installation.

## Features

- **Minimal Footprint:** Installs only essential XFCE packages without unnecessary bloatware.
- **Fast Setup:** Automates desktop environment, display manager, and core utility installation.
- **Customizable:** Easy to modify before running to include your preferred packages.
- **Caveat:** Installs Flatpak. Also installs Flatpak versions of WPS-Office and Gnome-Boxes. WPS-Office is chosen for its arguably best compatibility with documents created in MS Office.
- **CAUTION:** This script is purely non-interactive. Kindly review beforehand.

## Prerequisites

- A fresh installation of **Debian (netinstall)** or **Ubuntu Server**
- An active internet connection
- A user account with `sudo` privileges

## Installation & Usage

1. **Update your system and install `git`:**
   ```bash
   sudo apt update && sudo apt install -y git
   ```

2. **Clone this repository:**
   ```bash
   git clone https://github.com/archee79/xfce-minimal-setup.git
   cd xfce-minimal-setup
   ```

3. **Make the setup script executable:**
   ```bash
   chmod +x xfce-minimal-setup.sh
   ```

4. **Run the script:**
   ```bash
     sed -i 's/\r$//' xfce-minimal-setup.sh
     ./xfce-minimal-setup.sh
   ```

5. **Reboot your system** once the installation finishes to boot into XFCE:
   ```bash
   sudo reboot
   ```

## License

This project is open-source and available under the [MIT License](LICENSE).
