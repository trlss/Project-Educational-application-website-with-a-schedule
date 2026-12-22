import os,sys,json,time,datetime as dt,pathlib as pl,uuid,re
from urllib.request import build_opener,Request,ProxyHandler
from urllib.error import HTTPError
D=pl.Path(__file__).resolve().parent
url,root=sys.argv[1:]
if not re.fullmatch('http://127[.]0[.]0[.]1:[0-9]+',url):raise SystemExit('Local only')
spec=(pl.Path(root)/'api/openapi.yaml').read_bytes()
http=build_opener(ProxyHandler({})); results=[]; tokens={}; meta={}
start=dt.datetime.now().astimezone().isoformat(timespec='seconds')
def test(name,path,actor='',method='GET',body=None,status=200,expect='',verify=None,etag=None):
 hdr={'Content-Type':'application/octet-stream' if isinstance(body,bytes) else 'application/json'}
 if actor:hdr['Authorization']='Bearer '+tokens[actor]
 if etag:hdr['If-Match']=etag
 if body is not None and not isinstance(body,bytes):body=json.dumps(body).encode()
 route=path if path.startswith('/') else ('/api/v1/'+path if path!='health' else '/health')
 req=Request(url+route,data=body,headers=hdr,method=method)
 then=time.perf_counter()
 try:r=http.open(req,timeout=100)
 except HTTPError as e:r=e
 with r:
  data=r.read();ms=round(1000*(time.perf_counter()-then),1)
  v=json.loads(data) if data and 'json' in r.headers.get('Content-Type','') else data
 meta['tag']=r.headers.get('ETag')
 ok=r.status==status
 if verify:
  try:ok=ok and bool(verify(v))
  except Exception:ok=False
 fact=str(r.status)
 if isinstance(v,list):fact+=f' · записей {len(v)}'
 if isinstance(v,dict) and 'items' in v:fact+=f" · записей {len(v['items'])}"
 if isinstance(v,dict) and 'code' in v:fact+=' · '+str(v['code'])
 if verify:fact+=(' · условие выполнено' if ok else ' · условие не подтверждено')
 if status==204 and data:ok=False
 row=[f'API-{len(results)+1:02}',name,actor or 'гость',method+' '+route,str(status)+' '+expect,fact,ms,'PASS' if ok else 'FAIL']
 results.append(row)
 if not ok:print(row,flush=True)
 (D/'results.json').write_text(json.dumps(dict(start=start,end=dt.datetime.now().astimezone().isoformat(timespec='seconds'),postgres=os.environ['PG_VERSION'],rows=results),ensure_ascii=False,indent=1),encoding='utf8')
 return v
s,t,d,p,v='s3','t1','d1','p1','v1'
test('Подключение к БД','health',expect='ok, postgresql',verify=lambda x:x['status']=='ok' and x['database']=='postgresql')
test('Контракт сборки','openapi.yaml',expect='совпадает с файлом проекта',verify=lambda x:x==spec)
test('Профиль без входа','me',status=401)
test('Неверный пароль','auth/login',method='POST',body=dict(email='s3@example.test',password='wrong'),status=401)
for role,label in [(s,'student'),(t,'teacher'),(d,'dispatcher'),(p,'parent'),(v,'director')]:
 email=role+'@example.test'
 auth=test('Вход · '+label,'auth/login',method='POST',body=dict(email=email,password=os.environ['QA_SECRET']),expect='Bearer, срок 8 часов',verify=lambda a:a['accessToken'] and a['tokenType']=='Bearer' and a['expiresIn']==28800)
 tokens[role]=auth['accessToken']
 test('Профиль · '+label,'me',role,expect='роль и email совпадают',verify=lambda a:a['role']==label and a['email']==email)
