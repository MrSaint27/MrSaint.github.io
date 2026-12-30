# Mr Saint — Website + CRM package

This package contains the Mr Saint storefront, a private CRM dashboard, a Supabase PostgreSQL schema, and a secure order-submission Edge Function.

## What it does

- Customers submit orders from the storefront with their name, email and phone number.
- Product IDs, prices and totals are validated server-side; browser-submitted prices are never trusted.
- New orders and customer details are stored in Supabase PostgreSQL.
- The private dashboard shows order, customer and payment-transaction records.
- Admins can update order status.
- **No payment gateway is connected.** Orders are saved with `payment_status = not_connected`. The payment transaction table stays empty until a real transaction is verified or an admin records one.
- No card details, CVVs, PINs or banking credentials are collected or stored.

## Files

- `index.html` — public storefront with order-request checkout.
- `admin.html` — private CRM sign-in and dashboard.
- `supabase/schema.sql` — database tables, indexes and row-level security.
- `supabase/functions/create-order/index.ts` — server-side order endpoint.
- `supabase/config.toml` — Supabase CLI function configuration.

## 1. Create the Supabase project

1. Create a project at https://supabase.com.
2. Open **Project Settings → API** and copy the Project URL and anon/public key.
3. In `index.html`, replace:
   - `YOUR_SUPABASE_PROJECT_URL`
   - `YOUR_SUPABASE_ANON_KEY`
4. In `admin.html`, replace the same two placeholders.
5. Never put the `service_role` key in either HTML file or in GitHub.

## 2. Create the database

1. Open the Supabase **SQL Editor**.
2. Paste and run all of `supabase/schema.sql`.
3. In Supabase **Authentication → Users**, create an admin user with an email and password.
4. Copy that user's UUID.
5. Run this SQL, replacing the UUID:

```sql
insert into public.admin_users (user_id)
values ('PASTE-AUTH-USER-UUID-HERE');
```

Only users listed in `admin_users` can read CRM customer, order and transaction data through the dashboard's row-level security policies. Keep admin credentials private and enable MFA where available.

## 3. Deploy the order API

Install the Supabase CLI and sign in, then from this folder:

```bash
supabase link --project-ref YOUR_PROJECT_REF
supabase secrets set SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
supabase secrets set SUPABASE_SERVICE_ROLE_KEY=YOUR_SERVICE_ROLE_KEY
supabase functions deploy create-order
```

The service-role key is a server secret. Never commit it to this repository. The function validates customer data and recalculates prices from its server-side catalogue.

## 4. Deploy the storefront and dashboard

For GitHub Pages:
1. Upload `index.html`, `admin.html`, and the `README.md` to the repository root. Keep the `supabase/` directory in the repository for backend source and schema.
2. Enable **Settings → Pages → Deploy from a branch → main → /(root)**.
3. Your public store will be at the repository's Pages URL.
4. The CRM is at `https://YOUR-PAGES-DOMAIN/admin.html`.

The dashboard is not linked in the public storefront navigation. Share its URL only with administrators. The Supabase authentication and RLS policies protect the data; an unlisted URL alone is not security.

## Important launch checks

- Replace both project URL and anon-key placeholders before testing.
- Create at least one admin user and add their UUID to `admin_users`.
- Test an order using a small test cart, then confirm it appears in the dashboard.
- Verify unauthorised signed-out users cannot query customer or order tables.
- The current catalogue is server-side and contains the four fixed-price products visible on the site. If you change prices/products, update both the storefront display and `catalog` in the Edge Function.
- The storefront order form collects customer contact details. Add a privacy notice and publish a POPIA-compliant privacy policy before accepting real customer information. Restrict access and retention to what your business needs.
- Add abuse protection/rate limiting and a spam challenge to the public order endpoint before promoting the store widely.
- Payment integration is intentionally disabled. Do not mark an order paid unless you have independently verified the transaction.

## Troubleshooting

- **Order system is not connected:** project URL or anon key placeholders are still present.
- **Order submission fails:** check that the Edge Function is deployed, its secrets are set, and the schema SQL has run.
- **Dashboard shows permission errors:** confirm the admin user's UUID is present in `public.admin_users` and the user is signed in.
