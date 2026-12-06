begin;

-- Both modes check the upfront cost for affordability, then apply the
-- published net balance effect. The fee is already reflected in that effect.
create or replace function group_private.choice_balance_change(c public.choices)
returns numeric language sql stable set search_path = '' as $$
  select c.balance_change
$$;

update cms_private.publication_runtime_contract
set definition_hash = md5(pg_get_functiondef(to_regprocedure(signature)))
where to_regprocedure(signature) =
  'group_private.choice_balance_change(public.choices)'::regprocedure;

commit;
