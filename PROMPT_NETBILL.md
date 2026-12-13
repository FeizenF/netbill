# NetBill: Instruksi Pengembangan untuk OpenCode

**Judul:** Rancang Bangun Aplikasi Android Manajemen Billing dan Layanan Internet Pelanggan Berbasis Flutter

## 0. Cara kerja (wajib diikuti)

1. Baca seluruh isi proyek ini dulu. Laporkan struktur, package, backend/penyimpanan yang dipakai, dan masalah yang ditemukan.
2. Buat rencana per tahap (lihat bagian 9), lalu tunggu persetujuan saya sebelum mengubah kode.
3. Perbaiki proyek yang ada. Jangan membuat proyek baru, dan jangan mengganti backend yang sudah berjalan tanpa bertanya.
4. Setelah tiap tahap, jalankan `flutter analyze` dan pastikan aplikasi bisa di-build. Laporkan apa yang berubah.
5. Jangan menyatakan fitur selesai jika tombolnya belum berfungsi.

## 1. Gambaran aplikasi

Aplikasi Android untuk pelanggan internet RT/RW Net. Fokus utama adalah **pelanggan**: cek status internet, lihat dan bayar tagihan, serta lapor gangguan. Penggunanya warga umum, termasuk yang tidak terbiasa dengan aplikasi, jadi semua harus jelas tanpa penjelasan.

Admin hanya pendukung: fungsional, sederhana, tanpa desain khusus.

## 2. Teknis

- Flutter (Dart), Material 3, target Android.
- **Database: SQLite (`sqflite`).** Jangan pakai Firebase, Supabase, atau server lain. Admin dan pelanggan memakai database yang sama di satu perangkat.
- Akses database hanya lewat lapisan repository, bukan langsung dari widget.
- Tabel minimal: `users`, `packages`, `bills`, `payments`, `tickets`, `notifications`, `settings`. Pakai foreign key, nomor versi skema, dan migrasi (`onUpgrade`) agar data lama tidak hilang.
- Satu tagihan per pelanggan per periode (`UNIQUE`). Perubahan pembayaran dan tagihan dilakukan dalam satu transaksi.
- Simpan uang sebagai integer rupiah. Foto bukti disimpan sebagai file di folder aplikasi, database hanya menyimpan path-nya.
- Pisahkan folder: `core/` (tema, util), `data/` (model, repository), `features/<nama_fitur>/`, `shared/widgets/`.
- Gunakan satu state management secara konsisten (pertahankan yang sudah ada).
- Format uang `Rp150.000`, tanggal `13 Desember 2026` (locale `id_ID`).

## 3. Fitur pelanggan

Navigasi bawah 4 tab: **Beranda, Tagihan, Bantuan, Akun**. Notifikasi lewat ikon lonceng di Beranda.

**Masuk**
- Login dengan nomor HP atau nomor pelanggan dan kata sandi.
- Tetap login setelah aplikasi ditutup. Ada tombol keluar.
- "Lupa kata sandi" mengarahkan untuk menghubungi admin via WhatsApp.

**Beranda**
- Status layanan: Aktif, Terisolir, atau Berhenti, disertai penjelasan satu kalimat.
- Tagihan bulan ini: nominal, jatuh tempo, sisa hari, tombol "Bayar tagihan".
- Paket aktif (nama, kecepatan, harga) dan pembayaran terakhir.

**Tagihan**
- Daftar per bulan dengan status: Belum dibayar, Menunggu verifikasi, Lunas, Ditolak.
- Detail: periode, rincian, jatuh tempo, riwayat status.
- Bayar: tampilkan rekening/QRIS admin, tombol salin nomor, unggah foto bukti (kamera/galeri), pratinjau, kirim.
- Jika ditolak, tampilkan alasan dan tombol unggah ulang.
- Tagihan lunas punya bukti bayar yang bisa dibagikan.

**Paket dan layanan** (dibuka dari Beranda atau Akun)
- Daftar paket, ajukan upgrade/downgrade, info biaya pasang.
- Ajukan pemasangan baru (bisa diakses sebelum punya akun).

**Bantuan**
- Lapor gangguan: kategori, keterangan, foto opsional.
- Status: Diterima, Diproses, Selesai. Tampilkan jadwal dan nama teknisi jika ada.
- Riwayat laporan dan tombol chat WhatsApp admin.

