# HostelHub v2 — Hostel & PG discovery platform

A responsive React + Vite application for discovering hostels and PG accommodation in Hyderabad. It includes customer discovery, authentication, saved properties, visit/booking enquiries, owner onboarding and property management, admin moderation, Supabase/PostgreSQL schema, and property photo uploads.

## Included functionality

### Customer
- Email/password sign-up and login through Supabase Auth.
- Search by hostel name/locality; filter by locality, accommodation category, budget, food and AC; sort by rent/rating.
- Property details with monthly rent, security deposit, facilities, rules and verification status.
- Wishlist stored in Supabase for signed-in users (browser storage in preview mode).
- Visit requests and booking enquiries; customers can see their own requests in the account view.

### Property owner
- Owner application form. New accounts are seekers by default; an admin must approve owner applications and the application assigns the owner role.
- Create and edit hostel listings, set room-sharing type, pricing, amenities and availability, and upload multiple JPG/PNG/WebP images (5 MB each).
- Owner dashboard and customer enquiry handling.
- New/edited listings return to pending verification. Owners cannot self-approve listings.

### Administrator
- Admin listing review and approve/reject controls.
- Owner application review and owner-role assignment.
- Admin privileges must be bootstrapped by a trusted person through Supabase SQL Editor.

### Demo mode
Without Supabase environment variables, the site opens with sample Hyderabad listings so the UI can be reviewed. Demo listings, photos, ratings and statuses are illustrative and are not real or verified properties. Demo mode does not create accounts or sync data between devices.

## Requirements
- Node.js 20 or newer (Node 22 recommended)
- npm
- A Supabase project for real accounts, shared listings, image uploads and enquiry workflows

## 1. Run locally

```bash
unzip hostelhub-v2.zip
cd hostelhub
npm install
cp .env.example .env
npm run dev
```

Open the local URL printed by Vite (normally `http://localhost:5173`). Without Supabase values, the app stays in demo preview mode.

## 2. Configure Supabase

1. Create a new Supabase project.
2. Open **SQL Editor** and run `supabase/schema.sql` once on the new project. The schema creates tables, triggers, Row Level Security policies and a public `hostel-photos` Storage bucket with owner-folder upload restrictions.
3. In **Authentication → Providers**, enable Email. Decide whether to require email confirmation (recommended for production).
4. In **Authentication → URL Configuration**, set the Site URL to your local URL during development and add the eventual production URL to Redirect URLs.
5. In **Project Settings → API**, copy the Project URL and the publishable/anon client key.
6. Add those values to `.env`:

```env
VITE_SUPABASE_URL=https://YOUR_PROJECT.supabase.co
VITE_SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_OR_ANON_KEY
```

7. Restart `npm run dev` after changing `.env`.

**Never put the Supabase `service_role` secret in this React app, `.env` variables prefixed with `VITE_`, GitHub, or a public repository.** The browser must use only the publishable/anon key; database access is constrained by RLS.

## 3. Create the first administrator

1. Start the app with Supabase configured.
2. Sign up using the email address that will own the platform.
3. Confirm the email if confirmation is enabled, then sign in once.
4. In Supabase **SQL Editor**, run the following after replacing the email:

```sql
update public.profiles
set role = 'admin'
where id = (
  select id from auth.users where email = 'YOUR_ADMIN_EMAIL'
);
```

5. Sign out and sign in again. The Admin panel should now appear.

Keep admin access limited. Do not make public signup automatically assign owner or admin roles.

## 4. Owner onboarding

1. A hostel owner signs up as a normal customer account.
2. They choose **List your property**, complete the owner application and submit it.
3. An admin reviews the application in **Admin panel → Owner applications** and approves/rejects it.
4. Once approved, the user's role becomes `owner`; they can sign in and use the owner dashboard.
5. Owner-created or edited properties remain pending until an admin approves them.

## 5. Deploy the frontend

This is a Vite single-page frontend and can be deployed to a static hosting provider such as Vercel, Netlify or Cloudflare Pages.

- Build command: `npm run build`
- Output directory: `dist`
- Add `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` in the hosting provider's environment-variable settings.
- Add your deployed site URL to Supabase Authentication URL Configuration.
- Configure SPA fallback/rewrites to serve `index.html` for application routes if routes are added later.

The frontend is not deployed automatically by this ZIP. You must create/configure the Supabase project and hosting account, set environment variables, and publish the build.

## Security and operational notes

- RLS is enabled on application tables. Review the SQL policies with test accounts for seeker, owner and admin before launch.
- Admin role is assigned manually by a trusted operator. Owner role is granted through the admin-reviewed application workflow.
- Public listing queries show only active, admin-approved hostels. Owners can see their own pending listings.
- Owners cannot modify their own verification status. Editing a listing returns it to pending review.
- Photo uploads are restricted to the authenticated owner's own storage folder and supported image formats; maximum 5 MB per image.
- Enquiries are requests only. No payment is collected and no bed is automatically reserved.
- This project does not currently integrate payment gateways, SMS/WhatsApp notifications, Google Maps/geocoding, identity-document verification, automated fraud detection, or a legal/privacy compliance workflow. These must be designed and tested before commercial launch.
- Add a privacy policy, terms of service, support contact, data-retention/deletion process and moderation procedures before accepting real users.
- Do not publish demo listings as genuine properties. Replace them with owner-submitted information and verify it in person/documentation.

## Verification performed for this handoff

The JavaScript/JSX files were parsed with the TypeScript compiler in no-emit mode. A full Vite production build could not be completed in the authoring environment because package installation did not finish. Run `npm install` and `npm run build` locally; resolve any dependency or build errors before deployment.
