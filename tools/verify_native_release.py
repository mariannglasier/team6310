#!/usr/bin/env python3
"""Run only against a newly created private native cluster; no external DSN input."""
import argparse
import json
import os
import sys
import importlib
import traceback
from isolated_native import NativeCluster
from native_release_baseline import bootstrap, seed, install_forward
from native_release_services import NativeServices

def main():
    p=argparse.ArgumentParser();p.add_argument('--distribution',required=True);p.add_argument('--auth-binary',default='/tmp/cac-native-auth/auth');p.add_argument('--postgrest-binary',default='/tmp/cac-native-packages/postgrest');p.add_argument('--interactive',action='store_true');p.add_argument('--installer',action='store_true');p.add_argument('--case',action='append',dest='cases');args=p.parse_args()
    with NativeCluster(args.distribution) as cluster:
        print('Owned native PostgreSQL 17.11 cluster started',flush=True)
        with NativeServices(cluster,args.auth_binary,args.postgrest_binary) as api:
            print('Native Auth and PostgREST started',flush=True)
            with cluster.connect() as c:
                patches=bootstrap(c)
                print('Repository baseline installed:',len(patches),'main reference files',flush=True)
                versions=seed(c)
                print('Synthetic published editions:',len(versions),flush=True)
                if not args.installer:
                    install_forward(c)
                    print('Native CMS forward references installed',flush=True)
            if args.installer:
                from native_installer_rehearsal import run
                results=run(cluster,api)
                print('Private evidence:',cluster.root,flush=True)
                if any(result.get('passed') is False for result in results):
                    raise RuntimeError('Installer body did not pass all checks; see private evidence')
            meta=json.loads(cluster.context.read_text());meta['baseline_version']=versions[-1];cluster.context.write_text(json.dumps(meta))
            os.environ['CAC_NATIVE_CONTEXT']=str(cluster.context)
            if args.interactive:
                print('READY native case driver',flush=True)
                for line in sys.stdin:
                    name=line.strip()
                    if name=='quit':break
                    try:
                        module=importlib.import_module('native_release_cases');importlib.reload(module)
                        client=module.Api(cluster,api)
                        module.basic_api(client)
                        print('PASS native API baseline',flush=True)
                        if name!='api':getattr(module,name)(client)
                    except Exception as e:
                        print('FAIL native case:',type(e).__name__,str(e).replace(api.secret,'[redacted]'),flush=True)
                        traceback.print_exc()
            else:
                module=importlib.import_module('native_release_cases')
                client=module.Api(cluster,api)
                try:
                    module.basic_api(client)
                    for name in args.cases or ['authorization','staff_publication_contract','concurrency','publication_races','failure_recovery','legacy_jobs','legacy_personas','worker','gameplay','worker','publication_contract']:
                        getattr(module,name)(client)
                finally:
                    report=cluster.root/'api-results.json'
                    report.write_text(json.dumps({'completed':client.results},indent=2))
                    report.chmod(0o600)
                    print('Private evidence:',cluster.root,flush=True)
        print('Private evidence:',cluster.root,flush=True)

if __name__=='__main__':main()
