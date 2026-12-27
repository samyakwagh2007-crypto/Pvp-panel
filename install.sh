
#!/usr/bin/env bash
# ==================================================
#                 PVP PANEL V1
#             MULTI LINUX INSTALLER
#             CLOUDFLARE TOKEN SUPPORT
# ==================================================

set -o pipefail

VERSION="1.0.0"

CYAN='\033[0;36m'
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
WHITE='\033[1;37m'
RESET='\033[0m'

OS=""
PKG=""
IS_CODESPACES=0

# ------------------------------
# ANIMATION
# ------------------------------

loading() {
    printf "${CYAN}%s ${RESET}" "$1"
    for i in {1..20}; do
        printf "■"
        sleep 0.035
    done
    echo
}

# ------------------------------
# PVP BANNER
# ------------------------------

banner() {
    clear
    echo -e "${CYAN}"
    cat <<'EOF'

       ██████╗ ██╗   ██╗██████╗
       ██╔══██╗██║   ██║██╔══██╗
       ██████╔╝██║   ██║██████╔╝
       ██╔═══╝ ██║   ██║██╔═══╝
       ██║      ╚██████╔╝██║
       ╚═╝       ╚═════╝ ╚═╝

              PVP PANEL V1

EOF
    echo -e "${RESET}"
    echo -e "${WHITE}         Welcome to PVP Panel${RESET}"
    echo "  ==================================="
    echo
}

startup() {
    clear
    echo -e "${CYAN}Initializing PVP PANEL V1${RESET}"
    loading "Starting PVP Panel"
    loading "Loading components"
    loading "Preparing installer"
    banner
}

pause() {
    echo
    read -rp "Press Enter to continue..."
}

# ------------------------------
# OS DETECTION
# ------------------------------

detect_os() {
    if [ ! -f /etc/os-release ]; then
        echo -e "${RED}OS not detected.${RESET}"
        return 1
    fi

    . /etc/os-release
    OS="${ID:-unknown}"

    case "$OS" in
        ubuntu|debian|linuxmint|pop|kali|raspbian)
            PKG="apt"
            ;;
        fedora)
            PKG="dnf"
            ;;
        rhel|rocky|almalinux|centos)
            if command -v dnf >/dev/null 2>&1; then
                PKG="dnf"
            else
                PKG="yum"
            fi
            ;;
        arch|manjaro|endeavouros)
            PKG="pacman"
            ;;
        opensuse*|sles)
            PKG="zypper"
            ;;
        *)
            echo -e "${RED}Unsupported OS: $OS${RESET}"
            return 1
            ;;
    esac

    return 0
}

# ------------------------------
# ROOT COMMAND
# ------------------------------

root_cmd() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    else
        echo -e "${RED}Root or sudo access required.${RESET}"
        return 1
    fi
}

# ------------------------------
# PACKAGE MANAGEMENT
# ------------------------------

pkg_update() {
    case "$PKG" in
        apt) root_cmd apt-get update ;;
        dnf) root_cmd dnf makecache ;;
        yum) root_cmd yum makecache ;;
        pacman) root_cmd pacman -Sy ;;
        zypper) root_cmd zypper refresh ;;
    esac
}

pkg_install() {
    case "$PKG" in
        apt) root_cmd apt-get install -y "$@" ;;
        dnf) root_cmd dnf install -y "$@" ;;
        yum) root_cmd yum install -y "$@" ;;
        pacman) root_cmd pacman -S --noconfirm --needed "$@" ;;
        zypper) root_cmd zypper --non-interactive install "$@" ;;
    esac
}

pkg_remove() {
    case "$PKG" in
        apt) root_cmd apt-get remove -y "$@" ;;
        dnf|yum) root_cmd "$PKG" remove -y "$@" ;;
        pacman) root_cmd pacman -Rns --noconfirm "$@" ;;
        zypper) root_cmd zypper --non-interactive remove "$@" ;;
    esac
}

# ------------------------------
# ENVIRONMENT CHECK
# ------------------------------

check_environment() {
    if ! detect_os; then
        return 1
    fi

    echo -e "${GREEN}Detected OS: ${OS}${RESET}"
    echo -e "${GREEN}Package manager: ${PKG}${RESET}"

    if [ -n "${CODESPACES:-}" ]; then
        IS_CODESPACES=1
        echo -e "${YELLOW}Codespaces environment detected.${RESET}"
    fi

    if [ "$IS_CODESPACES" -eq 0 ] &&
       [ "$(id -u)" -ne 0 ] &&
       ! command -v sudo >/dev/null 2>&1; then
        echo -e "${RED}Root or sudo required.${RESET}"
        return 1
    fi

    return 0
}

# ------------------------------
# MAIN PANEL INSTALLATION
# ------------------------------

