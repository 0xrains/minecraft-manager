#!/usr/bin/env bash
set -Eeuo pipefail

# ============================================================
# Minecraft Bedrock Server Manager for Pterodactyl
# ============================================================

VERSION="1.2.0"

# GANTI dua nilai ini sesuai akun/repository GitHub kamu.
GITHUB_OWNER="0xrains"
GITHUB_REPO="minecraft-manager"
GITHUB_BRANCH="main"

VOLUMES_DIR="/var/lib/pterodactyl/volumes"
INSTALL_PATH="/usr/local/bin/minecraft-manager"

RAW_BASE="https://raw.githubusercontent.com/${GITHUB_OWNER}/${GITHUB_REPO}/${GITHUB_BRANCH}"
REMOTE_SCRIPT_URL="${RAW_BASE}/minecraft-manager.sh"
REMOTE_VERSION_URL="${RAW_BASE}/VERSION"

# API resmi Minecraft untuk mengambil link download Bedrock terbaru.
# Catatan: hostname yang benar adalah "minecraft-services.net" (hyphen),
# bukan "minecraft.services.net" (titik) yang DNS-nya tidak ada.
API_LINKS_URL="https://net-secondary.web.minecraft-services.net/api/v1.0/download/links"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

info()    { echo -e "${BLUE}[INFO]${NC} $*"; }
success() { echo -e "${GREEN}[✓]${NC} $*"; }
warn()    { echo -e "${YELLOW}[!]${NC} $*"; }
error()   { echo -e "${RED}[ERROR]${NC} $*" >&2; }
abort()   { error "$*"; echo; echo "Proses dibatalkan."; exit 1; }

pause_menu() {
    echo
    read -r -p "Tekan ENTER untuk kembali ke menu..."
}

require_root() {
    [[ "${EUID}" -eq 0 ]] || abort "Script harus dijalankan sebagai root."
}

check_base_dependencies() {
    [[ -d "$VOLUMES_DIR" ]] || abort "Direktori tidak ditemukan: $VOLUMES_DIR"

    local cmd
    for cmd in find stat cp rm sort du date chmod chown; do
        command -v "$cmd" >/dev/null 2>&1 || abort "Dependency '$cmd' tidak ditemukan."
    done

    command -v unzip >/dev/null 2>&1 || abort "Program 'unzip' belum terinstall."
}

download_to_file() {
    local url="$1"
    local destination="$2"

    rm -f "$destination"

    if command -v curl >/dev/null 2>&1; then
        if curl -fL --connect-timeout 30 --retry 3 --progress-bar \
            "$url" -o "$destination"; then
            [[ -s "$destination" ]] && return 0
        fi
    fi

    rm -f "$destination"

    if command -v wget >/dev/null 2>&1; then
        if wget --timeout=30 --tries=3 --show-progress \
            -O "$destination" "$url"; then
            [[ -s "$destination" ]] && return 0
        fi
    fi

    rm -f "$destination"
    return 1
}

fetch_text() {
    local url="$1"

    if command -v curl >/dev/null 2>&1; then
        curl -fsSL --connect-timeout 15 --retry 2 "$url" 2>/dev/null && return 0
    fi

    if command -v wget >/dev/null 2>&1; then
        wget -qO- --timeout=15 --tries=2 "$url" 2>/dev/null && return 0
    fi

    return 1
}

