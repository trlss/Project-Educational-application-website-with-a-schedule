import os,secrets,hashlib,subprocess,urllib.request as h,json
base="http://127.0.0.1:15081/api/v1/"
def sql(s):
 return subprocess.check_output(['sudo','-u','postgres','psql','-XAtq','campus_qa_final17'],input=s.encode()).decode().strip()
import time
# Destructive fixture tests. Isolated loopback and disposable PostgreSQL replica only.
if os.environ.get("CAMPUS_ALLOW_FIXTURE_TEST")!="campus_qa_final17" or not __debug__:
 raise SystemExit("Use the disposable QA database only")
if sql("select current_database()")!="campus_qa_final17":
 raise SystemExit("QA database missing")
h.install_opener(h.build_opener(h.ProxyHandler({})))
tokens={}
def req(path,body=None,etag=None,role='d1',want=200,method=None):
 if role not in tokens:
  token=secrets.token_hex(32)
  digest=hashlib.sha256(token.encode()).hexdigest().upper()
  sql(f"insert into campus.sessions(user_id,token_hash,expires_at,last_seen_at) select id,'{digest}',now()+interval '10 minutes',now() from campus.users where email='{role}@example.test';")
  tokens[role]=token
 hdr={'Authorization':'Bearer '+tokens[role],'Content-Type':'application/json'}
 if etag: hdr['If-Match']=etag
 start=time.monotonic()
 try:
  r=h.urlopen(h.Request(base+path,data=None if body is None else json.dumps(body,ensure_ascii=False).encode(),headers=hdr,method=method or ('PUT' if body and path=='desktop/college' else 'POST' if body else 'GET')),timeout=200)
  result=json.loads(r.read() or b'{}')
  if type(result)==list:
   assert r.status==want
   print(role,path,r.status,len(result))
   return result,r.headers.get('ETag')
  print(role,path,r.status,r.headers.get('ETag'),round(time.monotonic()-start,2),len(result.get("changes",[])),len(result.get("issues",[])),result.get("issues",[])[:2],result.get('before'),result.get('after'))
  assert r.status==want
  return result,r.headers.get('ETag')
 except h.HTTPError as ex:
  print(path,ex.status,ex.read()[:350].decode(errors='ignore'))
  if ex.status!=want:raise