install_main_panel() {
    banner

    echo -e "${GREEN}INSTALL MAIN PANEL${RESET}"
    echo "Panel: Cockpit Web Console"
    echo "Default port: 9090"
    echo

    if ! check_environment; then
        pause
        return
    fi

    if [ "$IS_CODESPACES" -eq 1 ]; then
        echo -e "${YELLOW}Codespaces cannot install system services.${RESET}"
        pause
        return
    fi

    loading "Updating packages"

    if ! pkg_update; then
        echo -e "${RED}Package update failed.${RESET}"
        pause
        return
    fi

    loading "Installing Cockpit"

    if pkg_install cockpit; then
        if command -v systemctl >/dev/null 2>&1; then
            root_cmd systemctl enable --now cockpit.socket || true
        fi

        echo
        echo -e "${GREEN}MAIN PANEL INSTALLED${RESET}"
        echo "URL: https://YOUR-SERVER-IP:9090"
    else
        echo -e "${RED}Main Panel installation failed.${RESET}"
    fi

    pause
}

# ------------------------------
# UNINSTALL
# ------------------------------

uninstall_panel() {
    banner

    echo -e "${RED}PVP PANEL UNINSTALL${RESET}"
    echo
    echo "This removes Cockpit packages installed by this script."
    echo "It does not delete VM disk images."
    echo

    read -rp "Type YES to continue: " confirm

    if [ "$confirm" != "YES" ]; then
        echo "Uninstall cancelled."
        pause
        return
    fi

    if ! check_environment; then
        pause
        return
    fi

    if [ "$IS_CODESPACES" -eq 1 ]; then
        echo "No system packages were installed by this menu."
        pause
        return
    fi

    loading "Stopping Cockpit"

    if command -v systemctl >/dev/null 2>&1; then
        root_cmd systemctl disable --now cockpit.socket 2>/dev/null || true
    fi

    loading "Removing Cockpit"

    if pkg_remove cockpit cockpit-machines; then
        echo -e "${GREEN}Uninstall operation completed.${RESET}"
    else
        echo -e "${RED}Uninstall encountered an error.${RESET}"
    fi

    pause
}

# ------------------------------
# VM PANEL INSTALLATION
# ------------------------------

install_vm_panel() {
    banner

    echo -e "${GREEN}VM PANEL INSTALLATION${RESET}"
    echo
    echo "Requires hardware virtualization and KVM."
    echo

    if [ -n "${CODESPACES:-}" ]; then
        echo -e "${RED}VM installation unavailable in Codespaces.${RESET}"
        pause
        return
    fi

    if ! check_environment; then
        pause
        return
    fi

    if ! grep -Eqw 'vmx|svm' /proc/cpuinfo 2>/dev/null; then
        echo -e "${RED}Virtualization support not detected.${RESET}"
        pause
        return
    fi

    loading "Updating packages"

    if ! pkg_update; then
        echo -e "${RED}Package update failed.${RESET}"
        pause
        return
    fi

    local packages

    case "$PKG" in
        apt)
            packages=(
                cockpit
                cockpit-machines
                qemu-kvm
                libvirt-daemon-system
                libvirt-clients
            )
            ;;
        dnf|yum)
            packages=(cockpit cockpit-machines qemu-kvm libvirt)
            ;;
        pacman)
            packages=(cockpit qemu-full libvirt)
            ;;
        zypper)
            packages=(cockpit qemu-kvm libvirt)
            ;;
    esac

    loading "Installing VM components"

    if pkg_install "${packages[@]}"; then
        if command -v systemctl >/dev/null 2>&1; then
            root_cmd systemctl enable --now cockpit.socket || true
            root_cmd systemctl enable --now libvirtd || true
        fi

        echo
        echo -e "${GREEN}VM COMPONENTS INSTALLED${RESET}"
        echo "Open: https://YOUR-SERVER-IP:9090"
        echo "Select Virtual Machines in Cockpit."
    else
        echo -e "${RED}VM installation failed.${RESET}"
    fi

    pause
}

# ------------------------------
# CLOUDFLARE BINARY INSTALL
# ------------------------------

