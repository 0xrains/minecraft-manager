# Minecraft Bedrock Server Manager for Pterodactyl

CLI manager untuk memperbarui Minecraft Bedrock Dedicated Server pada Pterodactyl tanpa mereset world dan konfigurasi.

## Fitur

- Scan otomatis `/var/lib/pterodactyl/volumes`
- Hanya menampilkan volume yang terdeteksi sebagai Minecraft Bedrock
- Backup permanen sebelum update
- Mempertahankan:
  - `worlds/`
  - `allowlist.json`
  - `permissions.json`
  - `server.properties`
  - `resource_packs/`
  - `behavior_packs/`
- Download update dengan `curl`, fallback ke `wget`
- Validasi ZIP sebelum instalasi
- Ekstraksi ke staging directory
- Selective copy sehingga world/config tidak ditimpa
- Restore backup
- Membuat safety backup sebelum restore
- Self-update dari GitHub

## 1. Konfigurasi Repository

Cari:

```bash
GITHUB_OWNER="YOUR_GITHUB_USERNAME"
```

pada:

- `install.sh`
- `minecraft-manager.sh`

Ganti menjadi username GitHub kamu.

Contoh:

```bash
GITHUB_OWNER="rains123"
GITHUB_REPO="minecraft-bedrock-manager"
GITHUB_BRANCH="main"
```

## 2. Struktur Repository

```text
minecraft-bedrock-manager/
├── install.sh
├── minecraft-manager.sh
├── VERSION
└── README.md
```

Pastikan line ending script adalah **LF**, bukan CRLF.

## 3. Install dari GitHub

Setelah repository menjadi public:

```bash
curl -fsSL https://raw.githubusercontent.com/USERNAME/minecraft-bedrock-manager/main/install.sh | sudo bash
```

Atau dengan wget:

```bash
wget -qO- https://raw.githubusercontent.com/USERNAME/minecraft-bedrock-manager/main/install.sh | sudo bash
```

Ganti `USERNAME` dengan username GitHub kamu.

## 4. Menjalankan

```bash
sudo minecraft-manager
```

Menu:

```text
[1] Update Minecraft Bedrock Server
[2] Restore Backup
[3] List Backup
[4] Update Minecraft Manager
[5] About
[0] Keluar
```

## Backup

Sebelum server diperbarui, manager membuat:

```text
/var/lib/pterodactyl/volumes/SERVER-UUID/
└── BACKUP-YYYY-MM-DD_HHMMSS/
    ├── worlds/
    ├── allowlist.json
    ├── permissions.json
    ├── server.properties
    ├── resource_packs/
    └── behavior_packs/
```

Folder backup tidak dihapus oleh updater.

## Self Update

Ubah `VERSION` setiap kali merilis script baru.

Contoh:

```text
1.0.1
```

Kemudian ubah juga:

```bash
VERSION="1.0.1"
```

pada `minecraft-manager.sh`.

Commit dan push keduanya ke branch `main`.

Pada VPS:

```bash
sudo minecraft-manager
```

pilih:

```text
[4] Update Minecraft Manager
```

Manager akan:

1. Membaca `VERSION` dari GitHub.
2. Membandingkannya dengan versi lokal.
3. Mendownload script terbaru.
4. Menjalankan `bash -n` untuk validasi syntax.
5. Mengganti `/usr/local/bin/minecraft-manager`.

## Dependency

Ubuntu/Debian:

```bash
sudo apt update
sudo apt install -y curl wget unzip rsync
```

`rsync` direkomendasikan. Jika tidak tersedia, manager memiliki fallback menggunakan `cp`.

## Catatan Penting

Server Minecraft harus STOP sebelum melakukan update atau restore.

Backup di dalam volume server melindungi data dari kegagalan update, tetapi bukan dari kerusakan disk/VPS. Untuk backup disaster recovery, salin backup ke storage terpisah.
