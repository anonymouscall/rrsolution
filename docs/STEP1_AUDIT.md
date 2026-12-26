# Step 1 Audit: Stitch UI Inventory, Gaps, Defects & Flutter Architecture

**Workspace:** `c:\Users\vaibh\Downloads\stitch_electronics_e_commerce_homepage`  
**Stitch Reference Folder (Preserved Intact):** `stitch_electronics_e_commerce_homepage/`  
**Target Stack:** Flutter `3.44.9` / Dart `3.12.2` · `flutter_riverpod` · `go_router` · Directus + PostgreSQL/Supabase · Android 16 (API 36)

---

## 1. Existing Stitch UI & Asset Inventory

All 10 Stitch screens/sheets, the design system specification, and the logo asset were audited:

| # | Stitch Source File | Target Flutter Destination | Existing Contents & Interactive Elements |
|---|---|---|---|
| 1 | `circuitry_co._design_system.md` | `lib/core/theme/app_theme.dart` | **Precision Sharp** light-mode design system: `#FAFAFA` canvas, `#FFFFFF` cards, `#B91C1C` primary crimson, `#1F2937` graphite secondary, `1px` `#E4E4E7` structural borders, zero drop shadows, `Archivo` + `Instrument Sans` + `Source Code Pro` (`tabular-nums`), radii `2`/`4`/`8`/`9999` px. |
| 2 | `assets/RRSOLUTIONS LOGO.png` | `assets/images/logo_placeholder.png` | Brand logo asset (`10.8 KB` PNG) copied to `assets/images/logo_placeholder.png`; original preserved untouched in reference folder. |
| 3 | `circuitry_co._home/code.html` (+ `images/image_1..4.png`) | `lib/features/explore/explore_screen.dart` (`/explore`) | Top promo strip, sticky brand header + search bar, horizontal category chips, 2-column Flash Deals grid with discount badges and `+ Add` buttons, dark Repair Bench spotlight card, and Top Accessories list. |
| 4 | `circuitry_co._services/code.html` | `lib/features/services/services_screen.dart` (`/services`) | Header with `90-Day Warranty` badge, 6 device type cards (AC, TV, Fridge, Laptop, Washer, Microwave), multi-select issue chips + note textarea, optional photo input, 3-day date + 3 time-slot pickers, visiting charge card, sticky `Book Technician` CTA bar. |
| 5 | `circuitry_co._cart/code.html` (+ `images/image_1.png`) | `lib/features/cart/cart_screen.dart` (`/cart`) | Delivery ETA banner, pincode/city COD serviceability check, cart item cards with quantity stepper (`-`/`+`) and remove action, empty cart view, price breakdown, sticky `Proceed to Checkout` CTA. |
| 6 | `circuitry_co._orders/code.html` (+ `images/image_1..3.png`) | `lib/features/orders/orders_screen.dart` (`/orders`) | Sticky header with top-right Settings icon, `Product Orders` / `Repair Bookings` sub-tabs, active order dark card with 4-step progress bar, past orders & repairs list, saved addresses, support card, and Settings modal. |
| 7 | `circuitry_co._product_detail/code.html` (+ `images/image_1..2.png`) | `lib/features/product_detail/product_detail_screen.dart` (`/product/:id`) | Swipeable image gallery + counter pill, stock badge + SKU, title + MRP/sale price + savings badge, 2x2 key specs grid, warranty badge, collapsible accordions (`Full Technical Specs`, `In the Box`), sticky `Add to Cart` + `Buy Now` footer. |
| 8 | `circuitry_co._checkout/code.html` | `lib/features/checkout/checkout_screen.dart` (`/checkout`) | Saved address card with inline edit toggle, delivery speed radio group, plain COD payment card, compact total card, sticky `Confirm COD Order` button. |
| 9 | `circuitry_co._order_detail/code.html` (+ `images/image_1.png`) | `lib/features/order_detail/order_detail_screen.dart` (`/order/:id`) | Contextual header with order code & status badge, item summary card, vertical delivery timeline, GST Tax Invoice (PDF) download card, Return/Warranty Claim & WhatsApp Support buttons. |
| 10 | `circuitry_co._filter_sort_sheet/code.html` | `lib/features/explore/filter_sort_sheet.dart` | Bottom sheet with Reset + Close header, Sort By pills, Max Price slider, Brand chips, In-Stock toggle switch, Key Specs pills, sticky results CTA. |
| 11 | `circuitry_co._lazy_login_sheet/code.html` | `lib/features/auth/lazy_login_sheet.dart` | Bottom sheet with phone input + Send OTP button, OTP digit boxes, Verify & Continue CTA, Terms & Privacy Policy link. |
| 12 | `circuitry_co._legal_policy_sheet/code.html` | `lib/features/settings/legal_policy_sheet.dart` | Bottom sheet with tabbed policy viewer (`Returns`, `Warranty`, `Privacy`, `Terms`) and `Done` footer CTA. |

---

## 2. Missing Screens, States & Production Flows

