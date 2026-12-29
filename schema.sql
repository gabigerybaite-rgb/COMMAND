-- COMMAND database setup. Run once in Supabase: SQL Editor > New query > Run.

create table public.tasks (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name        text not null,
  minutes     int  not null check (minutes > 0),
  category    text not null check (category in
              ('Work','Kitchen','Laundry','Cleaning','Food','Money','Self-care','Personal')),
  must_do     boolean not null default true,
  frequency   text not null,
  days        text not null,          -- 0 = Monday ... 6 = Sunday, e.g. '01234'
  once_date   date,                   -- only for "Today only" tasks
  created_at  timestamptz not null default now()
);

-- One row per day, so ticks and trackers start fresh each morning
create table public.daily_state (
  user_id  uuid not null default auth.uid() references auth.users(id) on delete cascade,
  day      date not null,
  energy   text not null default 'Steady' check (energy in ('Low','Steady','High')),
  water    int  not null default 0 check (water between 0 and 8),
  done     jsonb not null default '{}',   -- completed task ids
  skipped  jsonb not null default '{}',   -- rescheduled task ids and their order
  meals    jsonb not null default '{}',   -- chosen meals
  eaten    jsonb not null default '{}',
  primary key (user_id, day)
);

create table public.recipes (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name        text not null,
  category    text not null,
  minutes     int  not null check (minutes > 0),
  servings    int  not null default 2 check (servings > 0),
  ingredients text[] not null default '{}',
  method      text[] not null default '{}'
);

create table public.bills (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name       text not null,
  amount     numeric(10,2) not null check (amount >= 0),
  due_day    int not null check (due_day between 1 and 31),
  paid_month date                        -- first day of the last month paid
);

-- Security: signed-in people can only reach their own rows
do $$
declare t text;
begin
  foreach t in array array['tasks','daily_state','recipes','bills'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
    execute format(
      'create policy "own rows" on public.%I for all to authenticated
       using ((select auth.uid()) = user_id)
       with check ((select auth.uid()) = user_id)', t);
  end loop;
end $$;
