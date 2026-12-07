-- Public, read-only CAC statistics for the Explore Data page.
--
-- Returns the newest year of every CAC statistic held by the newest published
-- edition (the edition new playthroughs start on). An edition with no CAC rows
-- of its own reads the shared registry, matching cms_private.cac_facts. Drafts
-- are never read, and staff fields (last_updated_by) are not exposed.

create or replace function public.get_published_cac_facts()
returns table (
  service_key text,
  fact_key text,
  fact_title text,
  reporting_year integer,
  value numeric,
  unit text
)
language sql
stable
security definer
set search_path = ''
as $$
  with edition as (
    select v.version_id
    from public.content_versions v
    where v.status = 'published' and v.published_at is not null
    order by v.published_at desc, v.version_id
    limit 1
  ),
  facts as (
    select e.service_key, e.fact_key, e.fact_title, e.reporting_year, e.value, e.unit
    from public.cac_edition_facts e
    join edition using (version_id)
    union all
    select f.service_key::text, f.fact_key::text, f.fact_title, f.reporting_year, f.value, f.unit
    from public.cac_service_facts f
    where not exists (
      select 1 from public.cac_edition_facts e join edition using (version_id)
    )
  )
  select distinct on (facts.service_key, facts.fact_key)
    facts.service_key, facts.fact_key, facts.fact_title,
    facts.reporting_year, facts.value, facts.unit
  from facts
  order by facts.service_key, facts.fact_key, facts.reporting_year desc
$$;

revoke all on function public.get_published_cac_facts() from public;
grant execute on function public.get_published_cac_facts()
  to anon, authenticated, service_role;
