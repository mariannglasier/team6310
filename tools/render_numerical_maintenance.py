"""Fold the forward extraction's literal transformations into final installer SQL.

No database is used. Unsupported transformation expressions fail closed. The
migration and installer share literal function bodies and extraction operations.
"""
import re
import sqlparse

COPY_FILE = '20261126045554_shared_content_copy.sql'
MAINTENANCE_FILE = '20261126051857_numerical_maintenance_publication.sql'
# Literal-only REPLACE calls. CASE-based guard authorization is handled explicitly.
LITERAL = r"(?:'(?:''|[^'])*'|\$actor\$.*?\$actor\$)"
REPLACE = re.compile(r'd:=replace\(d,\s*('+LITERAL+r'),\s*('+LITERAL+r')\);',re.S)

def literal(value):
    return value[1:-1].replace("''", "'") if value.startswith("'") else value[len('$actor$'):-len('$actor$')]

def fold(functions, migration_root, strip):
    copy = (migration_root / COPY_FILE).read_text()
    maintenance = (migration_root / MAINTENANCE_FILE).read_text()
    original = re.search(r'original constant text := \$original\$(.*?)\$original\$;',copy,re.S)[1]
    if functions['public.cms_create_draft'].count(original)!=1:
        raise ValueError('Shared copier source drift')
    functions['public.cms_create_draft']=functions['public.cms_create_draft'].replace(original,' PERFORM cms_private.copy_content_graph(p_source,v,snapshot);')
    statements=[strip(s) for s in sqlparse.split(maintenance)]
    copy_function=next(strip(s) for s in sqlparse.split(copy) if strip(s).startswith('CREATE FUNCTION cms_private.copy_content_graph'))
    functions['cms_private.copy_content_graph']=copy_function
    guards=['cms_private.version_guard','cms_private.content_guard']
    for name in guards:
        d=functions[name]
        actor="PERFORM cms_private.require_content_actor(v);" if name.endswith('content_guard') else "PERFORM cms_private.require_content_actor(CASE WHEN TG_OP='DELETE' THEN OLD.version_id ELSE NEW.version_id END);"
        if 'PERFORM cms_private.require_staff();' not in d:raise ValueError('Guard extraction drift')
        d=d.replace('PERFORM cms_private.require_staff();',actor)
        # Reuse the migration's literal guard patches, selecting the appropriate branch.
        block=maintenance.split(" IF n='cms_private.version_guard()' THEN",1)[1].split(" EXECUTE d;",1)[0]
        version,content=block.split('\n ELSE\n',1)
        for old,new in REPLACE.findall(version if name.endswith('version_guard') else content.split('\n END IF;',1)[0]):
            d=d.replace(literal(old),literal(new))
        d=d.replace('permit.actor=auth.uid()','permit.actor IS NOT DISTINCT FROM auth.uid()')
        functions[name]=d
    extraction=maintenance.split(" d:=pg_get_functiondef('cms_private.copy_content_graph",1)[1].split('END $extract$;',1)[0]
    blocks=re.split(r" d:=pg_get_functiondef\('([^']+)'::regprocedure\);", " d:=pg_get_functiondef('cms_private.copy_content_graph(uuid,uuid,jsonb)'::regprocedure);"+extraction.split("'::regprocedure);",1)[1])
    # A separate source block exists for each shared kernel, in dependency order.
    for signature,block in zip(blocks[1::2],blocks[2::2]):
        name=signature.split('(')[0]
        d=functions[name]
        if block.count('d:=replace(d,')!=len(REPLACE.findall(block)):
            raise ValueError('Unsupported nonliteral extraction transformation')
        for old,new in REPLACE.findall(block):
            d=d.replace(literal(old),literal(new))
        d=d.replace('cms-hosted-publication-v1','cms-shared-publication-v1')
        final_name=re.search(r'FUNCTION ([\w.]+)',d)[1]
        functions[final_name]=d
        if final_name!=name:del functions[name]
    # Draft cleanup is also an exact literal forward adaptation.
    cleanup=maintenance.split('DO $cleanup$',1)[1].split('END $cleanup$;',1)[0]
    for old,new in REPLACE.findall(cleanup):
        old,new=literal(old),literal(new)
        if old not in functions['public.cms_delete_draft']:raise ValueError('Cleanup extraction drift')
        functions['public.cms_delete_draft']=functions['public.cms_delete_draft'].replace(old,new)
    tables=[];alter=[];triggers=[];privileges=[]
    for s in statements:
        m=re.match(r'CREATE (?:OR REPLACE )?FUNCTION ([\w.]+)',s)
        if m:
            name=m[1]
            functions[name]=s if name=='public.publish_scenario_source_edition' else s.replace('CREATE OR REPLACE FUNCTION','CREATE FUNCTION',1)
        elif s.startswith('CREATE TABLE '):tables.append(s)
        elif s.startswith(('ALTER TABLE ','CREATE INDEX ')):alter.append(s)
        elif s.startswith('CREATE TRIGGER '):triggers.append(s)
        elif s.startswith(('REVOKE ','GRANT ')):privileges.append(s)
        elif s in ('BEGIN;','COMMIT;') or s.startswith(('DO $security$','DO $extract$','DO $cleanup$','NOTIFY ')):pass
        elif s:raise ValueError('Unrecognized maintenance installation statement: '+s[:100])
    for name in functions:
        functions[name]=functions[name].replace('CREATE OR REPLACE FUNCTION','CREATE FUNCTION',1) if name!='public.publish_scenario_source_edition' and name!='public.manage_scheduled_scenario_progression' else functions[name]
    return tables,alter,triggers,privileges
