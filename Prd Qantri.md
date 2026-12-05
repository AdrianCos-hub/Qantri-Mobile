# Product Requirement Document (PRD)

## Qantri — Sistem Antrean & Booking Digital SaaS Multi-Tenant Berbasis Mobile

## 1. Ringkasan Dokumen & Metadata

* **Nama Proyek:** Qantri (Versi Mobile SaaS)
* **Slogan:** *"Antre Lebih Mudah, Layanan Lebih Teratur."*
* **Versi Dokumen:** 2.0 (Edisi Transformasi Mobile)
* **Penulis:** Lead Product Architect / UI-UX Engineering
* **Tech Stack Utama:** Flutter (Dart), Supabase (PostgreSQL, Realtime Engine, RLS), Firebase Cloud Messaging (FCM), Google OAuth.
* **Target Platform:** Android, iOS, Tablet / POS Stand Layout.

---

## 2. Ringkasan Eksekutif & Visi Produk

Qantri adalah platform *Software-as-a-Service* (SaaS) Multi-Tenant yang dirancang untuk mengeliminasi penumpukan antrean fisik pada Usaha Mikro, Kecil, dan Menengah (UMKM) berbasis pelayanan—seperti barbershop, klinik, salon, laundry, bengkel, dan tempat servis.

Mentransformasi konsep web awalnya, Qantri Mobile menawarkan sinkronisasi *real-time*, interaksi mobile native, *dynamic QR/deep linking*, notifikasi FCM otomatis, dan integrasi printer thermal Bluetooth. Sistem ini beroperasi dengan model bisnis berlangganan (*subscription*) dan isolasi data antar-tenant yang ketat.

---

## 3. Matriks Peran Pengguna (User Roles)

| Peran | Tingkat Akses | Tujuan Utama | Touchpoint Utama |
| :--- | :--- | :--- | :--- |
| **Pelanggan (Customer)** | Pengguna Mobile Terautentikasi | Mengambil antrean live via QR code, melakukan booking jadwal, memantau posisi antrean secara *real-time*, dan menerima notifikasi saat giliran tiba. | Aplikasi Android/iOS, Dynamic Link / Web Deep Link. |
| **Admin Merchant / Staf** | Operator Usaha Terautentikasi | Memanggil nomor antrean, menginput pelanggan *walk-in*, mencetak tiket antrean fisik, serta mengubah status layanan (*Selesai/Skip*). | Smartphone (Portrait) / Tablet (POS Landscape). |
| **Super Admin (Tim Qantri)** | Administrator Platform Internal | Mengelola akun tenant, memverifikasi pembayaran manual QRIS statis, memperpanjang masa aktif langganan, dan melihat analitik platform. | Dashboard Web Internal. |

---

## 4. Aturan Bisnis & Operasional Kunci

### 4.1 Akses & Autentikasi Tenant
1. **Mandatory Customer Login:** Pelanggan wajib melakukan login menggunakan **Google OAuth** atau Email/Password via Supabase Auth sebelum mengambil antrean *live* maupun melakukan *booking*.
2. **Dynamic Link / Identifikasi QR Code Tenant:**
   * Setiap merchant memiliki *slug/URL* unik (contoh: `qantri.app/toko/barber-barokah`) beserta QR Code khusus.
   * Pemindaian QR Code di lokasi merchant akan langsung mengarahkan aplikasi pelanggan ke beranda merchant tersebut (*Deep Linking*), tanpa perlu pencarian manual.

### 4.2 Aturan Eksekusi Antrean & Booking
1. **Jam Operasional & Pembatasan Antrean Live:**
   * **Mode Antrean Live ("Ambil Antrean"):** Tombol aktif **hanya** pada jam operasional toko dan belum melewati batas waktu *cutoff* (misal: 30 menit sebelum toko tutup).
   * **Mode Booking ("Reservasi Jadwal"):** Dapat diakses **24/7**, memungkinkan reservasi untuk tanggal/jam di masa mendatang meskipun toko sedang tutup.
