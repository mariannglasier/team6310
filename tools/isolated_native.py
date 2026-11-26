"""Owned native test clusters only. Never accepts an external DSN or existing PGDATA."""
from contextlib import contextmanager
import json
import os
from pathlib import Path
import socket
import subprocess
import tempfile
import uuid


def free_port():
    with socket.socket() as s:
        s.bind(('127.0.0.1', 0))
        return s.getsockname()[1]


class NativeCluster:
    def __init__(self, distribution, create_extensions=True):
        self.distribution = Path(distribution).resolve()
        self.bin = self.distribution / 'usr/lib/postgresql/17/bin'
        self.root = Path(tempfile.mkdtemp(prefix='cac-native-release-'))
        self.root.chmod(0o700)
        self.socket = self.root / 'socket'
        self.socket.mkdir(mode=0o700)
        self.port = free_port()
        self.marker = str(uuid.uuid4())
        self.started = False
        self.create_extensions = create_extensions
        self.children = []
        self.environment = {k:v for k,v in os.environ.items() if k in ('PATH','LANG','LC_ALL','TZ','TMPDIR','HOME','USER','LOGNAME')}
        self.context = self.root / 'context.json'

    def __enter__(self):
        try:return self._start()
        except Exception:
            self.__exit__()
            raise

    def _start(self):
        subprocess.run([str(self.bin/'initdb'), '-D',str(self.root/'data'), '-L',str(self.distribution/'usr/share/postgresql/17'), '--auth=trust','--username=postgres','--no-locale','--encoding=UTF8'],env=self.environment,check=True,capture_output=True)
        options=f"-k {self.socket} -p {self.port} -c listen_addresses='' -c unix_socket_permissions=0700 -c shared_preload_libraries=pg_cron,pg_net -c cron.launch_active_jobs=off -c pg_net.database_name=cac_test_net_disabled -c cac.fixture_id={self.marker}"
        subprocess.run([str(self.bin/'pg_ctl'),'-D',str(self.root/'data'),'-l',str(self.root/'postgres.log'),'-o',options,'-w','start'],env=self.environment,check=True,capture_output=True)
        self.started=True
        self.context.write_text(json.dumps({'root':str(self.root),'socket':str(self.socket),'port':self.port,'marker':self.marker,'psql':'/usr/lib/postgresql/17/bin/psql','database':'postgres','owner':os.getuid()}))
        self.context.chmod(0o600)
        with self.connect() as c:
            assert c.execute('SHOW server_version').fetchone()[0].startswith('17.11')
            if self.create_extensions:
                c.execute('CREATE SCHEMA extensions; CREATE EXTENSION pgcrypto WITH SCHEMA extensions; CREATE EXTENSION pg_cron; CREATE EXTENSION supabase_vault; CREATE EXTENSION pg_net')
        return self

    def connect(self, database='postgres', user='postgres', autocommit=True):
        import psycopg
        assert database == 'postgres' or database.startswith('cac_test_')
        c=psycopg.connect(host=str(self.socket),port=self.port,user=user,dbname=database,autocommit=autocommit)
        assert c.execute("SELECT current_setting('cac.fixture_id')").fetchone()[0]==self.marker
        return c

    def spawn(self, command, env=None, log='service.log'):
        output=(self.root/log).open('w')
        p=subprocess.Popen(command,env={**self.environment,**(env or {})},stdout=output,stderr=subprocess.STDOUT)
        self.children.append((p,output))
        return p

    def __exit__(self,*exc):
        for p,output in reversed(self.children):
            p.terminate()
            try:p.wait(timeout=10)
            except subprocess.TimeoutExpired:p.kill();p.wait()
            output.close()
        if self.started:
            subprocess.run([str(self.bin/'pg_ctl'),'-D',str(self.root/'data'),'-m','fast','-w','stop'],env=self.environment,check=True,capture_output=True)
        # Retain private logs/dumps for diagnosis; never delete an existing database.


def isolated_cli():
    """Legacy test bridge: only a context emitted by NativeCluster is accepted."""
    context_path=Path(os.environ.get('CAC_NATIVE_CONTEXT','/nonexistent')).resolve()
    if not context_path.is_file():raise RuntimeError('Start the owned native release harness; existing/local databases are forbidden')
    meta=json.loads(context_path.read_text());root=Path(meta['root']).resolve()
    if not str(root).startswith('/tmp/cac-native-release-') or context_path.parent!=root or Path(meta['socket']).resolve()!=root/'socket' or meta['database']!='postgres' or meta['owner']!=os.getuid() or (root/'data/PG_VERSION').read_text().strip()!='17':
        raise RuntimeError('Invalid disposable database identity')
    command=[meta['psql'],'-h',meta['socket'],'-p',str(meta['port']),'-U','postgres','-d',meta['database'],'-XAtq','-v','ON_ERROR_STOP=1']
    result=subprocess.run(command+['-c',"SELECT current_setting('cac.fixture_id')"],capture_output=True,text=True,check=True)
    if result.stdout.strip()!=meta['marker']:raise RuntimeError('Disposable database marker mismatch')
    return command
