-- =============================================================================
-- Electronics E-Commerce & Home-Repair App — PostgreSQL / Supabase DDL
-- Compatible with Directus 11+ on PostgreSQL 15+ / Supabase
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- -----------------------------------------------------------------------------
-- Shared updated_at trigger helper
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

-- -----------------------------------------------------------------------------
-- 1. products
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS products (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  category TEXT NOT NULL,
  brand TEXT NOT NULL,
  mrp NUMERIC(10, 2) NOT NULL CHECK (mrp >= 0),
  sale_price NUMERIC(10, 2) NOT NULL CHECK (sale_price >= 0 AND sale_price <= mrp),
  stock_qty INT NOT NULL DEFAULT 0 CHECK (stock_qty >= 0),
  in_stock BOOLEAN NOT NULL DEFAULT true,
  key_specs JSONB NOT NULL DEFAULT '{}'::jsonb,
  full_specs JSONB NOT NULL DEFAULT '{}'::jsonb,
  box_contents JSONB NOT NULL DEFAULT '[]'::jsonb,
  warranty_text TEXT NOT NULL DEFAULT '1 Year Manufacturer Warranty',
  country_of_origin TEXT NOT NULL DEFAULT 'India',
  images JSONB NOT NULL DEFAULT '[]'::jsonb,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_products_active_category
  ON products (is_active, category, brand);

CREATE INDEX IF NOT EXISTS idx_products_sale_price
  ON products (sale_price)
  WHERE is_active = true;

DROP TRIGGER IF EXISTS trg_products_updated_at ON products;
CREATE TRIGGER trg_products_updated_at
  BEFORE UPDATE ON products
  FOR EACH ROW
  EXECUTE FUNCTION set_updated_at();

-- -----------------------------------------------------------------------------
-- 2. users
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  phone VARCHAR(20) NOT NULL UNIQUE,
  name TEXT NOT NULL DEFAULT '',
  saved_addresses JSONB NOT NULL DEFAULT '[]'::jsonb,
  is_blocked BOOLEAN NOT NULL DEFAULT false,
  fcm_token TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_users_phone ON users (phone);

DROP TRIGGER IF EXISTS trg_users_updated_at ON users;
CREATE TRIGGER trg_users_updated_at
  BEFORE UPDATE ON users
  FOR EACH ROW
  EXECUTE FUNCTION set_updated_at();

-- -----------------------------------------------------------------------------
-- 3. orders
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_code VARCHAR(32) NOT NULL UNIQUE,
  user_id UUID REFERENCES users(id) ON DELETE SET NULL,
  customer_name TEXT NOT NULL,
  phone VARCHAR(20) NOT NULL,
  address TEXT NOT NULL,
  pincode VARCHAR(6) NOT NULL CHECK (pincode ~ '^[0-9]{6}$'),
  items JSONB NOT NULL DEFAULT '[]'::jsonb,
  total_amount NUMERIC(10, 2) NOT NULL CHECK (total_amount >= 0),
  advance_paid NUMERIC(10, 2) NOT NULL DEFAULT 200 CHECK (advance_paid >= 0),
  cod_balance NUMERIC(10, 2) NOT NULL CHECK (cod_balance >= 0),
  payment_proof_url TEXT,
  utr_number VARCHAR(12) CHECK (utr_number IS NULL OR utr_number ~ '^[0-9]{12}$'),
  status VARCHAR(32) NOT NULL DEFAULT 'pending_call'
    CHECK (status IN (
      'pending_call',
      'confirmed_paid',
      'packed',
      'out_for_delivery',
      'delivered',
      'cancelled'
    )),
  serial_number_imei TEXT,
  invoice_pdf_url TEXT,
  call_link TEXT GENERATED ALWAYS AS ('tel:' || regexp_replace(phone, '\s+', '', 'g')) STORED,
  whatsapp_link TEXT GENERATED ALWAYS AS (
    'https://wa.me/91' || right(regexp_replace(phone, '[^0-9]', '', 'g'), 10)
  ) STORED,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT chk_orders_proof_present CHECK (
    payment_proof_url IS NOT NULL OR utr_number IS NOT NULL
  )
);

