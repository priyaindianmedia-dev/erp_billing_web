-- NAGESH CHAIRS ERP : PostgreSQL structure behind Reports & Business Analytics
-- Fresh database: every table starts EMPTY. No sample rows, no test admin data.
-- Run once:  psql "$DATABASE_URL" -f backend/reports-schema.sql

CREATE TABLE IF NOT EXISTS customers (
  id BIGSERIAL PRIMARY KEY, name TEXT NOT NULL, mobile VARCHAR(10), gstin VARCHAR(15),
  customer_type TEXT CHECK (customer_type IN ('Retailer','Dealer','Distributor','Corporate')),
  address TEXT, birthday DATE, anniversary DATE, created_at TIMESTAMPTZ NOT NULL DEFAULT now());

CREATE TABLE IF NOT EXISTS invoices (
  id BIGSERIAL PRIMARY KEY, invoice_no TEXT UNIQUE NOT NULL,
  customer_id BIGINT NOT NULL REFERENCES customers(id),
  invoice_date DATE NOT NULL, due_date DATE, gst_type TEXT CHECK (gst_type IN ('intra','inter')),
  subtotal NUMERIC(14,2) NOT NULL, discount NUMERIC(14,2) NOT NULL DEFAULT 0,
  cgst NUMERIC(14,2) DEFAULT 0, sgst NUMERIC(14,2) DEFAULT 0, igst NUMERIC(14,2) DEFAULT 0,
  transport NUMERIC(14,2) DEFAULT 0, round_off NUMERIC(14,2) DEFAULT 0,
  total NUMERIC(14,2) NOT NULL, paid NUMERIC(14,2) NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'Unpaid' CHECK (status IN ('Draft','Unpaid','Partial','Paid','Cancelled')),
  created_by BIGINT, created_at TIMESTAMPTZ NOT NULL DEFAULT now());
CREATE INDEX IF NOT EXISTS ix_inv_date ON invoices(invoice_date);
CREATE INDEX IF NOT EXISTS ix_inv_cust ON invoices(customer_id);

CREATE TABLE IF NOT EXISTS invoice_items (
  id BIGSERIAL PRIMARY KEY, invoice_id BIGINT NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
  model TEXT NOT NULL, sku TEXT, qty INT NOT NULL CHECK (qty>0), rate NUMERIC(14,2) NOT NULL,
  discount_pct NUMERIC(5,2) DEFAULT 0, gst_pct NUMERIC(5,2) DEFAULT 0, line_total NUMERIC(14,2) NOT NULL);

CREATE TABLE IF NOT EXISTS payments (
  id BIGSERIAL PRIMARY KEY, receipt_no TEXT UNIQUE NOT NULL,
  customer_id BIGINT NOT NULL REFERENCES customers(id),
  invoice_id BIGINT REFERENCES invoices(id),            -- NULL = advance / unallocated
  payment_date DATE NOT NULL, amount NUMERIC(14,2) NOT NULL CHECK (amount>0),
  method TEXT NOT NULL CHECK (method IN ('Cash','UPI / Online','Bank Transfer','Cheque')),
  status TEXT NOT NULL DEFAULT 'Received' CHECK (status IN ('Received','Pending clearance','Cleared','Bounced')),
  transaction_id TEXT, cheque_no VARCHAR(6), bank_name TEXT, cheque_date DATE, notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now());
CREATE INDEX IF NOT EXISTS ix_pay_date ON payments(payment_date);

