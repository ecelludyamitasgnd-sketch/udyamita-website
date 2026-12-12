# Udyamita website
Static site (no build). Render Static Site: build command empty, publish directory `.`
1. Run `supabase/schema.sql` in Supabase SQL Editor.
2. Put Project URL + anon key in `assets/js/app.js` (never the service_role key).
3. Supabase Auth, URL Configuration: set Site URL and Redirect URLs to your Render link.
4. Sign up once, then run: `update profiles set role='core' where email='YOUR_EMAIL';`
Full plan: PLAN.md