fetch_download_url() {
    # Ambil link download Linux terbaru dari API resmi Minecraft.
    local json=""

    if command -v curl >/dev/null 2>&1; then
        json="$(curl -fsSL --compressed --connect-timeout 30 --retry 3 \
            -H 'User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/151.0.0.0 Safari/537.36' \
            -H 'Accept: application/json' \
            -H 'Origin: https://www.minecraft.net' \
            -H 'Referer: https://www.minecraft.net/' \
            "$API_LINKS_URL" 2>/dev/null || true)"
    fi

    if [[ -z "$json" ]] && command -v wget >/dev/null 2>&1; then
        json="$(wget -qO- --timeout=30 --tries=3 \
            --header='User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/151.0.0.0 Safari/537.36' \
            --header='Accept: application/json' \
            --header='Origin: https://www.minecraft.net' \
            --header='Referer: https://www.minecraft.net/' \
            "$API_LINKS_URL" 2>/dev/null || true)"
    fi

    [[ -n "$json" ]] || return 1

    local url=""
    if command -v jq >/dev/null 2>&1; then
        url="$(printf '%s' "$json" | jq -r '.result.links[] | select(.downloadType == "serverBedrockLinux") | .downloadUrl' 2>/dev/null | head -n1 || true)"
    fi

    if [[ -z "$url" ]]; then
        url="$(printf '%s' "$json" | tr -d '\r\n[:space:]' | sed -n 's/.*"downloadType":"serverBedrockLinux","downloadUrl":"\([^"]*\)".*/\1/p' | head -n1 || true)"
    fi

    [[ -n "$url" ]] || return 1
    printf '%s\n' "$url"
}

version_gt() {
    # Return true jika $1 lebih baru dari $2.
    [[ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | tail -n1)" == "$1" && "$1" != "$2" ]]
}

validate_github_config() {
    if [[ "$GITHUB_OWNER" == "YOUR_GITHUB_USERNAME" ]]; then
        warn "GITHUB_OWNER belum dikonfigurasi."
        warn "Edit repository terlebih dahulu dan ganti YOUR_GITHUB_USERNAME."
        return 1
    fi
    return 0
}

check_for_update() {
    validate_github_config || return 0

    local remote_version
    remote_version="$(fetch_text "$REMOTE_VERSION_URL" | tr -d '\r\n[:space:]' || true)"

    [[ -n "$remote_version" ]] || return 0

    if version_gt "$remote_version" "$VERSION"; then
        echo
        warn "Versi baru Minecraft Manager tersedia."
        echo " Lokal  : $VERSION"
        echo " Terbaru: $remote_version"
        echo
    fi
}

self_update() {
    validate_github_config || {
        pause_menu
        return
    }

    echo
    info "Mengecek versi terbaru..."

    local remote_version
    remote_version="$(fetch_text "$REMOTE_VERSION_URL" | tr -d '\r\n[:space:]' || true)"

    if [[ -z "$remote_version" ]]; then
        error "Gagal membaca VERSION dari GitHub."
        pause_menu
        return
    fi

    echo "Versi lokal   : $VERSION"
    echo "Versi GitHub  : $remote_version"
    echo

    if ! version_gt "$remote_version" "$VERSION"; then
        success "Minecraft Manager sudah versi terbaru."
        pause_menu
        return
    fi

    local temp_file
    temp_file="$(mktemp /tmp/minecraft-manager.XXXXXX)"

    info "Mendownload versi $remote_version..."

    if ! download_to_file "$REMOTE_SCRIPT_URL" "$temp_file"; then
        rm -f "$temp_file"
        error "Gagal mendownload script terbaru."
        pause_menu
        return
    fi

    # Normalisasi CRLF untuk berjaga-jaga.
    sed -i 's/\r$//' "$temp_file"

    if ! head -n1 "$temp_file" | grep -q '^#!/usr/bin/env bash'; then
        rm -f "$temp_file"
        error "File terbaru gagal divalidasi."
        pause_menu
        return
    fi

    if ! bash -n "$temp_file"; then
        rm -f "$temp_file"
        error "Script terbaru memiliki syntax error. Update dibatalkan."
        pause_menu
        return
    fi

    chmod 0755 "$temp_file"

    local target="$INSTALL_PATH"
    if [[ ! -e "$INSTALL_PATH" ]]; then
        target="$(readlink -f "$0" 2>/dev/null || printf '%s' "$0")"
    fi

    cp -f "$temp_file" "$target"
    chmod 0755 "$target"
    rm -f "$temp_file"

    success "Minecraft Manager berhasil diperbarui ke versi $remote_version."
    echo
    echo "Jalankan kembali:"
    echo "  minecraft-manager"
    exit 0
}

PRESERVE_ITEMS=(
    "worlds"
    "allowlist.json"
    "permissions.json"
    "server.properties"
    "resource_packs"
    "behavior_packs"
)

is_bedrock_server() {
    local dir="$1"
    [[ -f "$dir/bedrock_server" ]] &&
    [[ -f "$dir/server.properties" ]] &&
    [[ -d "$dir/worlds" ]]
}

select_server() {
    SERVER_LIST=()

    while IFS= read -r -d '' dir; do
        if is_bedrock_server "$dir"; then
            SERVER_LIST+=("$dir")
        fi
    done < <(
        find "$VOLUMES_DIR" \
            -mindepth 1 \
            -maxdepth 1 \
            -type d \
            -print0 | sort -z
    )

    local count="${#SERVER_LIST[@]}"

    clear
    echo "============================================================"
    echo " Minecraft Bedrock Server Manager"
    echo " Pterodactyl Edition"
    echo "============================================================"
    echo

    if [[ "$count" -eq 0 ]]; then
        error "Tidak ada Minecraft Bedrock Server yang terdeteksi."
        pause_menu
        return 1
    fi

    echo "Minecraft Bedrock Server ditemukan:"
    echo

    local i uuid
    for i in "${!SERVER_LIST[@]}"; do
        uuid="$(basename "${SERVER_LIST[$i]}")"
        printf " [%d] %s\n" "$((i + 1))" "$uuid"
    done

    echo
    local choice

    while true; do
        read -r -p "Pilih nomor server (0 = kembali): " choice

        if [[ "$choice" == "0" ]]; then
            return 1
        fi

        if [[ ! "$choice" =~ ^[0-9]+$ ]]; then
            warn "Masukkan nomor yang valid."
            continue
        fi

        if (( choice < 1 || choice > count )); then
            warn "Pilihan harus antara 1 sampai $count."
            continue
        fi

        break
    done

    SERVER_DIR="${SERVER_LIST[$((choice - 1))]}"
    SERVER_UUID="$(basename "$SERVER_DIR")"

    echo
    success "Server dipilih:"
    echo " UUID : $SERVER_UUID"
    echo " Path : $SERVER_DIR"
    return 0
}

confirm_server_stopped() {
    echo
    warn "Server Minecraft HARUS dalam keadaan STOP."
    warn "Matikan server melalui panel Pterodactyl sebelum melanjutkan."
    echo

    local confirm
    read -r -p "Server sudah STOP? [y/N]: " confirm

    case "$confirm" in
        y|Y|yes|YES) return 0 ;;
        *) warn "Operasi dibatalkan."; return 1 ;;
    esac
}

create_backup() {
    TIMESTAMP="$(date '+%Y-%m-%d_%H%M%S')"
    BACKUP_NAME="BACKUP-${TIMESTAMP}"
    BACKUP_DIR="${SERVER_DIR}/${BACKUP_NAME}"

    echo
    info "Membuat backup..."
    echo "  $BACKUP_DIR"
    echo

    mkdir -p "$BACKUP_DIR"

    local copied=0
    local item source destination

    for item in "${PRESERVE_ITEMS[@]}"; do
        source="${SERVER_DIR}/${item}"
        destination="${BACKUP_DIR}/${item}"

        if [[ -e "$source" ]]; then
            info "Backup: $item"

            if ! cp -a "$source" "$BACKUP_DIR/"; then
                error "Gagal membackup $item."
                return 1
            fi

            if [[ ! -e "$destination" ]]; then
                error "Verifikasi backup gagal untuk $item."
                return 1
            fi

            success "$item"
            copied=$((copied + 1))
        else
            warn "$item tidak ditemukan. Dilewati."
        fi
    done

    if [[ "$copied" -eq 0 ]]; then
        error "Tidak ada file yang berhasil dibackup."
        return 1
    fi

    sync
    echo
    success "Backup berhasil dan akan tetap disimpan."
    echo "Lokasi: $BACKUP_DIR"
}

download_server() {
    echo
    info "Mencari link download terbaru dari API Minecraft..."

    local download_url=""
    download_url="$(fetch_download_url)" || true

    if [[ -n "$download_url" ]]; then
        local found_version
        found_version="$(printf '%s' "$download_url" | sed -n 's/.*bedrock-server-\([0-9.]*\)\.zip.*/\1/p' || true)"

        echo
        success "Link download otomatis ditemukan:"
        echo "  Versi : ${found_version:-tidak diketahui}"
        echo "  URL   : $download_url"
        echo

        local use_auto
        read -r -p "Gunakan link ini? [Y/n]: " use_auto
        case "$use_auto" in
            n|N|no|NO)
                warn "Menggunakan input manual."
                download_url=""
                ;;
        esac
    else
        warn "Gagal mengambil link download otomatis."
        warn "Masukkan URL secara manual."
    fi

    if [[ -z "$download_url" ]]; then
        echo
        read -r -p "Masukkan direct download URL Bedrock Server terbaru (kosong = batal): " download_url

        if [[ -z "$download_url" ]]; then
            error "URL download kosong."
            return 1
        fi
    fi

    TEMP_DIR="${SERVER_DIR}/.update-temp-${TIMESTAMP}"
    DOWNLOAD_FILE="${TEMP_DIR}/bedrock-server.zip"
    EXTRACT_BASE="${TEMP_DIR}/extracted"
    EXTRACT_DIR="$EXTRACT_BASE"

    mkdir -p "$EXTRACT_BASE"

    echo
    info "Mendownload Minecraft Bedrock Server..."

    if ! download_to_file "$download_url" "$DOWNLOAD_FILE"; then
        error "Download gagal menggunakan curl maupun wget."
        return 1
    fi

    local size
    size="$(du -h "$DOWNLOAD_FILE" | cut -f1)"
    success "Download berhasil: $size"
}

