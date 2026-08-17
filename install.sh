#!/usr/bin/env bash
set -Eeuo pipefail

# ============================================================
# Installer - Minecraft Bedrock Server Manager
# ============================================================

# GANTI sesuai akun/repository GitHub kamu.
GITHUB_OWNER="YOUR_GITHUB_USERNAME"
GITHUB_REPO="minecraft-bedrock-manager"
GITHUB_BRANCH="main"

INSTALL_PATH="/usr/local/bin/minecraft-manager"
RAW_BASE="https://raw.githubusercontent.com/${GITHUB_OWNER}/${GITHUB_REPO}/${GITHUB_BRANCH}"
SCRIPT_URL="${RAW_BASE}/minecraft-manager.sh"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info()    { echo -e "${BLUE}[INFO]${NC} $*"; }
success() { echo -e "${GREEN}[✓]${NC} $*"; }
warn()    { echo -e "${YELLOW}[!]${NC} $*"; }
error()   { echo -e "${RED}[ERROR]${NC} $*" >&2; }
abort()   { error "$*"; exit 1; }

if [[ "${EUID}" -ne 0 ]]; then
    abort "Installer harus dijalankan sebagai root."
fi

if [[ "$GITHUB_OWNER" == "YOUR_GITHUB_USERNAME" ]]; then
    abort "Ganti YOUR_GITHUB_USERNAME pada install.sh dan minecraft-manager.sh sebelum digunakan."
fi

download_file() {
    local url="$1"
    local destination="$2"

    if command -v curl >/dev/null 2>&1; then
        curl -fL --connect-timeout 30 --retry 3 --progress-bar \
            "$url" -o "$destination" && return 0
    fi

    if command -v wget >/dev/null 2>&1; then
        wget --timeout=30 --tries=3 --show-progress \
            -O "$destination" "$url" && return 0
    fi

    return 1
}

echo
echo "============================================================"
echo " Minecraft Bedrock Server Manager Installer"
echo "============================================================"
echo

TEMP_FILE="$(mktemp /tmp/minecraft-manager.XXXXXX)"
trap 'rm -f "$TEMP_FILE"' EXIT

info "Mendownload Minecraft Manager dari GitHub..."

if ! download_file "$SCRIPT_URL" "$TEMP_FILE"; then
    abort "Gagal mendownload minecraft-manager.sh."
fi

[[ -s "$TEMP_FILE" ]] || abort "File hasil download kosong."

# Hindari masalah CRLF.
sed -i 's/\r$//' "$TEMP_FILE"

head -n1 "$TEMP_FILE" | grep -q '^#!/usr/bin/env bash' ||
    abort "File script tidak valid."

bash -n "$TEMP_FILE" ||
    abort "Script memiliki syntax error. Instalasi dibatalkan."

chmod 0755 "$TEMP_FILE"
install -m 0755 "$TEMP_FILE" "$INSTALL_PATH"

success "Minecraft Bedrock Server Manager berhasil diinstall."
echo
echo "Lokasi:"
echo "  $INSTALL_PATH"
echo
echo "Jalankan dengan:"
echo "  sudo minecraft-manager"
echo