1. **Startup Force-Update Gate (`/force-update`):** Completely absent in Stitch. Must compare `PackageInfo.fromPlatform().version` against `app_settings.min_supported_version` on startup and block navigation with an `"Update on Play Store"` CTA when outdated.
2. **Checkout ₹200 Token Advance, UPI Intent, QR Fallback & Proof Gate:** `checkout/code.html` only supports plain full COD (`$145.78`). Missing:
   - Price breakdown deducting `₹200` Token Advance (`Adjusted in Final Bill`) and computing Remaining Cash on Delivery (`COD Balance`).
   - Primary `Pay ₹200 via UPI App` CTA launching `upi://pay?pa=...&pn=...&am=200&cu=INR` via `url_launcher`.
   - Collapsible `"Paying from another phone? Show QR Code"` panel rendering `app_settings.upi_qr_image_url`.
   - Proof Gate requiring either a compressed payment screenshot (`flutter_image_compress`) **or** a 12-digit numeric UTR (`^\d{12}$`) before enabling `Confirm Order Request`.
   - Editable `customer_name`, `phone`, and `pincode` validation against serviceable pincodes.
3. **Post-Submit Confirmation View (Checkout & Service Booking):** `checkout/code.html` only flashes button text for `1.6s`, and `services/code.html` links directly to `LazyLoginSheet` without submitting. Both flows require a dedicated confirmation view showing the generated `order_code`/`booking_code`, shop-hours-aware message (`"Request Received — we will verify and call you within 15 minutes"` inside `AppConfig.shopHours`, or next-day opening time outside hours), and a 1-tap WhatsApp support button.
4. **Services Customer Contact & Address Fields:** `services/code.html` collects device, issue, photo, and slot, but omits `customer_name`, `phone`, `address`, and `pincode` required by the `service_bookings` schema.
5. **Settings, Real Delete Account & Indian Consumer Protection Disclosures:**
   - `orders/code.html` `#settings-modal` only changes button text to `"Confirm Deletion?"` with no dialog, API call, or local storage wipe.
   - Missing Sign Out action, external HTTPS links (`AppConfig.legalUrls`), and mandatory Indian Consumer Protection (E-Commerce) Rules, 2020 fields (`legalBusinessName`, `registeredAddress`, `gstin`, `grievanceOfficerName`, `grievanceOfficerEmail`, `grievanceOfficerPhone`).
6. **Loading Skeletons, Error/Retry, Offline & Empty States:**
   - `/explore`: missing skeleton grid cards, empty search/filter state, network error + retry, and offline cached-catalog banner.
   - `/services`: missing image compression feedback, submission spinner, and error banner.
   - `/orders`: missing logged-out state with `"Sign In with Phone"` CTA, empty states for both `Product Orders` and `Repair Bookings`, and pull-to-refresh.
   - `/product/:id`: missing `Country of Origin` field, out-of-stock guard (`!inStock || stockQty == 0`), and not-found/loading states.
   - `/order/:id`: missing Repair Booking detail layout variant, conditional GST invoice button (hidden/disabled when `invoice_pdf_url` is null), and 1-tap `tel:` Call button alongside WhatsApp.
7. **OTP Session Persistence, Reviewer Bypass & Image Compression Pipeline:** Missing `SharedPreferences` auth persistence, `is_blocked` user guard, Play Store reviewer phone/static OTP (`9999999999` / `123456`), and `image_picker` + `flutter_image_compress` (`<= 500 KB`) multipart upload to Directus `/files`.

---

## 3. Hardcoded Dummy Data, Currency Mismatches, Branding Leaks & Bugs

