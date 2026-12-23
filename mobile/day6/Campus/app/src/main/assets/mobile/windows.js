let remoteSession=null;
const mobileTasks=()=>remoteSession ? remoteSession.tasks : taskList();
const mobileRows=()=>remoteSession ? remoteSession.rows : visible();
const mobileShown=x=>remoteSession ? true : shown(x);
function remoteEmpty(d){
  const state=remoteSession.weeks.get(week(d)[0]);
  return state==='error'?'Не удалось загрузить расписание':state==='ready'?'Нет пар':'Загрузка…';
}
function ensureWeek(d){
  const session=remoteSession, key=week(d)[0];
  if(!session.weeks.has(key))session.load(d).catch(()=>{}).finally(()=>{
    if(remoteSession===session && page===0)render();
  });
}
if (window.CampusWindows) {
  const pendingRequests = new Map();
  let seq=0, loginId=0;
  const localLogin=startLogin, localSignIn=signIn;
  window.campusResult=(id,status,data)=>pendingRequests.get(id)?.(status,data);
  async function callApi(route,method="GET",body=null){
    try{return await requestOnce(route,method,body)}
    catch(e){
      if(!e.transient || method!=="GET")throw e;
      await new Promise(resolve=>setTimeout(resolve,650));
      return requestOnce(route,method,body);
    }
  }
  function requestOnce(route,method,body){
    return new Promise((resolve,reject)=>{
      const id=++seq;
      if(route==="auth/login"||route==="me"&&method==="GET")loginId=id;
      const timer=setTimeout(()=>window.campusResult(id,-2,""),route==="desktop/files"?180000:60000);
      pendingRequests.set(id,(status,data)=>{
        clearTimeout(timer);
        pendingRequests.delete(id);
        if(loginId===id)loginId=0;
        if(status===-6)return reject(Error(data));
        if(status<=0){
          const reason={
            "-1":"Не найден адрес сервера. Проверьте DNS или VPN.",
            "-2":"Сервер не ответил вовремя. Повторите попытку.",
            "-3":"Ошибка защищённого соединения. Проверьте дату и время телефона.",
            "-4":"Сервер недоступен. Попробуйте другую сеть или отключите VPN."
          }[status]||"Не удалось прочитать ответ сервера.";
          return reject(Object.assign(Error(reason+" ("+route.split("?")[0]+")"),{transient:[-1,-2,-4,0].includes(status)}));
        }
        if(status===401 && remoteSession){
          hub.events=remoteSession.localEvents;
          remoteSession=null;
          localLogin(4);
          $("#fail").textContent="Сессия истекла. Войдите заново.";
        }
        if(status===401 && route!=="auth/login")return reject(Object.assign(Error("Сессия истекла. Войдите заново."),{expired:true}));
        if(status===401 && route==="auth/login")return reject(Error("Проверьте почту и пароль"));
        if(status>=400 && (route.startsWith("planning/")||route==="me/curator-messages")){
          const msg={400:"Проверьте параметры.",403:"У этого профиля нет прав.",404:"Куратор не назначен.",409:"Изменения конфликтуют с расписанием.",412:"Версия устарела."};
          return reject(Object.assign(Error(data||msg[status]||"Ошибка HTTP "+status),{status}));
        }
        if(route.startsWith("teacher/")||route==="desktop/files"){
          const text={400:"Проверьте поля и срок сдачи.",403:"Нет прав для этого занятия.",404:"Занятие или студент недоступны.",409:"Изменение недоступно. Проверьте начало пары и обновите данные.",413:"Файл должен быть от 1 байта до 100 МБ.",415:"Тип или содержимое файла не поддерживаются."};
          if(status>=400)return reject(Object.assign(Error(text[status]||"Ошибка HTTP "+status),{status}));
        }
        if(route.startsWith("mobile/")&&status>=400){
          const errors={400:"Проверьте поля, дату, аудиторию и количество мест.",403:"Нет доступа для этой роли.",404:"Для этой функции необходимо обновить сервер до версии 6.5.",409:route==="mobile/review"?"Работа изменилась или уже проверена. Обновите список.":"Аудитория или преподаватель заняты."};
          return reject(Error(errors[status]||"Ошибка HTTP "+status));
        }
        if(status===409&&route.endsWith("/bookings"))return reject(Object.assign(Error("Места закончились или время занято. Обновите список событий."),{status}));
        if(status===409 && route.endsWith("/submit"))return reject(Error("Ответ уже проверен. Откройте задания заново."));
        if(status<200||status>=300)return reject(Error(status===401?"Сессия истекла. Войдите заново.":status===409?"Данные изменились. Проверьте доступность мест и запись.":status===403?"Нет доступа для этого профиля.":status?"Ошибка HTTP "+status:"Нет связи с сервером. Попробуйте позже."));
        try{resolve(data?JSON.parse(data):null)}catch{reject(Error("Не удалось загрузить данные"))}
      });
      CampusWindows.request(id,method,route,body?JSON.stringify(body):"");
    });
  }
  window.campusTransport=callApi;
  function lessonRow(l){
    const start=l.startsAt.slice(11,16);
    const kind=l.status==="cancelled"?"Отмена":l.status==="online"?"Онлайн":l.status==="substituted"?"Замена":
      ({lecture:"Лекция",practice:"Практика",seminar:"Семинар",project:"Проект"}[l.type]||"Пара");
    const item=[l.startsAt.slice(0,10),Number(start.replace(":","")),l.group,l.title,l.teacher||"",
      l.room||"—",l.subgroup||"",kind==="Отмена"?kind:"Пара","",start+"-"+l.endsAt.slice(11,16)];
    item.meeting=l.meetingUrl||"";item.lessonId=l.id;item.status=l.status;item.dept=l.departmentId;item.remoteType=kind;
    return item;
  }
  function sessionFor(p){
    return {profile:p,rows:[],weeks:new Map(),async load(d){
      const days=week(d),key=days[0];
      this.weeks.set(key,"loading");
      try{
        const list=await callApi("schedule?from="+key+"&to="+days[6]);
        if(!Array.isArray(list))throw Error("Не удалось загрузить расписание");
        this.rows=this.rows.filter(x=>!days.includes(x[0])).concat(list.map(lessonRow));
        this.weeks.set(key,"ready");
        if(remoteSession===this && key===week(today)[0] && !this.offline){
          const {email,role,displayName,group,id}=this.profile;
          CampusWindows.cacheWeek(JSON.stringify({profile:{email,role,displayName,group,id},list,key,at:Date.now()}));
        }
      }catch(e){this.weeks.set(key,"error");throw e}
    }};
  }
  startLogin=function(...args){
    if(remoteSession){hub.events=remoteSession.localEvents;callApi("auth/logout","POST").catch(()=>{});}
    remoteSession=null;
    localLogin(...args);
  };
  window.resumeCampus=()=>{
    localLogin(4);
    signIn({preventDefault(){},target:$("#signin")},true);
  };
  signIn=async function(e,resuming=false){
    e.preventDefault();
    const email=$("#email").value.trim().toLowerCase();
    if(!resuming && !email.endsWith("@example.test") && hub.profiles.some(x=>x.email===email))return localSignIn(e);
    const f=e.target;
    if(f.dataset.busy)return;
    const fail=$("#fail");
    if(!resuming && !$("#pass").value){
      fail.textContent="Проверьте почту и пароль";return;
    }
    f.dataset.busy="1";
    f.querySelectorAll("input,button").forEach(el=>el.disabled=true);
    const cancel=document.createElement("button");
    cancel.type="button";cancel.className="link wide";cancel.textContent="Отменить вход";
    fail.after(cancel);
    const stop=reason=>{
      if(!loginId)return;
      CampusWindows.cancelLogin();
      window.campusResult(loginId,-6,reason);
    };
    cancel.onclick=()=>stop("Вход отменён.");
    const deadline=setTimeout(()=>stop("Сервис не ответил за 12 секунд. Повторите вход позже."),12000);
    fail.textContent=resuming?"Восстанавливаем сеанс…":"Выполняем вход…";
    try{
      if(!resuming)await callApi("auth/login","POST",{email,password:$("#pass").value});
      fail.textContent="Получаем профиль…";
      let p,cached;
      try{p=await requestOnce("me","GET",null)}catch(err){
        if(!resuming||(!err.transient&&!err.message.includes("12 секунд")))throw err;
        cached=JSON.parse(CampusWindows.cachedWeek()||"null");
        if(!cached||Date.now()-cached.at>604800000||Date.now()<cached.at)throw err;
        p=cached.profile;
      }
      const r=["dispatcher","director","teacher","curator","student","parent"].indexOf(p.role);
      if(r<0||!p.displayName||!p.email)throw Error("Профиль недоступен");
      const session=sessionFor(p);
      Object.assign(session,{ids:new Map(),departments:[],depts:new Map(),settings:{},tasks:[],grades:[],events:[],news:[],read:[]});
      if(cached){
        session.offline=cached;
        session.rows=cached.list.map(lessonRow);
        session.weeks.set(cached.key,'ready');
        session.load=async d=>{session.weeks.set(week(d)[0],week(d)[0]===cached.key?'ready':'error')};
      }
      session.loadingHome=!cached;
      if(!f.isConnected){callApi("auth/logout","POST").catch(()=>{});return}
      remoteSession=session;
      session.localEvents=hub.events;
      hub.events=session.events;
      const settings=hub.prefs[p.email]??={};
      settings.display=p.displayName;
      settings.read=session.read;
      settings.alerts=[];
      $("#pass").value="";
      enter({name:p.displayName,email:p.email,r,key:r===2?p.displayName:p.group||"Все"});
      if(cached){date=cached.key;page=0;render();return}
      session.load(today).catch(()=>{session.weekError=true}).finally(()=>{
        session.loadingHome=false;
        if(remoteSession!==session)return;
        if(page===5&&!dlg.open)render();
        initialize(session).catch(e=>report(session,e));
      });
    }catch(err){
      if(remoteSession)hub.events=remoteSession.localEvents;
      remoteSession=null;
      if(CampusWindows.hasSession()&&!resuming)callApi("auth/logout","POST").catch(()=>{});
      fail.textContent=err.message;
      if(err.transient)fail.textContent+=" Можно войти как гость без данных колледжа.";
    }finally{
      clearTimeout(deadline);cancel.remove();
      delete f.dataset.busy;
      f.querySelectorAll("input,button").forEach(el=>el.disabled=false);
    }
  };

  const alertKeys=["schedule","deadlines","eventBookings","departmentNews","emailDigest"];
  const local={storeHub,inbox,markRead,bookEvent,openEvent,toggleReminder,settingsProfile,departments,go};
  storeHub=function(){
    if(!remoteSession)return local.storeHub();
    const events=hub.events;
    try{hub.events=remoteSession.localEvents;local.storeHub()}finally{hub.events=events}
  };
  async function pages(path,owner){
    const items=[], seen=new Set();
    let cursor;
    do{
      if(owner!==remoteSession)throw Error("Сеанс завершён");
      const result=await callApi(path+(cursor?"?cursor="+encodeURIComponent(cursor):""));
      items.push(...result.items);
      cursor=result.nextCursor;
      if(cursor&&seen.has(cursor))throw Error("Повтор страницы данных");
      seen.add(cursor);
    }while(cursor);
    return items;
  }
  function eventData(s,e,b){
    if(!s.ids.has(e.id))s.ids.set(e.id,10000+s.ids.size);
    const email=s.profile.email;
    return {id:s.ids.get(e.id),serverId:e.id,startsAt:e.startsAt,endsAt:e.endsAt,day:e.startsAt.slice(0,10),at:e.startsAt.slice(11,16),
      title:e.title,kind:({masterclass:"Мастер-класс",workshop:"Воркшоп",talk:"Лекция-встреча",consultation:"Консультация"})[e.type],
      department:s.depts.get(e.departmentId)||"Колледж",place:/^\d+$/.test(e.venue)?"ауд. "+e.venue:e.venue,
      text:e.description||"",host:e.speaker||"",outcomes:e.outcomes,status:e.status,
      limit:e.capacity,available:e.availableSeats,members:b?[email]:[],booking:b,refs:b?{[email]:b.confirmationCode}:{}};
  }
  async function fetchEvents(s){
    const events=await pages("events",s), bookings=await pages("me/bookings",s);
    const byId=new Map(events.map(e=>[e.id,e]));
    const mine=new Map();
    for(const b of bookings){mine.set(b.event.id,b);if(!byId.has(b.event.id))byId.set(b.event.id,b.event)}
    s.events=Array.from(byId.values(),e=>eventData(s,e,mine.get(e.id)));
    if(s===remoteSession)hub.events=s.events;
  }
  window.refreshNotes65=fetchNews;
  async function fetchNews(s){
    const notes=await pages("me/notifications",s);
    s.news=notes.map(n=>({id:n.id,text:n.title+" · "+n.message,type:n.type,at:n.createdAt}));
    s.read=notes.filter(n=>n.readAt).map(n=>n.id);
    if(s===remoteSession)pref().read=s.read;
  }
  async function fetchTasks(s){
    if(s.profile.role==="parent")s.grades=await callApi("me/grades");
    if(s.profile.role!=="student"){
      const list=await callApi("me/deadlines?from="+today+"&to="+add(today,30));
      s.tasks=list.map((t,i)=>({id:500000+i,serverId:t.id,title:t.title,text:t.description||"",
        group:s.profile.group||s.depts.get(t.departmentId),author:s.depts.get(t.departmentId)||"Колледж",
        day:t.dueAt.slice(0,10),at:t.dueAt.slice(11,16),done:[]}));
      return;
    }
    const grades=await callApi("me/grades");
    const tasks=await callApi("me/assignments");
    const replies=await callApi("me/submissions");
    const mine=new Map(replies.map(r=>[String(r.taskId),r]));
    s.grades=grades;
    s.taskIds??=new Map();
    s.tasks=tasks.map(t=>{
      const key=String(t.id),reply=mine.get(key);
      if(!s.taskIds.has(key))s.taskIds.set(key,500000+s.taskIds.size);
      return {...t,id:s.taskIds.get(key),serverId:key,reply,assignment:true,text:t.details||"",
        day:t.dueAt.slice(0,10),at:t.dueAt.slice(11,16),points:t.maxPoints,done:reply?[s.profile.email]:[]};
    }).sort((a,b)=>a.dueAt.localeCompare(b.dueAt));
  }
  window.remoteGrades=()=>{
    const uuid=x=>String(x).toLowerCase().replaceAll("-","");
    const lessons=new Map(remoteSession.rows.map(x=>[uuid(x.lessonId),x]));
    return remoteSession.grades.map(g=>{
      const l=lessons.get(uuid(g.lessonId));
      return {...g,mark:Number(g.value)||null,subject:l?.[3]||g.subject,teacher:l?.[4]||"",day:l?.[0]||g.day};
    }).sort((a,b)=>b.day.localeCompare(a.day));
  };
  window.remoteWork=t=>{
    const r=t.reply,locked=r?.points!=null;
    return '<p>'+esc(t.subject)+'</p>'+
      (t.attachmentKey?btn("Скачать · "+esc(t.attachmentName||"Материал"),"CampusWindows.download(taskM.attachmentKey, taskM.attachmentName||'material')","secondary wide"):"")+
      '<h2>Мой ответ</h2>'+
      (r?.at?'<small>Сдано '+esc(new Date(r.at).toLocaleString('ru-RU',{timeZone:'Europe/Moscow'}))+' МСК</small>':'')+
      (r?.attachmentKey?btn("Скачать ответ · "+esc(r.attachmentName||'Файл'),"CampusWindows.download(taskM.reply.attachmentKey,taskM.reply.attachmentName)","secondary wide"):'')+
      (locked?'<p style="white-space:pre-wrap;overflow-wrap:anywhere">'+esc(r.answer||'')+'</p>'+badgeM(r.points+" / "+t.points,"mint"):
      '<form onsubmit="sendWork(event)"><textarea maxlength="50000" rows="5" style="width:100%;font:inherit" placeholder="Ответ или комментарий к файлу">'+esc(r?.answer||"")+'</textarea>'+homeworkInput()+'<p role="status"></p><button type="submit" class="primary wide">'+(r?"Обновить ответ":"Сдать задание")+'</button></form>')+
      (r?.feedback?'<h2>Комментарий преподавателя</h2><p>'+esc(r.feedback)+'</p>':'');
  };
  window.sendWork=async e=>{
    e.preventDefault();
    const s=remoteSession,t=taskM,form=e.target,answer=form.querySelector("textarea").value.trim();
    if(!s||s.sending||t.reply?.points!=null)return;
    const file=form.elements.file.files[0],status=form.querySelector('[role=status]');
    if(!answer&&!file){status.textContent='Напишите ответ или выберите файл.';return}
    const valid=()=>remoteSession===s&&taskM===t&&form.isConnected;
    s.sending=true;
    const controls=[...form.elements];controls.forEach(c=>c.disabled=true);
    try{
      const data={answer};
      if(file)data.attachmentKey=await uploadHomework(file,valid,status);
      if(!valid())return;
      status.textContent='Отправляем ответ…';
      await callApi("me/assignments/"+encodeURIComponent(t.serverId)+"/submit","POST",data);
      if(remoteSession!==s)return;
      status.textContent='Ответ сохранён';
      toast('Ответ сохранён');
      try{await fetchTasks(s)}catch{status.textContent='Ответ принят. Обновите список заданий.';return}
      if(valid()&&page===6&&screenM===18)semester(18,t.id);
    }catch(err){if(valid())status.textContent=err.message}finally{s.sending=false;controls.forEach(c=>c.disabled=false)}
  };
  async function initialize(s){
    const failed=[];
    if(s.weekError)failed.push("расписание");
    const sections=[
      ["отделения",async()=>{
        s.departments=await callApi("departments");
        s.depts=new Map(s.departments.map(d=>[d.id,d.name]));
      }],
      ["настройки",async()=>{
        s.settings=await callApi("me/notification-settings");
        s.settingsReady=true;
        if(remoteSession===s)pref().alerts=alertKeys.map(k=>s.settings[k]);
      }],
      ["учёба",fetchTasks],["уведомления",fetchNews],["события",fetchEvents]
    ];
    if(dow(today)>=4)sections.push(["следующая неделя",()=>s.load(add(today,7))]);
    for(const [name,load] of sections){
      if(remoteSession!==s)return;
      try{await load(s)}catch(e){if(e.expired)return;failed.push(name)}
      if(remoteSession===s&&!dlg.open&&!detail&&screenM===15&&![ "INPUT","TEXTAREA","SELECT"].includes(document.activeElement?.tagName))render();
    }
    if(failed.length&&remoteSession===s)toast("Не загрузились: "+failed.join(", "));
  }
  const report=(s,e)=>{if(remoteSession===s)toast(e.message)};
  departments=function(){
    if(!remoteSession)return local.departments();
    return "<h1>Отделения</h1>"+remoteSession.departments.map(d=>card("<h2>"+esc(d.name)+"</h2>"+esc(d.description))).join("");
  };
  inbox=()=>remoteSession?remoteSession.news:local.inbox();
  markRead=async function(i){
    const s=remoteSession;
    if(!s)return local.markRead(i);
    try{
      if(i==null)await callApi("me/notifications/read-all","POST");
      else await callApi("me/notifications/"+s.news[i].id+"/read","PUT");
      if(remoteSession!==s)return;
      await fetchNews(s);
      if(remoteSession===s)render();
    }catch(e){report(s,e)}
  };
  openEvent=async function(id){
    const s=remoteSession;
    if(!s)return local.openEvent(id);
    const t=s.events.find(x=>x.id===id);
    if(!t)return;
    const previousPage=page;
    try{
      const e=await callApi("events/"+t.serverId);
      if(remoteSession!==s||page!==previousPage)return;
      const current=s.events.find(x=>x.id===id);
      if(!current)return;
      Object.assign(current,eventData(s,e,current.booking));
      local.openEvent(id);
    }catch(e){report(s,e)}
  };
  bookEvent=async function(id){
    const s=remoteSession;
    if(!s&&account?.email==='guest@campus.test')return toast('Для записи войдите в аккаунт');
    if(!s)return local.bookEvent(id);
    const t=s.events.find(x=>x.id===id);
    if(!t||s.booking)return;
    const b=t.booking;
    if(s.profile.role!=="student")return toast("Запись доступна только студентам");
    if(!b&&(t.status!=="scheduled"||!upcoming(t)||!t.available))return toast("Запись недоступна");
    bookingDialog(s,t,async remind=>{
      if(remoteSession!==s||s.booking)throw Error('Обновите страницу');
      s.booking=true;
      try{
        let result;
        if(b)await callApi("me/bookings/"+b.id,"DELETE");
        else result=await callApi("events/"+t.serverId+"/bookings","POST",{remindBeforeStart:remind});
        if(remoteSession!==s)return;
        if(result?.event)Object.assign(t,eventData(s,result.event,result));
        if(b){t.members=[];t.booking=null;t.refs={};t.available=Math.min(t.limit,t.available+1)}
        if(page===7&&detail===id){detail=b?id:-id;scrollTo(0,0)}
        render();
        if(b)toast("Запись отменена");
        Promise.all([fetchEvents(s),fetchNews(s)]).then(()=>{
          if(remoteSession===s&&!dlg.open&&page===7)render()
        }).catch(()=>report(s,Error("Изменения сохранены. Обновите список событий.")));
      }catch(err){
        if(err.status===409)await fetchEvents(s).catch(()=>{});
        throw err
      }finally{s.booking=false}
    });
  };
  toggleReminder=async function(i,value){
    const s=remoteSession;
    if(!s)return local.toggleReminder(i,value);
    if(!s.settingsReady){render();return toast("Настройки пока не загружены")}
    const key=alertKeys[i];
    if(s.updating){render();return}
    s.updating=true;
    try{
      s.settings=await callApi("me/notification-settings","PUT",{...s.settings,[key]:value});
      if(remoteSession===s)pref().alerts=alertKeys.map(k=>s.settings[k]);
    }catch(e){report(s,e)}finally{s.updating=false;if(remoteSession===s)render()}
  };
  settingsProfile=function(){
    const s=remoteSession;
    if(!s)return local.settingsProfile();
    modal("Профиль",'<form id="editRemote"><label>Имя и фамилия<input required maxlength="120" name="displayName" value="'+esc(s.profile.displayName)+'"></label><label>Учебная почта<input required name="email" type="email" value="'+esc(s.profile.email)+'"></label><button class="primary wide">Сохранить</button></form>');
    $("#editRemote").insertAdjacentHTML("afterend",["Новости отделения","Дайджест на почту"].map((name,i)=>
      '<label class="setting">'+name+'<input type="checkbox" '+(s.settings[alertKeys[i+3]]?'checked':'')+' onchange="toggleReminder('+(i+3)+',this.checked)"></label>').join(""));
    $("#editRemote").onsubmit=async e=>{
      e.preventDefault();
      const form=e.target;
      const data=Object.fromEntries(new FormData(form));
      form.querySelector("button").disabled=true;
      try{
        const p=await callApi("me","PATCH",data);
        if(remoteSession!==s)return;
        const saved=pref();
        s.profile=p;account.name=p.displayName;account.email=p.email;
        hub.prefs[p.email]=saved;saved.display=p.displayName;
        s.events.forEach(t=>{if(t.booking){t.members=[p.email];t.refs={[p.email]:t.booking.confirmationCode}}});
        if(form.isConnected)dlg.close();
        render();
      }catch(err){report(s,err)}finally{form.querySelector("button").disabled=false}
    };
  };
  go=function(i){
    if(remoteSession?.offline){page=0;date=remoteSession.offline.key;render();return}
    if(remoteSession&&i===0){
      window.teacherFilter="";
      const key=week(date)[0];
      if(remoteSession.weeks.get(key)!=="loading")remoteSession.weeks.delete(key);
    }
    local.go(i);
    const s=remoteSession;
    if(!s)return;
    const refresh=({6:fetchTasks,7:fetchEvents,9:fetchNews,10:fetchEvents})[i];
    if(refresh&&!s.booking)refresh(s).then(()=>{
      if(remoteSession===s&&page===i&&!detail&&screenM===15&&!dlg.open&&document.activeElement?.tagName!=="INPUT")render();
    }).catch(e=>report(s,e));
  };
}
