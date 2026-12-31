-- =====================================================================
-- VR Jeevan — Personal Lending / Digital Bahi-Khata
-- Complete Supabase PostgreSQL Schema + Realtime + Seed Data
-- Run this entire script inside the Supabase SQL Editor.
-- =====================================================================

-- Enable UUID extension if not already enabled
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ---------------------------------------------------------------------
-- 1. USERS TABLE (Simple 2-user PIN login: Papa & Partner)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.users (
    id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name       TEXT NOT NULL UNIQUE,
    pin_code   TEXT NOT NULL CHECK (char_length(pin_code) = 4),
    role       TEXT NOT NULL DEFAULT 'partner' CHECK (role IN ('owner', 'partner')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- 2. KHATA ACCOUNTS TABLE (One row per borrower / digital panna)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.khata_accounts (
    id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    customer_name    TEXT NOT NULL,
    phone            TEXT NOT NULL,
    guarantor_name   TEXT,
    principal_amount NUMERIC(14, 2) NOT NULL DEFAULT 0 CHECK (principal_amount >= 0),
    interest_rate    NUMERIC(8, 2)  NOT NULL DEFAULT 0 CHECK (interest_rate >= 0),
    interest_type    TEXT NOT NULL DEFAULT 'monthly_percent'
                     CHECK (interest_type IN ('monthly_percent', 'fixed', 'none')),
    start_date       DATE NOT NULL DEFAULT CURRENT_DATE,
    status           TEXT NOT NULL DEFAULT 'active'
                     CHECK (status IN ('active', 'closed')),
    created_by       UUID NOT NULL REFERENCES public.users(id),
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_khata_accounts_status
    ON public.khata_accounts(status);
CREATE INDEX IF NOT EXISTS idx_khata_accounts_start_date
    ON public.khata_accounts(start_date ASC);
CREATE INDEX IF NOT EXISTS idx_khata_accounts_customer_name
    ON public.khata_accounts(customer_name);

-- ---------------------------------------------------------------------
-- 3. TRANSACTIONS TABLE (Immutable ledger with soft-cancel audit trail)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.transactions (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    khata_id     UUID NOT NULL REFERENCES public.khata_accounts(id) ON DELETE RESTRICT,
    type         TEXT NOT NULL CHECK (type IN ('DIYA', 'MILA', 'BYAJ_JAMA')),
    amount       NUMERIC(14, 2) NOT NULL CHECK (amount > 0),
    payment_mode TEXT NOT NULL DEFAULT 'CASH' CHECK (payment_mode IN ('CASH', 'UPI')),
    note         TEXT NOT NULL DEFAULT '',
    entry_date   DATE NOT NULL DEFAULT CURRENT_DATE,
    created_by   UUID NOT NULL REFERENCES public.users(id),
    is_cancelled BOOLEAN NOT NULL DEFAULT false,
    cancelled_by UUID REFERENCES public.users(id),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_transactions_khata_id
    ON public.transactions(khata_id);
CREATE INDEX IF NOT EXISTS idx_transactions_entry_date
    ON public.transactions(entry_date DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_type_cancelled
    ON public.transactions(type, is_cancelled);

-- Auto-update `updated_at` on every transaction modification (e.g., cancel)
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_transactions_updated_at ON public.transactions;
CREATE TRIGGER trg_transactions_updated_at
    BEFORE UPDATE ON public.transactions
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

-- ---------------------------------------------------------------------
-- 4. ENABLE SUPABASE REALTIME PUBLICATION
-- ---------------------------------------------------------------------
-- Ensure full row data is replicated on UPDATE/DELETE (important for cancel sync)
ALTER TABLE public.users REPLICA IDENTITY FULL;
ALTER TABLE public.khata_accounts REPLICA IDENTITY FULL;
ALTER TABLE public.transactions REPLICA IDENTITY FULL;

-- Add tables to the supabase_realtime publication safely
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'users'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.users;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'khata_accounts'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.khata_accounts;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'transactions'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.transactions;
    END IF;
END $$;

-- ---------------------------------------------------------------------
-- 5. TABLE GRANTS + ROW LEVEL SECURITY (RLS)
-- NOTE: VR Jeevan uses a simple shared 2-user PIN screen directly from
-- Flutter without email/password Auth. Explicit GRANTs are required in
-- addition to RLS policies on newer Supabase projects.
-- ---------------------------------------------------------------------
GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

GRANT SELECT ON TABLE public.users TO anon, authenticated, service_role;
GRANT SELECT, INSERT, UPDATE ON TABLE public.khata_accounts TO anon, authenticated, service_role;
GRANT SELECT, INSERT, UPDATE ON TABLE public.transactions TO anon, authenticated, service_role;

ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.khata_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;

-- Users policies
DROP POLICY IF EXISTS "users_select_all" ON public.users;
CREATE POLICY "users_select_all" ON public.users
    FOR SELECT TO anon, authenticated USING (true);

-- Khata accounts policies (no DELETE allowed — use status = 'closed')
DROP POLICY IF EXISTS "khata_select_all" ON public.khata_accounts;
CREATE POLICY "khata_select_all" ON public.khata_accounts
    FOR SELECT TO anon, authenticated USING (true);

DROP POLICY IF EXISTS "khata_insert_all" ON public.khata_accounts;
CREATE POLICY "khata_insert_all" ON public.khata_accounts
    FOR INSERT TO anon, authenticated WITH CHECK (true);

DROP POLICY IF EXISTS "khata_update_all" ON public.khata_accounts;
CREATE POLICY "khata_update_all" ON public.khata_accounts
    FOR UPDATE TO anon, authenticated USING (true) WITH CHECK (true);

-- Transactions policies (no DELETE allowed — use is_cancelled = true)
DROP POLICY IF EXISTS "tx_select_all" ON public.transactions;
CREATE POLICY "tx_select_all" ON public.transactions
    FOR SELECT TO anon, authenticated USING (true);

DROP POLICY IF EXISTS "tx_insert_all" ON public.transactions;
CREATE POLICY "tx_insert_all" ON public.transactions
    FOR INSERT TO anon, authenticated WITH CHECK (true);

DROP POLICY IF EXISTS "tx_update_all" ON public.transactions;
CREATE POLICY "tx_update_all" ON public.transactions
    FOR UPDATE TO anon, authenticated USING (true) WITH CHECK (true);

-- ---------------------------------------------------------------------
-- 6. SEED DEFAULT 2 USERS (Change PINs after first setup!)
-- ---------------------------------------------------------------------
INSERT INTO public.users (name, pin_code, role)
VALUES
    ('Papa', '1234', 'owner'),
    ('Partner', '5678', 'partner')
ON CONFLICT (name) DO NOTHING;

-- Optional helper view: quickly inspect active accounts in SQL Editor
CREATE OR REPLACE VIEW public.khata_summary_view AS
SELECT
    k.id,
    k.customer_name,
    k.phone,
    k.principal_amount,
    k.interest_rate,
    k.interest_type,
    k.start_date,
    k.status,
    COALESCE(SUM(CASE WHEN t.type = 'DIYA' AND NOT t.is_cancelled THEN t.amount ELSE 0 END), 0) AS total_diya,
    COALESCE(SUM(CASE WHEN t.type IN ('MILA', 'BYAJ_JAMA') AND NOT t.is_cancelled THEN t.amount ELSE 0 END), 0) AS total_jama
FROM public.khata_accounts k
LEFT JOIN public.transactions t ON t.khata_id = k.id
GROUP BY k.id;

GRANT SELECT ON TABLE public.khata_summary_view TO anon, authenticated, service_role;
