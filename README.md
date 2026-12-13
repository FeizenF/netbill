# NetBill

**Rancang Bangun Aplikasi Android Manajemen Billing dan Layanan Internet Pelanggan Berbasis Flutter**

NetBill adalah aplikasi Android berbasis Flutter (Material 3) untuk operasional ISP lokal atau RT/RW Net. Aplikasi ini berfokus pada pengalaman **pelanggan** yang tenang, jelas, dan mudah dipahami untuk mengecek status layanan, membayar tagihan, dan melaporkan gangguan, didukung menu **admin** yang sederhana dan fungsional.

---

## Fitur Utama

### Pelanggan (Navigasi 4 Tab: Beranda, Tagihan, Bantuan, Akun)
- **Autentikasi & Sesi Lokal:** Masuk menggunakan nomor HP atau nomor pelanggan beserta kata sandi (hash PBKDF2-HMAC-SHA256 + salt acak), sesi tetap aktif setelah aplikasi ditutup, ubah kata sandi, dan bantuan lupa kata sandi melalui WhatsApp admin.
- **Beranda Pelanggan:** Fokus utama pada blok **Tagihan bulan ini** (nominal terbesar, jatuh tempo, sisa hari, tombol utama bayar/unggah ulang), status layanan (*Aktif*, *Terisolir*, *Berhenti*) beserta penjelasan singkat, ringkasan paket aktif, pembayaran terakhir, dan ikon lonceng notifikasi.
- **Tagihan & Pembayaran:** Daftar tagihan bulanan dengan filter status (*Belum dibayar*, *Menunggu verifikasi*, *Lunas*, *Ditolak*), detail tagihan, tampilan rekening bank & QRIS admin (dengan salin nomor rekening), unggah foto bukti dari kamera/galeri + pratinjau, tampilkan alasan penolakan & unggah ulang, riwayat pembayaran, serta pembuatan dan berbagi kuitansi pembayaran lokal (PNG) untuk tagihan lunas.
- **Paket & Layanan:** Daftar paket internet (kecepatan, harga bulanan, biaya pemasangan), pengajuan upgrade/downgrade paket (dengan persetujuan admin), dan pengajuan pemasangan baru (dapat diakses juga sebelum punya akun dari layar Masuk).
- **Bantuan & Pengaduan:** Laporan gangguan berkategori dengan lampiran foto opsional, pelacakan status (*Diterima*, *Diproses*, *Selesai*), informasi teknisi & jadwal kunjungan, riwayat laporan, dan tombol chat WhatsApp admin.
- **Notifikasi:** Pusat notifikasi dalam aplikasi (tagihan baru, verifikasi/penolakan pembayaran, pembaruan pengaduan, perubahan status layanan, pengumuman lokal) serta pengingat jatuh tempo menggunakan notifikasi lokal Android.
- **Akun Pelanggan:** Informasi nama, nomor pelanggan, alamat pemasangan, nomor HP, paket aktif, info router, ubah nomor HP, ubah kata sandi, dan keluar.

### Admin (Antarmuka Material Sederhana)
- **Kelola Pelanggan:** Tambah, ubah data, reset kata sandi, dan ubah cepat status layanan (*Aktif* / *Terisolir* / *Berhenti*).
- **Kelola Paket Internet:** Tambah, ubah tarif/kecepatan/biaya pasang, serta aktif/nonaktifkan paket.
- **Kelola Tagihan Bulanan:** Buat tagihan bulanan massal (satu tombol untuk semua pelanggan aktif tanpa duplikat) dan buat tagihan satuan.
- **Verifikasi Pembayaran:** Periksa foto bukti pembayaran, setujui (otomatis Lunas dalam 1 transaksi database), atau tolak dengan alasan wajib.
- **Permintaan Layanan:** Setujui/tolak pengajuan perubahan paket dan jadwalkan pemasangan baru beserta teknisi.
- **Kelola Pengaduan:** Perbarui status pengaduan, isi nama teknisi, jadwal kunjungan, dan tanggapan admin.
- **Pengaturan & Pengumuman:** Atur nama layanan, nomor WhatsApp admin, tanggal jatuh tempo, rekening bank & gambar QRIS lokal, serta kirim pengumuman lokal ke semua pelanggan.

