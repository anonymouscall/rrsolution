# Headless CMS Backend Guide (Directus + PostgreSQL / Supabase)

This directory contains the database schema, Directus collection metadata, RBAC role definitions, and instant FCM alert flows for the Electronics E-Commerce & Home-Repair mobile app.

---

## Files in `backend/`

| File | Purpose |
|---|---|
| `supabase_directus_schema.sql` | PostgreSQL 15+ / Supabase DDL for `products`, `users`, `orders`, `service_bookings`, `app_settings`, `reserve_order_inventory()` RPC + trigger, RLS policies, and INR sample seed data. |
| `directus/collections.json` | Directus interface & display config (read-only 1-tap `tel:` and `https://wa.me/91...` links, status badge colors, image/PDF file fields). |
| `directus/roles_permissions.json` | RBAC definitions for **Shop Owner (Client Admin)** and **App Customer / Public**. |
| `directus/flows_fcm_webhook.json` | Directus event-hook flows (`orders.items.create` and `service_bookings.items.create`) dispatching FCM HTTP v1 notifications to `shop_owner_alerts`. |

---

## 1. PostgreSQL / Supabase Setup

1. Create a PostgreSQL database (local Docker Postgres or a Supabase project).
2. Run `backend/supabase_directus_schema.sql` in the SQL Editor or via `psql`:
   ```bash
   psql "$DATABASE_URL" -f backend/supabase_directus_schema.sql
   ```
3. Verify the 5 tables (`products`, `users`, `orders`, `service_bookings`, `app_settings`) and sample INR products are populated.

### Important Note on `reserve_order_inventory` Trigger vs Direct Supabase RPC
- By default, `trg_orders_reserve_inventory` (`AFTER INSERT ON orders`) invokes `reserve_order_inventory(NEW.items)` automatically so both Directus REST inserts (`POST /items/orders`) and direct SQL inserts atomically lock product rows `FOR UPDATE`, verify stock, and decrement `stock_qty`.
- If you move order creation to a **Supabase Edge Function** that calls `SELECT reserve_order_inventory(...)` explicitly before inserting into `orders`, **disable the trigger** to avoid double-decrementing inventory:
  ```sql
  DROP TRIGGER IF EXISTS trg_orders_reserve_inventory ON orders;
  ```

---

## 2. Directus Local / Docker Setup

Run Directus 11+ pointing at your PostgreSQL/Supabase database:

```bash
docker run -d --name circuitry-directus \
  -p 8055:8055 \
  -e KEY="replace-with-random-uuid" \
  -e SECRET="replace-with-random-secret" \
  -e DB_CLIENT="pg" \
  -e DB_CONNECTION_STRING="postgresql://postgres:postgres@host.docker.internal:5432/circuitry_shop" \
  -e ADMIN_EMAIL="admin@placeholder-shop.example" \
  -e ADMIN_PASSWORD="change-me-strong-password" \
  -e FCM_WEBHOOK_URL="https://fcm.googleapis.com/v1/projects/YOUR_PROJECT_ID/messages:send" \
  -e FCM_SERVER_OR_OAUTH_TOKEN="YOUR_OAUTH2_ACCESS_TOKEN_OR_RELAY_SECRET" \
  directus/directus:11
```

Once Directus starts (`http://localhost:8055`):
1. Open Directus Data Studio and inspect the 5 introspected collections.
2. Apply field/display presets from `backend/directus/collections.json` (most importantly marking `call_link` and `whatsapp_link` as `readonly: true` with clickable URI formatting, and configuring `payment_proof_url`, `invoice_pdf_url`, `photo_url`, and `upi_qr_image_url` as file/image interfaces).
3. Create the two roles from `backend/directus/roles_permissions.json`.

---

## 3. Shop Owner (Client Admin) Workflow

The `"Shop Owner (Client Admin)"` role is designed for non-technical store staff:
- **Allowed:**
  - `products`: Full CRUD (add/edit INR prices, stock quantities, specs, active flag).
  - `orders`: Read all fields + Update **only** `status`, `serial_number_imei`, and `invoice_pdf_url`.
  - `service_bookings`: Read all fields + Update **only** `status`, `preferred_slot`, and `visiting_charge`.
  - `app_settings`: Read & Update `min_supported_version`, `serviceable_pincodes`, `shop_open_time`, `shop_close_time`, `store_banner_text`, `upi_qr_image_url`.
  - `directus_files`: Upload & read invoices, product images, and UPI QR assets.
- **Strictly Blocked:**
  - Zero access to `users` (prevents bulk export or tampering with customer records/blocks).
  - Zero access to Directus System Settings, Flows, Roles, Permissions, Webhooks, or Schema Editor.
- **1-Tap Customer Contact:**
  - Every row in `orders` and `service_bookings` automatically exposes PostgreSQL-generated `call_link` (`tel:+91...`) and `whatsapp_link` (`https://wa.me/91...`) columns so the owner can verify ₹200 UTR/payment screenshots or confirm technician visits in one tap.

---

## 4. Instant Client Alerts (FCM Webhook & Supabase Alternative)

### Option A: Directus Flows (`backend/directus/flows_fcm_webhook.json`)
1. Configure `FCM_WEBHOOK_URL` (either an FCM HTTP v1 endpoint or a lightweight Google Cloud Run / Cloudflare Worker OAuth2 relay that signs requests for `https://fcm.googleapis.com/v1/projects/<project>/messages:send`).
2. Import or recreate the two flows from `flows_fcm_webhook.json`:
   - `orders.items.create` -> sends notification `"New Order #{{order_code}}"` with customer name, phone, total amount, advance paid, and `call_link` / `whatsapp_link`.
   - `service_bookings.items.create` -> sends notification `"New Repair Booking #{{booking_code}}"` with customer name, phone, device type, visiting charge, and slot.
3. Have the shop owner's admin companion device subscribe to the `shop_owner_alerts` topic.

### Option B: Supabase Database Webhook + Edge Function Alternative
If running Supabase without Directus Flows:
1. Create a Supabase Database Webhook on `INSERT` for `public.orders` and `public.service_bookings`.
2. Point both webhooks to a Supabase Edge Function (`notify-shop-owner`) that mints a Firebase service-account OAuth2 token via `JWT` and POSTs the exact `topic: "shop_owner_alerts"` payload from `flows_fcm_webhook.json` to FCM HTTP v1.

---

## 5. Connecting the Flutter App

Pass environment overrides at build/run time using `--dart-define` (configured in `lib/core/config/app_config.dart`):

```bash
# Directus on Android Emulator (default)
flutter run --dart-define=CMS_BASE_URL=http://10.0.2.2:8055 --dart-define=CMS_BACKEND_TYPE=directus

# Production Directus with public API token & mock fallback disabled
flutter run \
  --dart-define=CMS_BASE_URL=https://cms.yourdomain.in \
  --dart-define=CMS_BACKEND_TYPE=directus \
  --dart-define=CMS_PUBLIC_TOKEN=your-directus-token \
  --dart-define=ENABLE_MOCK_FALLBACK=false

# Direct Supabase PostgREST mode
flutter run \
  --dart-define=CMS_BASE_URL=https://your-project.supabase.co \
  --dart-define=CMS_BACKEND_TYPE=supabase \
  --dart-define=SUPABASE_ANON_KEY=your-anon-key \
  --dart-define=ENABLE_MOCK_FALLBACK=false
```
