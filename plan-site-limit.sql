-- Wazora Sites: server-side site limit by plan (PREPARED ONLY, NOT RUN)
-- Free = 1 site, Pro = 5 sites, Business = 20 sites.
-- Plan source: public.user_plans (owner panel se set hota hai).
-- No row in user_plans = Free. Platform admins are exempt.
-- Existing extra sites are untouched; only NEW inserts beyond
-- the limit are blocked. Run only with owner's explicit approval
-- in Supabase project wazora-sites, after admin-full-access.sql.

begin;

create or replace function public.wz_enforce_site_limit()
returns trigger
language plpgsql security definer set search_path = public
as $$
declare
  v_plan text;
  v_limit int;
  v_count int;
begin
  if public.wz_is_platform_admin() then
    return new;
  end if;
  select plan into v_plan from public.user_plans where user_id = new.owner_id;
  v_plan := coalesce(v_plan, 'free');
  v_limit := case v_plan when 'pro' then 5 when 'business' then 20 else 1 end;
  select count(*) into v_count from public.sites where owner_id = new.owner_id;
  if v_count >= v_limit then
    raise exception 'plan site limit reached (% plan allows % site(s))', v_plan, v_limit
      using errcode = '42501';
  end if;
  return new;
end $$;

drop trigger if exists wz_site_limit on public.sites;
create trigger wz_site_limit
  before insert on public.sites
  for each row execute function public.wz_enforce_site_limit();

commit;

-- Verify after running (SQL editor):
--   select tgname from pg_trigger where tgname = 'wz_site_limit';
-- Rollback if ever needed:
--   drop trigger wz_site_limit on public.sites;
--   drop function public.wz_enforce_site_limit();