2. **Pencegahan Spam & Fraud (Anti-Spam Rules):**
   * **1 Akun = 1 Antrean Aktif:** Satu akun pelanggan terautentikasi hanya diperbolehkan memiliki **1 tiket antrean aktif** (status `waiting`, `calling`, atau `serving`) pada merchant yang sama di hari yang sama.
   * Identifikasi *device & phone fingerprinting* via Supabase Auth mencegah pembuatan tiket ganda secara bersamaan.
3. **Kebijakan Pembatalan & Auto-Skip (No-Show Handling):**
   * **Toleransi Panggilan:** Pelanggan memiliki waktu **5 menit** sejak statusnya berubah menjadi `calling`.
   * **Auto-Skip:** Jika tidak merespons dalam 5 menit, status otomatis berubah menjadi `skipped` dan sistem mengirimkan push notification FCM: *"Antrean Anda terlewati. Silakan konfirmasi ke kasir."*
   * **Batas Panggil Ulang (Re-Call):** Admin hanya dapat memanggil ulang antrean yang di-skip **maksimal 1 kali**. Nomor yang dipanggil ulang diletakkan tepat di belakang pelanggan yang sedang dilayani saat itu (tidak mengulang dari urutan paling belakang). Pelanggan juga dapat membatalkan tiketnya secara mandiri kapan saja.

### 4.3 Matriks Paket Langganan & Strategi Trial
1. **7-Day Free Trial:** Merchant yang baru mendaftar otomatis mendapatkan akses **7 Hari Free Trial Paket Standard** secara penuh.
2. **Matriks Fitur Paket Langganan:**

| Fitur / Parameter | Paket Basic | Paket Standard | Paket Premium |
| :--- | :--- | :--- | :--- |
| **Harga Langganan Bulanan** | **Rp 50.000 / Bulan** | **Rp 100.000 / Bulan** | **Rp 200.000 / Bulan** |
| **Batas Antrean Bulanan** | Maks. 300 Antrean | Maks. 1.500 Antrean | Tanpa Batas (*Unlimited*) |
| **Batas Device Admin Logged-in** | 1 Device | Maks. 3 Device | Unlimited Device |
| **Jumlah Cabang (Outlets)** | 1 Outlet | 1 Outlet | Multi-Outlet |
| **Mode Layanan Supported** | Live Queue Digital | Live Queue + Booking | Live Queue + Booking + Multi-Outlet |
| **Integrasi Hardware & WA** | In-App FCM Notif | Bluetooth Printer Support | FCM Notif + Printer + WA Gateway API |

3. **Alur Pembayaran Manual & QRIS Statis:**
   * Upgrade paket menggunakan alur manual tanpa Payment Gateway otomatis di tahap awal.
   * Merchant membuka menu *"Upgrade Paket"* $\rightarrow$ Sistem menampilkan gambar **QRIS Statis Qantri** & Rekening Bank.
   * Merchant melakukan transfer dan mengunggah bukti pembayaran (gambar).
   * Super Admin memeriksa bukti di panel internal lalu menyetujui & memperpanjang tanggal `ends_at` tenant.

---

## 5. Arsitektur Sistem & Spesifikasi Teknis

```
  [ Customer App (Flutter) ]       [ Admin POS App (Flutter) ]
              │                                │
              │ (Google Auth / Dynamic Links)  │ (Thermal Printer SDK)
              ▼                                ▼
  ┌────────────────────────────────────────────────────────────┐
  │                 Supabase BaaS Platform                     │
  │  ┌───────────────────┐ ┌───────────────────┐ ┌───────────┐ │
  │  │ PostgreSQL + RLS  │ │ Realtime Engine   │ │ FCM Auth  │ │
  │  └───────────────────┘ └───────────────────┘ └───────────┘ │
  └────────────────────────────────────────────────────────────┘
```

