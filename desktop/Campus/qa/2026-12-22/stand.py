import tempfile,subprocess as sp,os,pathlib as pl,sys,socket,secrets,hashlib,time
from urllib.request import build_opener,ProxyHandler
D=pl.Path(__file__).resolve().parent
root=pl.Path(sys.argv[1]).resolve()
pg=pl.Path(sys.argv[2])
def port():
 with socket.socket() as s:
  s.bind(('127.0.0.1',0))
  return s.getsockname()[1]
p=port()
with tempfile.TemporaryDirectory(prefix='campusQA-') as tmp:
 t=pl.Path(tmp); db=t/'pg';pw=secrets.token_hex(18); f=t/'secret'; f.write_text(pw+'\n')
 env=dict(os.environ,PGPASSWORD=pw,PGCLIENTENCODING='UTF8')
 def run(*a,stdin=None):
  sp.run([pg/(a[0]+'.exe'),*a[1:]],check=True,input=stdin,encoding='utf8',env=env,stdout=sp.DEVNULL)
 run('initdb','-D',db,'-U','postgres','-A','scram-sha-256','--pwfile',f,'-E','UTF8','--locale=C')
 def ctl(*a):run('pg_ctl','-D',db,'-w',*a)
 ctl('start','-l',t/'postgres.log','-o',f'-p {p} -h 127.0.0.1')
 try:
  def sql(user,name,*args,q=None):run('psql','-P','pager=off','-X','-v','ON_ERROR_STOP=1','-h','127.0.0.1','-p',str(p),'-U',user,'-d',name,*args,stdin=q)
  sql('postgres','postgres',q=f"CREATE ROLE campus_owner LOGIN PASSWORD '{pw}'; CREATE ROLE campus_web LOGIN PASSWORD '{pw}'; CREATE DATABASE campus OWNER campus_owner;")
  folder=root/'database'
  for prefix in ['01_','02_','03_','initial','04_','05_','06_','07_']:
   path=next(folder.glob(prefix+'*.sql'));print(path.name,flush=True)
   sql('campus_owner','campus','-f',path)
  try:
   sp.run([pg/'psql.exe','-X','-v','ON_ERROR_STOP=1','-h','127.0.0.1','-p',str(p),'-U','campus_owner','-d','campus','-f',folder/'acceptance.sql'],env=env,check=True,stdout=(D/'sql-acceptance.txt').open('w'),stderr=sp.STDOUT)
  except sp.CalledProcessError: print('SQL acceptance failed; see report',flush=True)
  password=secrets.token_hex(16)
  for role in ['s3','t1','d1','p1','v1','s1']:
   salt=secrets.token_bytes(16); digest=hashlib.pbkdf2_hmac('sha256',password.encode(),salt,600000)
   h='$'.join(['pbkdf2',salt.hex(),digest.hex()])
   sql('campus_owner','campus',q=f"UPDATE campus.users SET password_hash='{h}' WHERE email='{role}@example.test';")
  url=f'http://127.0.0.1:{port()}'
  app=root/'api/bin/Release/net10.0'
  env.update(ConnectionStrings__Campus=f'Host=127.0.0.1;Port={p};Database=campus;Username=campus_web;Password={pw};Search Path=campus,pg_catalog;Timezone=Europe/Moscow',ASPNETCORE_ENVIRONMENT='Production')
  with (t/'api.log').open('w') as log:
   proc=sp.Popen(['dotnet',app/'Campus.Api.dll','--urls',url],cwd=app,env=env,stdout=log,stderr=log)
   try:
    for _ in range(60):
     try:
      with build_opener(ProxyHandler({})).open(url+'/health',timeout=2) as r:print(r.read(),flush=True)
      break
     except Exception:time.sleep(.4)
    else:raise RuntimeError('health failed')
    sp.run([sys.executable,D/'cases.py',url,str(root)],env=dict(os.environ,QA_SECRET=password,PG_VERSION=sp.check_output([pg/'postgres.exe','--version']).decode().strip()),check=True)
   finally:
    proc.terminate();proc.wait()
    for line in (t/'api.log').read_text(errors='replace').splitlines():
     if 'Exception:' in line:print(line[:130])
 finally:ctl('stop','-m','fast')
