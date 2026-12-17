# Deployment checklist

1. Apply the SQL migration in Supabase.
2. Create a staff user in Supabase Auth and promote the cashier profile to admin using the SQL in README.
3. Add the Supabase URL and anon key to Vercel project environment variables.
4. Deploy the main branch.
5. Test one dine-in QR and the pickup QR on separate phones.
6. Confirm the cashier receives a live order and can update status and mark payment paid.
7. Enable browser notifications and sound on the cashier tablet.
8. Add menu items, product photos, categories and offers from the admin dashboard.