extract_server() {
    echo
    info "Memvalidasi ZIP..."

    if ! unzip -tq "$DOWNLOAD_FILE" >/dev/null; then
        error "File corrupt atau bukan ZIP yang valid."
        return 1
    fi

    success "ZIP valid."
    info "Mengekstrak server..."

    if ! unzip -q "$DOWNLOAD_FILE" -d "$EXTRACT_BASE"; then
        error "Ekstraksi gagal."
        return 1
    fi

    local nested_bedrock=""

    if [[ -f "${EXTRACT_BASE}/bedrock_server" ]]; then
        EXTRACT_DIR="$EXTRACT_BASE"
    else
        nested_bedrock="$(
            find "$EXTRACT_BASE" \
                -maxdepth 3 \
                -type f \
                -name "bedrock_server" \
                -print \
                -quit
        )"

        if [[ -z "$nested_bedrock" ]]; then
            error "bedrock_server tidak ditemukan dalam archive."
            return 1
        fi

        EXTRACT_DIR="$(dirname "$nested_bedrock")"
    fi

    success "Minecraft Bedrock Server berhasil diverifikasi."
}

install_update() {
    echo
    info "Memperbarui server..."

    local server_owner server_group
    server_owner="$(stat -c '%u' "$SERVER_DIR")"
    server_group="$(stat -c '%g' "$SERVER_DIR")"

    if command -v rsync >/dev/null 2>&1; then
        info "Menggunakan rsync."

        if ! rsync -a \
            --exclude='worlds/' \
            --exclude='allowlist.json' \
            --exclude='permissions.json' \
            --exclude='server.properties' \
            --exclude='resource_packs/' \
            --exclude='behavior_packs/' \
            --exclude='BACKUP-*' \
            --exclude='.update-temp-*' \
            "${EXTRACT_DIR}/" \
            "${SERVER_DIR}/"; then
            error "rsync gagal."
            return 1
        fi
    else
        warn "rsync tidak tersedia. Menggunakan cp fallback."

        (
            cd "$EXTRACT_DIR" || exit 1
            shopt -s dotglob nullglob

            local item
            for item in *; do
                case "$item" in
                    worlds|allowlist.json|permissions.json|server.properties|resource_packs|behavior_packs)
                        continue
                        ;;
                esac
                cp -a "$item" "$SERVER_DIR/"
            done
        ) || {
            error "Copy fallback gagal."
            return 1
        }
    fi

    success "File server baru berhasil dipasang."

    echo
    info "Memverifikasi world dan konfigurasi..."

    local item backup live
    for item in "${PRESERVE_ITEMS[@]}"; do
        backup="${BACKUP_DIR}/${item}"
        live="${SERVER_DIR}/${item}"

        if [[ -e "$backup" && ! -e "$live" ]]; then
            warn "$item hilang setelah update. Melakukan restore otomatis."

            if ! cp -a "$backup" "$SERVER_DIR/"; then
                error "Restore otomatis $item gagal."
                return 1
            fi
        fi
    done

    if [[ ! -f "${SERVER_DIR}/bedrock_server" ]]; then
        error "bedrock_server tidak ditemukan setelah update."
        return 1
    fi

    chmod +x "${SERVER_DIR}/bedrock_server"

    info "Memperbaiki ownership..."
    chown -R "${server_owner}:${server_group}" "$SERVER_DIR"

    info "Membersihkan temporary update files..."
    rm -rf "$TEMP_DIR"

    echo
    echo "============================================================"
    echo -e "${GREEN} UPDATE BERHASIL${NC}"
    echo "============================================================"
    echo
    echo "Server : $SERVER_UUID"
    echo "Backup : $BACKUP_DIR"
    echo
    echo "Backup TIDAK dihapus."
    echo "World dan konfigurasi tetap dipertahankan."
    echo
    echo "Silakan START server melalui panel Pterodactyl."
}