test('Смена имени','me',s,'PATCH',dict(displayName='Студент Проверка'),expect='новое имя',verify=lambda a:a['displayName']=='Студент Проверка')
test('Имя сохранено','me',s,expect='Студент Проверка',verify=lambda a:a['displayName']=='Студент Проверка')
test('Отделения','departments',expect='3 отделения',verify=lambda a:len(a)==3)
test('Состояние журнала','desktop/status',expect='5100 занятий',verify=lambda a:a['lessons']==5100)
test('Гостевой доступ','desktop/guest',expect='нет оценок и ответов',verify=lambda a:not a.get('marks') and not a.get('submissions'))
test('Журнал без входа','desktop/college',status=401)
week='?from=2026-12-14&to=2026-12-20'
test('Занятия студента','schedule'+week,s,expect='15 пар, начало раньше конца',verify=lambda a:len(a)==15 and all(i['startsAt']<i['endsAt'] for i in a))
test('Период 31 день','schedule?from=2026-12-01&to=2026-12-31',s,expect='есть пары',verify=bool)
test('Период 32 дня','schedule?from=2026-12-01&to=2027-01-01',s,status=400)
test('Обратный интервал','schedule?from=2026-12-20&to=2026-12-14',s,status=400)
test('Дедлайны','me/deadlines'+week,s,expect='список',verify=lambda a:isinstance(a,list))
test('Оценки и посещаемость','me/grades',s,expect='есть урок, оценка и посещаемость',verify=lambda a:a and all({'lessonId','value','presence'}<=i.keys() for i in a))
test('Пустое сообщение','me/curator-messages',s,'POST',dict(text=' '),400)
test('Сообщение куратору','me/curator-messages',s,'POST',dict(text='QA local'),204)
opt='me/notification-settings'
prefs=test('Получить настройки',opt,s)
prefs['schedule']=not prefs['schedule']
test('Изменить подписку',opt,s,'PUT',prefs,expect='настройки совпадают',verify=lambda a:a==prefs)
test('Повторно прочитать подписку',opt,s,expect='изменение сохранено',verify=lambda a:a==prefs)
ns='me/notifications'
notes=test('Уведомления',ns,s,expect='есть записи',verify=lambda a:a['items'])
if notes['items']:test('Прочитать одно',ns+'/'+notes['items'][0]['id']+'/read',s,'PUT',status=204)
test('Прочитать все',ns+'/read-all',s,'POST',expect='счётчик ≥ 0',verify=lambda a:a['updatedCount']>=0)
test('Проверить непрочитанные',ns+'?unread=true',s,expect='0 непрочитанных',verify=lambda a:not a['items'] and a['unreadCount']==0)
ev=test('Страница событий','events?limit=2',s,expect='2 события и курсор',verify=lambda a:len(a['items'])==2 and a['nextCursor'])
test('Другая страница','events?limit=2&cursor=2',s,expect='без повторов первой страницы',verify=lambda a:len(a['items'])==2 and not {x['id'] for x in ev['items']}&{x['id'] for x in a['items']})
test('Лимит 101','events?limit=101',s,status=400)
test('Несуществующее событие','events/'+str(uuid.uuid4()),s,status=404)
eid=ev['items'][0]['id']
test('Карточка события','events/'+eid,s,expect='тот же ID',verify=lambda a:a['id']==eid)
test('Запись преподавателя','events/'+eid+'/bookings',t,'POST',dict(remindBeforeStart=True),403)
test('Записи студента','me/bookings',s,expect='список записей',verify=lambda a:isinstance(a['items'],list))
test('Отмена несуществующей записи','me/bookings/'+str(uuid.uuid4()),s,'DELETE',status=404)
test('Студент загружает файл без имени','desktop/files',s,'POST',b'qa',400)
file=test('Вложение преподавателя','desktop/files',t,'POST',b'QA campus',expect='32 символа ID',verify=lambda a:len(a)==32).decode()
test('Файл без привязки','desktop/files/'+file,s,status=403)
college='desktop/college'
db=test('Журнал преподавателя',college,t,expect='есть задания и ETag',verify=lambda a:a['assignments'] and meta['tag'])
rev=meta['tag']
uid=str(uuid.uuid4())
task=dict(db['assignments'][0],id=uid,group='ДИ-31',title='QA Sync',subject='Основы дизайна',author='Ирина Романова',dueAt='2027-01-15T18:00:00',attachmentName='qa.txt',attachmentKey=file,notifyGroup=False)
db['assignments'].append(task)
test('WPF публикует тестовое ДЗ',college,t,'PUT',db,204,etag=rev)
test('Мобильный API видит ДЗ','me/assignments',s,expect='ID, заголовок и файл совпадают',verify=lambda a:any(x['id']==uid and x['title']=='QA Sync' and x['attachmentKey']==file for x in a))
test('Скачать вложение','desktop/files/'+file,s,expect='байты совпадают',verify=lambda a:a==b'QA campus')
submit='me/assignments/'+uid+'/submit'
test('Пустой ответ',submit,s,'POST',dict(answer=' '),400)
test('Родитель сдаёт ДЗ',submit,p,'POST',dict(answer='QA'),403)
for ans in ['QA1','QA2']:test('Сдать ответ '+ans,submit,s,'POST',dict(answer=ans),204)
test('Ответ после обновления','me/submissions',s,expect='только QA2',verify=lambda a:[x['answer'] for x in a if x['taskId']==uid]==['QA2'])
teacher_db=test('Десктоп видит ответ',college,t,expect='QA2 у нужного задания',verify=lambda a:any(x['taskId']==uid and x['answer']=='QA2' for x in a['submissions']))
test('Запись со старым ETag',college,t,'PUT',db,412,etag=rev)
answer=next(i for i in teacher_db['submissions'] if i['taskId']==uid)
teacher_db=test('Обновить журнал перед оценкой',college,t)
tag=meta['tag']
answer=next(i for i in teacher_db['submissions'] if i['taskId']==uid)
answer.update(points=task['maxPoints']+1,feedback='QA')
test('Балл выше максимального',college,t,'PUT',teacher_db,400,etag=tag)
answer.update(points=task['maxPoints'])
test('Выставить максимальный балл',college,t,'PUT',teacher_db,204,etag=tag)
test('Студент видит балл и отзыв','me/submissions',s,expect='максимум и QA',verify=lambda a:any(i['taskId']==uid and i['points']==task['maxPoints'] and i['feedback']=='QA' for i in a))
test('Пересдача после проверки',submit,s,'POST',dict(answer='QA3'),409)
test('Студент открывает черновик','planning/draft',s,status=403)
preview='planning/preview'
test('Преподаватель меняет план',preview,t,'POST',dict(action='check'),403)
test('Недопустимые 53 недели',preview,d,'POST',dict(action='build',start='2026-11-16',weeks=53),400)
test('Аудит конфликтов',preview,d,'POST',dict(action='check'),expect='нет замечаний',verify=lambda a:a['issues']==[])
test('Пересборка семестра',preview,d,'POST',dict(action='build',start='2026-11-16',weeks=17),expect='есть изменения без конфликтов',verify=lambda a:a['changes'] and not a['issues'])
data=test('Черновик диспетчера','planning/draft',d,expect='есть занятия',verify=lambda a:len(a['draft'])>0)
rev=meta['tag']
x,y=[r for r in data['draft'] if r['day']=='2026-12-21' and r['group']==data['draft'][0]['group']][:2]
move=dict(action='move',lessonId=x['id'],day=y['day'],slot=y['slot'])
plan=test('Перенос в занятый слот',preview,d,'POST',move,expect='перенос ≥ 2 пар без конфликтов, ETag прежний',verify=lambda a:len(a['changes'])>=2 and not a['issues'] and meta['tag']==rev,etag=rev)
apply='planning/apply'
test('Защита проведённой пары',apply,d,'POST',dict(move,lessonId=data['completed'][0]),409,etag=rev)
test('Запрет применения завучем',apply,v,'POST',move,403,etag=rev)
test('Сохранить перенос',apply,d,'POST',move,expect='совпадает с предпросмотром',verify=lambda a:a==plan,etag=rev)
test('Повтор со старой версией',apply,d,'POST',move,412,etag=rev)
test('Проверить сохранённый план',college,d,expect='черновик обновлён, публикация прежняя',verify=lambda a:x in a['live'] and all(i['after'] in a['draft'] for i in plan['changes']))
for who,state in [(d,'На согласовании'),(v,'Согласовано'),(d,'Черновик')]:
 snapshot=test('Считать перед этапом «'+state+'»',college,who)
 tag=meta['tag']
 snapshot['status']=state
 if state=='Черновик':
  snapshot['live']=snapshot['draft']
  snapshot['history'].insert(0,dict(at=dt.datetime.now().isoformat(timespec='seconds'),author='qa',title='qa',lessons=snapshot['live']))
 test('Публикация и новый черновик' if state=='Черновик' else state,college,who,'PUT',snapshot,204,etag=tag)
