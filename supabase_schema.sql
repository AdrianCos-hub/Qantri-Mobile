-- ==============================================================================
-- QANTRI — SKEMA DATABASE LENGKAP POSTGRESQL / SUPABASE
-- Versi: 2.0 (Mobile SaaS Multi-Tenant)
-- ==============================================================================

-- 0. EXTENSIONS
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ==============================================================================
-- 1. TABEL PROFIL PENGGUNA (PROFILES / USERS)
-- Menghubungkan Supabase auth.users dengan tenant & role sistem
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email VARCHAR(255),
    full_name VARCHAR(150),
    phone VARCHAR(20),
    avatar_url TEXT,
    role VARCHAR(20) NOT NULL DEFAULT 'customer' CHECK (role IN ('customer', 'admin', 'superadmin')),
    tenant_id UUID, -- Diisi jika user adalah admin/staf dari tenant tertentu
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- ==============================================================================
-- 2. TABEL UTAMA TENANT / USAHA
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.tenants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(255) NOT NULL,
    slug VARCHAR(100) UNIQUE NOT NULL, -- Format deep link: qantri.app/toko/:slug
    business_type VARCHAR(50) NOT NULL, -- e.g. barbershop, clinic, salon, laundry, workshop
    logo_url TEXT,
    phone VARCHAR(20),
    address TEXT,
    is_active BOOLEAN DEFAULT true NOT NULL,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- Tambahkan foreign key tenant_id pada profiles setelah tabel tenants dibuat
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'fk_profiles_tenant'
    ) THEN
        ALTER TABLE public.profiles 
        ADD CONSTRAINT fk_profiles_tenant FOREIGN KEY (tenant_id) REFERENCES public.tenants(id) ON DELETE SET NULL;
    END IF;
END $$;

-- ==============================================================================
-- 3. TABEL JAM OPERASIONAL (OPERATING HOURS)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.operating_hours (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    day_of_week INT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7), -- 1 = Senin, 7 = Minggu
    open_time TIME NOT NULL,
    close_time TIME NOT NULL,
    cutoff_time TIME NOT NULL, -- Batas waktu terakhir ambil antrean live (misal 30 mnt sblm tutup)
    is_closed BOOLEAN DEFAULT false NOT NULL,
    CONSTRAINT uq_tenant_day UNIQUE (tenant_id, day_of_week)
);

