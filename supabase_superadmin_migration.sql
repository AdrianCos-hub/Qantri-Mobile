-- ==============================================================================
-- QANTRI — MIGRASI SQL SUPER ADMIN PANEL (MODE PRODUKSI)
-- Jalankan skrip ini di Supabase SQL Editor setelah supabase_schema.sql
-- ==============================================================================

-- 1. Tambahkan kolom rejection_reason & quota_reset_at pada tenant_subscriptions
ALTER TABLE public.tenant_subscriptions
    ADD COLUMN IF NOT EXISTS rejection_reason TEXT,
    ADD COLUMN IF NOT EXISTS quota_reset_at TIMESTAMPTZ;

-- Perbarui CHECK constraint status untuk mendukung pending_verification & rejected
DO $$
DECLARE
    v_constraint_name TEXT;
BEGIN
    SELECT conname INTO v_constraint_name
    FROM pg_constraint
    WHERE conrelid = 'public.tenant_subscriptions'::regclass
      AND contype = 'c'
      AND pg_get_constraintdef(oid) LIKE '%status%';

    IF v_constraint_name IS NOT NULL THEN
        EXECUTE format('ALTER TABLE public.tenant_subscriptions DROP CONSTRAINT %I', v_constraint_name);
    END IF;
END $$;

ALTER TABLE public.tenant_subscriptions
    ADD CONSTRAINT tenant_subscriptions_status_check
    CHECK (status IN ('trial', 'active', 'expired', 'pending_approval', 'pending_verification', 'rejected'));

-- 2. Tabel Konfigurasi Platform (QRIS Statis Resmi & Rekening Bank)
CREATE TABLE IF NOT EXISTS public.platform_settings (
    id TEXT PRIMARY KEY DEFAULT 'default',
    qris_image_url TEXT,
    qris_merchant_name VARCHAR(150) DEFAULT 'QANTRI OFFICIAL' NOT NULL,
    qris_nmid VARCHAR(60) DEFAULT 'ID1020039485712' NOT NULL,
    bank_account_info TEXT DEFAULT 'BCA 8820192831 a.n. PT Qantri Digital Nusantara' NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

INSERT INTO public.platform_settings (id, qris_merchant_name, qris_nmid, bank_account_info)
VALUES ('default', 'QANTRI OFFICIAL', 'ID1020039485712', 'BCA 8820192831 a.n. PT Qantri Digital Nusantara')
ON CONFLICT (id) DO NOTHING;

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

-- 3. Izinkan Super Admin mengelola master paket subscription_plans
DROP POLICY IF EXISTS "Superadmin manage subscription plans" ON public.subscription_plans;
CREATE POLICY "Superadmin manage subscription plans"
ON public.subscription_plans FOR ALL
USING (public.fn_current_role() = 'superadmin')
WITH CHECK (public.fn_current_role() = 'superadmin');

-- 4. Izinkan Admin Merchant membuat pengajuan baru pada tenant_subscriptions
DROP POLICY IF EXISTS "Admin can insert own subscription" ON public.tenant_subscriptions;
CREATE POLICY "Admin can insert own subscription"
ON public.tenant_subscriptions FOR INSERT
WITH CHECK (tenant_id = public.fn_current_tenant_id());

-- 5. Bucket Supabase Storage (platform_assets & payment-proofs)
INSERT INTO storage.buckets (id, name, public)
VALUES
    ('platform_assets', 'platform_assets', true),
    ('payment-proofs', 'payment-proofs', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Public read platform assets" ON storage.objects;
CREATE POLICY "Public read platform assets"
ON storage.objects FOR SELECT
USING (bucket_id IN ('platform_assets', 'payment-proofs'));

DROP POLICY IF EXISTS "Superadmin upload platform assets" ON storage.objects;
CREATE POLICY "Superadmin upload platform assets"
ON storage.objects FOR ALL
USING (bucket_id = 'platform_assets' AND public.fn_current_role() = 'superadmin')
WITH CHECK (bucket_id = 'platform_assets' AND public.fn_current_role() = 'superadmin');

DROP POLICY IF EXISTS "Authenticated upload payment proofs" ON storage.objects;
CREATE POLICY "Authenticated upload payment proofs"
ON storage.objects FOR INSERT
WITH CHECK (bucket_id = 'payment-proofs' AND auth.role() = 'authenticated');