clock=next(b['start'][:5] for b in data['bells'] if b['slot']==y['slot'] and '1' in b['days'])
test('Перенос в опубликованном расписании','schedule?from=2026-12-21&to=2026-12-25',d,expect='ID и новое время совпадают',verify=lambda a:any(i['id']==x['id'] and i['startsAt'][11:16]==clock for i in a))
obj=test('Загрузить аудитории',college,d)
tag=meta['tag']
future = dt.datetime.now(dt.timezone(dt.timedelta(hours=3))).date() + dt.timedelta(days=2)
lesson = min((z for z in obj['live'] if z['day'] >= future.isoformat() and z['group']=='ДИ-31' and z['room']), key=lambda z: (z['day'],z['slot']))
weekday = str(dt.date.fromisoformat(lesson['day']).isoweekday() % 7)
start_time=next(b['start'] for b in obj['bells'] if weekday in b['days'] and b['slot']==lesson['slot'])
event=dict(title='QAoverlap',kind='Мастер-класс',department='Дизайн',start=lesson['day']+'T'+start_time,minutes=40,room=lesson['room'],host=obj['accounts'][0]['name'],seats=1,taken=0,description='QA')
obj['events'].append(event)
test('Событие в занятой аудитории',college,d,'PUT',obj,409,etag=tag)
event['room']=next(r['number'] for r in obj['rooms'] if not any(z['room']==r['number'] and z['slot']==lesson['slot'] and z['day']==lesson['day'] for z in obj['live']))
obj['events'].append(dict(event,title='QAfree',start=(future + dt.timedelta(days=(6-future.weekday())%7)).isoformat()+'T17:00:00'))
test('Добавить события в свободной аудитории',college,d,'PUT',obj,204,etag=tag)
for title in ['QAoverlap','QAfree']:
 found=test('Поиск '+title,'events?q='+title,s,expect='1 событие',verify=lambda a:len(a['items'])==1)
 if not found['items']:continue
 path='events/'+found['items'][0]['id']
 booking=dict(remindBeforeStart=False)
 if title=='QAoverlap':
  test('Запись поверх пары',path+'/bookings',s,'POST',booking,409)
 else:
  booked=test('Занять последнее место',path+'/bookings',s,'POST',booking,201,'есть код',lambda a:a['confirmationCode'])
  test('Повторная запись',path+'/bookings',s,'POST',booking,409)
  test('Мест не осталось',path,s,expect='0 мест',verify=lambda a:a['availableSeats']==0)
  if 'id' in booked:test('Отмена брони','me/bookings/'+booked['id'],s,'DELETE',status=204)
  test('Место вернулось',path,s,expect='1 место',verify=lambda a:a['availableSeats']==1)
