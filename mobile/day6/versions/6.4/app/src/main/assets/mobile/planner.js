const campusTerms=[
["Назначение","jornal_sw 6.4 — учебное приложение для расписания, заданий и событий. Правила относятся к этой версии. Перед использованием ознакомьтесь с ними. Если условия не подходят, прекратите использование."],
["Доступ","Входите только под своей учётной записью. Права назначает организация. Гостевой режим и местная регистрация не предоставляют служебных прав. Не передавайте пароль, код записи или доступ к открытому профилю."],
["Данные","При входе приложение передаёт почту и пароль учебному сервису по HTTPS. Для работы используются профиль, группа, расписание, отметки, работы, записи и уведомления. Отправленные ответы и сообщения доступны уполномоченным получателям."],
["На устройстве","Сеанс защищён средствами Android. Если защищённое хранилище недоступно, токен остаётся в памяти приложения. Локальные настройки, профили и скачанные материалы могут остаться после выхода. На общем устройстве выйдите из профиля и удалите личные файлы."],
["Правила работы","Не размещайте чужие персональные данные без разрешения. Используйте материалы в учебных целях с учётом прав авторов. Перед отправкой работы, сообщения или изменением черновика проверьте содержимое и получателя."],
["Расписание","Предпросмотр не меняет опубликованные занятия. Диспетчер отвечает за подтверждение изменений. При расхождениях уточните расписание у учебной части. При сбое сети проверьте результат перед повторным действием."],
["Вопросы и прекращение использования","Для исправления данных, уточнения сроков хранения и удаления учётной записи обратитесь к администратору колледжа. Удаление приложения не удаляет записи учебного сервиса. При подозрении на утрату доступа сообщите администратору."]
];
function termsHtml(){return campusTerms.map(([a,b])=>'<h3>'+esc(a)+'</h3><p>'+esc(b)+'</p>').join('')}
function termsView(){modal('Пользовательское соглашение',termsHtml())}
function otherLogin(){
 modal('Служебный и семейный вход','<p>Права определяются учётной записью колледжа.</p>'+[0,1,3,5].map(i=>btn(esc(roles[i]),"selectOtherRole("+i+")",'secondary wide')).join(''))
}
function selectOtherRole(i){
 startLogin(i);
 $('#email').value='';
 $('.seg').insertAdjacentHTML('afterend','<small>'+esc(roles[i])+' · Введите данные колледжа</small>');
}
const oldChat=chatPage;
chatPage=function(){
 if(!remoteSession)return oldChat();
 if(![4,5].includes(role))return card("Отправка доступна студенту и родителю.");
 return '<h1>Написать куратору</h1><p>Куратор получит уведомление от вашего имени.</p><form onsubmit="contactTutor(event)"><label>Сообщение<textarea required maxlength="2000" rows="6" style="width:100%" oninput="this.form.querySelector(\'small\').textContent=this.value.length+\' / 2000\'"></textarea></label><small>0 / 2000</small><p role="status"></p><button class="primary wide">Отправить</button></form>';
};
async function contactTutor(e){
 e.preventDefault();
 const f=e.target,t=f.querySelector('textarea'),b=f.querySelector('button'),p=f.querySelector('p'),text=t.value.trim(),s=remoteSession;
 if(!s||![4,5].includes(role)||s.sendingNote)return;
 if(!text||text.length>2000){p.textContent="Введите от 1 до 2 000 символов.";return}
 s.sendingNote=b.disabled=t.disabled=true;
 try{
  await campusTransport('me/curator-messages','POST',{text});
  t.value='';f.querySelector('small').textContent='0 / 2000';p.textContent='Уведомление создано.';
 }catch(err){p.textContent=err.message}finally{s.sendingNote=b.disabled=t.disabled=false}
}
function weekButtons(ts){
 const teachers=[...new Set(ts.map(x=>x[4]).filter(Boolean))].sort();
 if(!teachers.includes(window.teacherFilter))window.teacherFilter="";
 return '<div class="planTools">'+btn('Обновить','go(0)','link')+(staff()?btn('Планирование','openPlan()','primary'):'')+'</div>'+(staff()?btn('Проверка недели и сравнение','openAudit()','secondary wide'):'')+
 (lessonFilter===2?'<label>Преподаватель<select onchange="window.teacherFilter=this.value;render()"><option value="">Все преподаватели</option>'+teachers.map(t=>'<option '+(window.teacherFilter===t?'selected':'')+'>'+esc(t)+'</option>').join('')+'</select></label>':'');
}
const planLine=l=>l?[l.day,'№ '+l.slot,l.group,l.subgroup,l.subject,l.teacher,l.room,l.format].filter(Boolean).map(esc).join(' · '):'Нет занятия';
let currentPlan;
async function openPlan(note=''){
 if(!remoteSession||!staff())return;
 const state=currentPlan={session:remoteSession};
 modal('Планирование','<div id="planner">Загрузка черновика…</div>');
 const box=$('#planner');
 const valid=()=>state===currentPlan&&remoteSession===state.session&&box.isConnected&&dlg.open;
 try{
  const {version,draftData:d}=await campusTransport('planning/draft');
  if(!valid())return;
  if(!version||!version.startsWith('"')||!version.endsWith('"')||!Array.isArray(d?.draft))throw Error('Нет версии или данных черновика.');
  const completed=new Set((d.completed||[]).map(x=>String(x).toLowerCase()));
  const fixed=l=>l.locked||completed.has(String(l.id).toLowerCase());
  const protectedIds=new Set(d.draft.filter(fixed).map(l=>l.id));
  const lessons=d.draft.filter(l=>l.id&&!fixed(l)&&l.active!==false);
  const groups=[...new Set(d.draft.map(x=>x.group).filter(Boolean))].sort();
  const options=a=>a.map((x,i)=>'<option value="'+i+'">'+esc(x)+'</option>').join('');
  const allowed=(d.status==='Черновик'&&role===0);
  let monday=mon(today);
  if(d.termStart&&monday<d.termStart)monday=mon(d.termStart);
  if(d.termStart&&monday<d.termStart)monday=add(monday,7);
  const dates=' min="'+esc(d.termStart)+'" max="'+esc(d.termEnd)+'"';
  box.innerHTML='<small>'+esc(d.status)+' · '+esc(d.termStart)+' — '+esc(d.termEnd)+'</small><p>'+esc(note|| (allowed?'Изменения попадут только в черновик.':'Доступен только предпросмотр.'))+'</p>'+
  '<details><summary>Занятия и звонки</summary>'+ (d.bells||[]).map(b=>'<p>№ '+esc(b.slot)+' · '+esc(b.start)+'–'+esc(b.end)+' · '+[1,2,3,4,5,6,0].filter(n=>String(b.days).includes(n)).map(n=>days[(n+6)%7]).join(', ')+'</p>').join('')+d.draft.map(l=>'<p>'+planLine(l)+(fixed(l)?' · Защищено':'')+'</p>').join('')+'</details>'+
  '<form id="planForm"><label>Действие<select name="action"><option value="check">Проверить конфликты</option><option value="build">Составить расписание</option><option value="move">Перенести пару</option></select></label>'+
  '<fieldset id="buildFields"><label>Группа<select name="group"><option>Все</option>'+groups.map(g=>'<option>'+esc(g)+'</option>').join('')+'</select></label><label>Понедельник<input name="start" type="date" required '+dates+' value="'+monday+'"></label><label>Недель<input name="weeks" type="number" min="1" max="52" value="1" required></label><label>День<select name="dayIndex"><option value="-1">Вся неделя</option>'+options(days)+'</select></label></fieldset>'+
  '<fieldset id="moveFields"><label>Незакреплённая пара<select name="source">'+options(lessons.map(l=>[l.day,l.slot,l.group,l.subject,l.teacher,l.room].join(' · ')))+'</select></label><small id="sourceInfo"></small><label>Дата в той же неделе<input type="date" name="day" required '+dates+'></label><label>Номер пары<input type="number" required name="slot" min="1" value="1"></label><label>Новая аудитория (необязательно)<input name="room"></label></fieldset>'+
  '<button class="primary wide">Предпросмотр</button></form><section id="planResult" aria-live="polite"></section>';
  const f=$('#planForm'),out=$('#planResult'),field=k=>f.elements.namedItem(k);
  function fields(){
   for(const a of ['build','move']){
    const el=$('#'+a+'Fields');el.hidden=el.disabled=field('action').value!==a;
   }
   const l=lessons[field('source').selectedIndex];
   $('#sourceInfo').innerHTML=l?planLine(l):'Нет доступных пар';
   if(l){field('day').value=l.day;field('slot').value=l.slot}
  }
  fields();
  let rev=0;
  f.oninput=()=>{rev++;out.replaceChildren()};
  f.onchange=e=>{if(['source','action'].includes(e.target.name))fields()};
  async function send(command,apply=false){
   if(!valid()||state.busy)return;
   const id=++rev;
   state.busy=true;
   out.textContent=apply?'Сохраняем…':'Рассчитываем…';
   const enabled=[...f.elements].filter(el=>!el.disabled);
   enabled.forEach(el=>el.disabled=true);
   try{
    const v=await campusTransport('planning/'+(apply?'apply':'preview'),'POST',{version,command});
    if(!valid()||id!==rev)return;
    if(apply)return openPlan('Черновик сохранён. Публикация выполняется в программе колледжа.');
    if(!Array.isArray(v?.issues)||!Array.isArray(v.changes))throw Error('Неполный ответ. Сохранение отключено.');
    out.innerHTML='<h3>Результат</h3><p>Строк в расписании: '+esc(v.total)+'<br>Штраф: '+esc(v.before)+' → '+esc(v.after)+'</p>'+
      (v.issues.length?'<h3>Конфликты</h3>'+v.issues.map(x=>'<p class="issue">'+esc(x)+'</p>').join(''):'<p>Конфликтов нет</p>')+
      v.changes.map(c=>'<div class="change"><small>Было</small><p>'+planLine(c.before)+'</p><small>Станет</small><p>'+planLine(c.after)+'</p></div>').join('');
    if(allowed&&!v.issues.length&&v.changes.length&&['build','move'].includes(command.action)&&!v.changes.some(c=>c.before&&(fixed(c.before)||protectedIds.has(c.before.id)))){
      const b=document.createElement('button');b.className='primary wide';b.textContent='Сохранить черновик';
      b.onclick=()=>{if(id===rev&&valid()&&role===0&&confirm('Подтвердить все изменения в черновике?'))send(command,true)};
      out.append(b);
    }
    out.scrollIntoView({block:'start'});
   }catch(e){
    if(!valid())return;
    if(e.status===412)return openPlan('Версия изменилась. Проверьте новый черновик, повторите предпросмотр и подтвердите заново.');
    out.textContent=e.message+(apply&&e.transient?' Проверьте черновик перед повтором.':'');
   }finally{state.busy=false;enabled.forEach(el=>el.disabled=false)}
  }
  f.onsubmit=e=>{
   e.preventDefault();
   const v=Object.fromEntries(new FormData(f)),cmd={action:v.action};
   if(v.action==='build'){
    if(dow(v.start)!==0){out.textContent='Выберите понедельник.';return}
    Object.assign(cmd,{start:v.start,group:v.group,weeks:+v.weeks,dayIndex:+v.dayIndex});
   }
   if(v.action==='move'){
    const l=lessons[v.source];
    if(!l||mon(l.day)!==mon(v.day)){out.textContent='Выберите доступную пару и дату той же недели.';return}
    Object.assign(cmd,{lessonId:l.id,day:v.day,slot:+v.slot});
    if(v.room.trim())cmd.room=v.room.trim();
   }
   send(cmd);
  };
 }catch(e){if(valid())box.textContent=e.message}
}
