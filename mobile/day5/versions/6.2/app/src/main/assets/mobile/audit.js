// Server-side week validation and read-only comparison. Never calls apply.
async function openAudit(){
 if(!remoteSession||!staff())return;
 const owner=remoteSession;
 modal('Проверка недели','<section id="weekAudit"><p>Загружаем группы…</p></section>');
 const box=$('#weekAudit');
 const active=()=>box.isConnected&&dlg.open&&owner===remoteSession;
 let draft;
 const refresh=async()=>{
  const snapshot=await campusTransport('planning/draft');
  if(!snapshot.version||!Array.isArray(snapshot.draftData?.draft))throw Error('Не удалось получить версию черновика.');
  draft=snapshot;
 };
 try{await refresh()}catch(e){if(active())box.textContent=e.message;return}
 if(!active())return;
 const groups=[...new Set([...draft.draftData.draft.map(l=>l.group),...owner.rows.map(l=>l[2])].filter(Boolean))].sort();
 box.innerHTML='<form><label>Дата на нужной неделе<input type="date" required value="'+mon(date)+'"></label>'+
 '<label>Группа<select id="auditGroup"><option value="">Все группы</option>'+groups.map(g=>'<option>'+esc(g)+'</option>').join('')+'</select></label>'+
 '<label>Расписание<select id="auditSource"><option value="live">Опубликовано</option><option value="draft">Черновик</option></select></label>'+
 '<button class="primary wide" type="submit">Проверить неделю</button>'+
 '<button class="secondary wide" type="button" id="compareWeek">Сравнить варианты черновика</button></form>'+
 '<small>Сравнение не меняет расписание.</small><section aria-live="polite" id="auditOutput"></section>';
 const f=box.querySelector('form'),out=$('#auditOutput'),src=$('#auditSource'),group=$('#auditGroup'),input=f.querySelector('input');
 f.onchange=()=>out.replaceChildren();
 f.onsubmit=e=>{e.preventDefault();run(false)};
 $('#compareWeek').onclick=()=>{if(f.reportValidity()){src.value='draft';run(true)}};
 async function run(compare){
  if(!active()||f.dataset.busy)return;
  f.dataset.busy='1';
  const day=mon(input.value),filter=group.value?'&group='+encodeURIComponent(group.value).replaceAll("'","%27"):'';
  const route=compare?'planning/compare?date='+day+filter:'planning/week-check?date='+day+'&source='+src.value+filter;
  const controls=[...f.elements];controls.forEach(c=>c.disabled=true);
  out.textContent=compare?'Сравниваем шесть вариантов…':'Проверяем занятия…';
  try{
   let r;
   for(let retry=0;retry<2;retry++){
    try{r=await campusTransport(route,'GET',compare?{version:draft.version}:null);break}
    catch(e){
     if(!compare||e.status!==412||retry)throw e;
     if(!active())return;
     out.textContent='Черновик изменился. Обновляем и сравниваем заново…';
     await refresh();if(!active())return;
    }
   }
   if(!active())return;
   if(r.monday!==day)throw Error('Сервер вернул другую неделю.');
   const info='<h3>'+esc(fmt(day))+' — '+esc(fmt(add(day,6)))+'</h3>';
   out.innerHTML=info+(compare?auditVariants(r):auditConflicts(r,group.value));
   out.scrollIntoView({block:'nearest',behavior:'smooth'});
  }catch(e){if(active())out.textContent=e.message}
  finally{delete f.dataset.busy;controls.forEach(c=>c.disabled=false)}
 }
}
function auditConflicts(r,groupName=''){
 if(!Number.isInteger(r.checkedLessons)||!Array.isArray(r.conflicts))throw Error('Неполный ответ проверки.');
 const n=r.conflicts.length;
 return '<p>Проверено за неделю: '+r.checkedLessons+'</p>'+(groupName?'<p>Замечания для группы '+esc(groupName)+'</p>':'')+
 '<div class="'+(n?'auditBad':'auditGood')+'">'+(n?'Пар с замечаниями: '+n:r.checkedLessons?(groupName?'Нет замечаний для этой группы':'Конфликтов не найдено'):'На этой неделе нет пар')+'</div>'+
 r.conflicts.map(({lesson:l,issues})=>'<article class="auditBad"><b>'+esc(l.subject)+'</b><p>'+planLine(l)+'</p>'+issues.map(i=>'<strong>! '+esc(i)+'</strong>').join('')+'</article>').join('');
}
function auditVariants(r){
 const names=['Вся неделя','Понедельник','Вторник','Среда','Четверг','Пятница'];
 if(!Array.isArray(r.variants)||r.variants.length!==6||new Set(r.variants.map(x=>names[x.request.dayIndex+1]).filter(Boolean)).size!==6)throw Error('Получены не все шесть вариантов.');
 return '<p>Черновик · '+esc(r.group||'Все группы')+'</p>'+r.variants.map(({request,result:v,acceptable})=>
 '<details class="'+(v.issues.length?'auditBad':acceptable?'auditGood':'auditNeutral')+'"><summary><b>'+names[request.dayIndex+1]+'</b><br>'+
 (acceptable?'Подходит':v.issues.length?'Есть замечания':'Штраф вырос')+' · '+esc(String(v.before))+' → '+esc(String(v.after))+
 '<br>Изменений: '+v.changes.length+' · Замечаний: '+v.issues.length+'</summary>'+
 v.issues.map(i=>'<p>'+esc(i)+'</p>').join('')+
 v.changes.map(c=>'<div class="auditDelta">Было: '+planLine(c.before)+'<br>Станет: '+planLine(c.after)+'</div>').join('')+'</details>').join('');
}