update_server() {
    select_server || return
    confirm_server_stopped || { pause_menu; return; }

    if ! create_backup; then
        error "Backup gagal. Update TIDAK dilanjutkan."
        pause_menu
        return
    fi

    if ! download_server; then
        warn "Server lama tidak diubah."
        warn "Backup tetap tersedia di: $BACKUP_DIR"
        [[ -n "${TEMP_DIR:-}" ]] && rm -rf "$TEMP_DIR"
        pause_menu
        return
    fi

    if ! extract_server; then
        warn "Server lama tidak diubah."
        warn "Backup tetap tersedia di: $BACKUP_DIR"
        [[ -n "${TEMP_DIR:-}" ]] && rm -rf "$TEMP_DIR"
        pause_menu
        return
    fi

    if ! install_update; then
        error "Update tidak selesai dengan sempurna."
        warn "JANGAN start server sebelum memeriksa kondisi file."
        warn "Backup recovery tersedia di: $BACKUP_DIR"
        warn "Temporary update disimpan jika masih tersedia: ${TEMP_DIR:-N/A}"
        pause_menu
        return
    fi

    pause_menu
}
backup_server_only() {
    select_server || return
    confirm_server_stopped || { pause_menu; return; }

    if ! create_backup; then
        error "Backup gagal."
        pause_menu
        return
    fi

    echo
    echo "============================================================"
    echo -e "${GREEN} BACKUP BERHASIL${NC}"
    echo "============================================================"
    echo
    echo "Server : $SERVER_UUID"
    echo "Backup : $BACKUP_DIR"
    echo
    echo "Backup TIDAK dihapus dan siap digunakan untuk restore."
    echo

    pause_menu
}