-- ==============================================================================
-- 4. TABEL KATALOG LAYANAN (SERVICES)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.services (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    name VARCHAR(100) NOT NULL,
    prefix_code VARCHAR(5) DEFAULT 'A' NOT NULL,
    duration_minutes INT NOT NULL DEFAULT 30,
    price DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    is_active BOOLEAN DEFAULT true NOT NULL,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- ==============================================================================
-- 5. TABEL MASTER PAKET LANGGANAN (SUBSCRIPTION PLANS)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.subscription_plans (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(50) UNIQUE NOT NULL, -- 'Basic', 'Standard', 'Premium'
    price DECIMAL(10,2) NOT NULL,
    max_monthly_queues INT NOT NULL, -- -1 atau 999999 untuk unlimited
    max_devices INT NOT NULL,
    has_printer_support BOOLEAN DEFAULT false NOT NULL,
    has_wa_gateway BOOLEAN DEFAULT false NOT NULL,
    description TEXT,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- ==============================================================================
-- 6. TABEL SUBSCRIPTION TENANT (TENANT SUBSCRIPTIONS)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.tenant_subscriptions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    plan_id UUID NOT NULL REFERENCES public.subscription_plans(id),
    status VARCHAR(24) DEFAULT 'trial' NOT NULL CHECK (status IN ('trial', 'active', 'expired', 'pending_approval', 'pending_verification', 'rejected')),
    starts_at TIMESTAMPTZ NOT NULL,
    ends_at TIMESTAMPTZ NOT NULL,
    payment_proof_url TEXT,
    rejection_reason TEXT,
    quota_reset_at TIMESTAMPTZ,
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- ==============================================================================
-- 7. TABEL TRANSAKSI ANTREAN & BOOKING (QUEUES)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.queues (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    customer_id UUID REFERENCES auth.users(id) ON DELETE SET NULL, -- NULL jika walk-in
    service_id UUID REFERENCES public.services(id) ON DELETE SET NULL,
    customer_name VARCHAR(100) NOT NULL,
    customer_phone VARCHAR(20) NOT NULL,
    fcm_token TEXT,
    queue_number INT NOT NULL,
    queue_date DATE NOT NULL DEFAULT CURRENT_DATE,
    booking_time TIMESTAMPTZ, -- Diisi jika tipe == 'booking'
    type VARCHAR(20) DEFAULT 'live' NOT NULL CHECK (type IN ('live', 'booking')),
    status VARCHAR(20) DEFAULT 'waiting' NOT NULL CHECK (status IN ('waiting', 'calling', 'called', 'serving', 'completed', 'skipped', 'cancelled')),
    recall_count INT DEFAULT 0 NOT NULL,
    called_at TIMESTAMPTZ,
    serving_at TIMESTAMPTZ,
    skipped_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
    CONSTRAINT uq_tenant_date_number UNIQUE (tenant_id, queue_date, queue_number)
);

-- Index performa pencarian antrean aktif
CREATE INDEX IF NOT EXISTS idx_queues_active ON public.queues(tenant_id, queue_date, status);
CREATE INDEX IF NOT EXISTS idx_queues_customer ON public.queues(customer_id, status);

-- ==============================================================================
-- 8. POSTGRESQL FUNCTION & TRIGGER: AUTO-INCREMENT NOMOR ANTREAN HARIAN
-- Menghindari race condition saat banyak pengguna mendaftar antrean secara simultan
-- ==============================================================================
CREATE OR REPLACE FUNCTION public.fn_assign_daily_queue_number()
RETURNS TRIGGER AS $$
DECLARE
    v_next_number INT;
    v_lock_key BIGINT;
BEGIN
    -- Jika queue_date belum diisi, set ke tanggal saat ini
    IF NEW.queue_date IS NULL THEN
        NEW.queue_date := CURRENT_DATE;
    END IF;

    -- Gunakan transactional advisory lock berdasarkan tenant_id + queue_date
    -- untuk mencegah race condition penomoran antrean di hari yang sama
    v_lock_key := ('x' || substr(md5(NEW.tenant_id::text || NEW.queue_date::text), 1, 15))::bit(64)::bigint;
    PERFORM pg_advisory_xact_lock(v_lock_key);

    -- Cari nomor antrean tertinggi untuk tenant dan tanggal tersebut
    SELECT COALESCE(MAX(queue_number), 0) + 1
    INTO v_next_number
    FROM public.queues
    WHERE tenant_id = NEW.tenant_id
      AND queue_date = NEW.queue_date;

    NEW.queue_number := v_next_number;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_set_queue_number ON public.queues;
CREATE TRIGGER trg_set_queue_number
BEFORE INSERT ON public.queues
FOR EACH ROW
WHEN (NEW.queue_number IS NULL OR NEW.queue_number = 0)
EXECUTE FUNCTION public.fn_assign_daily_queue_number();

-- ==============================================================================
-- 9. POSTGRESQL FUNCTION: ATURAN ANTI-SPAM (1 AKUN = 1 ANTREAN AKTIF)
-- ==============================================================================
CREATE OR REPLACE FUNCTION public.fn_check_anti_spam_queue()
RETURNS TRIGGER AS $$
DECLARE
    v_active_count INT;
BEGIN
    -- Validasi hanya untuk pelanggan terautentikasi (bukan walk-in tanpa customer_id)
    IF NEW.customer_id IS NOT NULL THEN
        SELECT COUNT(*)
        INTO v_active_count
        FROM public.queues
        WHERE customer_id = NEW.customer_id
          AND tenant_id = NEW.tenant_id
          AND queue_date = NEW.queue_date
          AND status IN ('waiting', 'calling', 'called', 'serving');

        IF v_active_count > 0 THEN
            RAISE EXCEPTION 'Pelanggan sudah memiliki antrean aktif pada tenant ini hari ini.'
                USING ERRCODE = 'P0001';
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_check_anti_spam ON public.queues;
CREATE TRIGGER trg_check_anti_spam
BEFORE INSERT ON public.queues
FOR EACH ROW
EXECUTE FUNCTION public.fn_check_anti_spam_queue();

-- ==============================================================================
-- 10. POSTGRESQL TRIGGER: AUTO CREATE PROFILE SAAT USER BARU SIGN UP (AUTH HOOK)
-- ==============================================================================
CREATE OR REPLACE FUNCTION public.fn_handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO public.profiles (id, email, full_name, avatar_url, role)
    VALUES (
        NEW.id,
        NEW.email,
        COALESCE(NEW.raw_user_meta_data->>'full_name', NEW.raw_user_meta_data->>'name', ''),
        COALESCE(NEW.raw_user_meta_data->>'avatar_url', NEW.raw_user_meta_data->>'picture', ''),
        'customer'
    )
    ON CONFLICT (id) DO NOTHING;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS trg_on_auth_user_created ON auth.users;
CREATE TRIGGER trg_on_auth_user_created
AFTER INSERT ON auth.users
FOR EACH ROW
EXECUTE FUNCTION public.fn_handle_new_user();

-- ==============================================================================
-- 11. ROW LEVEL SECURITY (RLS) POLICIES
-- ==============================================================================

-- Aktifkan RLS di setiap tabel
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tenants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.operating_hours ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.services ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subscription_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tenant_subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.queues ENABLE ROW LEVEL SECURITY;

-- Helper Function: Dapatkan Tenant ID dari user login
CREATE OR REPLACE FUNCTION public.fn_current_tenant_id()
RETURNS UUID AS $$
    SELECT tenant_id FROM public.profiles WHERE id = auth.uid();
$$ LANGUAGE sql STABLE SECURITY DEFINER;

-- Helper Function: Dapatkan Role dari user login
CREATE OR REPLACE FUNCTION public.fn_current_role()
RETURNS VARCHAR AS $$
    SELECT role FROM public.profiles WHERE id = auth.uid();
$$ LANGUAGE sql STABLE SECURITY DEFINER;

-- ------------------------------------------------------------------------------
-- A. Policies untuk PROFILES
-- ------------------------------------------------------------------------------
DROP POLICY IF EXISTS "Users can read their own profile" ON public.profiles;
CREATE POLICY "Users can read their own profile"
ON public.profiles FOR SELECT
USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can update their own profile" ON public.profiles;
CREATE POLICY "Users can update their own profile"
ON public.profiles FOR UPDATE
USING (auth.uid() = id);

DROP POLICY IF EXISTS "Superadmin can manage all profiles" ON public.profiles;
CREATE POLICY "Superadmin can manage all profiles"
ON public.profiles FOR ALL
USING (public.fn_current_role() = 'superadmin');

-- ------------------------------------------------------------------------------
-- B. Policies untuk TENANTS
-- ------------------------------------------------------------------------------
-- Siapapun dapat melihat tenant yang aktif (diperlukan untuk deep link & scanning QR pelanggan)
DROP POLICY IF EXISTS "Public read for active tenants" ON public.tenants;
CREATE POLICY "Public read for active tenants"
ON public.tenants FOR SELECT
USING (is_active = true);

-- Admin tenant dapat melihat, mendaftarkan, dan mengubah profil tokonya sendiri
DROP POLICY IF EXISTS "Admin can read own tenant" ON public.tenants;
CREATE POLICY "Admin can read own tenant"
ON public.tenants FOR SELECT
USING (id = public.fn_current_tenant_id());

DROP POLICY IF EXISTS "Admin can insert own tenant" ON public.tenants;
CREATE POLICY "Admin can insert own tenant"
ON public.tenants FOR INSERT
WITH CHECK (public.fn_current_role() = 'admin');

DROP POLICY IF EXISTS "Admin can update own tenant" ON public.tenants;
CREATE POLICY "Admin can update own tenant"
ON public.tenants FOR UPDATE
USING (id = public.fn_current_tenant_id());

-- Superadmin memiliki akses penuh ke semua tenant
DROP POLICY IF EXISTS "Superadmin can do all on tenants" ON public.tenants;
CREATE POLICY "Superadmin can do all on tenants"
ON public.tenants FOR ALL
USING (public.fn_current_role() = 'superadmin');

-- ------------------------------------------------------------------------------
-- C. Policies untuk OPERATING_HOURS & SERVICES
-- ------------------------------------------------------------------------------
-- Siapapun dapat membaca jam buka & layanan tenant aktif
DROP POLICY IF EXISTS "Public read operating hours" ON public.operating_hours;
CREATE POLICY "Public read operating hours"
ON public.operating_hours FOR SELECT
USING (true);

DROP POLICY IF EXISTS "Admin can manage own operating hours" ON public.operating_hours;
CREATE POLICY "Admin can manage own operating hours"
ON public.operating_hours FOR ALL
USING (tenant_id = public.fn_current_tenant_id());

DROP POLICY IF EXISTS "Public read services" ON public.services;
CREATE POLICY "Public read services"
ON public.services FOR SELECT
USING (is_active = true);

DROP POLICY IF EXISTS "Admin can read all own services" ON public.services;
CREATE POLICY "Admin can read all own services"
ON public.services FOR SELECT
USING (tenant_id = public.fn_current_tenant_id());

DROP POLICY IF EXISTS "Admin can manage own services" ON public.services;
CREATE POLICY "Admin can manage own services"
ON public.services FOR ALL
USING (tenant_id = public.fn_current_tenant_id());

-- ------------------------------------------------------------------------------
-- D. Policies untuk SUBSCRIPTION_PLANS & TENANT_SUBSCRIPTIONS
-- ------------------------------------------------------------------------------
DROP POLICY IF EXISTS "Public read subscription plans" ON public.subscription_plans;
CREATE POLICY "Public read subscription plans"
ON public.subscription_plans FOR SELECT
USING (true);

DROP POLICY IF EXISTS "Superadmin manage subscription plans" ON public.subscription_plans;
CREATE POLICY "Superadmin manage subscription plans"
ON public.subscription_plans FOR ALL
USING (public.fn_current_role() = 'superadmin')
WITH CHECK (public.fn_current_role() = 'superadmin');

DROP POLICY IF EXISTS "Admin can view own subscription" ON public.tenant_subscriptions;
CREATE POLICY "Admin can view own subscription"
ON public.tenant_subscriptions FOR SELECT
USING (tenant_id = public.fn_current_tenant_id());

DROP POLICY IF EXISTS "Admin can insert own subscription" ON public.tenant_subscriptions;
CREATE POLICY "Admin can insert own subscription"
ON public.tenant_subscriptions FOR INSERT
WITH CHECK (tenant_id = public.fn_current_tenant_id());

DROP POLICY IF EXISTS "Admin can upload payment proof" ON public.tenant_subscriptions;
CREATE POLICY "Admin can upload payment proof"
ON public.tenant_subscriptions FOR UPDATE
USING (tenant_id = public.fn_current_tenant_id())
WITH CHECK (tenant_id = public.fn_current_tenant_id());

DROP POLICY IF EXISTS "Superadmin full access subscriptions" ON public.tenant_subscriptions;
CREATE POLICY "Superadmin full access subscriptions"
ON public.tenant_subscriptions FOR ALL
USING (public.fn_current_role() = 'superadmin');

-- ------------------------------------------------------------------------------
-- E. Policies untuk QUEUES
-- ------------------------------------------------------------------------------
-- 1. Pelanggan dapat melihat antrean miliknya sendiri
DROP POLICY IF EXISTS "Customer can view own queues" ON public.queues;
CREATE POLICY "Customer can view own queues"
ON public.queues FOR SELECT
USING (customer_id = auth.uid());

-- 2. Pelanggan atau siapapun dapat memantau status antrean aktif per tenant (misal: nomor yang sedang dipanggil)
DROP POLICY IF EXISTS "Public can view active queue numbers for live board" ON public.queues;
CREATE POLICY "Public can view active queue numbers for live board"
ON public.queues FOR SELECT
USING (queue_date = CURRENT_DATE);

-- 3. Pelanggan terautentikasi dapat membuat tiket antrean baru
DROP POLICY IF EXISTS "Authenticated customer can take queue" ON public.queues;
CREATE POLICY "Authenticated customer can take queue"
ON public.queues FOR INSERT
WITH CHECK (
    auth.role() = 'authenticated' 
    AND (customer_id = auth.uid() OR customer_id IS NULL)
);

-- 4. Pelanggan dapat membatalkan tiketnya sendiri jika masih berstatus waiting
DROP POLICY IF EXISTS "Customer can cancel own waiting queue" ON public.queues;
CREATE POLICY "Customer can cancel own waiting queue"
ON public.queues FOR UPDATE
USING (customer_id = auth.uid() AND status = 'waiting')
WITH CHECK (status = 'cancelled');

-- 5. Admin tenant memiliki akses penuh mengelola antrean tokonya (panggil, selesaikan, walk-in, skip)
DROP POLICY IF EXISTS "Admin full manage own tenant queues" ON public.queues;
CREATE POLICY "Admin full manage own tenant queues"
ON public.queues FOR ALL
USING (tenant_id = public.fn_current_tenant_id())
WITH CHECK (tenant_id = public.fn_current_tenant_id());

-- ==============================================================================
-- 12. TABEL PENGATURAN PLATFORM & QRIS STATIS RESMI (PLATFORM SETTINGS)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.platform_settings (
    id TEXT PRIMARY KEY DEFAULT 'default',
    qris_image_url TEXT,
    qris_merchant_name VARCHAR(150) DEFAULT 'QANTRI OFFICIAL' NOT NULL,
    qris_nmid VARCHAR(60) DEFAULT 'ID1020039485712' NOT NULL,
    bank_account_info TEXT DEFAULT 'BCA 8820192831 a.n. PT Qantri Digital Nusantara' NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

ALTER TABLE public.platform_settings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public read platform settings" ON public.platform_settings;
CREATE POLICY "Public read platform settings"
ON public.platform_settings FOR SELECT
USING (true);

DROP POLICY IF EXISTS "Superadmin manage platform settings" ON public.platform_settings;
CREATE POLICY "Superadmin manage platform settings"
ON public.platform_settings FOR ALL
USING (public.fn_current_role() = 'superadmin')
WITH CHECK (public.fn_current_role() = 'superadmin');

-- ==============================================================================
-- 13. BUCKET SUPABASE STORAGE (PLATFORM ASSETS & PAYMENT PROOFS)
-- ==============================================================================
INSERT INTO storage.buckets (id, name, public)
VALUES
    ('platform_assets', 'platform_assets', true),
    ('payment_proofs', 'payment_proofs', true),
    ('payment-proofs', 'payment-proofs', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Public read platform assets" ON storage.objects;
CREATE POLICY "Public read platform assets"
ON storage.objects FOR SELECT
USING (bucket_id IN ('platform_assets', 'payment_proofs', 'payment-proofs'));

DROP POLICY IF EXISTS "Superadmin upload platform assets" ON storage.objects;
CREATE POLICY "Superadmin upload platform assets"
ON storage.objects FOR ALL
USING (bucket_id = 'platform_assets' AND public.fn_current_role() = 'superadmin')
WITH CHECK (bucket_id = 'platform_assets' AND public.fn_current_role() = 'superadmin');

DROP POLICY IF EXISTS "Authenticated upload payment proofs" ON storage.objects;
CREATE POLICY "Authenticated upload payment proofs"
ON storage.objects FOR INSERT
WITH CHECK (bucket_id IN ('payment_proofs', 'payment-proofs') AND auth.role() = 'authenticated');

-- ==============================================================================
-- 14. DATA AWAL (SEED DATA: SUBSCRIPTION PLANS & PLATFORM SETTINGS)
-- ==============================================================================
INSERT INTO public.subscription_plans (name, price, max_monthly_queues, max_devices, has_printer_support, has_wa_gateway, description)
VALUES 
    ('Basic', 50000.00, 300, 1, false, false, 'Paket Pemula: Maks. 300 antrean/bulan, 1 device admin, In-App FCM notification.'),
    ('Standard', 100000.00, 1500, 3, true, false, 'Paket Standar: Maks. 1500 antrean/bulan, 3 device admin, Bluetooth printer support, Live Queue & Booking.'),
    ('Premium', 200000.00, -1, 999, true, true, 'Paket Premium: Unlimited antrean, Unlimited device, Multi-outlet, Bluetooth printer, FCM + WA Gateway.')
ON CONFLICT (name) DO NOTHING;

INSERT INTO public.platform_settings (id, qris_merchant_name, qris_nmid, bank_account_info)
VALUES ('default', 'QANTRI OFFICIAL', 'ID1020039485712', 'BCA 8820192831 a.n. PT Qantri Digital Nusantara')
ON CONFLICT (id) DO NOTHING;