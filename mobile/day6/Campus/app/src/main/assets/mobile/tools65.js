function meeting65(x,i){
  let link;
  try{link=new URL(x.meeting)}catch{}
  if(link?.protocol!=='https:'||link.username||link.password)return 'Онлайн · нет доступной HTTPS-ссылки';
  return '<p style="overflow-wrap:anywhere">'+esc(link.href)+'</p>'+btn('Открыть встречу','College.meeting(mobileRows()['+i+'].meeting)','primary wide');
}
function tools65(){
 const s=remoteSession,main=document.querySelector('main');
 if(!s||!main)return;
 if(s.offline){
   main.insertAdjacentHTML('afterbegin',card('Сохранённая неделя · '+esc(new Date(s.offline.at).toLocaleString('ru-RU'))+
    btn('Подключиться','location.reload()','primary wide')+btn('Выйти','startLogin(4)','wide')));
   return;
 }
 if(!s.featuresStarted&&!s.oldApi){
   s.featuresStarted=true;
   campusTransport('mobile/features').then(f=>{
     if(s!==remoteSession)return;
     s.features=f;
     if(!dlg.open&&page===6&&screenM===15)render();
   }).catch(()=>{s.featuresStarted=false;s.oldApi=true});
 }
 const actions=[];
 if(page===6&&screenM===15){
   if([2,4,5].includes(role))actions.push(['История оценок','history']);
   if(role===2)actions.push(['Проверить работы','review']);
   if(s.features?.curator||role===3)actions.push(['Куратор · журнал и сообщения','curator']);
 }
 if(page===7&&role===2)actions.push(['Создать событие','event']);
 if(page===10)actions.push(['Уведомления на устройстве','alerts']);
 if(!actions.length)return;
 const box=document.createElement('div');
 box.className='actions65';
 box.innerHTML=actions.map(([label,key])=>btn(label,"panel65('"+key+"')","secondary wide")).join('');
 const anchor=main.querySelector('.headM,.catalogTop,.stats');
 if(anchor)anchor.after(box);
 else main.append(box);
}
function serverExport(){
 const s=remoteSession;
 if(s.weeks.get(week(date)[0])!=='ready')return toast('Дождитесь загрузки недели');
 const rows=s.rows.filter(x=>sameWeek(x,date)).sort((a,b)=>a[0].localeCompare(b[0])||a[1]-b[1]);
 if(!rows.length)return toast('На этой неделе пар нет');
 const table=[['Дата','Время','Группа','Подгруппа','Предмет','Преподаватель','Аудитория','Вид'],...rows.map(x=>[x[0],x[9],x[2],x[6],x[3],x[4],x[5],x.remoteType])];
 modal('Неделя · '+fmt(week(date)[0]),btn('Excel','', 'wide primary')+btn('Календарь iCal','','wide')+btn('Печать / PDF','','wide')+'<div id="exp65"></div>');
 const buttons=[...dlg.querySelectorAll('button.wide')];
 buttons[0].onclick=()=>sheet(table,'Расписание');
 buttons[1].onclick=()=>{
   const clean=x=>String(x).replace(/\\/g,'\\\\').replace(/\r?\n/g,'\\n').replace(/([,;])/g,'\\$1');
   const lines=['BEGIN:VCALENDAR','VERSION:2.0','PRODID:-//jornal_sw//Android//RU'];
   const iso=d=>d.toISOString().replace(/[-:]/g,'').slice(0,15)+'Z';
   for(const x of rows.filter(x=>x.status!=='cancelled')){
     const [a,b]=x[9].split('-').map(t=>iso(new Date(x[0]+'T'+t+':00+03:00')));
     lines.push('BEGIN:VEVENT','UID:'+x.lessonId+'@jornal_sw','DTSTAMP:'+iso(new Date()),'DTSTART:'+a,'DTEND:'+b,'SUMMARY:'+clean(x[3]),'LOCATION:'+clean(x[5]),'DESCRIPTION:'+clean(x[2]+' · '+x[4]),'END:VEVENT');
   }
   download('jornal_sw.ics','text/calendar',encode([...lines,'END:VCALENDAR',''].join('\r\n')));
 };
 buttons[2].onclick=()=>College.printSchedule('<!doctype html><meta charset="utf-8"><style>table{border-collapse:collapse;font:12px sans-serif}td{padding:5px;border:1px solid #999}tr{break-inside:avoid}tr:first-child{font-weight:bold}</style><h2>Расписание · '+esc(rows[0][0])+'</h2><table>'+table.map(r=>'<tr>'+r.map(v=>'<td>'+esc(String(v||''))+'</td>').join('')+'</tr>').join('')+'</table>');
}
async function panel65(mode){
 const s=remoteSession;
 if(!s||s.offline)return;
 const titles={history:'История оценок',event:'Новое событие',review:'Проверка работ',curator:'Куратор',alerts:'Уведомления'};
 modal(titles[mode],'<section id="extra65">Загрузка…</section>');
 const root=dlg.querySelector('#extra65');
 const valid=()=>root.isConnected&&s===remoteSession&&dlg.open;
 const form=(html,label)=>'<form>'+html+'<p role="status"></p><button class="primary wide">'+label+'</button></form>';
 const field=(title,name,attrs='')=>'<label>'+title+'<input required name="'+name+'" '+attrs+'></label>';
 const select=(title,name,list)=>'<label>'+title+'<select name="'+name+'">'+list.map(x=>'<option>'+esc(x)+'</option>').join('')+'</select></label>';
 const submit=(f,route,make)=>{
  f.onsubmit=async e=>{
   e.preventDefault();const button=f.querySelector('button'),msg=f.querySelector('p');
   if(button.disabled||!valid())return;
   button.disabled=true;msg.textContent='Сохранение…';
   try{
    await campusTransport('mobile/'+route,'POST',make(Object.fromEntries(new FormData(f))));
    if(valid()){f.textContent=route==='event'?'Событие опубликовано':'Работа проверена';if(route==='event'){dlg.close();go(7);toast('Событие опубликовано')}}
   }catch(err){msg.textContent=err.message;button.disabled=false}
  };
 };
 try{
  if(!s.features)s.features=await campusTransport('mobile/features');
  if(!valid())return;
  if(mode==='alerts'){
   root.innerHTML='<p>Сигналы от сервера поступают, пока приложение работает и есть интернет. После закрытия процесса доставка останавливается.</p>'+btn('Включить','CampusWindows.alerts(true)','primary wide')+btn('Выключить','CampusWindows.alerts(false)','wide');
   return;
  }
  if(mode==='history'){
   const changes=await campusTransport('mobile/history');
   if(valid())root.innerHTML=changes.map(x=>card('<b>'+esc(x.subject||'Занятие')+' · '+esc(x.day||'')+'</b><p>'+esc(x.student)+' · '+esc(x.old||'—')+' → '+esc(x.new||'—')+'</p><small>'+esc(x.actor||'Система')+' · '+esc(new Date(x.at).toLocaleString('ru-RU'))+'</small>')).join('')||'Изменений с момента подключения истории нет.';
  }
  if(mode==='curator'){
   const people=await campusTransport('mobile/curator');
   await refreshNotes65(s);
   if(valid())root.innerHTML='<h3>Сообщения</h3>'+(s.news.filter(x=>x.type==='message').map(x=>card(esc(x.text))).join('')||'Новых сообщений нет')+'<h3>Журнал группы</h3>'+people.map(x=>card('<b>'+esc(x.cohort+' · '+x.student)+'</b><p>Оценки · '+esc(x.grades||'—')+'</p>Пропусков · '+x.absent)).join('');
  }
  if(mode==='event'){
   if(!s.depts.size)throw Error('Дождитесь загрузки отделений');
   root.innerHTML=form(field('Название','title','maxlength="160"')+select('Формат','kind',['Мастер-класс','Лекция','Воркшоп','Консультация'])+select('Отделение','department',[...s.depts.values()])+field('Начало · Москва','start','type="datetime-local"')+field('Минут','minutes','type="number" min="1" max="720" value="60"')+field('Аудитория','room')+field('Мест','seats','type="number" min="1" value="10"')+field('Описание','description','maxlength="3000"'),'Опубликовать');
   submit(root.querySelector('form'),'event',x=>({...x,minutes:+x.minutes,seats:+x.seats}));
  }
  if(mode==='review'){
   const list=await campusTransport('me/assignments'),answers=await campusTransport('me/submissions');
   if(!valid())return;
   root.textContent='';
   for(const r of answers.filter(x=>x.points==null)){
    const task=list.find(t=>t.id===r.taskId);
    if(!task)continue;
    const block=document.createElement('section');
    block.innerHTML='<h3>'+esc(task.title)+'</h3><small>'+esc(r.studentEmail)+'</small><p>'+esc(r.answer||'')+'</p>'+form(field('Балл из '+task.maxPoints,'points','type="number" min="0" max="'+task.maxPoints+'"')+'<label>Отзыв<textarea name="feedback" maxlength="2000"></textarea></label>','Поставить балл');
    if(r.attachmentKey){
     const b=document.createElement('button');b.textContent='Скачать · '+r.attachmentName;
     b.onclick=()=>CampusWindows.download(r.attachmentKey,r.attachmentName);block.querySelector('form').before(b);
    }
    root.append(block);
    submit(block.querySelector('form'),'review',x=>({...x,points:+x.points,studentEmail:r.studentEmail,taskId:r.taskId,at:r.at}));
   }
   if(!root.childElementCount)root.textContent='Нет непроверенных работ';
  }
 }catch(err){if(valid())root.textContent=err.message.includes('404')?'Для этой функции необходимо обновить сервер до версии 6.5.':err.message}
}

function previewWeek65(json){
 if(!json||remoteSession||!document.querySelector('#signin'))return;
 const data=JSON.parse(json);
 const lines=data.list.map(x=>card('<b>'+esc(x.title)+'</b><p>'+esc(x.startsAt.slice(0,10)+' · '+x.startsAt.slice(11,16)+' — '+x.endsAt.slice(11,16))+'</p>'+esc([x.group,x.teacher,x.status==='cancelled'?'Отмена':x.status==='online'?'Онлайн':x.room].filter(Boolean).join(' · '))));
 modal('Сохранённая неделя','<div id="extra65"><small>Копия от '+esc(new Date(data.at).toLocaleString('ru-RU'))+'</small>'+(lines.join('')||'Нет занятий')+'</div>');
}
