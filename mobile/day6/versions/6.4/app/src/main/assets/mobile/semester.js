// Mobile routes M15–M22. Records belong to a lesson and a student on this device.
let draftM={},screenM=15, taskM, lessonM=0, studentM=0, filterM=0, publishedM, lessonRows=[], rosterM=[];
const jumpM=go, backM=hubBack;
go=function(i){draftM={};screenM=15; filterM=0; jumpM(i)};
function semester(n,id){
 if(n>=19 && role!==2)return;
 screenM=n;
 if(n===18)taskM=mobileTasks().find(t=>t.id===id);
 if(n===20)studentM=id;
 if(page!==6)jumpM(6);else render();
 scrollTo(0,0)
}
hubBack=function(){
 if(!dlg.open&&account&&page===6&&screenM!==15)return semester(({18:17,20:19,21:17,22:17})[screenM]||15);
 backM()
};
const badgeM=(s,k='')=>'<span class="tagM '+k+'">'+esc(String(s))+'</span>';
const headM=(title,sub='',prev=15)=>'<div class="headM">'+(prev?tool('arrowLeft','semester('+prev+')','Назад'):'')+'<div><h1>'+title+'</h1><small>'+esc(sub)+'</small></div>'+(!prev?avatar():'')+'</div>';
const footM=html=>'<div class="footM">'+html+'</div>';
const mButton=(s,fn)=>btn(s,fn,'primary');
const meanM=a=>a.length?(a.reduce((s,x)=>s+x,0)/a.length).toFixed(1):'—';
const taskDone=t=>t.done.includes(uid());
function taskRowM(t){
 const done=taskDone(t),late=!done&&t.day+'T'+t.at<campusNow();
 return btn('<i class="tileM '+(done?'mint':late?'rose':'sand')+'">'+glyph(done?'check':late?'alert':'board')+'</i><div><b>'+esc(t.title)+'</b><small>'+esc(t.group)+' · до '+shortDay(t.day)+', '+esc(t.at)+'</small></div><footer>'+esc(t.author)+badgeM(done?'Сдано':late?'Просрочено':'Выдано',done?'mint':late?'rose':'sand')+'</footer>','semester(18,'+t.id+')','rowM taskM')
}
function overviewM(tasks){
 const records=remoteSession?.grades?remoteGrades():Object.values(hub.journal||{}).map(row=>row[uid()]).filter(Boolean);
 const marks=records.filter(r=>r.mark), avg=meanM(marks.map(r=>r.mark));
 const visits=records.filter(r=>!remoteSession||r.presence&&!["—","-"].includes(r.presence));
 const attendance=remoteSession?(visits.length?Math.round(100*visits.filter(r=>["Пришёл","Опоздал"].includes(r.presence)).length/visits.length)+"%":"—"):records.length?Math.round(100*records.filter(r=>r.state!==2).length/records.length)+'%':'—';
 const done=tasks.filter(taskDone).length;
 const summary='<div class="twinsM"><div><b>'+avg+'</b><small>средний балл</small></div><div><b>'+attendance+'</b><small>посещаемость</small></div></div>';
 const subjects=[...new Set(marks.map(r=>r.subject))];
 if(screenM===16)return headM('Оценки','Текущий семестр')+summary+'<h2>Оценки по предметам</h2>'+ (subjects.map(s=>{
 const list=marks.filter(r=>r.subject===s);
 return '<div class="rowM"><div><b>'+esc(s)+'</b><small>'+esc(list[0].teacher)+'</small>'+list.map(r=>badgeM(r.mark,r.mark===5?'mint':r.mark<4?'sand':'')).join(' ')+'</div><b>'+meanM(list.map(r=>r.mark))+'</b></div>'
 }).join('')||card('Оценок пока нет'))+
 (remoteSession?'<h2>Журнал занятий</h2>'+records.map(r=>'<div class="rowM"><div><b>'+esc(r.subject)+'</b><small>'+shortDay(r.day)+' · '+esc(r.presence||"—")+'</small><small>'+esc(r.comment||"")+'</small></div>'+badgeM(r.value||"—")+'</div>').join(""):"");
 const next=tasks.find(t=>!taskDone(t)&&t.day+'T'+t.at>=campusNow());
 return headM('Учёба',profileLine(),0)+'<section class="blueM"><small>СРЕДНИЙ БАЛЛ</small><b>'+avg+'</b>'+btn('Оценки','semester(16)')+'<small>из 5,0 · за текущий семестр</small></section>'+
 '<div class="twinsM">'+btn(glyph('calendar')+' Посещаемость<b>'+attendance+'</b><small>'+visits.length+' '+countWord(visits.length,'отметка','отметки','отметок')+'</small>','semester(16)')+btn(glyph('board')+' Домашние задания<b>'+done+' / '+tasks.length+'</b><small>к сдаче · '+(tasks.length-done)+'</small>','semester(17)')+'</div>'+
 '<h2>Ближайший дедлайн</h2>'+(next?taskRowM(next):card('Нет предстоящих заданий'))+
 '<h2>Последние оценки '+btn('Ведомость →','semester(16)','link')+'</h2>'+
 (marks.sort((a,b)=>b.day.localeCompare(a.day)).slice(0,4).map(r=>'<div class="lineM">'+badgeM(r.mark,r.mark===5?'mint':'')+'<div>'+esc(r.subject)+'<small>'+shortDay(r.day)+' · '+esc(r.comment||r.teacher)+'</small></div></div>').join('')||card('Здесь появятся оценки преподавателя'))+
 btn('Учебный план','go(13)','secondary wide')
}
function journalM(){
 lessonRows=mobileRows().filter(x=>x[4]===teacher&&active(x)).sort((a,b)=>Math.abs(Date.parse(a[0])-Date.parse(today))-Math.abs(Date.parse(b[0])-Date.parse(today)));
 const x=lessonRows[lessonM]||lessonRows[lessonM=0];
 if(!x)return headM('Журнал занятия')+card('Нет опубликованных пар')+btn('Расписание','go(0)','primary wide');
 rosterM=[...identities(4),...hub.profiles].filter(u=>u.r===4&&u.key===x[2]);
 if(!rosterM.length)return headM("Журнал занятия",x[2])+card("Нет локальных профилей студентов этой группы.");
 const key=JSON.stringify(x.slice(0,6)), entries=draftM[key]??=JSON.parse(JSON.stringify(hub.journal?.[key]||{}));
 const record=u=>entries[u.email]??={state:0,day:x[0],subject:x[3],teacher};
 const states=['Пришёл','Опоздал','Не пришёл'], colors=['mint','sand','rose'];
 const choices=(r,i)=>'<div class="statesM">'+states.map((s,j)=>btn(screenM===20?s:['✓','◷','×'][j],'markStateM('+i+','+j+')',r.state===j?colors[j]:'')).join('')+'</div>';
 const person=u=>'<div class="personM"><span>'+esc(u.name.split(' ').map(w=>w[0]).join('').slice(0,2))+'</span><div>'+esc(u.name)+'<small>'+esc(u.key)+'</small></div></div>';
 if(screenM===20&&rosterM[studentM]){
 const u=rosterM[studentM],r=record(u);
 return headM('Оценка за занятие',x[3]+' · '+x[2],19)+btn(person(u)+glyph('chevronDown'),'semester(20,'+((studentM+1)%rosterM.length)+')','rowM')+
 '<section class="marksM"><small>ОЦЕНКА ЗА РАБОТУ НА ПАРЕ</small><div>'+[5,4,3,2].map((m,i)=>btn(m,'setMarkM('+m+')',['mint','','sand','rose'][i]+(m===r.mark?' chosen':''))).join('')+'</div></section><label>Комментарий<textarea id="commentM" maxlength="500" rows="4" placeholder="Что получилось, над чем поработать">'+esc(r.comment||'')+'</textarea></label><small>ПОСЕЩАЕМОСТЬ</small>'+choices(r,studentM)+footM(mButton('Сохранить оценку','saveGradeM()')+btn('Пропустить и перейти к следующему','nextM()','link'))
 }
 return headM('Журнал занятия',shortDay(x[0])+' · '+lessonTime(x)+' · '+x[5])+'<select onchange="lessonM=+this.value;render()">'+lessonRows.map((l,i)=>'<option value="'+i+'" '+(i===lessonM?'selected':'')+'>'+esc(l[3]+' · '+l[2]+' · '+shortDay(l[0])+' '+lessonTime(l))+'</option>').join('')+'</select><div class="statesM">'+states.map((s,i)=>badgeM(rosterM.filter(u=>record(u).state===i).length+' '+s,colors[i])).join('')+'</div>'+
 rosterM.map((u,i)=>'<div class="studentM">'+btn(person(u),'semester(20,'+i+')')+choices(record(u),i)+'</div>').join('')+footM(btn('Оценки','semester(20,0)','secondary')+mButton('Сохранить','commitM();semester(15)'))
}
function entryM(i){return draftM[JSON.stringify(lessonRows[lessonM].slice(0,6))][rosterM[i].email]}
function refreshGradeM(){if($('#commentM'))entryM(studentM).comment=$('#commentM').value; render()}
function markStateM(i,j){entryM(i).state=j;refreshGradeM()}
function setMarkM(m){entryM(studentM).mark=m;refreshGradeM()}
function nextM(){studentM+1<rosterM.length?semester(20,studentM+1):semester(19)}
function commitM(){
 Object.assign(hub.journal??={},draftM);
 storeHub();
 draftM={};
}
function saveGradeM(){const r=entryM(studentM);if(!r.mark)return alert('Выберите оценку');r.comment=$('#commentM').value;commitM();nextM()}