get_backup_list() {
    BACKUP_LIST=()

    while IFS= read -r -d '' backup; do
        BACKUP_LIST+=("$backup")
    done < <(
        find "$SERVER_DIR" \
            -mindepth 1 \
            -maxdepth 1 \
            -type d \
            -name 'BACKUP-*' \
            -print0 | sort -zr
    )
}

show_backup_list() {
    get_backup_list

    if [[ "${#BACKUP_LIST[@]}" -eq 0 ]]; then
        warn "Belum ada backup untuk server ini."
        return 1
    fi

    local i name size
    for i in "${!BACKUP_LIST[@]}"; do
        name="$(basename "${BACKUP_LIST[$i]}")"
        size="$(du -sh "${BACKUP_LIST[$i]}" | cut -f1)"
        printf " [%d] %-32s %s\n" "$((i + 1))" "$name" "$size"
    done
}

list_backups() {
    select_server || return

    echo
    echo "============================================================"
    echo " Backup Server: $SERVER_UUID"
    echo "============================================================"
    echo

    show_backup_list || true
    pause_menu
}

restore_backup() {
    select_server || return
    confirm_server_stopped || { pause_menu; return; }

    echo
    echo "Backup tersedia:"
    echo

    if ! show_backup_list; then
        pause_menu
        return
    fi

    local count="${#BACKUP_LIST[@]}"
    local choice

    echo
    while true; do
        read -r -p "Pilih backup (0 = kembali): " choice

        if [[ "$choice" == "0" ]]; then
            return
        fi

        if [[ ! "$choice" =~ ^[0-9]+$ ]] ||
           (( choice < 1 || choice > count )); then
            warn "Pilihan tidak valid."
            continue
        fi

        break
    done

    local restore_dir="${BACKUP_LIST[$((choice - 1))]}"
    local restore_name
    restore_name="$(basename "$restore_dir")"

    echo
    warn "Backup yang akan direstore:"
    echo "  $restore_name"
    warn "World dan konfigurasi aktif akan ditimpa."
    echo

    local confirm
    read -r -p "Lanjutkan restore? [y/N]: " confirm

    case "$confirm" in
        y|Y|yes|YES) ;;
        *) warn "Restore dibatalkan."; pause_menu; return ;;
    esac

    local pre_owner pre_group
    pre_owner="$(stat -c '%u' "$SERVER_DIR")"
    pre_group="$(stat -c '%g' "$SERVER_DIR")"

    info "Membuat safety backup kondisi saat ini..."

    if ! create_backup; then
        error "Safety backup gagal. Restore dibatalkan."
        pause_menu
        return
    fi

    local safety_backup="$BACKUP_DIR"

    echo
    info "Melakukan restore dari $restore_name..."

    local item source target
    for item in "${PRESERVE_ITEMS[@]}"; do
        source="${restore_dir}/${item}"
        target="${SERVER_DIR}/${item}"

        if [[ -e "$source" ]]; then
            info "Restore: $item"
            rm -rf "$target"

            if ! cp -a "$source" "$SERVER_DIR/"; then
                error "Restore $item gagal."
                warn "Safety backup tersedia di: $safety_backup"
                pause_menu
                return
            fi

            success "$item"
        else
            warn "$item tidak tersedia pada backup ini."
        fi
    done

    chown -R "${pre_owner}:${pre_group}" "$SERVER_DIR"

    echo
    echo "============================================================"
    echo -e "${GREEN} RESTORE BERHASIL${NC}"
    echo "============================================================"
    echo
    echo "Restore dari : $restore_name"
    echo "Safety backup: $safety_backup"
    echo
    echo "Silakan START server melalui Pterodactyl."

    pause_menu
}

