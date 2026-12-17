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


## Kitchen Display System (KDS)
- Open \`/kitchen/login\` on the kitchen tablet and sign in with a dedicated Supabase Auth user.
- Assign kitchen access after the user has signed in once:
  \`\`\`sql
  update public.profiles set role='kitchen' where email='KITCHEN_EMAIL';
  \`\`\`
- Admin accounts can also access \`/kitchen\`.
- New customer orders appear automatically in the kitchen queue through Supabase Realtime. Staff tap **Ready to serve** when preparation is complete; the cashier order status updates to Ready.
- Enable sound/notifications once on the kitchen tablet. Browsers require a user interaction before playing alert audio.
- Apply the updated migration before enabling kitchen accounts. If the original migration was already run, re-run the complete migration in Supabase SQL Editor; statements are designed to be repeatable.
