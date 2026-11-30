-- Run in Supabase SQL Editor as project administrator.
-- Replace the UUID below with the existing administrator's Auth user UUID before running.
begin;
create table public.catalog_admins (user_id uuid primary key references auth.users(id));
alter table public.catalog_admins enable row level security;
create policy "Read own admin membership" on public.catalog_admins for select to authenticated using (user_id = auth.uid());
-- Administrator membership must be inserted separately by project owner.
create table public.catalogs (
 id uuid primary key default gen_random_uuid(),
 title text not null check (length(title) between 1 and 200),
 category text not null,
 description text not null default '',
 pdf_path text not null,
 cover_path text,
 published boolean not null default false,
 created_at timestamptz not null default now()
);
alter table public.catalogs enable row level security;
create policy "Published catalogs" on public.catalogs for select to anon, authenticated using (published);
create policy "Catalog admin management" on public.catalogs for all to authenticated
 using (exists (select 1 from public.catalog_admins where user_id = auth.uid()))
 with check (exists (select 1 from public.catalog_admins where user_id = auth.uid()));
create table public.catalog_requests (
 id uuid primary key default gen_random_uuid(),
 catalog_id uuid not null references public.catalogs(id),
 customer_name text not null check (length(customer_name) between 1 and 200),
 contact text not null check (length(contact) between 1 and 300),
 items text not null check (length(items) between 1 and 5000),
 created_at timestamptz not null default now(),
 status text not null default 'new' check (status in ('new','reviewing','confirmed','closed'))
);
alter table public.catalog_requests enable row level security;
create policy "Admin request read" on public.catalog_requests for select to authenticated using (exists (select 1 from public.catalog_admins where user_id = auth.uid()));
create policy "Admin request update" on public.catalog_requests for update to authenticated using (exists (select 1 from public.catalog_admins where user_id = auth.uid())) with check (exists (select 1 from public.catalog_admins where user_id = auth.uid()));
-- Public submissions require a rate-limited server endpoint; do not grant anonymous direct insert.
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types) values ('catalogs','catalogs',false,52428800,array['application/pdf','image/jpeg','image/png','image/webp']);
create policy "Catalog admin files" on storage.objects for all to authenticated
 using (bucket_id='catalogs' and exists (select 1 from public.catalog_admins where user_id=auth.uid()))
 with check (bucket_id='catalogs' and exists (select 1 from public.catalog_admins where user_id=auth.uid()));
create policy "Published catalog files" on storage.objects for select to anon, authenticated using (bucket_id='catalogs' and exists (select 1 from public.catalogs c where c.published and (c.pdf_path=storage.objects.name or c.cover_path=storage.objects.name)));
commit;
-- After verifying Auth user UUID, project owner must insert it into public.catalog_admins.
