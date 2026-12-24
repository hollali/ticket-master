-- Ticket Master schema for Supabase (Postgres)

create extension if not exists "uuid-ossp";

create table if not exists public.users (
  id uuid primary key references auth.users(id) on delete cascade,
  name text,
  email text,
  role text default 'user',
  created_at timestamptz default now()
);

create table if not exists public.events (
  id uuid primary key default gen_random_uuid(),
  organizer_id uuid references auth.users(id) on delete set null,
  title text not null,
  description text,
  category text,
  venue_name text,
  venue_city text,
  image_url text,
  start_time timestamptz,
  end_time timestamptz,
  status text default 'published'
);

create table if not exists public.ticket_tiers (
  id uuid primary key default gen_random_uuid(),
  event_id uuid references public.events(id) on delete cascade,
  name text,
  price numeric,
  quantity int,
  available int
);

create table if not exists public.bookings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id),
  event_id uuid references public.events(id),
  status text default 'confirmed',
  total_amount numeric,
  created_at timestamptz default now(),
  event_title text,
  event_start timestamptz
);

create table if not exists public.booking_items (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid references public.bookings(id) on delete cascade,
  tier_id uuid,
  quantity int,
  unit_price numeric
);

create table if not exists public.tickets (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid references public.bookings(id) on delete cascade,
  tier_id uuid,
  code text,
  status text default 'valid',
  created_at timestamptz default now(),
  tier_name text
);

-- Columns added for organizer check-in (safe on existing databases).
alter table public.events add column if not exists organizer_id uuid references auth.users(id) on delete set null;
alter table public.tickets add column if not exists scanned_at timestamptz;
alter table public.tickets add column if not exists scanned_by uuid references auth.users(id) on delete set null;

alter table public.users enable row level security;
alter table public.events enable row level security;
alter table public.ticket_tiers enable row level security;
alter table public.bookings enable row level security;
alter table public.booking_items enable row level security;
alter table public.tickets enable row level security;

-- Policies are dropped before being recreated so this file can be re-run safely.
-- public read for events and tiers
drop policy if exists "events are readable by everyone" on public.events;
create policy "events are readable by everyone" on public.events for select using (true);
drop policy if exists "tiers are readable by everyone" on public.ticket_tiers;
create policy "tiers are readable by everyone" on public.ticket_tiers for select using (true);

-- users manage own profile
drop policy if exists "users read own profile" on public.users;
create policy "users read own profile" on public.users for select using (auth.uid() = id);
drop policy if exists "users insert own profile" on public.users;
create policy "users insert own profile" on public.users for insert with check (auth.uid() = id);
drop policy if exists "users update own profile" on public.users;
create policy "users update own profile" on public.users for update using (auth.uid() = id);

-- bookings own
drop policy if exists "users read own bookings" on public.bookings;
create policy "users read own bookings" on public.bookings for select using (auth.uid() = user_id);
drop policy if exists "users insert own bookings" on public.bookings;
create policy "users insert own bookings" on public.bookings for insert with check (auth.uid() = user_id);

drop policy if exists "users read own booking items" on public.booking_items;
create policy "users read own booking items" on public.booking_items for select
  using (exists (select 1 from public.bookings b where b.id = booking_id and b.user_id = auth.uid()));
drop policy if exists "users insert own booking items" on public.booking_items;
create policy "users insert own booking items" on public.booking_items for insert
  with check (exists (select 1 from public.bookings b where b.id = booking_id and b.user_id = auth.uid()));

drop policy if exists "users read own tickets" on public.tickets;
create policy "users read own tickets" on public.tickets for select
  using (exists (select 1 from public.bookings b where b.id = booking_id and b.user_id = auth.uid()));
drop policy if exists "users insert own tickets" on public.tickets;
create policy "users insert own tickets" on public.tickets for insert
  with check (exists (select 1 from public.bookings b where b.id = booking_id and b.user_id = auth.uid()));

-- allow authenticated users to update tier availability (for booking)
drop policy if exists "authenticated update tiers" on public.ticket_tiers;
create policy "authenticated update tiers" on public.ticket_tiers for update
  using (auth.role() = 'authenticated');

-- organizers can see and check in tickets for events they own
drop policy if exists "organizers read event bookings" on public.bookings;
create policy "organizers read event bookings" on public.bookings for select
  using (exists (select 1 from public.events e where e.id = event_id and e.organizer_id = auth.uid()));

