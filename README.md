# Tawook Basha QR Ordering

Next.js 15 + Supabase ordering and cashier dashboard.

## Setup
1. Create a Supabase project.
2. Run \`supabase/migrations/0001_initial.sql\` in Supabase SQL Editor.
3. Copy \`.env.example\` to \`.env.local\` and set the Supabase project URL and anon key.
4. Run \`npm install\` then \`npm run dev\`.
5. Create a cashier user in Supabase Authentication. After the user signs in once, promote the profile:
   \`\`\`sql
   update public.profiles set role='admin' where email='CASHIER_EMAIL';
   \`\`\`
6. Add categories and products in /admin.

## QR URLs
- Table 1: \`https://YOUR-DOMAIN/order?type=dine_in&table=1\`
- Table 2: \`https://YOUR-DOMAIN/order?type=dine_in&table=2\`
- Pickup: \`https://YOUR-DOMAIN/order?type=pickup\`

Generate one QR per table, changing the table number. QR codes contain no secrets.

## Deploy
Import this repo into Vercel and add \`NEXT_PUBLIC_SUPABASE_URL\` and \`NEXT_PUBLIC_SUPABASE_ANON_KEY\`. Apply the migration before opening orders. Never expose the Supabase service-role key in browser code.

## Operations
Orders are paid at the restaurant; cashier manually marks payment paid. Realtime alerts need cashier to enable sound once due to browser autoplay restrictions. Add the direct Google review URL in \`lib/config.ts\` when available.


## Passwordless staff QR access
- Run migrations `0002_staff_qr_pairing.sql` and `0003_permanent_staff_qr.sql` after `0001_initial.sql`.
- Enable Anonymous Sign-Ins in Supabase Authentication settings.
- An administrator opens `/admin` → **Staff QR access** and generates separate QR codes for cashier and kitchen. Each code is permanent and reusable until the administrator regenerates it.
- Scan each QR once on the intended device. The device stays paired in its browser session; no username or password is required.
- Generate a replacement QR when adding or replacing a terminal. A paired device can be disconnected with the sign-out button.
- Cashier and kitchen QR roles are separate. Only an admin can issue QR codes; cashier devices cannot issue codes or administer staff profiles.
- New orders appear through Supabase Realtime. Kitchen staff tap **Ready to serve** and cashier status updates automatically. Enable sound once on each device because browsers require a user interaction before audio alerts.
- Only the administrator uses the password login at `/admin/login`; cashier and kitchen staff use their QR codes without usernames or passwords.
