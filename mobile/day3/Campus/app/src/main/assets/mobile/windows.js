let remoteSession=null;
const mobileTasks=()=>remoteSession ? remoteSession.tasks.concat(hub.tasks.filter(t=>t.author===account.name&&role===2)) : taskList();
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
  let seq=0;
  const localLogin=startLogin, localSignIn=signIn;
  window.campusResult=(id,status,data)=>pendingRequests.get(id)?.(status,data);
  function callApi(route,method="GET",body=null){
    return new Promise((resolve,reject)=>{
      const id=++seq;
      const timer=setTimeout(()=>window.campusResult(id,0,""),12000);
      pendingRequests.set(id,(status,data)=>{
        clearTimeout(timer);
        pendingRequests.delete(id);
        if(status<200||status>=300)return reject(Error(status===401?"Сессия истекла. Войдите заново.":status===409?"Данные изменились. Проверьте доступность мест и запись.":status===403?"Нет доступа для этого профиля.":status?"Ошибка HTTP "+status:"Нет связи с сервером. Попробуйте позже."));
        try{resolve(data?JSON.parse(data):null)}catch{reject(Error("Не удалось загрузить данные"))}
      });
      CampusWindows.request(id,method,route,body?JSON.stringify(body):"");
    });
  }
  function lessonRow(l){
    const start=l.startsAt.slice(11,16);
    const kind=l.status==="cancelled"?"Отмена":l.status==="online"?"Онлайн":
      ({lecture:"Лекция",practice:"Практика",seminar:"Семинар",project:"Проект"}[l.type]||"Пара");
    const item=[l.startsAt.slice(0,10),Number(start.replace(":","")),l.group,l.title,l.teacher||"",
      l.room||"—",l.subgroup||"",kind==="Отмена"?kind:"Пара","",start+"-"+l.endsAt.slice(11,16)];
    item.dept=l.departmentId;item.remoteType=kind;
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
      }catch(e){this.weeks.set(key,"error");throw e}
    }};
  }
  startLogin=function(...args){
    if(remoteSession){hub.events=remoteSession.localEvents;callApi("auth/logout","POST").catch(()=>{});}
    remoteSession=null;
    localLogin(...args);
  };
  signIn=async function(e){
    e.preventDefault();
    const email=$("#email").value.trim().toLowerCase();
    if(hub.profiles.some(x=>x.email===email))return localSignIn(e);
    const f=e.target;
    if(f.dataset.busy)return;
    const fail=$("#fail");
    if(!$("#pass").value){
      fail.textContent="Проверьте почту и пароль";return;
    }
    f.dataset.busy="1";
    f.querySelectorAll("input,button").forEach(el=>el.disabled=true);
    fail.textContent="";
    try{
      await callApi("auth/login","POST",{email,password:$("#pass").value});
      const p=await callApi("me");
      const r=["dispatcher","director","teacher","curator","student","parent"].indexOf(p.role);
      if(r<0||!p.displayName||!p.email)throw Error("Профиль недоступен");
      const session=sessionFor(p);
      await session.load(today);
      await initialize(session);
      if(!f.isConnected){callApi("auth/logout","POST").catch(()=>{});return}
      remoteSession=session;
      session.localEvents=hub.events;
      hub.events=session.events;
      const settings=hub.prefs[p.email]??={};
      settings.display=p.displayName;
      settings.read=session.read;
      settings.alerts=alertKeys.map(k=>session.settings[k]);
      enter({name:p.displayName,email:p.email,r,key:r===2?p.displayName:p.group||"Все"});
    }catch(err){
      if(remoteSession)hub.events=remoteSession.localEvents;
      remoteSession=null;
      callApi("auth/logout","POST").catch(()=>{});
      fail.textContent=err.message;
    }finally{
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
  async function pages(path){
    const items=[], seen=new Set();
    let cursor;
    do{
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
    return {id:s.ids.get(e.id),serverId:e.id,day:e.startsAt.slice(0,10),at:e.startsAt.slice(11,16),
      title:e.title,kind:({masterclass:"Мастер-класс",workshop:"Воркшоп",talk:"Лекция-встреча",consultation:"Консультация"})[e.type],
      department:s.depts.get(e.departmentId)||"Колледж",place:/^\d+$/.test(e.venue)?"ауд. "+e.venue:e.venue,
      text:e.description||"",host:e.speaker||"",outcomes:e.outcomes,status:e.status,
      limit:e.capacity,available:e.availableSeats,members:b?[email]:[],booking:b,refs:b?{[email]:b.confirmationCode}:{}};
  }
  async function fetchEvents(s){
    const events=await pages("events"), bookings=await pages("me/bookings");
    const byId=new Map(events.map(e=>[e.id,e]));
    const mine=new Map();
    for(const b of bookings){mine.set(b.event.id,b);if(!byId.has(b.event.id))byId.set(b.event.id,b.event)}
    s.events=Array.from(byId.values(),e=>eventData(s,e,mine.get(e.id)));
    if(s===remoteSession)hub.events=s.events;
  }
  async function fetchNews(s){
    const notes=await pages("me/notifications");
    s.news=notes.map(n=>({id:n.id,text:n.title+" · "+n.message,type:n.type,at:n.createdAt}));
    s.read=notes.filter(n=>n.readAt).map(n=>n.id);
    if(s===remoteSession)pref().read=s.read;
  }
  async function fetchTasks(s){
    const list=await callApi("me/deadlines?from="+today+"&to="+add(today,30));
    s.tasks=list.map((t,i)=>({id:500000+i,serverId:t.id,title:t.title,text:t.description||"",
      group:s.profile.group||s.depts.get(t.departmentId),author:s.depts.get(t.departmentId)||"Колледж",
      day:t.dueAt.slice(0,10),at:t.dueAt.slice(11,16),done:[]}));
  }
  async function initialize(s){
    s.ids=new Map();
    s.departments=await callApi("departments");
    s.depts=new Map(s.departments.map(d=>[d.id,d.name]));
    s.settings=await callApi("me/notification-settings");
    await fetchTasks(s);
    await fetchEvents(s);
    await fetchNews(s);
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
    if(!s)return local.bookEvent(id);
    const t=s.events.find(x=>x.id===id);
    if(!t||s.booking)return;
    const b=t.booking;
    if(b&&!confirm("Отменить запись?"))return;
    if(!b&&(t.status!=="scheduled"||!upcoming(t)||!t.available))return toast("Запись недоступна");
    s.booking=true;
    try{
      if(b)await callApi("me/bookings/"+b.id,"DELETE");
      else await callApi("events/"+t.serverId+"/bookings","POST",{remindBeforeStart:s.settings.eventBookings});
      if(remoteSession!==s)return;
      await fetchEvents(s);
      if(remoteSession!==s)return;
      if(page===7&&detail===id){detail=b?0:-id;scrollTo(0,0)}
      render();
      await fetchNews(s);
      if(remoteSession===s)render();
    }catch(e){report(s,e)}finally{s.booking=false}
  };
  toggleReminder=async function(i,value){
    const s=remoteSession;
    if(!s)return local.toggleReminder(i,value);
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
    if(remoteSession&&i===0){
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
