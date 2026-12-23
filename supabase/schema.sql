-- ============================================================================
-- Aura Fit Closet - Complete Supabase PostgreSQL Schema, RLS & Storage Setup
-- Run this script in the Supabase SQL Editor (idempotent / safe to re-run).
-- ============================================================================

create extension if not exists pgcrypto;

-- ─── Shared updated_at Trigger Function ──────────────────────────────────────

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ─── 1. User Profiles ────────────────────────────────────────────────────────

create table if not exists public.profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  full_name text not null default '',
  email text not null default '',
  city text not null default '',
  preferred_style text not null default 'Eastern',
  favorite_colors jsonb not null default '[]'::jsonb,
  photo_path text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.profiles add column if not exists photo_path text not null default '';
alter table public.profiles add column if not exists created_at timestamptz not null default now();
alter table public.profiles add column if not exists updated_at timestamptz not null default now();

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (user_id, full_name, email)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', ''),
    coalesce(new.email, '')
  )
  on conflict (user_id) do update
    set full_name = excluded.full_name,
        email = excluded.email,
        updated_at = now();
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();

-- ─── 2. User Preferences ─────────────────────────────────────────────────────

create table if not exists public.user_preferences (
  user_id uuid primary key references auth.users (id) on delete cascade,
  city text not null default '',
  temperature_unit text not null default 'C',
  use_current_location_weather boolean not null default false,
  updated_at timestamptz not null default now()
);

alter table public.user_preferences add column if not exists use_current_location_weather boolean not null default false;
alter table public.user_preferences add column if not exists updated_at timestamptz not null default now();

drop trigger if exists trg_user_preferences_updated_at on public.user_preferences;
create trigger trg_user_preferences_updated_at
  before update on public.user_preferences
  for each row execute function public.set_updated_at();

-- ─── 3. Login History ────────────────────────────────────────────────────────

create table if not exists public.login_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  logged_in_at timestamptz not null default now()
);

create index if not exists idx_login_history_user_time
  on public.login_history (user_id, logged_in_at desc);

-- ─── 4. Clothing Items (Personal Wardrobe) ───────────────────────────────────

