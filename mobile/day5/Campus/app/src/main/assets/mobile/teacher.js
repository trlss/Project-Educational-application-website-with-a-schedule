function teacherScreen(compose){
 const session=remoteSession;
 queueMicrotask(()=>{const root=document.querySelector('#teacherPanel');if(root&&session===remoteSession)bindTeacher(root,session,compose)});
 return '<section class="studyM m21">'+headM(compose?'Новое задание':'Журнал занятия',account.name,compose?17:15)+
 '<div id="teacherPanel"><label>Неделя · выберите дату<input type="date" value="'+today+'" id="teachDate"></label>'+
 '<label>Группа и предмет<select id="teachLesson"></select></label><div id="teachBody"></div><p role="status" id="teachStatus"></p></div></section>';
}
function bindTeacher(root,s,compose){
 const day=root.querySelector('#teachDate'),lessons=root.querySelector('#teachLesson'),body=root.querySelector('#teachBody'),msg=root.querySelector('#teachStatus');
 const valid=()=>root.isConnected&&s===remoteSession;
 const options=(xs,v)=>xs.map(x=>'<option '+(x===v?'selected':'')+'>'+esc(x)+'</option>').join('');
 let rows=[],students=[],busy=false;
 async function execute(fn){
  if(busy||!valid())return;
  busy=true;msg.textContent='Загрузка…';
  const controls=[...root.querySelectorAll('input,button,textarea,select')].filter(x=>!x.disabled);
  controls.forEach(x=>x.disabled=true);
  try{const text=await fn();if(valid())msg.textContent=text||''}
  catch(e){if(valid())msg.textContent=e.message}
  finally{controls.forEach(x=>x.disabled=false);busy=false}
 }
 const current=()=>rows[lessons.selectedIndex];
 async function journal(index=0){
  const lesson=current();
  students=await campusTransport('teacher/lessons/'+lesson.lessonId+'/journal');
  if(!valid())return;
  if(!students.length){body.textContent='В группе нет студентов.';return}
  body.innerHTML='<label>Студент<select id="teachStudent">'+options(students.map(x=>x.name))+'</select></label><div id="markFields"></div>';
  const list=body.querySelector('select');
  list.selectedIndex=Math.min(index,students.length-1);
  function show(){
   const student=students[list.selectedIndex],fields=body.querySelector('#markFields');
   fields.innerHTML='';
   for(const [key,title,values] of [['grade','Оценка',['—','2','3','4','5','Зачёт','Незачёт']],['attendance','Посещаемость',['—','Пришёл','Опоздал','Не пришёл','Уважительная']]]){
    const f=document.createElement('form');f.id='edit'+key;
    f.innerHTML='<label>'+title+'<select name="value">'+options(values,student[key]||'—')+'</select></label><label>Комментарий<input maxlength="2000" name="comment"></label><button class="primary wide">'+(key==='grade'?'Сохранить оценку':'Сохранить посещаемость')+'</button>';
    f.elements.comment.value=student[key+'Comment']||'';
    f.onsubmit=e=>{
     e.preventDefault();const data=Object.fromEntries(new FormData(f)),i=list.selectedIndex;
     const other=fields.querySelector('form:not(#'+f.id+')'),pending=Object.fromEntries(new FormData(other));
     execute(async()=>{
      await campusTransport('teacher/lessons/'+lesson.lessonId+'/students/'+student.studentId+'/'+key,'PUT',data);
      if(!valid())return;
      try{await journal(i)}catch{return 'Изменение принято. Обновите журнал для проверки.'}
      if(!valid())return;
      const second=body.querySelector('#'+other.id);
      if(second&&students[i]?.studentId===student.studentId){second.elements.namedItem('value').value=pending.value;second.elements.comment.value=pending.comment}
      return title+' · сохранено';
     });
    };
    fields.append(f);
   }
   fields.insertAdjacentHTML('beforeend','<small>Выберите «—» и сохраните, чтобы убрать отметку.</small>');
  }
  list.onchange=()=>{msg.textContent='';show()};show();
 }
 function assignment(){
  body.innerHTML='<form id="teachTask"><label>Название<input name="title" maxlength="200" required></label><label>Задание<textarea name="details" maxlength="50000" required rows="4"></textarea></label><label>Срок сдачи · Москва<input name="due" type="datetime-local" value="'+add(today,7)+'T18:00" required></label><label>Максимальный балл<input type="number" name="max" min="1" max="100" required value="10"></label><label>Вложение до 20 МБ<input type="file" name="file"></label><label><input type="checkbox" name="notify" checked> Уведомить группу</label><button class="primary wide">Опубликовать задание</button></form>';
  const form=body.querySelector('form');
  form.onsubmit=e=>{
   e.preventDefault();
   const v=Object.fromEntries(new FormData(form)),l=current();
   const payload={group:l[2],subject:l[3],title:v.title.trim(),details:v.details.trim(),dueAt:v.due+':00+03:00',maxPoints:+v.max,notifyGroup:!!v.notify};
   execute(async()=>{
    if(!payload.title||!payload.details||!(Date.parse(payload.dueAt)>Date.now()))throw Error('Заполните задание и выберите будущий срок.');
    if(v.file.name){
     if(!v.file.size||v.file.size>20971520||v.file.name.length>255)throw Error('Проверьте размер и название файла.');
     const data=await new Promise((ok,no)=>{const reader=new FileReader();reader.onload=()=>ok(reader.result.split(',')[1]);reader.onerror=()=>no(Error('Не удалось прочитать файл.'));reader.readAsDataURL(v.file)});
     if(!valid())return;
     payload.attachmentKey=await campusTransport('desktop/files','POST',data);
     payload.attachmentName=v.file.name;
    }
    if(!valid())return;
    const created=await campusTransport('teacher/assignments','POST',payload);
    if(!valid())return;
    body.innerHTML='<h2>Задание опубликовано</h2><p>'+esc(created.title)+' · '+esc(created.group)+'</p>'+btn('К заданиям','go(6)','secondary wide');
   });
  };
 }
 async function load(){
  if(!day.value)return;
  body.replaceChildren();lessons.replaceChildren();
  await s.load(day.value);if(!valid())return;
  rows=s.rows.filter(x=>x.lessonId&&sameWeek(x,day.value)&&x.status!=='cancelled').sort((a,b)=>a[0].localeCompare(b[0])||a[1]-b[1]);
  if(!rows.length)return 'Нет занятий. Выберите другую неделю.';
  lessons.innerHTML=options(rows.map(x=>x[0]+' · '+x[9]+' · '+x[2]+' · '+x[3]));
  if(compose)assignment();else await journal();
 }
 day.onchange=()=>execute(load);
 lessons.onchange=()=>{msg.textContent='';if(!compose){body.replaceChildren();execute(()=>journal())}};
 execute(load);
}
