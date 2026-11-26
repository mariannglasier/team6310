"""Shared source/draft fixtures; published content is never torn down in place."""
import json
import os
from pathlib import Path
import subprocess
import uuid
from isolated_native import isolated_cli


def context():
    isolated_cli()  # Verify native server marker before exposing any API target.
    meta=json.loads(Path(os.environ['CAC_NATIVE_CONTEXT']).read_text())
    if not meta.get('api','').startswith('http://127.0.0.1:'):raise RuntimeError('Owned loopback API required')
    return meta


def sql(statement):
    r=subprocess.run(isolated_cli(),input=statement,capture_output=True,text=True,check=False)
    if r.returncode:raise RuntimeError(r.stderr.strip())
    return r.stdout.strip()


def draft(h,staff,name,source=None):
    source=source or json.loads(sql('SELECT cms_private.publication_heads()'))['individual']
    return h.rpc('cms_create_draft',{'p_source':source,'p_name':name,'p_request':str(uuid.uuid4())},staff)


def author(staff,version,statement):
    version=str(uuid.UUID(version));actor=str(uuid.UUID(staff['id']))
    # Explicit privileged setup restricted to an unpublished synthetic workspace.
    # Actual allow/deny cases use Auth-issued JWTs through PostgREST, not this path.
    claims=json.dumps({'sub':actor,'role':'authenticated','is_anonymous':False})
    return sql("BEGIN; SELECT set_config('request.jwt.claims','"+claims+"',true); DO $$ BEGIN IF NOT EXISTS(SELECT 1 FROM cms_private.workspaces w JOIN content_versions v USING(version_id) WHERE v.version_id='"+version+"' AND v.status='draft' AND v.published_at IS NULL) THEN RAISE EXCEPTION 'Unpublished fixture draft required'; END IF; END $$; "+statement+"; COMMIT;")


def publish(h,staff,version):
    report=h.rpc('cms_publication_preflight',{'p_version':version},staff)
    assert report['can_publish'],[x['code'] for x in report['findings'] if x['severity']=='blocker']
    return h.rpc('cms_publish_draft',{'p_version':version,'p_revision':report['revision'],'p_request':str(uuid.uuid4()),'p_validator':report['validator'],'p_heads':report['heads']},staff)


def retain(versions):
    context()
    # Entire owned cluster is stopped/discarded by its outer harness. Historical
    # published content, audit, runs, bills and Auth identities remain intact.
    for version in versions:uuid.UUID(version)