---

## Arsitektur & Database

- **Teknologi:** Flutter (Dart), Material 3, `provider` (`ChangeNotifier`), SQLite (`sqflite`), locale `id_ID`, font lokal `Plus Jakarta Sans` di `assets/fonts/`.
- **Penyimpanan Data:** SQLite lokal (`netbill.db`, skema versi 3) dengan `PRAGMA foreign_keys = ON`, transaksi database untuk pembayaran & tagihan, constraint `UNIQUE(customer_id, periode)`, indeks query, serta migrasi aman v1 → v2 → v3 tanpa menghapus data lama.
- **12 Tabel SQLite:** `users`, `customers`, `internet_packages`, `invoices`, `payments`, `complaints`, `notifications`, `package_change_requests`, `installation_requests`, `payment_methods`, `settings`, `activity_logs`.
- **Penyimpanan Media:** Foto bukti bayar, lampiran gangguan, QRIS, dan kuitansi disimpan sebagai file di folder privat aplikasi (`netbill_media/`); database hanya menyimpan path file.
- **Struktur Folder:**
  - `lib/core/` — konstanta, tema, formatter, password hasher, validator, layanan lokal (gambar, notifikasi lokal, WhatsApp, kuitansi).
  - `lib/data/` — model data immutable, datasource SQLite + seeder debug, dan 7 repository (seluruh akses SQLite melalui repository).
  - `lib/shared/widgets/` — komponen UI bersama (status badge ikon+teks, loading/empty/error state, dialog konfirmasi, pratinjau gambar).
  - `lib/features/` — `auth/`, `customer/`, dan `admin/`.

---

## Batasan Deployment Lokal

- Versi ini menggunakan **satu database SQLite lokal pada satu perangkat Android** (tanpa backend server, REST API, Firebase, Supabase, maupun payment gateway eksternal).
- Akun admin dan pelanggan berbagi database yang sama pada perangkat tersebut untuk operasional lokal dan demonstrasi alur billing ISP kecil.
- Tidak ada sinkronisasi data otomatis antar perangkat berbeda dan tidak ada remote push notification (pengingat jatuh tempo menggunakan notifikasi lokal Android).

---

## Akun Demo (Hanya Aktif di Mode Debug)

Data contoh dan akun demo otomatis terisi **hanya saat menjalankan mode debug (`kDebugMode`)** pada database kosong, dan tidak disertakan otomatis pada build rilis kosong.

| Peran | Login (HP / ID / Username) | Kata Sandi | Kondisi Awal |
|---|---|---|---|
| Admin | `admin` | `admin123` | Pengelola penuh |
| Pelanggan 1 (Siti Aminah) | `081234567801` atau `NB-0001` | `pelanggan123` | Layanan **Aktif**, tagihan bulan ini **Belum dibayar**, bulan lalu **Lunas** |
| Pelanggan 2 (Ahmad Fauzi) | `081234567802` atau `NB-0002` | `pelanggan123` | Layanan **Aktif**, tagihan bulan ini **Lunas** |
| Pelanggan 3 (Rudi Santoso) | `081234567803` atau `NB-0003` | `pelanggan123` | Layanan **Terisolir**, 1 tagihan **Ditolak** (dengan alasan) & 1 **Belum dibayar** |

---

## Panduan Setup, Pengujian & Build APK Rilis

1. **Instalasi dependensi:**
   ```bash
   flutter pub get
   ```
2. **Analisis statis kode:**
   ```bash
   flutter analyze
   ```
3. **Menjalankan pengujian (unit, integrasi SQLite, migrasi v2→v3, dan widget test):**
   ```bash
   flutter test
   ```
4. **Menjalankan di emulator atau perangkat Android (debug):**
   ```bash
   flutter run
   ```
5. **Membangun APK rilis Android:**
   ```bash
   flutter build apk --release
   ```
   File APK hasil build akan tersimpan di:
   `build/app/outputs/flutter-apk/app-release.apk`
6. **Instalasi APK ke perangkat Android (opsional via ADB):**
   ```bash
   adb install build/app/outputs/flutter-apk/app-release.apk
   ```
