
#!/usr/bin/env bash
# ============================================
#             PVP PANEL V1
#          Custom Installation
# ============================================

set -o pipefail

APP="PVP PANEL"
VERSION="1.0.0"

CYAN='\033[0;36m'
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
WHITE='\033[1;37m'
RESET='\033[0m'

loading() {
    local msg="$1"
    echo -ne "${CYAN}${msg} ${RESET}"
    for i in {1..20}; do
        echo -ne "■"
        sleep 0.04
    done
    echo
}

thumbnail() {
    clear
    echo -e "${CYAN}"
    cat <<'EOF'

    ██████╗ ██╗   ██╗██████╗
    ██╔══██╗██║   ██║██╔══██╗
    ██████╔╝██║   ██║██████╔╝
    ██╔═══╝ ██║   ██║██╔═══╝
    ██║      ╚██████╔╝██║
    ╚═╝       ╚═════╝ ╚═╝

       P V P   P A N E L
             V 1 . 0

EOF
    echo -e "${RESET}"
    echo -e "${WHITE}     Welcome to PVP Panel${RESET}"
    echo "  =================================="
    echo
}

startup() {
    clear
    echo -e "${CYAN}"
    echo "       PVP PANEL V1"
    echo "  Initializing installation..."
    echo -e "${RESET}"
    loading "Starting"
    loading "Loading components"
    loading "Preparing dashboard"
    thumbnail
}

pause() {
    echo
    read -rp "Press Enter to continue..."
}

check_os() {
    if [ ! -f /etc/os-release ]; then
        echo -e "${RED}Cannot detect operating system.${RESET}"
        return 1
    fi

    . /etc/os-release

    case "$ID" in
        ubuntu|debian) return 0 ;;
        *)
            echo -e "${RED}Ubuntu/Debian supported only.${RESET}"
            return 1
            ;;
    esac
}

root_cmd() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    else
        echo -e "${RED}Root permissions required.${RESET}"
        return 1
    fi
}

system_info() {
    thumbnail
    echo -e "${GREEN}SYSTEM INFORMATION${RESET}"
    echo "OS: $(. /etc/os-release && echo "$PRETTY_NAME")"
    echo "Kernel: $(uname -r)"
    echo "Architecture: $(uname -m)"
    echo "Hostname: $(hostname)"
    echo "User: $(whoami)"
    echo
    df -h /
    echo
    if [ -n "${CODESPACES:-}" ]; then
        echo -e "${GREEN}GitHub Codespaces detected${RESET}"
    fi
    pause
}

docker_install() {
    thumbnail
    echo -e "${YELLOW}DOCKER INSTALLATION${RESET}"

    if command -v docker >/dev/null 2>&1; then
        echo -e "${GREEN}Docker already installed.${RESET}"
        docker --version
        docker info 2>/dev/null || \
            echo -e "${YELLOW}Docker daemon unavailable.${RESET}"
        pause
        return
    fi

    if [ -n "${CODESPACES:-}" ]; then
        echo -e "${YELLOW}Codespaces detected.${RESET}"
        echo "Use the Docker environment provided by Codespaces."
        echo "This installer will not install a privileged daemon."
        pause
        return
    fi

    if ! check_os; then
        pause
        return
    fi

    loading "Updating packages"

    if ! root_cmd apt-get update; then
        echo -e "${RED}Update failed.${RESET}"
        pause
        return
    fi

    loading "Installing Docker"

    if root_cmd apt-get install -y docker.io; then
        root_cmd systemctl enable --now docker 2>/dev/null || true
        echo -e "${GREEN}Docker installation completed.${RESET}"
        docker --version
    else
        echo -e "${RED}Docker installation failed.${RESET}"
    fi

    pause
}

cloudflare_install() {
    thumbnail
    echo -e "${YELLOW}CLOUDFLARED INSTALLATION${RESET}"

    if command -v cloudflared >/dev/null 2>&1; then
        echo -e "${GREEN}Cloudflared already installed.${RESET}"
        cloudflared --version
        pause
        return
    fi

    if ! check_os; then
        pause
        return
    fi

    local arch codename

    arch="$(dpkg --print-architecture)"
    codename="$(. /etc/os-release && echo "${VERSION_CODENAME:-}")"

    case "$arch" in
        amd64|arm64) ;;
        *)
            echo -e "${RED}Unsupported architecture: $arch${RESET}"
            pause
            return
            ;;
    esac

    if [ -z "$codename" ]; then
        echo -e "${RED}OS codename not detected.${RESET}"
        pause
        return
    fi

    loading "Installing dependencies"

    if ! root_cmd apt-get update ||
       ! root_cmd apt-get install -y curl ca-certificates; then
        echo -e "${RED}Dependency installation failed.${RESET}"
        pause
        return
    fi

    loading "Adding Cloudflare repository"

    if ! root_cmd mkdir -p /usr/share/keyrings; then
        pause
        return
    fi

    if ! curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg |
        root_cmd tee /usr/share/keyrings/cloudflare-main.gpg >/dev/null; then
        echo -e "${RED}Signing key download failed.${RESET}"
        pause
        return
    fi

    echo "deb [arch=${arch} signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared ${codename} main" |
        root_cmd tee /etc/apt/sources.list.d/cloudflared.list >/dev/null

    loading "Installing Cloudflared"

    if root_cmd apt-get update &&
       root_cmd apt-get install -y cloudflared; then
        echo -e "${GREEN}Cloudflared installed successfully!${RESET}"
        cloudflared --version
    else
        echo -e "${RED}Installation failed.${RESET}"
    fi

    pause
}

component_status() {
    thumbnail
    echo -e "${GREEN}COMPONENT STATUS${RESET}"
    echo

    if command -v docker >/dev/null 2>&1; then
        echo -e "${GREEN}[INSTALLED] Docker${RESET}"
        docker --version
    else
        echo -e "${RED}[NOT INSTALLED] Docker${RESET}"
    fi

    if command -v cloudflared >/dev/null 2>&1; then
        echo -e "${GREEN}[INSTALLED] Cloudflared${RESET}"
        cloudflared --version
    else
        echo -e "${RED}[NOT INSTALLED] Cloudflared${RESET}"
    fi

    pause
}

main_menu() {
    while true; do
        thumbnail

        echo -e "${WHITE}       MAIN MENU${RESET}"
        echo
        echo -e "${GREEN} [1]${RESET} Install Docker"
        echo -e "${GREEN} [2]${RESET} Install Cloudflared"
        echo -e "${GREEN} [3]${RESET} System Information"
        echo -e "${GREEN} [4]${RESET} Component Status"
        echo -e "${RED} [5]${RESET} Exit"
        echo
        read -rp " Enter your choice: " choice

        case "$choice" in
            1) docker_install ;;
            2) cloudflare_install ;;
            3) system_info ;;
            4) component_status ;;
            5)
                clear
                loading "Closing PVP Panel"
                echo
                echo -e "${GREEN}Bye! Thanks for using PVP PTERO!${RESET}"
                echo -e "${CYAN}       PVP PANEL V1${RESET}"
                echo
                exit 0
                ;;
            *)
                echo -e "${RED}Invalid choice! Choose 1-5.${RESET}"
                sleep 1
                ;;
        esac
    done
}

startup
main_menu