try:
 data,etag=req("planning/draft")
 print(data["termStart"],data["termEnd"],len(data["draft"]))
 req("planning/preview",{"action":"check"})
 req("planning/preview",{"action":"build","start":"2026-11-16","weeks":17})
 req('planning/preview',dict(action='build',start="2026-12-21",weeks=53),want=400)
 req('planning/preview',dict(action='build',group="ДИ-31",start="2026-12-21",dayIndex=1))
 req('planning/preview',dict(action='build',group="ДИ-31",start="2026-12-21"))
 req('schedule?from=2026-12-01&to=2027-01-30',role='s1',want=400)
 req('schedule?from=2026-12-14&to=2026-12-20',role='s1')
 data,etag=req("planning/draft")
 assert data["status"]=="Черновик"
 req("planning/draft",role="s1",want=403)
 req("planning/preview",{"action":"check"},role="t1",want=403)
 rows=data["draft"]
 x,y=[x for x in rows if x["day"]=="2026-12-21" and x["group"]==rows[0]["group"]][:2]
 move=dict(action="move",lessonId=x["id"],day=y["day"],slot=y["slot"])
 preview,rev=req("planning/preview",move,etag)
 assert rev==etag and len(preview["changes"])>=2 and not preview["issues"]
 req("planning/apply",dict(move,lessonId=data["completed"][0]),etag,want=409)
 req("planning/apply",move,etag,role="v1",want=403)
 saved,new=req("planning/apply",move,etag)
 assert saved==preview
 req("planning/apply",move,etag,want=412)
 obj,etag=req("desktop/college")
 assert all(q["after"] in obj["draft"] for q in saved["changes"])
 assert x in obj["live"]
 for role,status in [("d1","На согласовании"),("v1","Согласовано"),("d1","Черновик")]:
  obj,etag=req("desktop/college",role=role)
  obj["status"]=status
  if status=="Черновик":
   obj["live"]=obj["draft"]
   obj["history"].insert(0,dict(at="2026-12-17T22:00:00",author="qa",title="qa",lessons=obj["live"]))
  req("desktop/college",obj,etag,role,want=204)
 print(sql("set search_path=campus;select count(*) from conflicts((select id from schedule_versions where status='published'));"))
 mob,_=req('schedule?from=2026-12-21&to=2026-12-25')
 assert any(row['id']==x['id'] and row['startsAt'][11:16]==next(b['start'][:5] for b in data['bells'] if b['slot']==y['slot'] and '1' in b['days']) for row in mob)
 d,e=req("desktop/college")
 done=set(d['completed'])
 d["draft"]=[x for x in d["draft"] if x["id"] in done]
 assert len(d['draft'])==1201
 req("desktop/college",d,e,want=204)
 cmd=dict(action="build",start="2026-11-16",weeks=17)
 p,e=req("planning/preview",cmd)
 assert len(p["changes"])==3899 and not p['issues']
 actual,_=req("planning/apply",cmd,e)
 assert actual==p
 req("planning/preview",{"action":"check"})
 for role,status in [("d1","На согласовании"),("v1","Согласовано"),("d1","Черновик")]:
  obj,etag=req("desktop/college",role=role)
  obj["status"]=status
  if status=="Черновик":
   obj["live"]=obj["draft"]
   obj["history"].insert(0,dict(at="2026-12-17T22:00:00",author="qa",title="qa",lessons=obj["live"]))
  req("desktop/college",obj,etag,role,want=204)
 print(sql("set search_path=campus;select count(*) from conflicts((select id from schedule_versions where status='published'));"))
 import uuid,datetime
 uid=str(uuid.uuid4())
 name='qa-'+uid[:8]
 def get(role):return req('desktop/college',role=role)
 def put(role,val,etag,want=204):return req('desktop/college',val,etag,role,want)
 st,_=get('s1')
 student=st["accounts"][0]
 t,e=get("t1")
 teacher=t["accounts"][0]
 group=student["group"]
 lesson=next(x for x in t["live"] if x["group"]==group and x["id"] in t["completed"])
 t["marks"]=[m for m in t["marks"] if (m["lessonId"],m["student"])!=(lesson["id"],student["name"])]
 t["marks"].append(dict(lessonId=lesson["id"],student=student["name"],value="5",presence="Опоздал",comment=name))
 t["assignments"].append(dict(id=uid,title=name,author=teacher["name"],group=group,subject=lesson["subject"],details="QA",dueAt="2027-02-20T13:00:00",maxPoints=5,attachmentName="",attachmentKey="",notifyGroup=True))
 put('t1',t,e)
 for role in ('s1','p1'):
  obj,rev=get(role)
  assert any(m["comment"]==name and m["presence"]=="Опоздал" for m in obj["marks"])
  assert any(q["id"]==uid for q in obj["assignments"])
 assert not any(m["comment"]==name for m in get("s2")[0]["marks"])
 req("me/assignments/"+uid+"/submit",dict(answer='answer'),role="s1",want=204)
 t,e=get('t1')
 answer=next(q for q in t["submissions"] if q["taskId"]==uid)
 answer.update(points=6,feedback="checked")
 put("t1",t,e,400)
 answer.update(points=4)
 put("t1",t,e)
 req("me/assignments/"+uid+"/submit",dict(answer='later'),role="s1",want=409)
 assert any(q["taskId"]==uid and q["points"]==4 for q in get('p1')[0]["submissions"])
 t,e=get("t1")
 a=dict(title=name,kind="Мастер-класс",department="Дизайн",start="2027-02-07T10:00:00",minutes=120,room=t["rooms"][0]["number"],host=teacher["name"],seats=1,taken=0,description=name)
 t["events"].append(a)
 put("t1",t,e)
 ev=sql("select id from campus.events where title='"+name+"'")
 path="events/"+ev+"/bookings"
 book=dict(remindBeforeStart=True)
 ticket,_=req(path,book,role="s1",want=201)
 req(path,book,role="s2",want=409)
 req("me/bookings/"+ticket['id'],role="s1",method="DELETE",want=204)
 req(path,book,role="s2",want=201)
 print("QA PASS")
 t,e=req("desktop/college",role="t1")
 teacher=t["accounts"][0]
 previous=teacher["name"]
 new="QA Teacher"
 teacher.update(name=new,city="Москва")
 for l in t["live"]:
  if l["teacher"]==previous:l["teacher"]=new
 for a in t["assignments"]:
  if a["author"]==previous:a["author"]=new
 req('desktop/college',t,e,'t1',want=204)
 updated,e=req("desktop/college",role="t1")
 assert len(updated["live"])==len(t["live"]) and updated["accounts"][0]["city"]=="Москва" and all(x['teacher']==new for x in updated["live"])
 res,_=req('planning/preview',dict(action="check"))
 assert not res['issues']
 d,e=req('desktop/college')
 d["draft"][0]["slot"]=8
 req('desktop/college',d,e,want=409)
 student,e=req("desktop/college",role="s1")
 student["draft"]=[t["live"][0]]
 req('desktop/college',student,e,"s1",want=403)
 for path in ('me','me/notifications','me/assignments','me/grades','me/submissions','me/deadlines?from=2026-12-14&to=2026-12-20','me/bookings','events','departments'):
  req(path,role="s1")
 print('PROFILE PASS')
 import uuid
 def blob(path,role,content=None,want=200):
  req('me',role=role)
  try:
   with h.urlopen(h.Request(base+path,data=content,headers={"Authorization":"Bearer "+tokens[role],"Content-Type":"application/octet-stream"})) as r:
    assert r.status==want
    return r.read()
  except h.HTTPError as ex:
   print(role,path,ex.status)
   assert ex.status==want
 blob("desktop/files","s1",b"unauthorized",403)
 payload=b"campus-attachment-test"
 key=blob("desktop/files","t1",payload).decode()
 t,e=req('desktop/college',role="t1")
 task=next(x for x in t['assignments'] if x['group']=="ДИ-31")
 task.update(attachmentKey=key,attachmentName="check.txt")
 req('desktop/college',t,e,'t1',want=204)
 assert blob('desktop/files/'+key,"s1")==payload
 other=sql("select split_part(email,'@',1) from campus.api_people where role_code='student' and cohort<>'ДИ-31' limit 1")
 blob('desktop/files/'+key,other,None,403)
 req("me/notifications/read-all",{},role="s1",method="POST")
 assert req("me/notifications",role="s1")[0]["unreadCount"]==0
 d,e=req("desktop/college")
 x=next(x for x in d["live"] if x['day']=='2026-12-21' and x['group']=="ДИ-31")
 a=dict(title='qa overlap',kind="Мастер-класс",department="Дизайн",start=x["day"]+"T"+next(b["start"] for b in d["bells"] if "1" in b["days"] and b["slot"]==x["slot"]),minutes=40,room=x["room"],host=d["accounts"][0]["name"],seats=1,taken=0,description="qa")
 d['events'].append(a)
 req("desktop/college",d,e,want=409)
 a["room"]=next(r['number'] for r in d['rooms'] if not any(z['room']==r['number'] and z['slot']==x['slot'] and z['day']==x['day'] for z in d['live']))
 req("desktop/college",d,e,want=204)
 ev=sql("select id from campus.events where title='qa overlap'")
 req("events/"+ev+"/bookings",dict(remindBeforeStart=False),role="s1",want=409)
 print('FILES AND EVENTS PASS')
 request=dict(text="QA message")
 req('me/curator-messages',request,role='s1',want=204)
 req('me/curator-messages',request,role='p1',want=204)
 req('me/curator-messages',request,role='t1',want=403)
 req('me/curator-messages',dict(text=' '),role='s1',want=400)
 assert sql("select count(*) from campus.notifications where category='message' and body='QA message'")=="2"
 d,e=req('desktop/college',role="s1")
 assert len(d['subjectDepartments'])==40 and sum(1 for a in d['events'] if a['outcomes'])==118
 print("CURATOR PASS")
finally:
 for token in tokens.values():
  sql("delete from campus.sessions where token_hash='"+hashlib.sha256(token.encode()).hexdigest().upper()+"'")
