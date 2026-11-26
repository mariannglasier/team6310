"""Actual GoTrue/PostgREST on private loopback ports. No hosted endpoints."""
import base64
import hashlib
import hmac
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import secrets
import threading
import time
from urllib.parse import urlencode
import requests
from isolated_native import free_port


def token(secret, role):
    def part(obj):return base64.urlsafe_b64encode(json.dumps(obj,separators=(',',':')).encode()).decode().rstrip('=')
    data=part({'alg':'HS256','typ':'JWT'})+'.'+part({'role':role,'iss':'cac-isolated-test','exp':int(time.time())+7200})
    return data+'.'+base64.urlsafe_b64encode(hmac.new(secret.encode(),data.encode(),hashlib.sha256).digest()).decode().rstrip('=')


class NativeServices:
    def __init__(self,cluster,auth_binary,rest_binary):
        self.cluster=cluster;self.auth_binary=auth_binary;self.rest_binary=rest_binary
        self.session=requests.Session();self.session.trust_env=False
        self.secret=secrets.token_urlsafe(48);self.auth_port=free_port();self.rest_port=free_port()
        self.http=ThreadingHTTPServer(('127.0.0.1',0),self.handler());self.api='http://127.0.0.1:'+str(self.http.server_port)
        self.anon=token(self.secret,'anon');self.service=token(self.secret,'service_role')

    def handler(self):
        services=self
        class Gateway(BaseHTTPRequestHandler):
            def log_message(self,*args):pass
            def do_GET(self):self.forward()
            def do_POST(self):self.forward()
            def do_PATCH(self):self.forward()
            def do_DELETE(self):self.forward()
            def forward(self):
                prefix,port=('/auth/v1',services.auth_port) if self.path.startswith('/auth/v1/') else ('/rest/v1',services.rest_port)
                if not self.path.startswith(prefix+'/') or self.headers.get('apikey') not in (services.anon,services.service):
                    self.send_error(401);return
                headers={k:v for k,v in self.headers.items() if k.lower() not in ('host','connection','content-length','accept-encoding')}
                body=self.rfile.read(int(self.headers.get('content-length',0)))
                response=services.session.request(self.command,'http://127.0.0.1:'+str(port)+self.path[len(prefix):],headers=headers,data=body,timeout=30,allow_redirects=False)
                self.send_response(response.status_code)
                for k,v in response.headers.items():
                    if k.lower() not in ('connection','content-length','transfer-encoding','content-encoding'):self.send_header(k,v)
                self.send_header('Content-Length',str(len(response.content)));self.end_headers();self.wfile.write(response.content)
        return Gateway

    def __enter__(self):
        with self.cluster.connect() as c:
            for role in ('anon','authenticated','service_role','authenticator','supabase_auth_admin','supabase_admin','dashboard_user'):
                c.execute('CREATE ROLE '+role+(' LOGIN' if role in ('authenticator','supabase_auth_admin') else ''))
            c.execute('CREATE SCHEMA auth AUTHORIZATION supabase_auth_admin; GRANT ALL ON DATABASE postgres TO supabase_auth_admin; GRANT anon,authenticated,service_role TO authenticator; ALTER ROLE authenticator NOINHERIT')
        query=urlencode({'host':str(self.cluster.socket),'port':self.cluster.port,'search_path':'auth'})
        uri='postgresql://supabase_auth_admin@/postgres?'+query
        env={'GOTRUE_DB_DRIVER':'postgres','GOTRUE_DB_DATABASE_URL':uri,'GOTRUE_DB_NAMESPACE':'auth','GOTRUE_API_PORT':str(self.auth_port),'DATABASE_URL':uri,'DB_NAMESPACE':'auth','API_EXTERNAL_URL':self.api+'/auth/v1','PORT':str(self.auth_port),
             'GOTRUE_API_HOST':'127.0.0.1','GOTRUE_SITE_URL':self.api,'GOTRUE_JWT_SECRET':self.secret,
             'GOTRUE_JWT_AUD':'authenticated','GOTRUE_JWT_DEFAULT_GROUP_NAME':'authenticated','GOTRUE_JWT_ADMIN_ROLES':'service_role','GOTRUE_JWT_EXP':'3600','GOTRUE_MAILER_AUTOCONFIRM':'true',
             'GOTRUE_EXTERNAL_ANONYMOUS_USERS_ENABLED':'true','GOTRUE_RATE_LIMIT_ANONYMOUS_USERS':'1000',
             'GOTRUE_RATE_LIMIT_EMAIL_SENT':'1000','GOTRUE_DB_MIGRATIONS_PATH':str(Path(self.auth_binary).parent/'migrations')}
        self.cluster.spawn([self.auth_binary],env,'auth.log')
        self.wait(self.auth_port,'/health','auth.log')
        uri='postgresql://authenticator@/postgres?'+urlencode({'host':str(self.cluster.socket),'port':self.cluster.port})
        self.cluster.spawn([self.rest_binary],{'PGRST_DB_URI':uri,'PGRST_DB_SCHEMAS':'public','PGRST_DB_ANON_ROLE':'anon','PGRST_JWT_SECRET':self.secret,'PGRST_SERVER_HOST':'127.0.0.1','PGRST_SERVER_PORT':str(self.rest_port)},'rest.log')
        self.wait(self.rest_port,'/','rest.log')
        threading.Thread(target=self.http.serve_forever,daemon=True).start()
        meta=json.loads(self.cluster.context.read_text());meta.update(api=self.api,anon_key=self.anon,service_key=self.service)
        self.cluster.context.write_text(json.dumps(meta));self.cluster.context.chmod(0o600)
        return self

    def wait(self,port,path,log):
        for _ in range(100):
            try:
                response=self.session.get(f'http://127.0.0.1:{port}'+path,timeout=.3)
                if response.status_code<500:return
            except requests.RequestException:pass
            time.sleep(.1)
        message=(self.cluster.root/log).read_text()[-5000:].replace(self.secret,'[redacted]')
        raise RuntimeError('Native service did not start: '+message)

    def __exit__(self,*exc):
        self.http.shutdown();self.http.server_close()
