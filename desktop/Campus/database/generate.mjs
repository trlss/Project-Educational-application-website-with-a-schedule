// node generate.mjs demo|full 2026-12-14 seed.sql (UTF-8)
import {createHash,scryptSync} from 'node:crypto'
import {writeFileSync} from 'node:fs'
const [mode='demo',anchor='2026-12-14',file='seed.sql',seed='20261215']=process.argv.slice(2)
if(!['demo','full'].includes(mode)||!/^\d{4}-\d\d-\d\d$/.test(anchor)||new Date(anchor).getUTCDay()!==1)throw Error('Нужны demo или full и дата понедельника')
const full=mode==='full', G=full?20:3,N=full?25:10,T=full?25:6,S=full?40:12,P=full?300:5,W=full?17:4,past=full?4:1
const day=i=>new Date(Date.parse(anchor)+(i-past*7)*86400000).toISOString().slice(0,10)
const at=(i,t='08:00')=>day(i)+' '+t+'+03'
const each=(n,fn)=>{for(let i=0;i<n;i++)fn(i)}
const hash=x=>createHash('sha256').update(seed+':'+x).digest('hex')
const id=x=>hash(x).slice(0,32).replace(/(.{8})(....)(....)(....)(.*)/,'$1-$2-$3-$4-$5')
const fields={
  users: ["id","email","password_hash","display_name","photo_key","city","bio","interests","status"],
  roles: ["id","code","name"],
  user_roles: ["id","user_id","role_id"],
  sessions: ["id","user_id","token_hash","expires_at","revoked_at","last_seen_at"],
  departments: ["id","code","name","description","color_key"],
  study_groups: ["id","code","department_id","admission_year","course_year","planned_size","active"],
  subgroups: ["id","group_id","name"],
  students: ["user_id","student_number","enrolled_on","status"],
  enrollments: ["id","student_id","group_id","subgroup_id","valid_from","valid_to"],
  teachers: ["user_id","department_id","qualification","contract_hours_week","max_hours_week"],
  guardian_students: ["id","guardian_id","student_id","relationship","verified_at","valid_to"],
  group_curators: ["id","group_id","curator_id","valid_from","valid_to"],
  consents: ["id","subject_id","signed_by_id","purpose","document_version","accepted_at","revoked_at"],
  subjects: ["id","code","title","short_title","department_id","is_difficult","prefer_double"],
  teacher_subjects: ["id","teacher_id","subject_id","valid_from","valid_to"],
  teacher_constraints: ["id","teacher_id","weekday","slot_no","valid_from","valid_to","kind","hard","weight","reason"],
  room_types: ["id","code","name","equipment"],
  rooms: ["id","building","number","floor","room_type_id","capacity","max_parallel_groups","active"],
  subject_room_types: ["id","subject_id","room_type_id","format","priority"],
  academic_periods: ["id","parent_id","kind","title","starts_on","ends_on"],
  bell_schedules: ["id","name","active_from","active_to"],
  bell_slots: ["id","bell_schedule_id","slot_no","starts_at","ends_at","academic_hours"],
  calendar_days: ["id","day","group_id","mode","bell_schedule_id","reason","transfer_to"],
  curriculum_items: ["id","period_id","group_id","subgroup_id","subject_id","weekly_hours","total_hours","kind"],
  teaching_assignments: ["id","curriculum_item_id","teacher_id","assigned_hours","format"],
  assessments: ["id","curriculum_item_id","kind","scheduled_on","room_id","examiner_id"],
  elective_enrollments: ["id","curriculum_item_id","student_id","valid_from","valid_to"],
  schedule_versions: ["id","period_id","parent_version_id","version_no","status","author_id","approved_by_id","approved_at","published_at","published_by_id"],
  lessons: ["id","curriculum_item_id","origin_lesson_id"],
  lesson_versions: ["id","version_id","lesson_id","teaching_assignment_id","teacher_id","room_id","day","bell_slot_id","starts_at","ends_at","academic_hours","format","status","platform","meeting_url","locked"],
  schedule_changes: ["id","version_id","lesson_id","actor_id","action","previous_values","new_values","reason","batch_id","changed_at"],
  audit_log: ["id","actor_id","action","entity_type","entity_id","before_json","after_json","occurred_at"],
  teacher_absences: ["id","teacher_id","starts_at","ends_at","reason","created_by_id"],
  teacher_presence: ["id","teacher_id","building","observed_at","expires_at","status"],
  substitutions: ["id","version_id","lesson_id","absence_id","original_teacher_id","substitute_id","alternate_subject_id","action","agreed_at","assigned_by_id"],
  scheduling_rules: ["id","period_id","group_id","rule_code","hard","weight","parameters_json"],
  generation_runs: ["id","input_version_id","output_version_id","initiated_by_id","scope_json","rules_snapshot","status","score_before","score_after","started_at","finished_at"],
  schedule_issues: ["id","version_id","run_id","lesson_id","conflicting_lesson_id","rule_code","severity","weight","message","state"],
  lesson_records: ["id","lesson_id","version_id","actual_teacher_id","actual_subject_id","actual_hours","topic","conducted_at","recorded_by_id","substitution_id"],
  attendance: ["id","lesson_record_id","student_id","status","comment","marked_by_id"],
  grades: ["id","lesson_record_id","assessment_id","assignment_id","student_id","value","category","comment","graded_by_id","graded_at"],
  assignments: ["id","author_id","group_id","subgroup_id","subject_id","lesson_id","title","details","due_at","status"],
  assignment_submissions: ["id","assignment_id","student_id","submitted_at","attempt","answer","file_key","status"],
  events: ["id","title","type","department_id","organizer_id","speaker_id","external_speaker","starts_at","ends_at","room_id","location_text","meeting_url","capacity","description","outcomes","audience","status"],
  event_bookings: ["id","event_id","student_id","confirmation_code","booked_at","status","cancelled_at","remind_before_minutes"],
  notifications: ["id","recipient_id","category","title","body","source_type","source_id","created_at","read_at"],
  notification_preferences: ["id","user_id","category","channel","enabled","lead_minutes"],
  messages: ["id","sender_id","recipient_id","group_id","body","sent_at","read_at"],
  notification_endpoints: ["id","user_id","channel","endpoint","verified_at","disabled_at"],
  notification_outbox: ["id","notification_id","endpoint_id","deduplication_key","scheduled_at","state","attempts","next_attempt_at","sent_at","last_error"],
  import_batches: ["id","created_by_id","entity_type","file_name","checksum","state","row_count","totals_json","errors_json","applied_at"]
}
const rows={}
function add(table,...values){
 if(values.length!==fields[table].length)throw Error(table+': '+values.length+' / '+fields[table].length)
 ;(rows[table]??=[]).push(values)
}
const D=i=>id('dep'+i%3), A=i=>id('s'+i), B=i=>id('t'+i), H=i=>id('p'+i), R=i=>id('room'+i), C=i=>id('group'+i), U=i=>id('subject'+i)
const admin=id('d0'),director=id('v0'),period=id('sem'),live=id('vLive'),archive=id('vOld'),draft=id('vDraft')
const roles=['student','teacher','parent','curator','dispatcher','director']
roles.forEach((r,i)=>add('roles',id(r),r,['Студент','Преподаватель','Родитель','Куратор','Диспетчер','Завуч'][i]))
const role=(u,r)=>add('user_roles',id(u+r),u,id(r))
const names=['Алексей','Денис','Олег','Максим','Антон','Иван','Семён','Павел','Тимур','Михаил','Никита','Матвей','Илья','Роман','Юрий','Пётр','Ярослав','Данил','Артур','Лев']
const surnames='Смирнов Петров Иванов Попов Козлов Зайцев Воронов Сергеев Орлов Макаров Морозов Егоров Титов Жуков Соколов Быков Власов Львов Крылов Романов Громов Мельников Осипов Волков Карпов'.split(' ')
function user(prefix,i,r,name){
 const u=id(prefix+i),mail=prefix+(i+1)+'@example.test'
 const salt=hash(mail).slice(0,32)
 const pass=i<2?'scrypt$16384$8$1$'+salt+'$'+scryptSync('campus-demo',salt,32).toString('hex'):null
 add('users',u,mail,pass,name??names[i%20]+' '+surnames[Math.floor(i/20)%25],null,'Москва','Учебный профиль','{Музыка,Спорт}','active')
 role(u,r)
}
user('d',0,'dispatcher','Антон Волков')
if(full)user('d',1,'dispatcher','Илья Львов')
user('v',0,'director','Мария Лебедева')
;['Дизайн','IT и разработка','Маркетинг'].forEach((x,i)=>add('departments',D(i),['DI','IT','MR'][i],x,'Отделение '+x,['design','it','marketing'][i]))
each(T,i=>{
 user('t',i,'teacher',['Ирина Романова','Елена Соколова'][i])
 add('teachers',B(i),D(i),'Высшая категория',24,30)
 add('teacher_constraints',id('tc'+i),B(i),6,null,day(0),null,'unavailable',true,null,'Методический день')
 add('teacher_presence',id('pr'+i),B(i),'А',at(past*7),at(past*7,'18:00'),'present')
})
each(G,g=>{
 let year=[3,2,1,4][g%4]
 add('study_groups',C(g),['ДИ','ИТ','МР'][g%3]+'-'+year+(1+Math.floor(g/3)),D(g),Number(day(0).slice(0,4))-year+1,year,N,true)
 each(2,b=>add('subgroups',id('sub'+(2*g+b)),C(g),'АБ'[b]))
 role(B(g),'curator')
 add('group_curators',id('cur'+g),C(g),B(g),day(0),null)
})
each(G*N,i=>{
 user('s',i,'student',['Даша Ковалёва','Олег Смирнов'][i])
 const g=Math.floor(i/N),hist=full&&i<5
 add('students',A(i),'ST-'+(1000+i),day(hist?-90:0),'active')
 if(hist)add('enrollments',id('hist'+i),A(i),C(1),null,day(-90),day(0))
 add('enrollments',id('en'+i),A(i),C(g),id('sub'+(2*g+Number(i%N>=Math.floor(N/2)))),day(0),null)
 add('notification_endpoints',id('end'+i),A(i),'test','mock://student/'+i,at(0),null)
 add('notification_preferences',id('pref'+i),A(i),'schedule','test',true,15)
})
each(P,i=>{
 user('p',i,'parent',i===0?'Вера Ковалёва':undefined)
 const link=j=>add('guardian_students',id('guard'+i+'-'+j),H(i),A(j),'Представитель',at(0),null)
 link(i)
 if(!i)link(1)
 if(full&&i<200)link(i+300)
})
const types=['Аудитория','Компьютерный класс','3D','Виртуальные машины','Мастерская','Спортзал']
types.forEach((x,i)=>add('room_types',id('type'+i),'R'+i,x,'{Проектор}'))
const rooms=full?30:8
each(rooms,i=>add('rooms',R(i),'А',String(101+i),1,id('type'+(i>=rooms-2?5:i%6)),i>=rooms-2?50:30,i>=rooms-2?2:1,true))
const titles='Основы дизайна|Программирование|Маркетинг|Композиция|Базы данных|Аналитика|Типографика|Веб-разработка|Продажи|Живопись|Информатика|Экономика|Фотография|Алгоритмы|Менеджмент|Рисунок|Математика|Статистика|История искусств|Сети|Реклама|Цветоведение|Английский язык|Логистика|Иллюстрация|Тестирование|Финансы|3D-моделирование|Операционные системы|Социология|Вёрстка|Архитектура ПО|Право|Брендинг|Физика|Копирайтинг|Анимация|Робототехника|Психология|Проектная практика'.split('|')
each(S,i=>{
 add('subjects',U(i),'S'+(i+1),titles[i],null,D(i),i%3===1,i%4===0)
 each(6,k=>add('subject_room_types',id('rt'+i+'-'+k),U(i),id('type'+k),null,k+1))
 const t=full?i%25:i<6?i:(Math.floor((i-6)/2)+4+i%2)%6
 each(full||i<6?2:1,b=>add('teacher_subjects',id('permit'+i+'-'+b),B((t+b*(full?20:3))%T),U(i),day(0),null))
})
add('academic_periods',id('year'),null,'year','Учебный год',day(0),day(364))
add('academic_periods',period,id('year'),'semester','Семестр 1',day(0),day(W*7-1))
if(full){
 add('academic_periods',id('sem2'),id('year'),'semester','Семестр 2',day(140),day(258))
 each(4,i=>add('academic_periods',id('mod'+i),i<2?period:id('sem2'),'module','Модуль '+(i+1),day((i<2?0:140)+i%2*56),day((i<2?0:140)+(i%2?118:55))))
}
const time=m=>String(Math.floor(m/60)).padStart(2,'0')+':'+String(m%60).padStart(2,'0')
function slot(b,k){let m=540+k*(b?80:100);return [id('slot'+b+k),time(m),time(m+(b?70:90))]}
each(2,b=>{
 add('bell_schedules',id('bell'+b),b?'Сокращённая':'Обычная',day(0),null)
 each(5,k=>{let [s,a,z]=slot(b,k);add('bell_slots',s,id('bell'+b),k+1,a,z,2)})
})
each(full?365:28,i=>{
 let study=i%7<5&&(i<W*7||i>=140&&i<259)
 add('calendar_days',id('day'+i),day(i),null,study?'study':i%7>=5?'weekend':'vacation',study?id('bell'+Number(i%7===4)):null,null,null)
})
const version=(v,p,n,status,prev,pub)=>add('schedule_versions',v,p,prev,n,status,admin,pub?director:null,pub?at(-4+n):null,pub?at(-3+n):null,pub?admin:null)
version(archive,period,1,'archived',null,true)
version(live,period,2,'published',archive,true)
version(draft,period,3,'draft',live,false)
if(full)version(id('review'),id('sem2'),1,'review',null,false)

