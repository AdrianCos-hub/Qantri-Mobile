# Panduan Setup Backend Supabase & Pengujian Koneksi Qantri Mobile

Dokumen ini berisi panduan langkah-demi-langkah untuk mengeksekusi skrip database `supabase_schema.sql` di Supabase SQL Editor dan menghubungkannya dengan aplikasi Flutter Qantri Mobile.

---

## 1. Persiapan Proyek Supabase

1. Buka dashboard [Supabase](https://supabase.com) dan login ke akun Anda.
2. Buat proyek baru (*New Project*):
   * **Name:** `Qantri-Mobile` (atau nama pilihan Anda)
   * **Database Password:** Simpan password database Anda dengan aman.
   * **Region:** Pilih region terdekat (misal: *Singapore - Southeast Asia*).
   * **Pricing Plan:** Free tier sudah cukup untuk pengujian dan development.
3. Tunggu 1–2 menit hingga penyediaan database (*provisioning*) selesai.

---

## 2. Eksekusi Skema Database (`supabase_schema.sql`)

1. Pada sidebar kiri dashboard Supabase, klik ikon **SQL Editor** (ikon tanda kurung siku `>_`).
2. Klik tombol **+ New query**.
3. Buka file [supabase_schema.sql](file:///d:/Qantri_Mobile/supabase_schema.sql) di root proyek ini, salin (**Ctrl+A** lalu **Ctrl+C**) seluruh isinya.
4. Tempel (**Ctrl+V**) ke dalam SQL Editor Supabase.
5. Klik tombol hijau **Run** (atau tekan **Ctrl+Enter**).
6. Pastikan muncul notifikasi **`Success. No rows returned`**.

### Verifikasi Tabel yang Terbentuk:
Buka menu **Table Editor** di sidebar kiri. Pastikan 7 tabel berikut sudah tersedia:
* `profiles` (Sinkronisasi otomatis dengan `auth.users`)
* `tenants` (Data UMKM/merchant)
* `operating_hours` (Jam operasional & batas cutoff antrean)
* `services` (Katalog layanan & durasi)
* `subscription_plans` (Master paket langganan: Basic, Standard, Premium)
* `tenant_subscriptions` (Status langganan & bukti bayar QRIS)
* `queues` (Transaksi antrean harian dan booking)

> [!NOTE]
> Buka tabel `subscription_plans`. Pastikan 3 baris seed data awal sudah masuk otomatis: **Basic** (Rp 50.000), **Standard** (Rp 100.000), dan **Premium** (Rp 200.000).

---

## 3. Mengambil Kredensial Supabase

1. Pada sidebar kiri dashboard Supabase, klik ikon **Project Settings** (ikon roda gigi).
2. Pilih submenu **API**.
3. Salin dua nilai berikut:
   * **Project URL**: Format `https://[project-ref].supabase.co`
   * **Project API Keys (anon / public)**: Kunci publik yang aman untuk aplikasi mobile.

---

## 4. Konfigurasi Kredensial di Aplikasi Flutter Qantri

Tersedia dua opsi konfigurasi:

### Opsi A: Edit Langsung di File Kode (Paling Mudah)
Buka file [lib/core/constants/app_constants.dart](file:///d:/Qantri_Mobile/lib/core/constants/app_constants.dart) dan masukkan nilai yang Anda salin:

```dart
class AppConstants {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://xyzabcdefghijklm.supabase.co', // Masukkan URL Anda
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...', // Masukkan Anon Key Anda
  );
  ...
}
```

### Opsi B: Gunakan Argument `--dart-define` Saat Menjalankan Aplikasi
Anda tidak perlu mengubah kode file sumber, jalankan via terminal:

```bash
flutter run --dart-define=SUPABASE_URL="https://your-project.supabase.co" --dart-define=SUPABASE_ANON_KEY="your-anon-key"
```

---

## 5. Konfigurasi Google OAuth (Supabase Authentication)

Untuk mengaktifkan login Google:
1. Buka dashboard Supabase $\rightarrow$ **Authentication** $\rightarrow$ **Providers** $\rightarrow$ **Google**.
2. Aktifkan *toggle* Google.
3. Masukkan **Client ID** dan **Client Secret** dari [Google Cloud Console](https://console.cloud.google.com/apis/credentials).
4. Tambahkan URI pengalihan (*Redirect URI*) yang disediakan Supabase ke Google Cloud Console Anda.
5. Pada `lib/core/constants/app_constants.dart`, isi `googleWebClientId` dengan Web Client ID tersebut.

---

## 6. Cara Menguji Koneksi dari Aplikasi Flutter

### Menggunakan Fitur In-App Connection Test:
1. Jalankan aplikasi Flutter:
   ```powershell
   flutter run
   ```
2. Di bagian atas layar aplikasi terdapat bilah:
   **"Uji Koneksi Supabase:"** $\rightarrow$ Klik tombol **[Test Koneksi]**.
3. Aplikasi akan memanggil kueri uji `SupabaseService.instance.testConnection()`:
   * **Warna Hijau:** *"Koneksi ke database Supabase BERHASIL! Skema tabel aktif."*
   * **Warna Merah:** Menandakan URL/Key salah atau `supabase_schema.sql` belum dijalankan di Supabase.

### Menguji Melalui Terminal (Dart Analyzer & Widget Test):
Jalankan perintah berikut di terminal root proyek:

```powershell
# Memeriksa sintaks dan type-check
dart analyze

# Menjalankan unit smoke test widget
flutter test
```

