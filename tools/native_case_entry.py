"""Run API regression cases only inside the parent harness's owned context."""
import json
import os
from pathlib import Path
from types import SimpleNamespace
from isolated_native import isolated_cli, NativeCluster
from native_release_cases import Api, basic_api


def attached_api():
    isolated_cli()  # Reject absent, foreign or stopped private fixture contexts.
    context=Path(os.environ['CAC_NATIVE_CONTEXT'])
    meta=json.loads(context.read_text())
    cluster=SimpleNamespace(socket=Path(meta['socket']),port=meta['port'],marker=meta['marker'],root=Path(meta['root']),context=context)
    cluster.connect=lambda **kwargs:NativeCluster.connect(cluster,**kwargs)
    services=SimpleNamespace(api=meta['api'],anon=meta['anon_key'],service=meta['service_key'])
    if not services.api.startswith('http://127.0.0.1:'):raise RuntimeError('Owned loopback API required')
    return Api(cluster,services)


def run_cases(names):
    import native_release_cases as cases
    client=attached_api();basic_api(client)
    for name in names:getattr(cases,name)(client)
