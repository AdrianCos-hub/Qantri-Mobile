# Qantri — Sistem Antrean & Booking Digital SaaS Multi-Tenant

Aplikasi Flutter **Qantri** (*"Antre Lebih Mudah, Layanan Lebih Teratur."*) terhubung ke **Supabase Auth**, **PostgreSQL + RLS**, dan **Supabase Realtime** dalam mode produksi penuh.

## Fitur Utama

- **Beranda Pelanggan (`/`)**: Branding Qantri dengan `assets/images/Logo.png`, uji koneksi Supabase, tombol *Pindai QR Merchant di Toko*, *Masuk / Daftar Pelanggan*, tautan *Masuk sebagai Mitra Toko / Pengelola*, daftar merchant aktif dari Supabase, serta kartu tiket aktif hari ini.
- **Autentikasi & Auto-Routing Role (`/login`)**: Login Email/Password, Google OAuth, dan Registrasi (`signUp` dengan metadata `role`: `customer` atau `admin`) yang membaca `role` dan `tenant_id` dari `public.profiles` melalui `onAuthStateChange` lalu mengarahkan otomatis ke:
  - `superadmin` → `SuperAdminDashboardScreen` (`/superadmin`)
  - `admin` → `AdminDashboardScreen` (`/admin/:tenantId`)
  - `customer` → Beranda Pelanggan (`/`) atau tujuan `?redirect=...`
- **Alur Pelanggan (`/scan`, `/toko/:slug`, `/ticket/:queueId`)**: Pemindaian QR merchant, jam operasional & cutoff antrean live, aturan anti-spam (`1 akun = 1 antrean aktif`), booking 24/7, tiket real-time dengan QR verifikasi kasir, dan pembatalan tiket.
- **Dashboard Admin Merchant (`/admin/:tenantId`, `/admin/:tenantId/scan`)**: Live Queue POS real-time (`Panggil Next`, `Panggil Ulang` maks. 1x, `Selesai`, `Lewati`, `Mulai Layani`, `Walk-In`, pratinjau & cetak thermal), scanner QR tiket pelanggan, kelola layanan, pengaturan jam operasional & QR poster toko, serta langganan & unggah bukti QRIS Statis (`/subscription/upgrade/:tenantId`).
- **Dashboard Super Admin (`/superadmin`)**: Verifikasi bukti pembayaran QRIS tenant, persetujuan aktivasi paket 30 hari, atau penolakan dengan catatan.

## Menjalankan Proyek

```bash
flutter pub get
flutter run -d web-server --web-port 3000 --web-hostname 0.0.0.0
```

Analisis & uji statis:

```bash
dart analyze
flutter test
```
