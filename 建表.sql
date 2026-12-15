-- ============================================================
-- 验收班无纸化办公系统 · Supabase 建表脚本
-- 在 Supabase 控制台 → SQL Editor 里整段粘贴，点 Run
-- 全部语句可重复执行，跑几次都不会出错
-- ============================================================

-- ---------- 0. 交接班记录（老系统也用这两张，缺了就补上） ----------
create table if not exists shift_handovers(
  id text primary key,
  user_id uuid,
  shift_date date not null,
  shift_type text not null,
  content text,
  handover_person text,
  receiver_person text,
  handover_time text,
  receive_at timestamptz,
  receive_by text,
  created_by text,
  updated_at timestamptz default now(),
  created_at timestamptz default now()
);
create unique index if not exists shift_handovers_uk on shift_handovers(shift_date, shift_type);
alter table shift_handovers enable row level security;
drop policy if exists shift_handovers_r on shift_handovers;
drop policy if exists shift_handovers_w on shift_handovers;
drop policy if exists shift_handovers_u on shift_handovers;
drop policy if exists shift_handovers_d on shift_handovers;
create policy shift_handovers_r on shift_handovers for select using (auth.uid() is not null);
create policy shift_handovers_w on shift_handovers for insert with check (auth.uid() is not null);
create policy shift_handovers_u on shift_handovers for update using (auth.uid() is not null) with check (auth.uid() is not null);
create policy shift_handovers_d on shift_handovers for delete using (auth.uid() is not null);

create table if not exists shift_checks(
  id text primary key,
  user_id uuid,
  check_date date,
  shift_date date,
  shift_type text,
  check_type text,
  item text,
  level text,
  issue text,
  rectify_status text default '待整改',
  rectify_note text,
  checker text,
  created_by text,
  created_at timestamptz default now()
);
create unique index if not exists shift_checks_uk on shift_checks(shift_date, shift_type, item);
alter table shift_checks enable row level security;
drop policy if exists shift_checks_r on shift_checks;
drop policy if exists shift_checks_w on shift_checks;
drop policy if exists shift_checks_u on shift_checks;
drop policy if exists shift_checks_d on shift_checks;
create policy shift_checks_r on shift_checks for select using (auth.uid() is not null);
create policy shift_checks_w on shift_checks for insert with check (auth.uid() is not null);
create policy shift_checks_u on shift_checks for update using (auth.uid() is not null) with check (auth.uid() is not null);
create policy shift_checks_d on shift_checks for delete using (auth.uid() is not null);

create table if not exists mill_screen(
  id text primary key,
  record_date date not null,
  goods text not null,
  std_req text,
  cars text,
  sample_time text,
  samplers text,
  total_weight numeric,
  screen_weight numeric,
  screen_kind text,
  remark text,
  filled boolean default true,
  created_by text,
  updated_at timestamptz default now(),
  created_at timestamptz default now()
);
create unique index if not exists mill_screen_uk on mill_screen(record_date, goods);
alter table mill_screen enable row level security;
drop policy if exists mill_screen_r on mill_screen;
drop policy if exists mill_screen_w on mill_screen;
drop policy if exists mill_screen_u on mill_screen;
drop policy if exists mill_screen_d on mill_screen;
create policy mill_screen_r on mill_screen for select using (auth.uid() is not null);
create policy mill_screen_w on mill_screen for insert with check (auth.uid() is not null);
create policy mill_screen_u on mill_screen for update using (auth.uid() is not null) with check (auth.uid() is not null);
create policy mill_screen_d on mill_screen for delete using (auth.uid() is not null);

-- ---------- 2. 原辅材料验收登记台账 ----------
create table if not exists raw_accept(
  id text primary key,
  record_date date not null,
  goods text,
  supplier text,
  cars text,
  accept_time text,
  result text,
  signers text,
  remark text,
  ties text,
  sort_no int default 0,
  created_by text,
  updated_at timestamptz default now(),
  created_at timestamptz default now()
);
create index if not exists raw_accept_date on raw_accept(record_date, sort_no);
alter table raw_accept enable row level security;
drop policy if exists raw_accept_r on raw_accept;
drop policy if exists raw_accept_w on raw_accept;
drop policy if exists raw_accept_u on raw_accept;
drop policy if exists raw_accept_d on raw_accept;
create policy raw_accept_r on raw_accept for select using (auth.uid() is not null);
create policy raw_accept_w on raw_accept for insert with check (auth.uid() is not null);
create policy raw_accept_u on raw_accept for update using (auth.uid() is not null) with check (auth.uid() is not null);
create policy raw_accept_d on raw_accept for delete using (auth.uid() is not null);

-- ---------- 3. 本班人员设置（每组 2 人，用于自动带出签名） ----------
create table if not exists crew_members(
  id text primary key,
  crew_key text not null,
  members text,
  updated_at timestamptz default now()
);
create unique index if not exists crew_members_uk on crew_members(crew_key);
alter table crew_members enable row level security;
drop policy if exists crew_members_r on crew_members;
drop policy if exists crew_members_w on crew_members;
drop policy if exists crew_members_u on crew_members;
create policy crew_members_r on crew_members for select using (auth.uid() is not null);
create policy crew_members_w on crew_members for insert with check (auth.uid() is not null);
create policy crew_members_u on crew_members for update using (auth.uid() is not null) with check (auth.uid() is not null);

-- ---------- 4. 给脚本取数用的 RPC ----------
create or replace function wpaper_fetch(p_key text, p_days int default 7)
returns jsonb language plpgsql security definer set search_path = public
as $$
declare
  v jsonb;
begin
  if p_key is distinct from 'shift_2026_gxys' then
    raise exception 'forbidden';
  end if;
  select coalesce(jsonb_agg(to_jsonb(t) order by t.record_date, t.goods), '[]'::jsonb)
    into v
  from (
    select record_date::text as record_date, goods, std_req, cars, sample_time,
           samplers, total_weight, screen_weight, screen_kind, remark, filled,
           created_by, created_at::text as created_at
      from mill_screen
     where record_date >= current_date - p_days
  ) t;
  return v;
end;
$$;

grant execute on function wpaper_fetch(text, int) to anon, authenticated;

-- ---------- 5. 完工提示 ----------
select 'wpaper tables ready' as result;