* **Frontend Framework:** Flutter SDK (Single Codebase dengan State Management Riverpod).
* **Database & BaaS:** Supabase (PostgreSQL dengan *Row Level Security* untuk mengisolasi data `tenant_id`).
* **Realtime Synchronization:** Supabase Realtime Engine (WebSockets untuk pembaruan status antrean tanpa *refresh*).
* **Hardware Interfacing:** Package `blue_thermal_printer` / `esc_pos_printer` untuk mencetak nomor antrean fisik bagi pelanggan *walk-in* (ukuran kertas 58mm/80mm).

---

## 6. Skema Database Lengkap (PostgreSQL / Supabase)

```sql
-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 1. TABEL UTAMA TENANT / USAMA
CREATE TABLE tenants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(255) NOT NULL,
    slug VARCHAR(100) UNIQUE NOT NULL, -- qantri.app/toko/slug
    business_type VARCHAR(50) NOT NULL,
    logo_url TEXT,
    phone VARCHAR(20),
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIMEZONE DEFAULT now()
);

-- 2. TABEL JAM OPERASIONAL
CREATE TABLE operating_hours (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID REFERENCES tenants(id) ON DELETE CASCADE,
    day_of_week INT NOT NULL, -- 1 = Senin, 7 = Minggu
    open_time TIME NOT NULL,
    close_time TIME NOT NULL,
    cutoff_time TIME NOT NULL, -- Waktu terakhir ambil antrean live
    is_closed BOOLEAN DEFAULT false
);

-- 3. TABEL KATALOG LAYANAN / SERVICES
CREATE TABLE services (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID REFERENCES tenants(id) ON DELETE CASCADE,
    name VARCHAR(100) NOT NULL,
    duration_minutes INT NOT NULL DEFAULT 30,
    price DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    is_active BOOLEAN DEFAULT true
);

-- 4. TABEL MASTER PAKET LANGGANAN
CREATE TABLE subscription_plans (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(50) NOT NULL, -- 'Basic', 'Standard', 'Premium'
    price DECIMAL(10,2) NOT NULL,
    max_monthly_queues INT NOT NULL,
    max_devices INT NOT NULL,
    has_printer_support BOOLEAN DEFAULT false,
    has_wa_gateway BOOLEAN DEFAULT false
);

-- 5. TABEL SUBSCRIPTION TENANT
CREATE TABLE tenant_subscriptions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID REFERENCES tenants(id) ON DELETE CASCADE,
    plan_id UUID REFERENCES subscription_plans(id),
    status VARCHAR(20) DEFAULT 'trial', -- 'trial', 'active', 'expired', 'pending_approval'
    starts_at TIMESTAMP WITH TIMEZONE NOT NULL,
    ends_at TIMESTAMP WITH TIMEZONE NOT NULL,
    payment_proof_url TEXT,
    created_at TIMESTAMP WITH TIMEZONE DEFAULT now()
);

-- 6. TABEL TRANSAKSI ANTREAN & BOOKING
CREATE TABLE queues (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID REFERENCES tenants(id) ON DELETE CASCADE,
    customer_id UUID REFERENCES auth.users(id),
    service_id UUID REFERENCES services(id),
    customer_name VARCHAR(100) NOT NULL,
    customer_phone VARCHAR(20) NOT NULL,
    fcm_token TEXT,
    queue_number INT NOT NULL,
    queue_date DATE NOT NULL,
    booking_time TIMESTAMP WITH TIMEZONE, -- Diisi jika tipe == 'booking'
    type VARCHAR(20) DEFAULT 'live', -- 'live' atau 'booking'
    status VARCHAR(20) DEFAULT 'waiting', -- 'waiting', 'calling', 'serving', 'completed', 'skipped', 'cancelled'
    recall_count INT DEFAULT 0,
    called_at TIMESTAMP WITH TIMEZONE,
    completed_at TIMESTAMP WITH TIMEZONE,
    created_at TIMESTAMP WITH TIMEZONE DEFAULT now()
);

-- CONTOH POLICY ROW LEVEL SECURITY (RLS)
ALTER TABLE queues ENABLE ROW LEVEL SECURITY;

CREATE POLICY tenant_isolation_policy ON queues
    FOR ALL
    USING (tenant_id = (SELECT tenant_id FROM users WHERE id = auth.uid()));
```