**Notifikasi**
- Tagihan baru, pengingat jatuh tempo, pembayaran diverifikasi/ditolak, info gangguan, perubahan status layanan.
- Pengingat jatuh tempo memakai notifikasi lokal. Push notification butuh server, jadi jangan dipalsukan.

**Akun**
- Nama, nomor pelanggan, alamat pemasangan, nomor HP, info router.
- Ubah nomor HP dan kata sandi.

## 4. Admin (sederhana saja)

Login yang sama dengan role admin. Cukup `ListView`, form, dan komponen Material bawaan:

- Kelola pelanggan dan paket.
- Buat tagihan bulanan (satu tombol untuk semua pelanggan aktif, tanpa duplikat).
- Setujui atau tolak bukti pembayaran (dengan alasan).
- Ubah status layanan, tanggapi laporan, kirim pengumuman.
- Atur rekening/QRIS dan nomor WhatsApp.

Tidak perlu grafik atau dashboard statistik.

## 5. Arahan desain

Rasanya seperti aplikasi layanan yang tenang dan bisa dipercaya, bukan template.

**Warna**
| Peran | Kode |
|---|---|
| Utama | `#0B5CAD` |
| Latar | `#F5F7F9` |
| Permukaan | `#FFFFFF` |
| Teks | `#17212B` |
| Lunas/Aktif | `#1F7A4D` |
| Menunggu | `#9A6200` |
| Terlambat/Terisolir | `#B3362D` |

Warna status selalu disertai teks dan ikon.

**Huruf:** Plus Jakarta Sans, disimpan di `assets/fonts`. Nominal tagihan adalah teks terbesar di Beranda.

**Tata letak**
- Satu elemen utama: blok tagihan di Beranda. Sisanya tenang.
- Daftar memakai baris dan pembatas, bukan kartu di dalam kartu.
- Jarak kelipatan 4, padding layar 16, radius 12 untuk blok dan 8 untuk tombol.
- Area sentuh minimal 48dp, teks isi minimal 14sp.

**Dilarang**
- Gradien ungu-biru, glassmorphism, bayangan tebal, emoji sebagai ikon.
- Grid menu berisi ikon warna-warni, ilustrasi generik, statistik hiasan.
- Sapaan berlebihan, teks pemasaran, lorem ipsum.
- Animasi masuk di setiap elemen.

**Bahasa:** Indonesia sehari-hari. Tombol menyebut aksinya ("Kirim bukti", bukan "Submit").

## 6. Perilaku seperti aplikasi sungguhan

- Setiap layar punya keadaan memuat, kosong, gagal (dengan "Coba lagi"), dan berhasil.
- Validasi form dengan pesan yang jelas; cegah kirim dua kali.
- Konfirmasi sebelum aksi penting.
- Tidak boleh overflow pada layar kecil atau saat ukuran huruf diperbesar.
- Tombol kembali Android berfungsi wajar.
- Ikon aplikasi, nama "NetBill", dan splash screen sederhana.

## 7. Data dan keamanan

- Pelanggan hanya bisa melihat datanya sendiri.
- Kata sandi disimpan sebagai hash, bukan teks biasa.
- Tidak ada kunci rahasia di dalam kode.
- Sediakan data contoh dan akun demo (1 admin, 3 pelanggan dengan kondisi berbeda) hanya untuk mode debug. Tulis di README.

## 8. Uji alur sebelum selesai

1. Admin membuat tagihan, pelanggan melihatnya.
2. Pelanggan mengunggah bukti, status jadi "Menunggu verifikasi".
3. Admin menolak, pelanggan unggah ulang, admin menyetujui, status jadi "Lunas".
4. Admin mengisolir, Beranda pelanggan berubah.
5. Pelanggan melapor, admin memperbarui status.
6. Data tetap ada setelah aplikasi ditutup.

## 9. Tahapan

1. Audit proyek dan rencana.
2. Struktur folder, tema, komponen dasar.
3. Model data, repository, login.
4. Beranda dan alur tagihan/pembayaran.
5. Bantuan, paket, akun, notifikasi.
6. Admin sederhana.
7. Pengujian, perbaikan, README, `flutter build apk --release`.
