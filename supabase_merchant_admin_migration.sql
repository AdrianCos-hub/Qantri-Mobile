-- ==============================================================================
-- QANTRI — MIGRASI SQL MODUL ADMIN MERCHANT & ONBOARDING TOKO (MODE PRODUKSI)
-- Jalankan skrip ini di Supabase SQL Editor setelah supabase_schema.sql &
-- supabase_superadmin_migration.sql
-- ==============================================================================

-- 1. Tambahkan kolom prefix_code pada tabel public.services (misal: 'A', 'B')
ALTER TABLE public.services
    ADD COLUMN IF NOT EXISTS prefix_code VARCHAR(5) DEFAULT 'A' NOT NULL;

-- 2. Tambahkan kolom skipped_at & perbarui CHECK constraint status pada public.queues
--    agar mendukung status 'called' serta batas waktu toleransi 5 menit setelah 'skipped'
ALTER TABLE public.queues
    ADD COLUMN IF NOT EXISTS skipped_at TIMESTAMPTZ;

DO $$
DECLARE
    v_constraint_name TEXT;
BEGIN
    SELECT conname INTO v_constraint_name
    FROM pg_constraint
    WHERE conrelid = 'public.queues'::regclass
      AND contype = 'c'
      AND pg_get_constraintdef(oid) LIKE '%status%';

    IF v_constraint_name IS NOT NULL THEN
        EXECUTE format('ALTER TABLE public.queues DROP CONSTRAINT %I', v_constraint_name);
    END IF;
END $$;

ALTER TABLE public.queues
    ADD CONSTRAINT queues_status_check
    CHECK (status IN ('waiting', 'calling', 'called', 'serving', 'completed', 'skipped', 'cancelled'));

-- Perbarui fungsi anti-spam agar mengecek status 'called' maupun 'calling'
CREATE OR REPLACE FUNCTION public.fn_check_anti_spam_queue()
RETURNS TRIGGER AS $$
DECLARE
    v_active_count INT;
BEGIN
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

-- 3. Fungsi pembantu pembuatan slug toko unik & onboarding mitra toko (Trial 7 hari)
CREATE OR REPLACE FUNCTION public.fn_generate_unique_tenant_slug(p_store_name TEXT)
RETURNS TEXT AS $$
DECLARE
    v_base TEXT;
    v_candidate TEXT;
    v_exists BOOLEAN;
BEGIN
    v_base := regexp_replace(lower(trim(COALESCE(p_store_name, 'toko-qantri'))), '[^a-z0-9]+', '-', 'g');
    v_base := trim(both '-' from v_base);
    IF v_base = '' THEN
        v_base := 'toko-qantri';
    END IF;

    v_candidate := left(v_base, 80);
    SELECT EXISTS(SELECT 1 FROM public.tenants WHERE slug = v_candidate) INTO v_exists;

    WHILE v_exists LOOP
        v_candidate := left(v_base, 72) || '-' || substr(md5(random()::text || clock_timestamp()::text), 1, 5);
        SELECT EXISTS(SELECT 1 FROM public.tenants WHERE slug = v_candidate) INTO v_exists;
    END LOOP;

    RETURN v_candidate;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION public.fn_onboard_merchant_admin(
    p_store_name TEXT,
    p_store_phone TEXT DEFAULT NULL,
    p_business_type TEXT DEFAULT 'Umum'
)
RETURNS UUID AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_existing_tenant UUID;
    v_current_role VARCHAR(20);
    v_tenant_id UUID;
    v_slug TEXT;
    v_plan_id UUID;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Pengguna belum terautentikasi.' USING ERRCODE = '42501';
    END IF;

    IF length(trim(COALESCE(p_store_name, ''))) < 2 THEN
        RAISE EXCEPTION 'Nama toko minimal 2 karakter.' USING ERRCODE = '22023';
    END IF;

    SELECT tenant_id, role INTO v_existing_tenant, v_current_role
    FROM public.profiles
    WHERE id = v_uid;

    IF v_existing_tenant IS NOT NULL THEN
        RETURN v_existing_tenant;
    END IF;

    v_slug := public.fn_generate_unique_tenant_slug(p_store_name);

    INSERT INTO public.tenants (name, slug, business_type, phone, is_active)
    VALUES (
        trim(p_store_name),
        v_slug,
        COALESCE(NULLIF(trim(p_business_type), ''), 'Umum'),
        NULLIF(trim(COALESCE(p_store_phone, '')), ''),
        true
    )
    RETURNING id INTO v_tenant_id;

    INSERT INTO public.operating_hours (tenant_id, day_of_week, open_time, close_time, cutoff_time, is_closed)
    SELECT v_tenant_id, d, '08:00:00', '21:00:00', '20:30:00', false
    FROM generate_series(1, 7) AS d;

    SELECT id INTO v_plan_id
    FROM public.subscription_plans
    WHERE name = 'Standard'
    LIMIT 1;

    IF v_plan_id IS NULL THEN
        SELECT id INTO v_plan_id
        FROM public.subscription_plans
        ORDER BY price ASC
        LIMIT 1;
    END IF;

    IF v_plan_id IS NOT NULL THEN
        INSERT INTO public.tenant_subscriptions (tenant_id, plan_id, status, starts_at, ends_at)
        VALUES (v_tenant_id, v_plan_id, 'trial', now(), now() + interval '7 days');
    END IF;

    UPDATE public.profiles
    SET tenant_id = v_tenant_id,
        role = CASE WHEN v_current_role = 'superadmin' THEN 'superadmin' ELSE 'admin' END,
        phone = COALESCE(NULLIF(trim(COALESCE(p_store_phone, '')), ''), phone),
        updated_at = now()
    WHERE id = v_uid;

    RETURN v_tenant_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Perbarui trigger auth.users agar mendukung pendaftaran role 'admin' beserta metadata toko