---

## 7. Persyaratan Antarmuka Pengguna (UI/UX Flows)

### 7.1 Layar Aplikasi Pelanggan (Customer App)
1. **Layar Login:** Form Email/Password dan tombol utama *"Masuk dengan Google"*.
2. **Beranda Merchant (via QR Code/Deep Link):** Menampilkan logo merchant, status jam operasional (Buka/Tutup), daftar layanan, serta pilihan tombol *Ambil Antrean Hari Ini* atau *Reservasi Jadwal*.
3. **Layar Tiket Antrean Realtime (Live Ticket Screen):**
   * Nomor Antrean Jumbo (contoh: `A-12`).
   * Status Nomor yang Sedang Dilayani (contoh: `A-09`).
   * Progress Bar & Estimasi Waktu Tunggu Dinamis ($\text{Estimasi} = \text{Sisa Antrean} \times \text{Rata-rata Durasi}$).
   * Status Badge Tiket (*Waiting*, *Calling*, *Serving*, *Completed*, *Skipped*).
   * Tampilan QR Code tiket untuk diverifikasi kasir.
   * Tombol aksi: *Batalkan Antrean* dan *Tunjukkan QR Code*.

### 7.2 Layar Operasional Admin / Merchant
1. **Tata Letak Responsif (Responsive Layout):**
   * **Mode Portrait (HP):** Tampilan kontrol bertumpuk secara vertikal.
   * **Mode Landscape (Tablet POS):** Tampilan layar terpisah (*Split Screen*) — Sisi kiri memuat panel kendali utama, sisi kanan memuat daftar antrean berikutnya.
2. **Panel Kendali Antrean (Hero Controls):**
   * Nomor antrean aktif ditampilkan besar.
   * Tombol aksi cepat 1 sentuhan: **[📢 Panggil Next]**, **[✅ Selesai]**, **[⏭️ Lewati / No-Show]**, **[🔄 Panggil Ulang]**.
3. **Modul Walk-In & Printer:**
   * Modal input cepat nama & layanan pelanggan *walk-in*.
   * Tombol cetak langsung ke printer thermal Bluetooth.
4. **Dashboard Langganan:** Informasi sisa kuota antrean bulan ini, status paket (*Trial/Active/Expired*), dan tombol unggah bukti pembayaran QRIS statis.

---

## 8. Roadmap Pengembangan (Google Antigravity IDE)

### Sprint 1: Pondasi & Backend (Supabase)
* [ ] Eksekusi skrip migrasi database (Tabel, Trigger, Policy RLS).
* [ ] Konfigurasi Supabase Authentication (Setup Client ID Google OAuth).
* [ ] Buat *database function/trigger* untuk penomoran antrean otomatis harian per tenant.

### Sprint 2: Aplikasi Mobile Pelanggan (Flutter)
* [ ] Setup Riverpod state management & listener Supabase Realtime.
* [ ] Implementasi Flutter Deep Linking / QR Route Handler (`qantri.app/toko/:slug`).
* [ ] Buat layar Login Google OAuth & Layar Tiket Antrean Realtime.

### Sprint 3: Dashboard Admin & Integrasi Hardware
* [ ] Buat Dashboard Admin Responsif (Layout Portrait HP & Landscape Tablet POS).
* [ ] Integrasi package `mobile_scanner` untuk validasi QR Code tiket pelanggan.
* [ ] Integrasi package printer thermal Bluetooth (`blue_thermal_printer`) untuk cetak struk antrean walk-in.

### Sprint 4: Pembatasan Fitur Paket & Alur Pembayaran Manual
* [ ] Implementasi *quota guard* (pengecekan limit paket sebelum menambah antrean baru).
* [ ] Buat layar Upgrade Paket yang menampilkan QRIS Statis dan *image picker* untuk bukti transfer.
* [ ] Buat alur verifikasi dan persetujuan upgrade paket di panel Super Admin.