function lessonTasksM(tasks,embedded=false){
 const pending=tasks.filter(t=>!taskDone(t)).length;
 return (embedded?'<h2>Домашние задания</h2>':headM('Домашние задания',pending+' к сдаче · '+(tasks.length-pending)+' сдано'))+
 ([0,2,3].includes(role)?mButton('＋ Новое задание',role===2?'semester(21)':'editItem(false)'):'')+
 '<div class="chips">'+['Все','К сдаче','Сданные'].map((s,i)=>btn(s,'filterM='+i+';render()',filterM===i?'on':'')).join('')+'</div>'+
 (tasks.filter(t=>!filterM||taskDone(t)===(filterM===2)).map(taskRowM).join('')||card('Нет заданий'))
}
function taskDetailM(t){
 if(!t)return lessonTasksM(mobileTasks());
 return headM('Задание',t.group+' · '+t.author,17)+'<h1>'+esc(t.title)+'</h1>'+badgeM(taskDone(t)?'Сдано':'Выдано')+' '+badgeM('вес '+(t.points||10)+' баллов')+
 '<section class="rowM sand">'+glyph('clock')+'<div>Сдать до '+shortDay(t.day)+', '+esc(t.at)+'<small>'+esc(t.author)+'</small></div></section><h2>Что нужно сделать</h2><p>'+esc(t.text)+'</p>'+
 (t.assignment?remoteWork(t):"")+
 (t.criteria?'<h2>Как оценивается</h2>'+t.criteria.split('\n').filter(Boolean).map(c=>'<div class="lineM">'+glyph('check')+esc(c)+'</div>').join(''):'')+
 (t.url?'<h2>Материалы</h2>'+btn(glyph('book')+' Скопировать ссылку','copyMaterialM()','secondary wide'):'')+
 (!t.serverId&&manageTask(t)?btn('Редактировать','editItem(false,'+t.id+')','secondary wide')+Object.values(t.files||{}).map((file,i)=>btn('Открыть · '+esc(file.name),'readWorkM('+i+')','rowM')).join(''):'')+
 (!t.serverId&&role===4?footM('<div>'+esc(t.files?.[uid()]?.name||'Работа на сдачу')+'<small>PNG, JPG · до 1 МБ</small></div><input type="file" hidden id="fileM" accept="image/png,image/jpeg" onchange="attachM(this.files[0])">'+mButton(taskDone(t)?'Вернуть в работу':'Прикрепить работу',taskDone(t)?'toggleTask('+t.id+')':"document.getElementById(\'fileM\').click()")):'')
}
function copyMaterialM(){const field=document.createElement('textarea');field.value=taskM.url;document.body.append(field);field.select();const ok=document.execCommand('copy');field.remove();alert(ok?'Ссылка скопирована':taskM.url)}
function attachM(file){
 if(!file)return;
 if(file.size>1000000||!['image/png','image/jpeg'].includes(file.type))return alert('Выберите PNG или JPG до 1 МБ');
 const t=taskM,user=uid(),reader=new FileReader();
 reader.onload=()=>{
 const prev=(t.files??={})[user],done=t.done;
 t.files[user]={name:file.name,data:reader.result};
 t.done=[...new Set([...done,user])];
 try{localStorage.campusHub=JSON.stringify(hub);render()}catch{t.done=done;if(prev)t.files[user]=prev;else delete t.files[user];alert('Недостаточно места')}
 };
 reader.readAsDataURL(file)
}
function readWorkM(i){
 const f=Object.values(taskM.files)[i];
 if(!/^data:(image\/(jpeg|png)|application\/pdf);base64,/.test(f.data))return;
 modal(esc(f.name),f.data.startsWith('data:image')?'<img style="max-width:100%" src="'+esc(f.data)+'">':'<embed width="100%" height="480" type="application/pdf" src="'+esc(f.data)+'">')
}
function semesterGroups(){
 return remoteSession && role===2 ? [...new Set(mobileRows().map(x=>x[2]))] : groupList()
}
function composeM(){
 return headM('Новое задание',teacher,17)+'<form onsubmit="publishM(event)"><label>Группа<select name="cohort" required>'+semesterGroups().map(g=>'<option>'+esc(g)+'</option>').join('')+'</select></label><label>Название задания<input name="titleM" required maxlength="110" placeholder="Собрать экран «Карточка события»"></label><label>Описание<textarea required name="bodyM" maxlength="800" rows="4" placeholder="Опишите задачу и требования"></textarea></label><div class="fieldsM"><label>Сдать до<input required type="datetime-local" name="deadline" value="'+add(today,1)+'T23:59"></label><label>Макс. балл<input required type="number" min="1" max="100" name="points" value="10"></label></div><details><summary>Критерии оценки</summary><label>По одному на строку<textarea name="criteria" maxlength="500" rows="3"></textarea></label></details><label>Прикрепить материалы<input name="material" type="url" pattern="https://.+" placeholder="https://figma.com/…"></label><label><input type="checkbox" checked name="notifyM"> Опубликовать и уведомить студентов</label>'+footM(btn('Отмена','semester(17)','link')+'<button type="submit" class="primary">Опубликовать</button>')+'</form>'
}
function publishM(e){
 e.preventDefault();
 const f=Object.fromEntries(new FormData(e.target)),[day,at]=f.deadline.split('T');
 if(!semesterGroups().includes(f.cohort)||!f.titleM.trim()||!f.bodyM.trim())return alert('Заполните поля');
 publishedM={id:Date.now(),group:f.cohort,author:teacher,title:f.titleM.trim(),text:f.bodyM.trim(),day,at,points:+f.points,criteria:f.criteria,url:f.material,done:[],notify:!!f.notifyM};
 hub.tasks.push(publishedM);
 if(f.notifyM)news('Задание · '+publishedM.title+' · '+shortDay(day)+' '+at,f.cohort);
 storeHub();semester(22)
}
function successM(t){
 return '<div class="successM"><span>'+glyph('check')+'</span><h1>Задание<br>опубликовано</h1><p>'+esc(t.title)+'</p>'+badgeM(t.group+' · '+[...identities(4),...hub.profiles].filter(u=>u.r===4&&u.key===t.group).length+' уч.')+'</div><div class="twinsM"><div>Сдать до<b>'+new Date(t.day+'T12:00').toLocaleDateString('ru',{day:'numeric',month:'short'})+', '+t.at+'</b></div><div>Максимум<b>'+t.points+' баллов</b></div></div><h2>Что дальше</h2><ul>'+(t.notify?'<li>Уведомление о задании добавлено для группы.</li>':'')+'<li>Студенты увидят задание со сроком сдачи в разделе «Учёба».</li><li>Откройте карточку задания, чтобы посмотреть сданные работы.</li></ul>'+footM(btn('К заданиям','semester(17)','secondary')+mButton('Выдать ещё','semester(21)'))
}
taskPage=function(){
 if(remoteSession&&role===2&&[19,20,21,22].includes(screenM))return teacherScreen(screenM===21||screenM===22);
 const tasks=mobileTasks();
 let html;
 switch(screenM){
 case 17:html=lessonTasksM(tasks);break;
 case 18:html=taskDetailM(taskM);break;
 case 19:case 20:html=journalM();break;
 case 21:html=composeM();break;
 case 22:html=successM(publishedM);break;
 default:html=role===2?headM('Учёба',teacher,0)+btn(glyph('book')+' Журнал занятия','semester(19)','primary wide')+lessonTasksM(tasks,true):overviewM(tasks)
 }
 if(screenM===15){
   const links=[['Отделения',11],['Замены',2]];
   if(role===2)links.push(['Учебный план',13]);
   if(remoteSession?[4,5].includes(role):role>=3)links.push(['Связь с куратором',12]);
   if(staff()&&!remoteSession)links.push(['Справочники',1],['Отчёты',3],['Запросы к API',4]);
   html+=links.map(([label,id])=>btn(label,'go('+id+')','secondary wide')).join('');
   if(staff()&&!remoteSession)html+=btn('Версии расписания','versions()','secondary wide');
 }
 return '<section class="studyM m'+screenM+'">'+html+'</section>'
};