drop policy if exists "organizers read event tickets" on public.tickets;
create policy "organizers read event tickets" on public.tickets for select
  using (exists (
    select 1 from public.bookings b
    join public.events e on e.id = b.event_id
    where b.id = tickets.booking_id and e.organizer_id = auth.uid()
  ));

drop policy if exists "organizers update event tickets" on public.tickets;
create policy "organizers update event tickets" on public.tickets for update
  using (exists (
    select 1 from public.bookings b
    join public.events e on e.id = b.event_id
    where b.id = tickets.booking_id and e.organizer_id = auth.uid()
  ))
  with check (exists (
    select 1 from public.bookings b
    join public.events e on e.id = b.event_id
    where b.id = tickets.booking_id and e.organizer_id = auth.uid()
  ));


-- auto-create profile on signup (bypasses RLS)
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.users (id, name, email, role)
  values (new.id, coalesce(new.raw_user_meta_data->>'name', ''), new.email, 'user')
  on conflict (id) do update set
    name = excluded.name,
    email = excluded.email;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();


-- atomic booking creation
create or replace function public.create_booking(p_event_id uuid, p_items jsonb)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_event record;
  v_total numeric := 0;
  v_booking_id uuid;
  v_item jsonb;
  v_tier record;
  v_qty int;
  v_tier_id uuid;
  i int;
begin
  if v_user is null then
    raise exception 'Not authenticated';
  end if;

  select * into v_event from public.events where id = p_event_id;
  if not found then
    raise exception 'Event not found';
  end if;

  for v_item in select * from jsonb_array_elements(p_items) loop
    v_tier_id := (v_item->>'tierId')::uuid;
    v_qty := (v_item->>'quantity')::int;
    if v_qty is null or v_qty <= 0 then
      raise exception 'Invalid quantity';
    end if;
    select * into v_tier from public.ticket_tiers where id = v_tier_id for update;
    if not found then
      raise exception 'Tier not found';
    end if;
    if v_tier.event_id is distinct from p_event_id then
      raise exception 'Tier does not belong to event';
    end if;
    if coalesce(v_tier.available, 0) < v_qty then
      raise exception 'Not enough tickets available';
    end if;
    v_total := v_total + (coalesce(v_tier.price, 0) * v_qty);
    -- Decrement here while the row is locked so duplicate tier entries in the
    -- same request cannot oversell.
    update public.ticket_tiers
      set available = greatest(coalesce(available, 0) - v_qty, 0)
      where id = v_tier_id;
  end loop;

  insert into public.bookings (user_id, event_id, status, total_amount, event_title, event_start)
  values (v_user, p_event_id, 'confirmed', v_total, v_event.title, v_event.start_time)
  returning id into v_booking_id;

  for v_item in select * from jsonb_array_elements(p_items) loop
    v_tier_id := (v_item->>'tierId')::uuid;
    v_qty := (v_item->>'quantity')::int;
    select * into v_tier from public.ticket_tiers where id = v_tier_id;
    insert into public.booking_items (booking_id, tier_id, quantity, unit_price)
    values (v_booking_id, v_tier_id, v_qty, coalesce(v_tier.price, 0));
    for i in 1..v_qty loop
      insert into public.tickets (booking_id, tier_id, code, status, tier_name)
      values (v_booking_id, v_tier_id, upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8)), 'valid', v_tier.name);
    end loop;
  end loop;

  return v_booking_id;
end;
$$;

grant execute on function public.create_booking(uuid, jsonb) to authenticated;


-- Realtime: the Flutter app uses `.stream()` on these tables, which only
-- receives live changes when they are part of the realtime publication.
do $$
declare
  t text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach t in array array['events', 'ticket_tiers', 'bookings', 'tickets'] loop
      if not exists (
        select 1 from pg_publication_tables
        where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
      ) then
        execute format('alter publication supabase_realtime add table public.%I', t);
      end if;
    end loop;
  end if;
end $$;


-- Helpful indexes for the queries the app runs.
create index if not exists events_organizer_id_idx on public.events (organizer_id);
create index if not exists ticket_tiers_event_id_idx on public.ticket_tiers (event_id);
create index if not exists bookings_user_id_idx on public.bookings (user_id);
create index if not exists booking_items_booking_id_idx on public.booking_items (booking_id);
create index if not exists tickets_booking_id_idx on public.tickets (booking_id);
create index if not exists tickets_code_idx on public.tickets (code);