const order=full?[0,1,5,10,15,20,6,11,16,21]:[0,1,2,3,4,5]
const week=full?[0,1,2,3,4,5,6,7,8,9,0,2,3,4,5]:[0,1,2,3,4,5,0,1,2,3]
let marks=0,gradeCount=0
each(G,g=>each(order.length,j=>{
 const t=(g+order[j])%T,s=full?(j>=5&&t<15?t+25:t):j>=4?6+2*g+j-4:t
 const ci=id('ci'+g+'-'+j),ta=id('ta'+ci),hours=week.filter(x=>x===j).length*2
 add('curriculum_items',ci,period,C(g),null,U(s),hours,hours*W,'required')
 add('teaching_assignments',ta,ci,B(t),hours*W,'Лекция')
 if(full||j<4)add('assignments',id('hw'+ci),B(t),C(g),null,U(s),null,'Практикум. '+titles[s],'Решите задачи и приложите отчёт.',at(past*7+j-2,'18:00'),'published')
 each(W,w=>week.forEach((v,k)=>{
  if(v!==j)return
  const per=week.length/5,d=w*7+Math.floor(k/per),b=Number(d%7===4),[sl,start,end]=slot(b,k%per)
  const l=id('lesson'+ci+'-'+k+'-'+w),rec=id('rec'+l)
  add('lessons',l,ci,null)
  const absent=k<2&&(full?w<4&&t>=1&&t<=4&&w*4+t<=15:w===0&&t<=1)
  const actual=absent?(t+(full?20:3))%T:t
  const sub=absent?id('substitute'+l):null
  if(absent){
   let a=id('absence'+w+'-'+t)
   if(!k)add('teacher_absences',a,B(t),at(d,'09:00'),at(d,'12:10'),'Командировка',admin)
   add('substitutions',sub,live,l,a,B(t),B(actual),null,'replace',at(d),admin)
  }
  for(const z of [archive,live,draft]){
   const moved=z===draft&&g===0&&w===past&&k===0
   const [q,a,e]=moved?slot(b,4):[sl,start,end]
   add('lesson_versions',id(z+l),z,l,ta,B(z===archive?t:actual),R(g),day(d),q,a,e,2,'Лекция','scheduled',null,null,false)
   if(moved)add('schedule_changes',id('move'),z,l,admin,'move',JSON.stringify({starts_at:start}),JSON.stringify({starts_at:a}),'Проверка переноса',null,at(d-1))
  }
  if(w>=past)return
  add('lesson_records',rec,l,live,B(actual),U(s),2,titles[s]+'. Практика '+(w+1),at(d,end),B(actual),sub)
  each(N,n=>{
   let student=A(g*N+n),m=marks++
   add('attendance',id('att'+m),rec,student,m%3===0?'present':m%17===0?'absent':m%19===0?'late':m%23===0?'excused':'present',null,B(actual))
   if(m%3===0)add('grades',id('grade'+m),rec,null,null,student,['5','4','3','2','зачёт','незачёт'][gradeCount++%6],'practice',null,B(actual),at(d,end))
  })
 }))
}))
each(full?120:8,i=>{
 const e=id('event'+i),d=past*7+(i===3?-1:i+7),n=full?10:i<4?8:7
 add('events',e,['День открытых дверей','Практикум по SQL','Встреча выпускников','Защита проектов'][i]??'Мастер-класс. '+titles[i%S]+' №'+i,'workshop',D(i),admin,B(i%T),null,at(d,'18:00'),at(d,'19:00'),R(rooms-1),null,null,i===0?n:i===1?n+1:25,'Учебное мероприятие','{Практика}','{Студенты}',i===2?'cancelled':i===3?'completed':'scheduled')
 each(n,k=>add('event_bookings',id('ticket'+i+'-'+k),e,A((i+k)%(N*G)),'C-'+i+'-'+k,at(past*7-3),i===2?'cancelled':'active',i===2?at(past*7-2):null,30))
})
each(full?3000:50,i=>{
 const u=i%(N*G),n=id('notice'+i)
 add('notifications',n,A(u),i%2?'schedule':'deadline',i%2?'Расписание опубликовано':'Новое задание','Подробности в личном кабинете',null,null,at(past*7-1),i%3?null:at(past*7))
 add('notification_outbox',id('out'+i),n,id('end'+u),n,at(past*7),'test',0,null,null,null)
})
const quote=x=>x==null?'NULL':typeof x==='string'?"'"+x.replaceAll("'","''")+"'":String(x)
let sql=['BEGIN;', 'ALTER TABLE campus.event_bookings DISABLE TRIGGER reserve;', 'ALTER TABLE campus.lesson_versions DISABLE TRIGGER draft_only;', 'SET LOCAL search_path=campus,pg_catalog;', "SET LOCAL TIME ZONE 'Europe/Moscow';"]
// Insert parents before dependents, independent of generator loop order.
for(const table of Object.keys(fields)){
 const data=rows[table]??[]
 for(let i=0;i<data.length;i+=500)sql.push('INSERT INTO '+table+' ('+fields[table].join(',')+') VALUES\n'+data.slice(i,i+500).map(row=>'('+row.map(quote).join(',')+')').join(',\n')+';')
}
sql.push("ALTER TABLE lesson_versions ENABLE TRIGGER draft_only;","ALTER TABLE event_bookings ENABLE TRIGGER reserve;", "UPDATE schedule_versions SET snapshot=directory_snapshot() WHERE status IN ('published','archived');","SELECT verify_fixture('"+mode+"');",'COMMIT;')
writeFileSync(file,sql.join('\n')+'\n')
