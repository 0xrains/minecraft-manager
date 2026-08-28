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
- Ambil link download otomatis dari API resmi Minecraft
- Validasi ZIP sebelum instalasi
- Ekstraksi ke staging directory
- Selective copy sehingga world/config tidak ditimpa
- Restore backup
- Membuat safety backup sebelum restore
- Backup server tanpa update (khusus backup, tidak ada perubahan pada server)
- Self-update dari GitHub

## 1. Install

Pastikan curl wget unzip rsync sudah terinstall. Jika belum, maka jalankan:

```bash
sudo apt update
```
```bash
sudo apt install -y curl wget unzip rsync jq
```

`jq` bersifat opsional — jika tidak terinstall, manager tetap berjalan dengan fallback parsing teks (sed).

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
[6] Backup Server (tanpa update)
[0] Keluar
```
## Update Server

Pilih:

```text
[1] Update Minecraft Bedrock Server
```

Manager akan otomatis mengambil link download **Linux** terbaru dari API resmi Minecraft:

```text
https://net-secondary.web.minecraft-services.net/api/v1.0/download/links
```

> **Catatan penting:** hostname API yang benar adalah `minecraft-services.net`
> (pakai **hyphen**), bukan `minecraft.services.net` (pakai **titik**) yang
> DNS-nya tidak terdaftar dan tidak dapat diakses.

Alur:

1. Mencari link download `serverBedrockLinux` dari API.
2. Menampilkan versi dan URL yang ditemukan, lalu meminta konfirmasi.
3. Jika disetujui, langsung mendownload versi tersebut.
4. Jika API tidak dapat diakses (misal DNS/network error) atau ditolak, manager meminta URL secara manual.

Link download manual server terbaru (jika perlu):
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

## Backup Server (tanpa update)

Untuk membuat backup tanpa mengubah/memperbarui server sama sekali, pilih:

```text
[6] Backup Server (tanpa update)
```

Alur:

1. Pilih server yang ingin dibackup.
2. Pastikan server dalam keadaan STOP.
3. Manager membuat backup world dan konfigurasi ke folder `BACKUP-YYYY-MM-DD_HHMMSS/`.

Tidak ada download, ekstraksi, atau instalasi yang dilakukan — server tidak tersentuh.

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

Server Minecraft harus STOP sebelum melakukan update, backup, atau restore.

Backup di dalam volume server melindungi data dari kegagalan update, tetapi bukan dari kerusakan disk/VPS. Untuk backup disaster recovery, salin backup ke storage terpisah.
