# HostelHub go-live checklist

## Before development testing
- [ ] Install Node.js 20+ and npm.
- [ ] Create a fresh Supabase project.
- [ ] Run `supabase/schema.sql` once.
- [ ] Enable email/password auth and configure local redirect URL.
- [ ] Set `.env` with the Supabase project URL and publishable/anon key.
- [ ] Run `npm install` and `npm run dev`.
- [ ] Create a normal account and promote it to admin using the SQL in README.

## Test accounts and permissions
- [ ] Seeker: sign up, sign in, search/filter, save a listing, submit visit and booking enquiries.
- [ ] Owner applicant: submit owner application; confirm they cannot create a listing before approval.
- [ ] Admin: approve/reject owner application; verify owner role assignment.
- [ ] Owner: create a property, upload images, edit listing, inspect enquiries.
- [ ] Admin: approve/reject property; verify only approved active properties appear in public search.
- [ ] Owner: edit an approved listing; verify it returns to pending review.
- [ ] Confirm one user cannot read or edit another user's private wishlist or enquiries.
- [ ] Confirm an owner cannot change their own listing verification status or another owner's property.
- [ ] Confirm no service-role key is present in frontend files, environment variables prefixed with VITE_, or source control.

## Before public launch
- [ ] Replace all demo content with real owner-submitted listings and real photos.
- [ ] Independently verify owner identity, property address, safety, facilities, prices and availability.
- [ ] Add privacy policy, terms, refund/booking policy, support and grievance contact.
- [ ] Add production auth redirect URLs and secure domain/HTTPS.
- [ ] Set frontend hosting environment variables and deploy `dist/`.
- [ ] Test the production URL with seeker, owner and admin accounts.
- [ ] Set up backups, error monitoring, audit logging and an incident response process.
- [ ] Decide whether to add payment, messaging, maps and identity verification; none are enabled in this version.