test('Корень API','/',expect='точный JSON',verify=lambda a:a==dict(name='Campus API',version='1.0',status='running',health='/health',documentation='/api/v1/openapi.yaml'))
check='planning/week-check?date=2026-12-23'
compare='planning/compare?date=2026-12-23'
test('Проверка недели без входа',check,status=401)
test('Студенту запрещена проверка недели',check,s,status=403)
test('Студенту запрещено сравнение',compare,s,status=403)
test('Некорректный источник',check+'&source=other',d,status=400)
test('Некорректная дата','planning/compare?date=abc',v,status=400)
before=test('Черновик перед сравнением','planning/draft',v)
rev=meta['tag']
for source in ('live','draft'):
 test('Проверка недели · '+source,check+'&source='+source,v,expect='понедельник, занятия, ETag',verify=lambda a:a['monday']=='2026-12-21' and a['source']==source and a['checkedLessons']>0 and meta['tag']==rev)
test('Отфильтрованная проверка учитывает всю неделю',check+'&source=draft&group=%D0%94%D0%98-31',v,expect='все занятия в счётчике',verify=lambda a:a['checkedLessons']==len([x for x in before['draft'] if '2026-12-21'<=x['day']<='2026-12-27' and x['active']]) and all(x['lesson']['group']=='ДИ-31' for x in a['conflicts']))
test('Устаревший ETag при сравнении',compare,v,etag='"stale"',status=412)
def ranked(a):
 items=a['variants']
 def order(i): return (not i['acceptable'],len(i['result']['issues']),i['result']['after'],len(i['result']['changes']))
 return sorted(i['request']['dayIndex'] for i in items)==list(range(-1,5)) and all(i['acceptable']==(not i['result']['issues'] and i['result']['after']<=i['result']['before']) for i in items) and items==sorted(items,key=order) and len({i['result']['before'] for i in items})==1 and meta['tag']==rev
