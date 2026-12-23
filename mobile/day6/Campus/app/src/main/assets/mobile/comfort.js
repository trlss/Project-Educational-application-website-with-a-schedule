const scales66=[85,90,95,100,105,110,115,120,125,130];
function applyScale66(n){
 if(!scales66.includes(n))n=100;
 const root=document.documentElement;
 root.style.zoom=n+'%';
 root.style.setProperty('--screen66',10000/n+'dvh');
 root.dataset.compact=innerWidth*100/n<365?'yes':'no';
 root.dataset.zoom=String(n);
}
function storedScale66(){return Number(localStorage.getItem('jornal.zoom'))||100}
applyScale66(storedScale66());
addEventListener('resize',()=>applyScale66(+document.documentElement.dataset.zoom));
function scaleEntry(){
 const anchor=document.querySelector('main .stats');
 if(anchor)anchor.insertAdjacentHTML('afterend',btn('Масштаб интерфейса · '+storedScale66()+'%','scaleDialog()','secondary wide zoomEntry'));
}
function scaleDialog(){
 const initial=storedScale66();
 modal('Масштаб интерфейса','<section class="comfort66"><div class="zoom66"><button type="button" aria-label="Уменьшить">−</button><output></output><button type="button" aria-label="Увеличить">+</button></div><input aria-label="Масштаб в процентах" type="range" min="85" max="130" step="5"><article><strong>Расписание</strong><p>09:30 — 10:50 · Аудитория 214</p>Проектирование интерфейсов</article><button class="primary wide">Сохранить</button><button class="link wide">Стандартный · 100%</button></section>');
 const box=dlg.querySelector('.comfort66'),slider=box.querySelector('input'),buttons=box.querySelectorAll('button');
 let saved=false;
 function preview(n){
   slider.value=n;
   const val=Number(slider.value);
   box.querySelector('output').textContent=val+'%';
   buttons[0].disabled=val===85;buttons[1].disabled=val===130;
   applyScale66(val)
 }
 buttons[0].onclick=()=>preview(+slider.value-5);
 buttons[1].onclick=()=>preview(+slider.value+5);
 slider.oninput=()=>preview(+slider.value);
 buttons[3].onclick=()=>preview(100);
 buttons[2].onclick=()=>{
   localStorage.setItem('jornal.zoom',slider.value);saved=true;
   const btn=document.querySelector('.zoomEntry');if(btn)btn.textContent='Масштаб интерфейса · '+slider.value+'%';
   dlg.close()
 };
 dlg.addEventListener('close',()=>{if(!saved)applyScale66(initial)},{once:true});
 preview(initial);
}
function eventAction(t,booked){
 const readOnly=remoteSession?role!==4:account.email==='guest@campus.test';
 const unavailable=t.status&&t.status!=='scheduled'?'Запись закрыта':!upcoming(t)?'Событие началось':(t.available??t.limit-t.members.length)<=0?'Нет мест':'';
 const hint=readOnly?(remoteSession?'Запись для студентов':'Войдите для записи'):booked?'Вы записаны':unavailable||'Свободно мест · '+(t.available??t.limit-t.members.length);
 return '<div class="cta"><div>Бесплатно<small>'+esc(hint)+'</small></div>'+
 (readOnly?'<span>Только просмотр</span>':!booked&&unavailable?'':btn(booked?'Отменить запись':'Записаться','bookEvent('+t.id+')','primary'))+'</div>';
}
function clash66(s,t){
 const start=Date.parse(t.startsAt),end=Date.parse(t.endsAt);
 const overlap=(a,b)=>a<end&&b>start;
 const another=s.events.find(e=>e.id!==t.id&&e.booking&&e.status==='scheduled'&&overlap(Date.parse(e.startsAt),Date.parse(e.endsAt)));
 if(another)return 'У вас уже есть запись на «'+another.title+'» в это время.';
 const lesson=s.rows.find(x=>{
   if(x.status==='cancelled')return false;
   const times=x[9].split('-').map(h=>Date.parse(x[0]+'T'+h+':00+03:00'));
   return overlap(...times)
 });
 return lesson?'В это время пара «'+lesson[3]+'» · '+lesson[9]+'.':'';
}
async function bookingDialog(s,t,send){
 const cancel=!!t.booking;
 modal(cancel?'Отменить запись?':'Подтвердите запись','<section class="comfort66"><article><strong>'+esc(t.title)+'</strong><p>'+esc(eventDate(t))+'</p>'+esc(t.place||'Место уточняется')+'</article>'+
 (cancel?'<p>Место освободится для другого студента. Повторная запись возможна, если останутся места.</p>':'<label><input type="checkbox" '+(s.settings.eventBookings===false?'':'checked')+'> Напомнить за 30 минут</label>')+
 '<p role="status">Проверяем расписание…</p><button class="primary wide" disabled>'+(cancel?'Да, отменить':'Подтвердить запись')+'</button><button class="link wide">'+(cancel?'Оставить запись':'Назад')+'</button></section>');
 const box=dlg.querySelector('.comfort66'),[submit,back]=box.querySelectorAll('button'),msg=box.querySelector('[role=status]');
 const valid=()=>s===remoteSession&&dlg.open&&box.isConnected;
 back.onclick=()=>dlg.close();
 if(!cancel){
   try{
    await s.load(t.day);
    if(!valid())return;
    if(t.endsAt?.slice(0,10)!==t.day&&t.endsAt)await s.load(t.endsAt.slice(0,10));
    if(!valid())return;
    const conflict=clash66(s,t);
    if(conflict){msg.textContent=conflict;msg.className='error66';return}
   }catch{if(valid())msg.textContent='Не удалось проверить расписание. Откройте запись ещё раз.';return}
 }
 msg.textContent=cancel?'':'Свободно мест · '+t.available+' из '+t.limit;
 submit.disabled=false;
 submit.onclick=async()=>{
   if(submit.disabled||!valid())return;
   submit.disabled=back.disabled=true;msg.textContent=cancel?'Отменяем запись…':'Сохраняем запись…';
   try{await send(!!box.querySelector('input')?.checked);if(valid())dlg.close()}
   catch(e){if(valid()){back.disabled=false;msg.textContent=e.message;msg.className='error66';back.textContent='Обновить события';back.onclick=()=>{dlg.close();go(7)}}}
 };
}