show_about() {
    clear
    echo "============================================================"
    echo " Minecraft Bedrock Server Manager"
    echo "============================================================"
    echo
    echo "Version : $VERSION"
    echo "GitHub  : ${GITHUB_OWNER}/${GITHUB_REPO}"
    echo
    echo "Fitur:"
    echo " - Deteksi otomatis server Bedrock Pterodactyl"
    echo " - Backup world dan konfigurasi"
    echo " - Backup server tanpa update"
    echo " - Ambil link download otomatis dari API resmi Minecraft"
    echo " - Update aman menggunakan staging directory"
    echo " - wget/curl fallback"
    echo " - Validasi ZIP"
    echo " - Restore backup + safety backup"
    echo " - Self-update dari GitHub"
    pause_menu
}

main_menu() {
    while true; do
        clear

        echo "============================================================"
        echo " Minecraft Bedrock Server Manager"
        echo " Pterodactyl Edition"
        echo " Version $VERSION"
        echo "============================================================"
        echo
        echo " [1] Update Minecraft Bedrock Server"
        echo " [2] Restore Backup"
        echo " [3] List Backup"
        echo " [4] Update Minecraft Manager"
        echo " [5] About"
        echo " [6] Backup Server (tanpa update)"
        echo " [0] Keluar"
        echo

        local menu
        read -r -p "Pilih menu: " menu

        case "$menu" in
            1) update_server ;;
            2) restore_backup ;;
            3) list_backups ;;
            4) self_update ;;
            5) show_about ;;
            6) backup_server_only ;;
            0) echo; echo "Keluar."; exit 0 ;;
            *) warn "Pilihan tidak valid."; sleep 1 ;;
        esac
    done
}

require_root
check_base_dependencies
check_for_update
main_menu
