-- HostelHub production-oriented starter schema for Supabase/PostgreSQL.
-- Run in Supabase SQL Editor on a NEW project. Review before production use.
create extension if not exists pgcrypto;

do $$ begin create type public.app_role as enum ('seeker','owner','admin'); exception when duplicate_object then null; end $$;
do $$ begin create type public.request_status as enum ('pending','approved','rejected','cancelled','completed'); exception when duplicate_object then null; end $$;
do $$ begin create type public.verification_status as enum ('pending','approved','rejected'); exception when duplicate_object then null; end $$;

create table if not exists public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 full_name text not null default '', phone text,
 role public.app_role not null default 'seeker', created_at timestamptz not null default now()
);
create table if not exists public.hostels (
 id uuid primary key default gen_random_uuid(), owner_id uuid not null references public.profiles(id) on delete cascade,
 name text not null, description text not null default '', city text not null default 'Hyderabad', area text not null, address text,
 gender_category text not null check(gender_category in ('Boys','Girls','Co-living')),
 monthly_rent integer not null check(monthly_rent>0), security_deposit integer not null default 0 check(security_deposit>=0),
 sharing_type text not null default 'Double' check(sharing_type in ('Single','Double','Triple','Four sharing')),
 food_available boolean not null default false, ac_available boolean not null default false,
 amenities text[] not null default '{}', rules text, contact_phone text,
 available_beds integer not null default 0 check(available_beds>=0),
 verification_status public.verification_status not null default 'pending', is_active boolean not null default true,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.owner_applications (
 id uuid primary key default gen_random_uuid(), applicant_id uuid not null references public.profiles(id) on delete cascade,
 business_name text not null, phone text not null, details text, status text not null default 'pending' check(status in ('pending','approved','rejected')),
 created_at timestamptz not null default now(), unique(applicant_id)
);
create table if not exists public.hostel_images (
 id uuid primary key default gen_random_uuid(), hostel_id uuid not null references public.hostels(id) on delete cascade,
 image_url text not null, sort_order integer not null default 0, created_at timestamptz not null default now()
);
create table if not exists public.room_types (
 id uuid primary key default gen_random_uuid(), hostel_id uuid not null references public.hostels(id) on delete cascade,
 sharing_type text not null check(sharing_type in ('Single','Double','Triple','Four sharing')),
 monthly_rent integer not null check(monthly_rent>0), available_beds integer not null default 0 check(available_beds>=0)
);
create table if not exists public.visit_requests (
 id uuid primary key default gen_random_uuid(), hostel_id uuid not null references public.hostels(id) on delete cascade,
 seeker_id uuid not null references public.profiles(id) on delete cascade, preferred_date date, message text,
 status public.request_status not null default 'pending', created_at timestamptz not null default now()
);
create table if not exists public.booking_requests (
 id uuid primary key default gen_random_uuid(), hostel_id uuid not null references public.hostels(id) on delete cascade,
 seeker_id uuid not null references public.profiles(id) on delete cascade, room_type_id uuid references public.room_types(id) on delete set null,
 move_in_date date, message text, status public.request_status not null default 'pending', created_at timestamptz not null default now()
);
create table if not exists public.wishlists (
 seeker_id uuid not null references public.profiles(id) on delete cascade,
 hostel_id uuid not null references public.hostels(id) on delete cascade, created_at timestamptz not null default now(),
 primary key(seeker_id,hostel_id)
);
create table if not exists public.reviews (
 id uuid primary key default gen_random_uuid(), hostel_id uuid not null references public.hostels(id) on delete cascade,
 seeker_id uuid not null references public.profiles(id) on delete cascade,
 rating integer not null check(rating between 1 and 5), review_text text, created_at timestamptz not null default now(),
 unique(hostel_id,seeker_id)
);
create table if not exists public.reports (
 id uuid primary key default gen_random_uuid(), hostel_id uuid not null references public.hostels(id) on delete cascade,
 reporter_id uuid not null references public.profiles(id) on delete cascade, reason text not null, details text,
 status text not null default 'open', created_at timestamptz not null default now()
);
create table if not exists public.notifications (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade,
 title text not null, body text, read_at timestamptz, created_at timestamptz not null default now()
);

-- Role helper: role is assigned by trusted admin workflow, never from signup metadata.
create or replace function public.current_role() returns public.app_role
language sql stable security definer set search_path=public
as $$ select role from public.profiles where id=auth.uid() $$;
revoke all on function public.current_role() from public;
grant execute on function public.current_role() to anon, authenticated;

-- Prevent users from changing their own role through profile updates.
create or replace function public.protect_profile_role() returns trigger
language plpgsql security definer set search_path=public
as $$ begin
 if auth.uid() is not null and new.role is distinct from old.role and public.current_role() <> 'admin' then
   raise exception 'Only an administrator can change account roles';
 end if;
 return new;
end $$;
drop trigger if exists protect_profile_role_trigger on public.profiles;
create trigger protect_profile_role_trigger before update on public.profiles for each row execute function public.protect_profile_role();

-- New accounts always receive the seeker role. Owner/admin privileges require trusted admin action.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path=public
as $$ begin
 insert into public.profiles(id,full_name,phone,role)
 values(new.id,coalesce(new.raw_user_meta_data->>'full_name',''),new.raw_user_meta_data->>'phone','seeker')
 on conflict(id) do nothing;
 return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();

-- Prevent owner from changing moderation status or owner_id on their own listing.
create or replace function public.protect_hostel_moderation() returns trigger
language plpgsql security definer set search_path=public
as $$ begin
 if auth.uid() is not null and public.current_role() <> 'admin' then
   if new.owner_id is distinct from old.owner_id or new.verification_status is distinct from old.verification_status then
     raise exception 'Only administrators can change listing ownership or verification status';
   end if;
   new.verification_status='pending';
 end if;
 new.updated_at=now(); return new;
end $$;
drop trigger if exists protect_hostel_moderation_trigger on public.hostels;
create trigger protect_hostel_moderation_trigger before update on public.hostels for each row execute function public.protect_hostel_moderation();

alter table public.profiles enable row level security;
alter table public.hostels enable row level security;
alter table public.owner_applications enable row level security;
alter table public.hostel_images enable row level security;
alter table public.room_types enable row level security;
alter table public.visit_requests enable row level security;
alter table public.booking_requests enable row level security;
alter table public.wishlists enable row level security;
alter table public.reviews enable row level security;
alter table public.reports enable row level security;
alter table public.notifications enable row level security;

drop policy if exists profiles_read on public.profiles;
create policy profiles_read on public.profiles for select to authenticated using(id=auth.uid() or public.current_role()='admin' or exists(select 1 from public.visit_requests vr join public.hostels h on h.id=vr.hostel_id where vr.seeker_id=profiles.id and h.owner_id=auth.uid()));
drop policy if exists profiles_update_self on public.profiles;
create policy profiles_update_self on public.profiles for update to authenticated using(id=auth.uid() or public.current_role()='admin') with check(id=auth.uid() or public.current_role()='admin');

create policy hostels_public_read on public.hostels for select using((is_active=true and verification_status='approved') or owner_id=auth.uid() or public.current_role()='admin');
create policy hostels_owner_insert on public.hostels for insert to authenticated with check(owner_id=auth.uid() and public.current_role()='owner' and verification_status='pending');
create policy hostels_owner_update on public.hostels for update to authenticated using(owner_id=auth.uid() or public.current_role()='admin') with check(owner_id=auth.uid() or public.current_role()='admin');
create policy hostels_owner_delete on public.hostels for delete to authenticated using(owner_id=auth.uid() or public.current_role()='admin');

create policy owner_application_self_insert on public.owner_applications for insert to authenticated with check(applicant_id=auth.uid() and public.current_role()='seeker');
create policy owner_application_self_read on public.owner_applications for select to authenticated using(applicant_id=auth.uid() or public.current_role()='admin');
create policy owner_application_admin_update on public.owner_applications for update to authenticated using(public.current_role()='admin') with check(public.current_role()='admin');
create policy images_read_visible on public.hostel_images for select using(exists(select 1 from public.hostels h where h.id=hostel_id and ((h.is_active and h.verification_status='approved') or h.owner_id=auth.uid() or public.current_role()='admin')));
create policy images_owner_manage on public.hostel_images for all to authenticated using(exists(select 1 from public.hostels h where h.id=hostel_id and (h.owner_id=auth.uid() or public.current_role()='admin'))) with check(exists(select 1 from public.hostels h where h.id=hostel_id and (h.owner_id=auth.uid() or public.current_role()='admin')));
create policy room_types_read_visible on public.room_types for select using(exists(select 1 from public.hostels h where h.id=hostel_id and ((h.is_active and h.verification_status='approved') or h.owner_id=auth.uid() or public.current_role()='admin')));
create policy room_types_owner_manage on public.room_types for all to authenticated using(exists(select 1 from public.hostels h where h.id=hostel_id and (h.owner_id=auth.uid() or public.current_role()='admin'))) with check(exists(select 1 from public.hostels h where h.id=hostel_id and (h.owner_id=auth.uid() or public.current_role()='admin')));

create policy visit_insert_self on public.visit_requests for insert to authenticated with check(seeker_id=auth.uid() and public.current_role()='seeker');
create policy visit_read_participant on public.visit_requests for select to authenticated using(seeker_id=auth.uid() or exists(select 1 from public.hostels h where h.id=hostel_id and h.owner_id=auth.uid()) or public.current_role()='admin');
create policy visit_owner_update on public.visit_requests for update to authenticated using(exists(select 1 from public.hostels h where h.id=hostel_id and h.owner_id=auth.uid()) or public.current_role()='admin') with check(exists(select 1 from public.hostels h where h.id=hostel_id and h.owner_id=auth.uid()) or public.current_role()='admin');
create policy booking_insert_self on public.booking_requests for insert to authenticated with check(seeker_id=auth.uid() and public.current_role()='seeker');
create policy booking_read_participant on public.booking_requests for select to authenticated using(seeker_id=auth.uid() or exists(select 1 from public.hostels h where h.id=hostel_id and h.owner_id=auth.uid()) or public.current_role()='admin');
create policy booking_owner_update on public.booking_requests for update to authenticated using(exists(select 1 from public.hostels h where h.id=hostel_id and h.owner_id=auth.uid()) or public.current_role()='admin') with check(exists(select 1 from public.hostels h where h.id=hostel_id and h.owner_id=auth.uid()) or public.current_role()='admin');
create policy wishlist_self_all on public.wishlists for all to authenticated using(seeker_id=auth.uid()) with check(seeker_id=auth.uid());
create policy reviews_public_read on public.reviews for select using(true);
create policy reviews_self_insert on public.reviews for insert to authenticated with check(seeker_id=auth.uid() and public.current_role()='seeker');
create policy reviews_self_or_admin_delete on public.reviews for delete to authenticated using(seeker_id=auth.uid() or public.current_role()='admin');
create policy reports_read_self_admin on public.reports for select to authenticated using(reporter_id=auth.uid() or public.current_role()='admin');
create policy reports_insert_self on public.reports for insert to authenticated with check(reporter_id=auth.uid());
create policy reports_admin_update on public.reports for update to authenticated using(public.current_role()='admin') with check(public.current_role()='admin');
create policy notifications_read_self on public.notifications for select to authenticated using(user_id=auth.uid() or public.current_role()='admin');
create policy notifications_update_self on public.notifications for update to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());