| Defect Category | Findings in Stitch `code.html` Files | Remediation in Flutter |
|---|---|---|
| **Currency Mismatch (`$` vs `₹`)** | All screens hardcode USD (`$89.99`, `$139.00`, `$44.99`, `$279.00`, `$145.78`, `$19.00`, `$15.00`, `$49` free shipping, `$20–$400` price slider, `8%` US sales tax). | Format all prices in INR (`₹`) via `Formatters.inr()`, convert catalog/slider/visiting-charge values to INR, remove US tax logic, and enforce `₹200` token advance. |
| **Branding Leaks** | `"Circuitry & Co."` is hardcoded in every `<title>`, header, footer, and `legal_policy_sheet`; `RRSOLUTIONS LOGO.png` leaks `"RR Solutions"`. | Centralize all brand strings, logo path, support contacts, UPI ID, and legal copy in `AppConfig` (`lib/core/config/app_config.dart`). |
| **US Locale Dummy Data** | US addresses (`742 Evergreen Terrace, Apt 4B, Austin, TX 78701`, `1180 Industrial Blvd, Suite 200, Austin, TX 78745`), `"Austin Sorting Facility"`, `+1 512-555-0194`, `78701`, `"Alex Rivera"`, `"Marcus V."`, `#CC-84920`. | Use `+91` 10-digit Indian phone validation, 6-digit pincode checks against `app_settings.serviceable_pincodes` (`462001`, `462003`, `462016`), and CMS-backed records. |
| **Shop Hours Mismatch** | `home/code.html` displays `BENCH OPEN 9–8` and `orders/code.html` displays `9am–8pm` instead of `10:00 AM - 8:00 PM`. | Route shop hours through `AppConfig.shopHours` overridden by `app_settings.shop_open_time` / `shop_close_time`. |
| **4-Digit vs 6-Digit OTP** | `lazy_login_sheet/code.html` uses `+1` prefix and 4 single-character OTP boxes (`4 8 2 •`). | Use `+91` prefix, 10-digit Indian mobile validation, and 6-digit OTP verification. |
| **Embedded Base64 Image Bloat** | `home/code.html` (`1.31 MB`), `cart/code.html` (`1.30 MB`), and `product_detail/code.html` (`1.49 MB`) inline massive base64 PNG strings. | Load WebP network URLs with `CachedNetworkImage`, shimmer/skeleton placeholders, and graceful error fallbacks. |
| **Touch Target Violations (< 48dp)** | `w-9 h-9` (36px) header icon buttons, `w-8 h-8` (32px) sheet close buttons and cart `-`/`+`/remove buttons, compact `+ Add` and `Edit` links. | Enforce minimum `48x48` dp interactive hit areas via `AppTheme` (`minimumSize: Size(48, 48)`, `MaterialTapTargetSize.padded`). |
| **Navigation & Logic Bugs** | 1. `cart/code.html` "Proceed to Checkout" always routes to `LazyLoginSheet` instead of `/checkout` (violating lazy-login rules).<br>2. `home/code.html` product cards are unlinked (`button` only); header Cart icon has no navigation; Repair Bench `"Book Repair"` only mutates text instead of navigating to `/services`.<br>3. `orders/code.html` places `Past Orders`, `Saved Addresses`, and `Support` outside `#panel-products`, leaving them visible when `Repair Bookings` is selected.<br>4. `orders/code.html` 4-step progress bar (`Ordered`, `Packed`, `In Transit`, `Delivered`) omits `pending_call`, `confirmed_paid`, `out_for_delivery`, and `cancelled`.<br>5. `filter_sort_sheet/code.html` JS allows multi-selecting `Sort By` pills and `Reset` has no listener.<br>6. `product_detail/code.html` hardcodes `/ 3` gallery count and labels the primary CTA `Buy Now` instead of `Order Now`.<br>7. Fixed `min-h-[884px]` wrappers and unguarded card heights risk overflow at large text scale. | Implement `go_router` `StatefulShellRoute.indexedStack` for the 4 tabs + root stack routes, trigger `LazyLoginSheet` strictly per spec, isolate `Product Orders` and `Repair Bookings` tab views, align 6 order statuses and 4 booking statuses, make sort single-select with working reset, compute gallery length dynamically, rename CTA to `Order Now`, and use `SafeArea` + responsive `LayoutBuilder`. |

---

## 4. Clean Flutter Folder Structure (Workspace Root)

```text
c:\Users\vaibh\Downloads\stitch_electronics_e_commerce_homepage\
├── stitch_electronics_e_commerce_homepage\   # PRESERVED INTACT (Stitch reference only)
├── docs\
│   └── STEP1_AUDIT.md
├── backend\
│   ├── README.md
│   ├── supabase_directus_schema.sql
│   └── directus\
│       ├── collections.json
│       ├── roles_permissions.json
│       └── flows_fcm_webhook.json
├── assets\
│   └── images\
│       └── logo_placeholder.png
├── android\                                  # Target API 36, 16 KB ELF page-size compliant
├── lib\
│   ├── main.dart
│   ├── core\
│   │   ├── config\app_config.dart
│   │   ├── theme\app_theme.dart
│   │   ├── router\app_router.dart
│   │   └── utils\formatters.dart
│   ├── data\
│   │   ├── models\
│   │   │   ├── app_settings.dart
│   │   │   ├── app_user.dart
│   │   │   ├── cart_item.dart
│   │   │   ├── order.dart
│   │   │   ├── product.dart
│   │   │   └── service_booking.dart
│   │   ├── services\
│   │   │   ├── cms_api_client.dart
│   │   │   ├── image_compression_service.dart
│   │   │   ├── local_storage_service.dart
│   │   │   └── push_notification_service.dart
│   │   └── providers\
│   │       ├── app_providers.dart
│   │       ├── auth_provider.dart
│   │       ├── cart_provider.dart
│   │       ├── orders_provider.dart
│   │       └── products_provider.dart
│   └── features\
│       ├── shared\widgets\
│       ├── force_update\force_update_screen.dart
│       ├── auth\lazy_login_sheet.dart
│       ├── explore\
│       │   ├── explore_screen.dart
│       │   └── filter_sort_sheet.dart
│       ├── services\services_screen.dart
│       ├── cart\cart_screen.dart
│       ├── orders\orders_screen.dart
│       ├── settings\
│       │   ├── settings_sheet.dart
│       │   └── legal_policy_sheet.dart
│       ├── product_detail\product_detail_screen.dart
│       ├── checkout\
│       │   ├── checkout_screen.dart
│       │   └── order_confirmation_view.dart
│       └── order_detail\order_detail_screen.dart
├── test\
│   ├── unit\
│   └── widget\
├── pubspec.yaml
└── analysis_options.yaml
```