test('Сравнение шести вариантов',compare,v,etag=rev,expect='единый исходный штраф, сортировка, ETag',verify=ranked)
test('Сравнение не сохраняет черновик','planning/draft',v,expect='данные и ETag прежние',verify=lambda a:a==before and meta['tag']==rev)
teach=test('Расписание преподавателя для журнала','schedule?from=2026-12-14&to=2026-12-20',t,verify=bool)
own=next(x for x in teach if x['group']=='ДИ-31' and x['status']!='cancelled')
journal='teacher/lessons/'+own['id']+'/journal'
students=test('Журнал: ученики своего занятия',journal,t,verify=bool)
test('Журнал: студенту запрещён список',journal,s,status=403)
test('Журнал: чужой преподаватель не получает список',journal,v,status=403)
student=students[0]
if not student['name']: raise RuntimeError('No student name')
target='teacher/lessons/'+own['id']+'/students/'+student['studentId']
test('Журнал: неверная оценка',target+'/grade',t,'PUT',dict(value='7'),400)
test('Журнал: оценка ученику',target+'/grade',t,'PUT',dict(value='5',comment='Mobile grade'),204)
test('Журнал: посещаемость ученика',target+'/attendance',t,'PUT',dict(value='Опоздал',comment='Mobile attendance'),204)
test('Журнал: обе отметки и комментарии сохранены',journal,t,verify=lambda a:any(x['studentId']==student['studentId'] and x['grade']=='5' and x['gradeComment']=='Mobile grade' and x['attendance']=='Опоздал' and x['attendanceComment']=='Mobile attendance' for x in a))
test('Журнал: WPF видит оценку и посещаемость',college,t,verify=lambda a:any(x['lessonId']==own['id'] and x['student']==student['name'] and x['value']=='5' and x['presence']=='Опоздал' for x in a['marks']))
test('Журнал: очистка посещаемости',target+'/attendance',t,'PUT',dict(value='—'),204)
test('Журнал: оценка не удалена',journal,t,verify=lambda a:any(x['studentId']==student['studentId'] and x['grade']=='5' and x['attendance'] is None for x in a))
home='teacher/assignments'
due=(dt.datetime.now(dt.timezone(dt.timedelta(hours=3)))+dt.timedelta(days=10)).isoformat()
attachment=test('ДЗ: загрузка вложения преподавателем','desktop/files',t,'POST',b'mobile fixture',200)
home_body=dict(group=own['group'],subject=own['title'],title='Mobile QA',details='Mobile fixture',dueAt=due,maxPoints=10,notifyGroup=True,attachmentKey=attachment.decode(),attachmentName='qa.txt')
test('ДЗ: запрет для студента',home,s,'POST',home_body,403)
test('ДЗ: чужой предмет',home,t,'POST',dict(home_body,subject='No such subject'),403)
test('ДЗ: неверный максимум',home,t,'POST',dict(home_body,maxPoints=101),400)
created=test('ДЗ: создание преподавателем',home,t,'POST',home_body,201,verify=lambda a:a['id'] and a['maxPoints']==10 and a['attachmentKey']==attachment.decode())
test('ДЗ: студент видит новую работу','me/assignments',s,verify=lambda a:any(x['id']==created['id'] for x in a))
test('ДЗ: студент скачивает вложение','desktop/files/'+created['attachmentKey'],s,verify=lambda a:a==b'mobile fixture')
test('ДЗ: WPF видит новую работу',college,t,verify=lambda a:any(x['id']==created['id'] for x in a['assignments']))
upload='desktop/files'
test('Вложения: недопустимое расширение',upload+'?fileName=test.exe',t,'POST',b'abc',415)
test('Вложения: содержимое не PDF',upload+'?fileName=test.pdf',t,'POST',b'abc',415)
test('Вложения: два файла',upload+'?fileName=one.txt&fileName=two.txt',t,'POST',b'abc',400)
test('Вложения: пустой файл',upload+'?fileName=empty.txt',t,'POST',b'',413)
limit=100*1024*1024
test('Вложения: 100 МБ включительно',upload+'?fileName=max.txt',t,'POST',b'x'*limit,200,verify=lambda a:len(a)==32)
from http.client import HTTPConnection
from urllib.parse import urlsplit
conn=HTTPConnection(urlsplit(url).netloc,timeout=10)
try:
 conn.putrequest('POST','/api/v1/'+upload+'?fileName=oversize.txt')
 conn.putheader('Authorization','Bearer '+tokens[t])
 conn.putheader('Content-Type','application/octet-stream')
 conn.putheader('Content-Length',str(limit+1))
 then=time.perf_counter()
 conn.endheaders()
 reply=conn.getresponse()
 status=reply.status
 reply.read()
 row=[f'API-{len(results)+1:02}','Вложения: 100 МБ + 1 байт',t,'POST /api/v1/'+upload,'413',str(status),round((time.perf_counter()-then)*1000,1),'PASS' if status==413 else 'FAIL']
 results.append(row)
