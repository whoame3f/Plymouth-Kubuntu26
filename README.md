# WHOAMI Cyber Beast V2 — Kubuntu Real Device / Dual Boot

Edisi ini mempertahankan animasi WHOAMI Cyber Beast V2, tetapi installer dibuat khusus untuk laptop/PC fisik Kubuntu yang dual-boot dengan Windows.

## Proteksi yang disertakan

- mendeteksi Dracut atau `initramfs-tools` dari initrd kernel aktif;
- mendeteksi GPU Intel (`i915`/`xe`), AMD (`amdgpu`), Nouveau, atau NVIDIA;
- menolak VirtualBox/VMware/QXL/virtio agar driver VM tidak masuk laptop;
- memeriksa NVIDIA DRM modeset dan signer saat Secure Boot aktif;
- tidak mengubah Secure Boot, UEFI, firmware, boot order, atau partisi;
- tidak menjalankan `update-grub` dan tidak memodifikasi Windows Boot Manager;
- backup initrd aktif dan seluruh konfigurasi yang akan disentuh;
- rollback memakai salinan initrd sebelum instalasi;
- test theme menolak SSH dan terminal desktop (`/dev/pts/*`).

## Dukungan

| Komponen | Dukungan |
|---|---|
| Kubuntu/Ubuntu family | Ya |
| Dracut (umumnya instalasi baru 25.10/26.04) | Ya |
| initramfs-tools (umumnya 24.04 atau upgrade lama) | Ya |
| Intel i915/xe | Ya |
| AMD amdgpu | Ya |
| Nouveau | Ya |
| NVIDIA proprietary | Bersyarat: DRM modeset dan Secure Boot harus valid |
| Virtual machine | Ditolak oleh installer |

## Sebelum mulai

1. Backup data penting Kubuntu dan Windows.
2. Jika Windows memakai BitLocker/Device Encryption, simpan Recovery Key di tempat lain.
3. Jangan menonaktifkan Secure Boot, TPM, VMD/AHCI, atau mengubah mode UEFI.
4. Siapkan live USB Kubuntu.
5. Pastikan kernel lama masih tersedia di `Advanced options for Kubuntu`.
6. Hubungkan charger laptop.

Theme Plymouth tidak mengakses partisi Windows. Risiko teknis berada pada proses rebuild initrd Linux, sehingga installer menyimpan salinan initrd asli sebelum perubahan.

## 1. Extract

```bash
unzip whoami-cyber-kubuntu-real-v2.zip
cd whoami-cyber-kubuntu-real-v2
chmod +x *.sh
```

Install dependency dasar bila belum ada:

```bash
sudo apt update
sudo apt install plymouth plymouth-themes pciutils mokutil efibootmgr
```

Jangan mengganti generator initrd hanya untuk memasang theme. Installer menggunakan generator yang sudah dipakai sistem.

## 2. Preflight read-only

```bash
sudo ./validate.sh
```

`PRECHECK PASSED` berarti pemeriksaan selesai. Script ini belum mengubah sistem.

Installer akan berhenti bila mendeteksi:

- virtual machine;
- OS di luar keluarga Ubuntu;
- initrd kernel aktif tidak ada;
- GPU/driver tidak didukung;
- NVIDIA DRM modeset belum aktif;
- modul NVIDIA tidak bertanda tangan saat Secure Boot aktif;
- plugin Plymouth atau aset theme tidak lengkap;
- parameter kernel `splash` tidak aktif;
- Windows Boot Manager tidak terdeteksi dari UEFI atau GRUB;
- ruang `/boot` tidak cukup.

Windows Boot Manager wajib sudah terdeteksi sebagai baseline keselamatan. Installer tidak membuat, menghapus, atau mengurutkan ulang entry tersebut.

## 3. Install

Setelah memastikan backup dan BitLocker Recovery Key tersedia:

```bash
sudo ./install.sh --confirm-backup
```

Perubahan dibatasi pada:

```text
/usr/share/plymouth/themes/whoami-cyber-v2/
/etc/plymouth/plymouthd.conf
/etc/dracut.conf.d/40-whoami-cyber-real.conf        # hanya Dracut
/etc/initramfs-tools/modules                        # hanya initramfs-tools
/boot/initrd.img-<kernel-aktif>
Plymouth default.plymouth alternative
```

Backup disimpan di:

```text
/var/backups/whoami-cyber-kubuntu-real-v2/YYYYMMDD-HHMMSS/
```

Installer tidak mengubah:

```text
/etc/default/grub
/boot/grub/grub.cfg
/boot/efi
UEFI boot order
Secure Boot / TPM
Windows partition / Windows BCD
```

## 4. Verifikasi sebelum reboot

```bash
sudo ./verify-installed.sh
```

Jangan reboot bila tidak menghasilkan:

```text
VERIFICATION PASSED
```

## 5. Test opsional

Test hanya dari TTY lokal. Pada Kubuntu tekan `Ctrl+Alt+F3`, login, lalu:

```bash
cd /path/to/whoami-cyber-kubuntu-real-v2
tty
```

Harus berupa `/dev/tty3` atau `/dev/ttyN`, bukan `/dev/pts/N`.

```bash
sudo ./test-theme.sh 10
```

Kembali ke desktop biasanya dengan `Ctrl+Alt+F2` atau `Ctrl+Alt+F1`, tergantung versi Kubuntu.

## 6. Reboot pertama

```bash
sudo reboot
```

Reboot pertama sebaiknya dilakukan saat Anda berada di depan laptop. Jika splash bermasalah, tekan `Esc` untuk melihat detail boot.

## 7. Rollback normal

```bash
cd /path/to/whoami-cyber-kubuntu-real-v2
sudo ./rollback.sh
sudo reboot
```

Rollback mengembalikan theme, konfigurasi, dan byte initrd kernel aktif dari backup instalasi. GRUB dan Windows tetap tidak disentuh.

## 8. Boot darurat

Jika hanya splash yang bermasalah:

1. tampilkan GRUB;
2. pilih `Advanced options for Kubuntu`;
3. boot kernel lama; atau
4. tekan `e` pada entry Kubuntu dan hapus kata `splash` untuk satu kali boot;
5. boot dengan `Ctrl+X` atau `F10`;
6. setelah masuk Kubuntu, jalankan `sudo ./rollback.sh`.

Menghapus `splash` dari editor GRUB hanya berlaku untuk satu boot dan tidak mengubah Windows.

## 9. Diagnostik read-only

```bash
sudo ./diagnose.sh
```

Script menampilkan generator initrd, GPU, DRM device, framebuffer, Secure Boot, Windows entry, dan status Plymouth tanpa membuat perubahan.

## Animasi

Urutan visual tetap sama dengan Cyber Beast V2:

1. black hold;
2. four-stage energy flare;
3. eye/core ignition dan scan beam;
4. sliced cyber-beast glitch;
5. glitch title WHOAMI;
6. rotating HUD assembly;
7. final logo, partikel, progress boot aktual, dan loading dots.

Plymouth tidak menunda boot untuk menyelesaikan animasi. Jika laptop boot sangat cepat, bagian akhir animasi mungkin terpotong secara normal.
