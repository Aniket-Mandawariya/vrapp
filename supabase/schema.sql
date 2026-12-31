-- =====================================================================
-- VR Jeevan v2.0 — EMI & File Charge Lending System (Supabase SQL)
-- Run this entire script inside the Supabase SQL Editor.
-- Safe to run on a fresh project or after dropping old v1 tables.
-- =====================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ---------------------------------------------------------------------
-- 1. USERS TABLE (Simple 2-user PIN login: Vijay Kumar & Partner)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.users (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name          TEXT NOT NULL UNIQUE,
    pin_code      TEXT NOT NULL CHECK (char_length(pin_code) = 4),
    role          TEXT NOT NULL DEFAULT 'partner' CHECK (role IN ('owner', 'partner')),
    recovery_code TEXT NOT NULL DEFAULT '112233',
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Safe migration if users table already exists
ALTER TABLE public.users
    ADD COLUMN IF NOT EXISTS recovery_code TEXT NOT NULL DEFAULT '112233';

-- ---------------------------------------------------------------------
-- 2. LOANS TABLE (One row per loan with File Charge & EMI plan)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.loans (
    id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    customer_name      TEXT NOT NULL,
    phone              TEXT NOT NULL,
    guarantor_name     TEXT,
    principal_amount   NUMERIC(14, 2) NOT NULL CHECK (principal_amount > 0),
    file_charge        NUMERIC(14, 2) NOT NULL DEFAULT 0 CHECK (file_charge >= 0),
    file_charge_mode   TEXT NOT NULL DEFAULT 'deducted'
                       CHECK (file_charge_mode IN ('deducted', 'separate')),
    net_disbursed      NUMERIC(14, 2) NOT NULL CHECK (net_disbursed >= 0),
    interest_amount    NUMERIC(14, 2) NOT NULL DEFAULT 0 CHECK (interest_amount >= 0),
    total_repayable    NUMERIC(14, 2) NOT NULL CHECK (total_repayable >= 0),
    frequency          TEXT NOT NULL DEFAULT 'weekly'
                       CHECK (frequency IN ('weekly', 'daily', 'monthly')),
    total_installments INT NOT NULL CHECK (total_installments > 0),
    emi_amount         NUMERIC(14, 2) NOT NULL CHECK (emi_amount >= 0),
    start_date         DATE NOT NULL DEFAULT CURRENT_DATE,
    status             TEXT NOT NULL DEFAULT 'active'
                       CHECK (status IN ('active', 'closed')),
    created_by         UUID NOT NULL REFERENCES public.users(id),
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_loans_status ON public.loans(status);
CREATE INDEX IF NOT EXISTS idx_loans_customer_name ON public.loans(customer_name);
CREATE INDEX IF NOT EXISTS idx_loans_start_date ON public.loans(start_date DESC);

-- ---------------------------------------------------------------------
-- 3. INSTALLMENTS TABLE (Full EMI schedule with partial & audit trail)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.installments (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    loan_id         UUID NOT NULL REFERENCES public.loans(id) ON DELETE CASCADE,
    emi_number      INT NOT NULL CHECK (emi_number > 0),
    due_date        DATE NOT NULL,
    expected_amount NUMERIC(14, 2) NOT NULL CHECK (expected_amount >= 0),
    paid_amount     NUMERIC(14, 2) NOT NULL DEFAULT 0 CHECK (paid_amount >= 0),
    status          TEXT NOT NULL DEFAULT 'pending'
                    CHECK (status IN ('pending', 'paid', 'partial', 'cancelled')),
    payment_mode    TEXT CHECK (payment_mode IS NULL OR payment_mode IN ('CASH', 'UPI')),
    paid_date       TIMESTAMPTZ,
    collected_by    UUID REFERENCES public.users(id),
    note            TEXT,
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (loan_id, emi_number)
);

CREATE INDEX IF NOT EXISTS idx_installments_loan_id ON public.installments(loan_id);
CREATE INDEX IF NOT EXISTS idx_installments_due_date ON public.installments(due_date ASC);
CREATE INDEX IF NOT EXISTS idx_installments_status ON public.installments(status);

-- Auto-update `updated_at` whenever an installment is modified
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_installments_updated_at ON public.installments;
CREATE TRIGGER trg_installments_updated_at
    BEFORE UPDATE ON public.installments
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

-- ---------------------------------------------------------------------
-- 4. ENABLE SUPABASE REALTIME PUBLICATION
-- ---------------------------------------------------------------------
ALTER TABLE public.users REPLICA IDENTITY FULL;
ALTER TABLE public.loans REPLICA IDENTITY FULL;
ALTER TABLE public.installments REPLICA IDENTITY FULL;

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
        WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'loans'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.loans;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'installments'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.installments;
    END IF;
END $$;

-- ---------------------------------------------------------------------
-- 5. EXPLICIT TABLE GRANTS + ROW LEVEL SECURITY (RLS)
-- ---------------------------------------------------------------------
GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

GRANT SELECT, UPDATE ON TABLE public.users TO anon, authenticated, service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.loans TO anon, authenticated, service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.installments TO anon, authenticated, service_role;

ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.loans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.installments ENABLE ROW LEVEL SECURITY;

-- Users (SELECT + UPDATE for PIN reset system)
DROP POLICY IF EXISTS "users_select_all" ON public.users;
CREATE POLICY "users_select_all" ON public.users
    FOR SELECT TO anon, authenticated USING (true);

DROP POLICY IF EXISTS "users_update_all" ON public.users;
CREATE POLICY "users_update_all" ON public.users
    FOR UPDATE TO anon, authenticated USING (true) WITH CHECK (true);

-- Loans (Full CRUD; smart delete confirmation handled in app)
DROP POLICY IF EXISTS "loans_select_all" ON public.loans;
CREATE POLICY "loans_select_all" ON public.loans
    FOR SELECT TO anon, authenticated USING (true);

DROP POLICY IF EXISTS "loans_insert_all" ON public.loans;
CREATE POLICY "loans_insert_all" ON public.loans
    FOR INSERT TO anon, authenticated WITH CHECK (true);

DROP POLICY IF EXISTS "loans_update_all" ON public.loans;
CREATE POLICY "loans_update_all" ON public.loans
    FOR UPDATE TO anon, authenticated USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "loans_delete_all" ON public.loans;
CREATE POLICY "loans_delete_all" ON public.loans
    FOR DELETE TO anon, authenticated USING (true);

-- Installments (Full CRUD)
DROP POLICY IF EXISTS "installments_select_all" ON public.installments;
CREATE POLICY "installments_select_all" ON public.installments
    FOR SELECT TO anon, authenticated USING (true);

DROP POLICY IF EXISTS "installments_insert_all" ON public.installments;
CREATE POLICY "installments_insert_all" ON public.installments
    FOR INSERT TO anon, authenticated WITH CHECK (true);

DROP POLICY IF EXISTS "installments_update_all" ON public.installments;
CREATE POLICY "installments_update_all" ON public.installments
    FOR UPDATE TO anon, authenticated USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "installments_delete_all" ON public.installments;
CREATE POLICY "installments_delete_all" ON public.installments
    FOR DELETE TO anon, authenticated USING (true);

-- ---------------------------------------------------------------------
-- 6. SEED / MIGRATE DEFAULT 2 USERS (Vijay Kumar & Partner)
-- ---------------------------------------------------------------------
UPDATE public.users SET name = 'Vijay Kumar' WHERE name = 'Papa';

INSERT INTO public.users (name, pin_code, role, recovery_code)
VALUES
    ('Vijay Kumar', '1234', 'owner', '112233'),
    ('Partner', '5678', 'partner', '445566')
ON CONFLICT (name) DO NOTHING;
