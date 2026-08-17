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

## 1. Install

Pastikan curl wget unzip rsync sudah terinstall. Jika belum, maka jalankan:

```bash
sudo apt update
```
```bash
sudo apt install -y curl wget unzip rsync
```

Install Minecraft Server Manager:

```bash
curl -fsSL https://raw.githubusercontent.com/0xrains/minecraft-manager/main/install.sh | sudo bash
```

Atau dengan wget:

```bash
wget -qO- https://raw.githubusercontent.com/0xrains/minecraft-manager/main/install.sh | sudo bash
```

## 2. Jalankan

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
Link Download server terbaru minecraft:
[https://www.minecraft.net/en-us/download/server/bedrock](https://www.minecraft.net/en-us/download/server/bedrock)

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

Pilih:

```text
[4] Update Minecraft Manager
```

Manager akan:

1. Membaca `VERSION` dari GitHub.
2. Membandingkannya dengan versi lokal.
3. Mendownload script terbaru.
4. Menjalankan `bash -n` untuk validasi syntax.
5. Mengganti `/usr/local/bin/minecraft-manager`.

## Catatan

Server Minecraft harus STOP sebelum melakukan update atau restore.

Backup di dalam volume server melindungi data dari kegagalan update, tetapi bukan dari kerusakan disk/VPS. Untuk backup disaster recovery, salin backup ke storage terpisah.