install_cloudflared_binary() {
    local arch url tmp destination

    arch="$(uname -m)"

    case "$arch" in
        x86_64|amd64) arch="amd64" ;;
        aarch64|arm64) arch="arm64" ;;
        *)
            echo -e "${RED}Unsupported architecture: $arch${RESET}"
            return 1
            ;;
    esac

    url="https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-${arch}"

    if [ "$IS_CODESPACES" -eq 1 ]; then
        destination="${HOME}/.local/bin"
        mkdir -p "$destination"
        destination="${destination}/cloudflared"
    else
        destination="/usr/local/bin/cloudflared"
    fi

    tmp="$(mktemp)" || return 1

    loading "Downloading Cloudflared"

    if command -v curl >/dev/null 2>&1; then
        if ! curl -fLsS --retry 2 "$url" -o "$tmp"; then
            echo -e "${RED}Cloudflared download failed.${RESET}"
            rm -f "$tmp"
            return 1
        fi
    elif command -v wget >/dev/null 2>&1; then
        if ! wget -q "$url" -O "$tmp"; then
            echo -e "${RED}Cloudflared download failed.${RESET}"
            rm -f "$tmp"
            return 1
        fi
    else
        echo -e "${RED}curl or wget is required.${RESET}"
        rm -f "$tmp"
        return 1
    fi

    chmod +x "$tmp"

    if [ "$IS_CODESPACES" -eq 1 ]; then
        if ! mv "$tmp" "$destination"; then
            rm -f "$tmp"
            return 1
        fi
    else
        if ! root_cmd install -m 0755 "$tmp" "$destination"; then
            rm -f "$tmp"
            return 1
        fi
        rm -f "$tmp"
    fi

    export PATH="${HOME}/.local/bin:${PATH}"

    return 0
}

# ------------------------------
# CLOUDFLARE TOKEN CONNECTION
# ------------------------------

install_cloudflare() {
    banner

    echo -e "${GREEN}CLOUDFLARE TOKEN CONNECTION${RESET}"
    echo
    echo "This option installs Cloudflared and connects"
    echo "your existing Cloudflare Tunnel using its token."
    echo

    if ! check_environment; then
        pause
        return
    fi

    if ! command -v cloudflared >/dev/null 2>&1; then
        if ! install_cloudflared_binary; then
            echo -e "${RED}Cloudflared installation failed.${RESET}"
            pause
            return
        fi
    fi

    echo
    echo -e "${GREEN}Cloudflared is ready!${RESET}"
    cloudflared --version
    echo

    echo -e "${YELLOW}Paste your Cloudflare Tunnel Token:${RESET}"
    read -rsp "Token: " token
    echo

    if [ -z "$token" ]; then
        echo -e "${RED}Empty token. Cancelled.${RESET}"
        unset token
        pause
        return
    fi

    loading "Preparing Cloudflare connection"

    if [ "$IS_CODESPACES" -eq 1 ]; then
        echo
        echo -e "${YELLOW}Starting Cloudflare Tunnel${RESET}"
        echo "Tunnel runs in foreground."
        echo "Press Ctrl+C to stop."

        cloudflared tunnel run --token "$token"
        local result=$?

        unset token

        if [ "$result" -eq 0 ]; then
            echo -e "${GREEN}Tunnel process ended.${RESET}"
        else
            echo -e "${RED}Tunnel stopped or connection failed.${RESET}"
        fi

        pause
        return
    fi

    if ! command -v systemctl >/dev/null 2>&1; then
        echo -e "${RED}Systemd is required for service installation.${RESET}"
        echo "Starting tunnel in foreground instead."
        cloudflared tunnel run --token "$token"
        unset token
        pause
        return
    fi

    echo
    echo -e "${YELLOW}Installing Cloudflare service...${RESET}"

    if root_cmd cloudflared service install "$token"; then
        unset token

        root_cmd systemctl enable cloudflared
        root_cmd systemctl restart cloudflared

        sleep 2

        if root_cmd systemctl is-active --quiet cloudflared; then
            echo
            echo -e "${GREEN}CLOUDFLARE CONNECTED!${RESET}"
            echo "Tunnel service is active."
        else
            echo -e "${RED}Tunnel service is not active.${RESET}"
            root_cmd systemctl status cloudflared --no-pager
        fi
    else
        unset token
        echo -e "${RED}Cloudflare service installation failed.${RESET}"
    fi

    pause
}

# ------------------------------
# MAIN MENU
# ------------------------------

main_menu() {
    while true; do
        banner

        echo -e "${WHITE}           MAIN MENU${RESET}"
        echo
        echo -e "${GREEN} [1]${RESET} Install Main Panel"
        echo -e "${GREEN} [2]${RESET} Uninstall"
        echo -e "${GREEN} [3]${RESET} VM Panel Install"
        echo -e "${GREEN} [4]${RESET} Cloudflare Installation"
        echo -e "${RED} [5]${RESET} Exit"
        echo
        read -rp " Enter your choice: " choice

        case "$choice" in
            1) install_main_panel ;;
            2) uninstall_panel ;;
            3) install_vm_panel ;;
            4) install_cloudflare ;;
            5)
                clear
                loading "Closing PVP Panel"
                echo
                echo -e "${GREEN}Bye!${RESET}"
                echo -e "${CYAN}Thanks for using PVP PANEL!${RESET}"
                echo
                exit 0
                ;;
            *)
                echo -e "${RED}Invalid option! Choose 1-5.${RESET}"
                sleep 1
                ;;
        esac
    done
}

# ------------------------------
# START
# ------------------------------

startup
main_menu