create table if not exists public.clothing_items (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null,
  category text not null,
  category_id text not null default '',
  subcategory text not null default '',
  primary_color text not null,
  secondary_color text not null default '',
  season text not null default 'All',
  occasions jsonb not null default '[]'::jsonb,
  notes text not null default '',
  image_path text not null default '',
  image_url text not null default '',
  date_added timestamptz not null default now(),
  is_demo boolean not null default false,
  wear_count integer not null default 0,
  last_worn timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index if not exists idx_clothing_items_user_date
  on public.clothing_items (user_id, date_added desc);
create index if not exists idx_clothing_items_user_category
  on public.clothing_items (user_id, category);
alter table public.clothing_items add column if not exists category_id text not null default '';
create index if not exists idx_clothing_items_user_category_id
  on public.clothing_items (user_id, category_id);
create index if not exists idx_clothing_items_user_updated
  on public.clothing_items (user_id, updated_at desc);

drop trigger if exists trg_clothing_items_updated_at on public.clothing_items;
create trigger trg_clothing_items_updated_at
  before update on public.clothing_items
  for each row execute function public.set_updated_at();

-- ─── 5. Favorites (Catalog Outfits) ──────────────────────────────────────────

create table if not exists public.favorites (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  outfit_id text not null,
  is_demo boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (user_id, outfit_id)
);

create index if not exists idx_favorites_user
  on public.favorites (user_id, updated_at desc);

drop trigger if exists trg_favorites_updated_at on public.favorites;
create trigger trg_favorites_updated_at
  before update on public.favorites
  for each row execute function public.set_updated_at();

-- ─── 6. Saved Outfits (Mix & Match / Wardrobe Combinations) ──────────────────

create table if not exists public.saved_outfits (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null,
  occasion text not null default '',
  season text not null default 'All',
  clothing_item_ids jsonb not null default '[]'::jsonb,
  image_paths jsonb not null default '[]'::jsonb,
  notes text not null default '',
  is_favorite boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index if not exists idx_saved_outfits_user_created
  on public.saved_outfits (user_id, created_at desc);

drop trigger if exists trg_saved_outfits_updated_at on public.saved_outfits;
create trigger trg_saved_outfits_updated_at
  before update on public.saved_outfits
  for each row execute function public.set_updated_at();

-- ─── 7. Planned Outfits (Outfit Planner) ─────────────────────────────────────

create table if not exists public.planned_outfits (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  planned_date timestamptz not null,
  occasion text not null,
  season text not null default 'All',
  clothing_item_ids jsonb not null default '[]'::jsonb,
  catalog_outfit_id text not null default '',
  notes text not null default '',
  reminder_enabled boolean not null default false,
  reminder_time text not null default '08:00',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index if not exists idx_planned_outfits_user_date
  on public.planned_outfits (user_id, planned_date asc);

drop trigger if exists trg_planned_outfits_updated_at on public.planned_outfits;
create trigger trg_planned_outfits_updated_at
  before update on public.planned_outfits
  for each row execute function public.set_updated_at();

-- ─── 8. Outfit-Clothing Junction Table ───────────────────────────────────────

create table if not exists public.outfit_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  saved_outfit_id uuid references public.saved_outfits (id) on delete cascade,
  planned_outfit_id uuid references public.planned_outfits (id) on delete cascade,
  clothing_item_id uuid not null references public.clothing_items (id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint chk_outfit_items_parent check (
    (saved_outfit_id is not null and planned_outfit_id is null) or
    (saved_outfit_id is null and planned_outfit_id is not null)
  )
);

create unique index if not exists idx_outfit_items_saved_unique
  on public.outfit_items (saved_outfit_id, clothing_item_id)
  where saved_outfit_id is not null;

create unique index if not exists idx_outfit_items_planned_unique
  on public.outfit_items (planned_outfit_id, clothing_item_id)
  where planned_outfit_id is not null;

create index if not exists idx_outfit_items_user
  on public.outfit_items (user_id);

-- ─── 9. Wear History ─────────────────────────────────────────────────────────

create table if not exists public.wear_history (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null,
  image_path text not null default '',
  source text not null default 'catalog',
  source_id text not null default '',
  clothing_item_id uuid references public.clothing_items (id) on delete set null,
  worn_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index if not exists idx_wear_history_user_worn
  on public.wear_history (user_id, worn_at desc);

drop trigger if exists trg_wear_history_updated_at on public.wear_history;
create trigger trg_wear_history_updated_at
  before update on public.wear_history
  for each row execute function public.set_updated_at();

-- ─── Row Level Security & Grants ─────────────────────────────────────────────

alter table public.profiles enable row level security;
alter table public.user_preferences enable row level security;
alter table public.login_history enable row level security;
alter table public.clothing_items enable row level security;
alter table public.favorites enable row level security;
alter table public.saved_outfits enable row level security;
alter table public.planned_outfits enable row level security;
alter table public.outfit_items enable row level security;
alter table public.wear_history enable row level security;

grant select, insert, update, delete on public.profiles to authenticated;
grant select, insert, update, delete on public.user_preferences to authenticated;
grant select, insert, update, delete on public.login_history to authenticated;
grant select, insert, update, delete on public.clothing_items to authenticated;
grant select, insert, update, delete on public.favorites to authenticated;
grant select, insert, update, delete on public.saved_outfits to authenticated;
grant select, insert, update, delete on public.planned_outfits to authenticated;
grant select, insert, update, delete on public.outfit_items to authenticated;
grant select, insert, update, delete on public.wear_history to authenticated;

drop policy if exists "Users manage their own profile" on public.profiles;
create policy "Users manage their own profile"
  on public.profiles
  for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users manage their own preferences" on public.user_preferences;
create policy "Users manage their own preferences"
  on public.user_preferences
  for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users read their own login history" on public.login_history;
create policy "Users read their own login history"
  on public.login_history
  for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Users record their own logins" on public.login_history;
create policy "Users record their own logins"
  on public.login_history
  for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "Users manage their own clothing items" on public.clothing_items;
create policy "Users manage their own clothing items"
  on public.clothing_items
  for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users manage their own favorites" on public.favorites;
create policy "Users manage their own favorites"
  on public.favorites
  for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users manage their own saved outfits" on public.saved_outfits;
create policy "Users manage their own saved outfits"
  on public.saved_outfits
  for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users manage their own planned outfits" on public.planned_outfits;
create policy "Users manage their own planned outfits"
  on public.planned_outfits
  for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users manage their own outfit items" on public.outfit_items;
create policy "Users manage their own outfit items"
  on public.outfit_items
  for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users manage their own wear history" on public.wear_history;
create policy "Users manage their own wear history"
  on public.wear_history
  for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ─── Supabase Storage Bucket & Policies (Private Wardrobe Images) ─────────────

insert into storage.buckets (id, name, public)
values ('wardrobe-images', 'wardrobe-images', false)
on conflict (id) do update set public = false;

drop policy if exists "Users read own wardrobe images" on storage.objects;
create policy "Users read own wardrobe images"
  on storage.objects
  for select
  to authenticated
  using (
    bucket_id = 'wardrobe-images'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "Users upload own wardrobe images" on storage.objects;
create policy "Users upload own wardrobe images"
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'wardrobe-images'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "Users update own wardrobe images" on storage.objects;
create policy "Users update own wardrobe images"
  on storage.objects
  for update
  to authenticated
  using (
    bucket_id = 'wardrobe-images'
    and auth.uid()::text = (storage.foldername(name))[1]
  )
  with check (
    bucket_id = 'wardrobe-images'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "Users delete own wardrobe images" on storage.objects;
create policy "Users delete own wardrobe images"
  on storage.objects
  for delete
  to authenticated
  using (
    bucket_id = 'wardrobe-images'
    and auth.uid()::text = (storage.foldername(name))[1]
  );