CREATE INDEX IF NOT EXISTS idx_orders_user_created
  ON orders (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_orders_status_created
  ON orders (status, created_at DESC);

DROP TRIGGER IF EXISTS trg_orders_updated_at ON orders;
CREATE TRIGGER trg_orders_updated_at
  BEFORE UPDATE ON orders
  FOR EACH ROW
  EXECUTE FUNCTION set_updated_at();

-- -----------------------------------------------------------------------------
-- 4. service_bookings
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS service_bookings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_code VARCHAR(32) NOT NULL UNIQUE,
  user_id UUID REFERENCES users(id) ON DELETE SET NULL,
  customer_name TEXT NOT NULL,
  phone VARCHAR(20) NOT NULL,
  address TEXT NOT NULL,
  pincode VARCHAR(6) NOT NULL CHECK (pincode ~ '^[0-9]{6}$'),
  device_type TEXT NOT NULL,
  issue_description TEXT NOT NULL,
  photo_url TEXT,
  preferred_slot TEXT NOT NULL,
  visiting_charge NUMERIC(10, 2) NOT NULL DEFAULT 199 CHECK (visiting_charge >= 0),
  status VARCHAR(32) NOT NULL DEFAULT 'pending_call'
    CHECK (status IN ('pending_call', 'scheduled', 'completed', 'cancelled')),
  call_link TEXT GENERATED ALWAYS AS ('tel:' || regexp_replace(phone, '\s+', '', 'g')) STORED,
  whatsapp_link TEXT GENERATED ALWAYS AS (
    'https://wa.me/91' || right(regexp_replace(phone, '[^0-9]', '', 'g'), 10)
  ) STORED,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_service_bookings_user_created
  ON service_bookings (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_service_bookings_status_created
  ON service_bookings (status, created_at DESC);

DROP TRIGGER IF EXISTS trg_service_bookings_updated_at ON service_bookings;
CREATE TRIGGER trg_service_bookings_updated_at
  BEFORE UPDATE ON service_bookings
  FOR EACH ROW
  EXECUTE FUNCTION set_updated_at();

-- -----------------------------------------------------------------------------
-- 5. app_settings (singleton row id = 1)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS app_settings (
  id INT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  min_supported_version VARCHAR(20) NOT NULL DEFAULT '1.0.0',
  serviceable_pincodes JSONB NOT NULL DEFAULT '["462001","462003","462016"]'::jsonb,
  shop_open_time VARCHAR(10) NOT NULL DEFAULT '10:00',
  shop_close_time VARCHAR(10) NOT NULL DEFAULT '20:00',
  store_banner_text TEXT NOT NULL DEFAULT 'Same-day local dispatch & doorstep technician visits.',
  upi_qr_image_url TEXT,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DROP TRIGGER IF EXISTS trg_app_settings_updated_at ON app_settings;
CREATE TRIGGER trg_app_settings_updated_at
  BEFORE UPDATE ON app_settings
  FOR EACH ROW
  EXECUTE FUNCTION set_updated_at();

-- -----------------------------------------------------------------------------
-- Atomic Inventory Reservation RPC + Trigger
-- Locks product rows FOR UPDATE in deterministic product_id order to prevent
-- overselling and deadlocks under concurrent orders.
-- Note: If calling reserve_order_inventory() directly from a Supabase Edge
-- Function / RPC, disable trg_orders_reserve_inventory to avoid double-decrement.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION reserve_order_inventory(p_items JSONB)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
  v_item RECORD;
  v_current_stock INT;
  v_product_active BOOLEAN;
BEGIN
  IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'Order items must be a non-empty JSON array';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM jsonb_array_elements(p_items) AS elem
    WHERE elem->>'product_id' IS NULL
       OR btrim(elem->>'product_id') = ''
       OR elem->>'quantity' IS NULL
       OR (elem->>'quantity')::INT <= 0
  ) THEN
    RAISE EXCEPTION 'Every order item must include a valid product_id and positive quantity';
  END IF;

  FOR v_item IN
    SELECT
      (elem->>'product_id')::UUID AS product_id,
      SUM((elem->>'quantity')::INT) AS qty
    FROM jsonb_array_elements(p_items) AS elem
    GROUP BY (elem->>'product_id')::UUID
    ORDER BY (elem->>'product_id')::UUID
  LOOP
    IF v_item.qty <= 0 THEN
      RAISE EXCEPTION 'Invalid quantity for product %', v_item.product_id;
    END IF;

    SELECT stock_qty, is_active
      INTO v_current_stock, v_product_active
      FROM products
      WHERE id = v_item.product_id
      FOR UPDATE;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Product % not found', v_item.product_id;
    END IF;

    IF NOT v_product_active THEN
      RAISE EXCEPTION 'Product % is inactive', v_item.product_id;
    END IF;

    IF v_current_stock < v_item.qty THEN
      RAISE EXCEPTION 'Insufficient stock for product % (available: %, requested: %)',
        v_item.product_id, v_current_stock, v_item.qty;
    END IF;

    UPDATE products
      SET stock_qty = stock_qty - v_item.qty,
          in_stock = (stock_qty - v_item.qty) > 0,
          updated_at = NOW()
      WHERE id = v_item.product_id;
  END LOOP;
END;
$$;

CREATE OR REPLACE FUNCTION trg_fn_orders_reserve_inventory()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  PERFORM reserve_order_inventory(NEW.items);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_orders_reserve_inventory ON orders;
CREATE TRIGGER trg_orders_reserve_inventory
  AFTER INSERT ON orders
  FOR EACH ROW
  EXECUTE FUNCTION trg_fn_orders_reserve_inventory();

-- -----------------------------------------------------------------------------
-- Row-Level Security (RLS) Notes & Baseline Policies for Direct Supabase Mode
-- Directus connects as a trusted DB role and enforces roles_permissions.json.
-- When exposing PostgREST directly via Supabase anon/authenticated roles,
-- enable RLS and restrict access per user_id / auth.uid().
-- -----------------------------------------------------------------------------
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE service_bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE app_settings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS products_public_read ON products;
CREATE POLICY products_public_read
  ON products FOR SELECT
  USING (is_active = true);

DROP POLICY IF EXISTS app_settings_public_read ON app_settings;
CREATE POLICY app_settings_public_read
  ON app_settings FOR SELECT
  USING (id = 1);

DROP POLICY IF EXISTS users_self_access ON users;
DROP POLICY IF EXISTS users_self_select ON users;
CREATE POLICY users_self_select
  ON users FOR SELECT
  USING (auth.uid() = id);

DROP POLICY IF EXISTS users_self_insert ON users;
CREATE POLICY users_self_insert
  ON users FOR INSERT
  WITH CHECK (auth.uid() = id AND is_blocked = false);

DROP POLICY IF EXISTS users_self_update ON users;
CREATE POLICY users_self_update
  ON users FOR UPDATE
  USING (auth.uid() = id)
  WITH CHECK (
    auth.uid() = id
    AND is_blocked = (SELECT u.is_blocked FROM users u WHERE u.id = auth.uid())
  );

DROP POLICY IF EXISTS users_self_delete ON users;
CREATE POLICY users_self_delete
  ON users FOR DELETE
  USING (auth.uid() = id);

DROP POLICY IF EXISTS orders_owner_read ON orders;
CREATE POLICY orders_owner_read
  ON orders FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS orders_owner_insert ON orders;
CREATE POLICY orders_owner_insert
  ON orders FOR INSERT
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS bookings_owner_read ON service_bookings;
CREATE POLICY bookings_owner_read
  ON service_bookings FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS bookings_owner_insert ON service_bookings;
CREATE POLICY bookings_owner_insert
  ON service_bookings FOR INSERT
  WITH CHECK (auth.uid() = user_id);

-- -----------------------------------------------------------------------------
-- Realistic INR Sample Seed Data
-- -----------------------------------------------------------------------------
INSERT INTO app_settings (
  id,
  min_supported_version,
  serviceable_pincodes,
  shop_open_time,
  shop_close_time,
  store_banner_text,
  upi_qr_image_url
)
VALUES (
  1,
  '1.0.0',
  '["462001", "462003", "462016"]'::jsonb,
  '10:00',
  '20:00',
  '₹200 UPI token advance on all local COD orders. Doorstep repair check at ₹199.',
  NULL
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO products (
  id,
  name,
  slug,
  category,
  brand,
  mrp,
  sale_price,
  stock_qty,
  in_stock,
  key_specs,
  full_specs,
  box_contents,
  warranty_text,
  country_of_origin,
  images,
  is_active
)
VALUES
  (
    '11111111-1111-4111-8111-111111111101',
    'Keychron K2 Pro Hot-Swappable Mechanical Keyboard',
    'keychron-k2-pro-mechanical-keyboard',
    'Peripherals',
    'Keychron',
    11499.00,
    8999.00,
    12,
    true,
    '{"Layout":"75% (84 Keys)","Switches":"Gateron G Pro Red","Connectivity":"Bluetooth 5.1 / USB-C","Battery":"4000 mAh"}'::jsonb,
    '{"Layout":"75% Compact 84-Key","Keycaps":"Double-shot PBT OSA Profile","Firmware":"QMK / VIA Programmable","Polling Rate":"1000 Hz Wired / 90 Hz BT","Compatibility":"Windows, macOS, Linux","Weight":"1070 g"}'::jsonb,
    '["Keychron K2 Pro Keyboard","Braided USB-C Cable","Keycap & Switch Puller","Extra macOS/Windows Keycaps","User Manual"]'::jsonb,
    '1 Year Official India Warranty',
    'China',
    '["https://placeholder-shop.example/media/k2-pro-1.webp","https://placeholder-shop.example/media/k2-pro-2.webp"]'::jsonb,
    true
  ),
  (
    '11111111-1111-4111-8111-111111111102',
    'Samsung 990 EVO 1TB NVMe M.2 PCIe 4.0 SSD',
    'samsung-990-evo-1tb-nvme-ssd',
    'Storage',
    'Samsung',
    11999.00,
    7499.00,
    18,
    true,
    '{"Capacity":"1 TB","Interface":"PCIe 4.0 x4 / 5.0 x2","Read Speed":"5000 MB/s","Form Factor":"M.2 2280"}'::jsonb,
    '{"Sequential Read":"Up to 5,000 MB/s","Sequential Write":"Up to 4,200 MB/s","NAND Type":"Samsung V-NAND TLC","Controller":"Samsung Piccolo","Encryption":"AES 256-bit Full Disk","TBW":"600 TBW"}'::jsonb,
    '["Samsung 990 EVO 1TB SSD","Warranty & Installation Leaflet"]'::jsonb,
    '5 Years Samsung India Warranty',
    'South Korea',
    '["https://placeholder-shop.example/media/990-evo-1.webp"]'::jsonb,
    true
  ),
  (
    '11111111-1111-4111-8111-111111111103',
    'Anker 735 GaNPrime 65W 3-Port Fast Charger',
    'anker-735-ganprime-65w-charger',
    'Accessories',
    'Anker',
    4999.00,
    3499.00,
    25,
    true,
    '{"Output":"65W Max PD 3.0","Ports":"2x USB-C, 1x USB-A","Technology":"GaNPrime ActiveShield 2.0","Plug":"Indian BIS 2-Pin"}'::jsonb,
    '{"Input":"100-240V ~ 1.8A 50-60Hz","Single USB-C Max":"65W PPS","Dual Port Split":"45W + 20W","Dimensions":"38 x 29 x 66 mm","Weight":"132 g","BIS Certified":"Yes (IS 13252)"}'::jsonb,
    '["Anker 735 65W GaN Charger","Welcome Guide"]'::jsonb,
    '18 Months Anker India Replacement Warranty',
    'Vietnam',
    '["https://placeholder-shop.example/media/anker-65w-1.webp"]'::jsonb,
    true
  ),
  (
    '11111111-1111-4111-8111-111111111104',
    'Sony WH-CH720N Wireless Noise Cancelling Headphones',
    'sony-wh-ch720n-anc-headphones',
    'Audio',
    'Sony',
    14990.00,
    9490.00,
    9,
    true,
    '{"ANC":"Dual Noise Sensor V1","Battery":"Up to 35 Hrs (ANC On)","Weight":"192 g","Multipoint":"2 Devices Bluetooth 5.2"}'::jsonb,
    '{"Driver Unit":"30 mm Dynamic","Processor":"Integrated Processor V1","Quick Charge":"3 min = 1 hr playback","Voice Assistant":"Google / Alexa / Siri","Wired Mode":"3.5 mm Audio Cable Included"}'::jsonb,
    '["Sony WH-CH720N Headphones","USB-C Charging Cable","3.5 mm Aux Cable","Warranty Card"]'::jsonb,
    '1 Year Sony India Warranty',
    'Vietnam',
    '["https://placeholder-shop.example/media/sony-ch720n-1.webp"]'::jsonb,
    true
  ),
  (
    '11111111-1111-4111-8111-111111111105',
    'APC Back-UPS BX600C-IN 600VA / 360W Power Backup',
    'apc-bx600c-in-600va-ups',
    'Power',
    'APC',
    4299.00,
    3199.00,
    7,
    true,
    '{"Capacity":"600VA / 360W","Sockets":"3x Indian 6A Outlets","AVR":"Automatic Voltage Regulation","Backup":"15-25 min Router/PC"}'::jsonb,
    '{"Input Voltage":"145 - 290V AC","Transfer Time":"6 ms typical","Battery Type":"12V 7Ah Sealed Lead-Acid","Surge Protection":"156 Joules","Net Weight":"4.5 kg"}'::jsonb,
    '["APC BX600C-IN UPS Unit","User Manual & Warranty Card"]'::jsonb,
    '2 Years On-Site APC India Warranty',
    'India',
    '["https://placeholder-shop.example/media/apc-600va-1.webp"]'::jsonb,
    true
  ),
  (
    '11111111-1111-4111-8111-111111111106',
    'TP-Link Archer AX53 AX3000 Dual-Band Wi-Fi 6 Router',
    'tp-link-archer-ax53-wifi6-router',
    'Networking',
    'TP-Link',
    6999.00,
    4499.00,
    0,
    false,
    '{"Wi-Fi Standard":"Wi-Fi 6 (802.11ax)","Speed":"AX3000 Dual-Band","Ports":"1x Gigabit WAN + 4x LAN","Antennas":"4x High-Gain External"}'::jsonb,
    '{"5 GHz Band":"2402 Mbps (160 MHz)","2.4 GHz Band":"574 Mbps","Security":"WPA3 + HomeShield","Mesh Support":"OneMesh Compatible","Processor":"Dual-Core CPU"}'::jsonb,
    '["Archer AX53 Router","Power Adapter","RJ45 Ethernet Cable","Quick Installation Guide"]'::jsonb,
    '3 Years TP-Link India Warranty',
    'India',
    '["https://placeholder-shop.example/media/ax53-1.webp"]'::jsonb,
    true
  )
ON CONFLICT (slug) DO NOTHING;