CREATE OR REPLACE FUNCTION public.fn_handle_new_user()
RETURNS TRIGGER AS $$
DECLARE
    v_role VARCHAR(20);
    v_store_name TEXT;
    v_store_phone TEXT;
    v_business_type TEXT;
    v_tenant_id UUID;
    v_slug TEXT;
    v_plan_id UUID;
BEGIN
    v_role := CASE
        WHEN COALESCE(NEW.raw_user_meta_data->>'role', 'customer') = 'admin' THEN 'admin'
        ELSE 'customer'
    END;
    v_store_name := trim(COALESCE(NEW.raw_user_meta_data->>'store_name', ''));
    v_store_phone := NULLIF(trim(COALESCE(NEW.raw_user_meta_data->>'store_phone', '')), '');
    v_business_type := COALESCE(NULLIF(trim(COALESCE(NEW.raw_user_meta_data->>'business_type', '')), ''), 'Umum');

    INSERT INTO public.profiles (id, email, full_name, phone, avatar_url, role)
    VALUES (
        NEW.id,
        NEW.email,
        COALESCE(NEW.raw_user_meta_data->>'full_name', NEW.raw_user_meta_data->>'name', ''),
        v_store_phone,
        COALESCE(NEW.raw_user_meta_data->>'avatar_url', NEW.raw_user_meta_data->>'picture', ''),
        v_role
    )
    ON CONFLICT (id) DO NOTHING;

    IF v_role = 'admin' AND length(v_store_name) >= 2 THEN
        v_slug := public.fn_generate_unique_tenant_slug(v_store_name);

        INSERT INTO public.tenants (name, slug, business_type, phone, is_active)
        VALUES (v_store_name, v_slug, v_business_type, v_store_phone, true)
        RETURNING id INTO v_tenant_id;

        INSERT INTO public.operating_hours (tenant_id, day_of_week, open_time, close_time, cutoff_time, is_closed)
        SELECT v_tenant_id, d, '08:00:00', '21:00:00', '20:30:00', false
        FROM generate_series(1, 7) AS d;

        SELECT id INTO v_plan_id FROM public.subscription_plans WHERE name = 'Standard' LIMIT 1;
        IF v_plan_id IS NULL THEN
            SELECT id INTO v_plan_id FROM public.subscription_plans ORDER BY price ASC LIMIT 1;
        END IF;

        IF v_plan_id IS NOT NULL THEN
            INSERT INTO public.tenant_subscriptions (tenant_id, plan_id, status, starts_at, ends_at)
            VALUES (v_tenant_id, v_plan_id, 'trial', now(), now() + interval '7 days');
        END IF;

        UPDATE public.profiles
        SET tenant_id = v_tenant_id,
            updated_at = now()
        WHERE id = NEW.id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 4. RLS tambahan agar Admin dapat melihat tokonya meskipun ditutup manual (is_active = false)
--    dan mendaftarkan toko saat onboarding
DROP POLICY IF EXISTS "Admin can read own tenant" ON public.tenants;
CREATE POLICY "Admin can read own tenant"
ON public.tenants FOR SELECT
USING (id = public.fn_current_tenant_id());

DROP POLICY IF EXISTS "Admin can insert own tenant" ON public.tenants;
CREATE POLICY "Admin can insert own tenant"
ON public.tenants FOR INSERT
WITH CHECK (public.fn_current_role() = 'admin');

DROP POLICY IF EXISTS "Admin can read all own services" ON public.services;
CREATE POLICY "Admin can read all own services"
ON public.services FOR SELECT
USING (tenant_id = public.fn_current_tenant_id());

-- Pastikan profil tidak dapat menaikkan role menjadi superadmin dari sisi klien
DROP POLICY IF EXISTS "Users can update their own profile" ON public.profiles;
CREATE POLICY "Users can update their own profile"
ON public.profiles FOR UPDATE
USING (auth.uid() = id)
WITH CHECK (auth.uid() = id AND role IN ('customer', 'admin'));

-- 5. Bucket Supabase Storage 'payment_proofs' (selain 'payment-proofs' untuk kompatibilitas)
INSERT INTO storage.buckets (id, name, public)
VALUES ('payment_proofs', 'payment_proofs', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Public read payment_proofs" ON storage.objects;
CREATE POLICY "Public read payment_proofs"
ON storage.objects FOR SELECT
USING (bucket_id IN ('payment_proofs', 'payment-proofs', 'platform_assets'));

DROP POLICY IF EXISTS "Authenticated upload payment_proofs" ON storage.objects;
CREATE POLICY "Authenticated upload payment_proofs"
ON storage.objects FOR INSERT
WITH CHECK (bucket_id IN ('payment_proofs', 'payment-proofs') AND auth.role() = 'authenticated');