-- Storage bucket and policies for owner-uploaded property photos.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('hostel-photos','hostel-photos',true,5242880,array['image/jpeg','image/png','image/webp'])
on conflict(id) do nothing;
drop policy if exists hostel_photos_public_read on storage.objects;
create policy hostel_photos_public_read on storage.objects for select using(bucket_id='hostel-photos');
drop policy if exists hostel_photos_owner_insert on storage.objects;
create policy hostel_photos_owner_insert on storage.objects for insert to authenticated
with check(bucket_id='hostel-photos' and (storage.foldername(name))[1]=auth.uid()::text and public.current_role()='owner');
drop policy if exists hostel_photos_owner_delete on storage.objects;
create policy hostel_photos_owner_delete on storage.objects for delete to authenticated
using(bucket_id='hostel-photos' and (storage.foldername(name))[1]=auth.uid()::text and public.current_role()='owner');
-- Do not put service-role credentials in the browser.

-- Request participants and property references are immutable after creation.
create or replace function public.protect_request_identity() returns trigger
language plpgsql security definer set search_path=public
as $$ begin
 if new.hostel_id is distinct from old.hostel_id or new.seeker_id is distinct from old.seeker_id then
   raise exception 'Request owner and property cannot be changed';
 end if;
 return new;
end $$;
drop trigger if exists protect_visit_request_identity on public.visit_requests;
create trigger protect_visit_request_identity before update on public.visit_requests for each row execute function public.protect_request_identity();
drop trigger if exists protect_booking_request_identity on public.booking_requests;
create trigger protect_booking_request_identity before update on public.booking_requests for each row execute function public.protect_request_identity();

-- First administrator: create your account, then run this manually in SQL Editor
-- after replacing the email. Never expose the SQL editor to application users.
-- update public.profiles set role='admin' where id=(select id from auth.users where email='YOUR_ADMIN_EMAIL');