CREATE TABLE IF NOT EXISTS quotations (
  id BIGSERIAL PRIMARY KEY, quotation_no TEXT UNIQUE NOT NULL, customer_id BIGINT NOT NULL REFERENCES customers(id),
  quotation_date DATE NOT NULL, valid_until DATE, total NUMERIC(14,2) NOT NULL,
  status TEXT NOT NULL DEFAULT 'Pending' CHECK (status IN ('Draft','Pending','Approved','Rejected','Expired')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now());

CREATE TABLE IF NOT EXISTS delivery_challans (
  id BIGSERIAL PRIMARY KEY, challan_no TEXT UNIQUE NOT NULL, customer_id BIGINT NOT NULL REFERENCES customers(id),
  invoice_id BIGINT REFERENCES invoices(id), challan_date DATE NOT NULL, vehicle_no TEXT, transporter TEXT,
  delivery_type TEXT CHECK (delivery_type IN ('Returnable','Non-returnable')),
  status TEXT NOT NULL DEFAULT 'Draft' CHECK (status IN ('Draft','Pending Dispatch','In Transit','Delivered','Returned')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now());

CREATE TABLE IF NOT EXISTS eway_bills (
  id BIGSERIAL PRIMARY KEY, eway_no TEXT UNIQUE,         -- issued by the GST portal, never by this system
  invoice_id BIGINT REFERENCES invoices(id), customer_id BIGINT REFERENCES customers(id),
  dispatch_at TIMESTAMPTZ, vehicle_no TEXT, distance_km INT, valid_until TIMESTAMPTZ,
  status TEXT NOT NULL DEFAULT 'Draft' CHECK (status IN ('Draft','Active','Expired','Cancelled')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now());

-- Reports bookkeeping: powers the "Last Generated" column and saved custom reports
CREATE TABLE IF NOT EXISTS report_runs (
  id BIGSERIAL PRIMARY KEY, report_key TEXT NOT NULL,   -- daily, monthly, invoice, outstanding, ledger, collection, quotation, delivery, eway, custom
  format TEXT CHECK (format IN ('view','pdf','excel')), date_from DATE, date_to DATE,
  filters JSONB NOT NULL DEFAULT '{}', generated_by BIGINT, generated_at TIMESTAMPTZ NOT NULL DEFAULT now());
CREATE INDEX IF NOT EXISTS ix_runs_key ON report_runs(report_key, generated_at DESC);

CREATE TABLE IF NOT EXISTS saved_reports (
  id BIGSERIAL PRIMARY KEY, name TEXT NOT NULL, report_key TEXT NOT NULL, filters JSONB NOT NULL DEFAULT '{}',
  created_by BIGINT, created_at TIMESTAMPTZ NOT NULL DEFAULT now());

-- Keep invoices.paid / status in step with payments (bounced cheques do not count)
CREATE OR REPLACE FUNCTION sync_invoice_paid() RETURNS trigger AS $$
DECLARE i BIGINT := COALESCE(NEW.invoice_id, OLD.invoice_id);
BEGIN
  IF i IS NOT NULL THEN
    UPDATE invoices SET paid = COALESCE((SELECT SUM(amount) FROM payments WHERE invoice_id=i AND status<>'Bounced'),0) WHERE id=i;
    UPDATE invoices SET status = CASE WHEN paid>=total THEN 'Paid' WHEN paid>0 THEN 'Partial' ELSE 'Unpaid' END
      WHERE id=i AND status NOT IN ('Draft','Cancelled');
  END IF; RETURN NULL;
END $$ LANGUAGE plpgsql;
DROP TRIGGER IF EXISTS trg_sync_paid ON payments;
CREATE TRIGGER trg_sync_paid AFTER INSERT OR UPDATE OR DELETE ON payments FOR EACH ROW EXECUTE FUNCTION sync_invoice_paid();

-- ===== Queries behind the page (parameters :from / :to) =====
-- Cards:     SELECT COALESCE(SUM(total),0), COUNT(*) FROM invoices WHERE invoice_date BETWEEN :from AND :to AND status NOT IN ('Draft','Cancelled');
--            SELECT COALESCE(SUM(amount),0) FROM payments WHERE payment_date BETWEEN :from AND :to AND status<>'Bounced';
-- Ageing:    SELECT CASE WHEN d<=30 THEN '0-30' WHEN d<=60 THEN '31-60' WHEN d<=90 THEN '61-90' ELSE '90+' END b, SUM(total-paid)
--            FROM (SELECT total,paid, GREATEST(:to::date - COALESCE(due_date,invoice_date),0) d FROM invoices
--                  WHERE total>paid AND status NOT IN ('Draft','Cancelled') AND invoice_date<=:to) x GROUP BY 1;
-- Modes:     SELECT method, SUM(amount) FROM payments WHERE payment_date BETWEEN :from AND :to AND status<>'Bounced' GROUP BY method;
-- Trend:     SELECT date_trunc(:view, invoice_date) k, SUM(total) FROM invoices ... GROUP BY 1;  (same for payments)

-- ===== Settings page =====
CREATE TABLE IF NOT EXISTS app_settings (      -- one row per setting key (company, gst, prefixes, payment, notifications...)
  key TEXT PRIMARY KEY, value JSONB NOT NULL, updated_by BIGINT, updated_at TIMESTAMPTZ NOT NULL DEFAULT now());
CREATE TABLE IF NOT EXISTS app_users (         -- empty until the first admin is created by you
  id BIGSERIAL PRIMARY KEY, name TEXT NOT NULL, email TEXT UNIQUE NOT NULL, mobile VARCHAR(10),
  role TEXT NOT NULL CHECK (role IN ('Owner / Admin','Accountant','Sales Executive','Store Manager')),
  password_hash TEXT NOT NULL, active BOOLEAN NOT NULL DEFAULT true, created_at TIMESTAMPTZ NOT NULL DEFAULT now());
CREATE TABLE IF NOT EXISTS backups (
  id BIGSERIAL PRIMARY KEY, file_name TEXT NOT NULL, size_bytes BIGINT, created_by BIGINT, created_at TIMESTAMPTZ NOT NULL DEFAULT now());