finally:
 conn.close()
submitted=test('Работа студента: загрузить один файл',upload+'?fileName=answer.TXT',s,'POST',b'student fixture',200,verify=lambda x:len(x)==32)
work_key=submitted.decode()
student_submit='me/assignments/'+created['id']+'/submit'
test('Работа студента: нельзя отправить чужой файл',student_submit,s,'POST',dict(attachmentKey=created['attachmentKey']),403)
test('Работа студента: нельзя отправить массив файлов',student_submit,s,'POST',dict(attachmentKey=[work_key,work_key]),400)
test('Работа студента: сдача только файлом',student_submit,s,'POST',dict(attachmentKey=work_key),204)
test('Работа студента: подтверждение после записи','me/submissions',s,verify=lambda a:any(x['taskId']==created['id'] and x['attachmentName']=='answer.TXT' and x['attachmentKey']==work_key for x in a))
test('Работа студента: преподаватель видит в WPF',college,t,verify=lambda a:any(x['taskId']==created['id'] and x['attachmentKey']==work_key for x in a['submissions']))
test('Работа студента: автор задания скачивает файл','desktop/files/'+work_key,t,verify=lambda x:x==b'student fixture')
test('Работа студента: другая роль не скачивает чужой файл','desktop/files/'+work_key,p,status=403)
test('Выйти','auth/logout',s,'POST',status=204)
test('Токен после выхода','me',s,status=401)
print(len(results),'cases',sum(r[-1]=='FAIL' for r in results),'failed')
