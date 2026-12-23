// Мобильные кабинеты. Локальный деморежим без внешней авторизации.
const shapes = {
  home: "M3 10L12 3L21 10V21H15V14H9V21H3Z",
  calendar: "M3 5H21V21H3Z M7 3V7M17 3V7M3 10H21M8 15H12",
  tasks: "M8 5H4V21H20V5H16M8 3H16V7H8ZM8 14L11 17L16 11",
  events: "M12 2L15 9L22 10L17 15L18 22L12 18L6 22L7 15L2 10L9 9Z",
  menu: "M3 3H10V10H3ZM14 3H21V10H14ZM3 14H10V21H3ZM14 14H21V21H14Z",
  bell: "M5 10A7 7 0 0 1 19 10V15L21 18H3L5 15ZM10 21H14",
  person: "M8 8A4 4 0 1 0 16 8A4 4 0 1 0 8 8M4 21A8 7 0 0 1 20 21",
  eye: "M2 12Q12 -3 22 12Q12 27 2 12ZM9 12A3 3 0 1 0 15 12A3 3 0 1 0 9 12",
  search: "M3 10A7 7 0 1 0 17 10A7 7 0 1 0 3 10M15 15L21 21",
  chat: "M3 4H21V17H10L5 21V17H3ZM8 9H16M8 13H13",
  dept: "M2 9L12 3L22 9L12 15ZM6 12V18Q12 22 18 18V12M22 9V17",
  api: "M8 6L2 12L8 18M16 6L22 12L16 18M14 3L10 21",
  chart: "M4 20V10M12 20V4M20 20V14",
  edit: "M4 15L16 3L21 8L9 20L3 21ZM13 6L18 11",
  change: "M3 7H20L16 3M21 17H4L8 21",
};
const icon = (k) =>
  '<svg class="ico" viewBox="0 0 24 24" aria-hidden="true"><path d="' +
  shapes[k] +
  '"/></svg>';
const logo =
  '<div class="brand"><img src="campus-logo.png" alt="">jornal_sw</div>';
const art =
  '<svg class=building viewBox="0 0 220 168"><circle cx="147" cy="64" r="59" fill="#ffffff15"/><path d="M20 90L116 43V175H20Z" fill="#16b6fb"/><path d="M116 43L181 70V175H116Z" fill="#0568b4"/><path d="M77 99L164 59V174H77Z" fill="#d6f4ff"/><path d="M164 59L220 88V174H164Z" fill="#65c6fc"/><path d="M124 44V11L160 23L124 34" fill="#bcf8df" stroke="#e5f8ff" stroke-width="2"/>' +
  [0, 1, 2]
    .map(
      (n) =>
        '<path d="M32 ' +
        (104 + n * 19) +
        "l36 -17 M91 " +
        (107 + n * 22) +
        "l60 -28 M175 " +
        (79 + n * 22) +
        'l38 19" fill="none" stroke="#06599e" stroke-width="9" stroke-dasharray="9 5"/>',
    )
    .join("") +
  "</svg>";
let account = null,
  choice = 4,
  whoIndex = 0,
  onlyMine = false,
  taskFilter = false,
  unreadOnly = false;
roles[1] = "Завуч";
const mailRole = [
  "dispatcher",
  "director",
  "teacher",
  "curator",
  "student",
  "parent",
];
const demoNames = [
  "Антон Волков",
  "Ирина Романова",
  "",
  "Мария Лебедева",
  "Даша Ковалёва",
  "Вера Ковалёва",
];
const identities = (r) =>
  (r < 2 ? ["Все"] : names(r === 2 ? "t" : "c")).map((key, i) => ({
    r,
    key,
    name: r === 2 ? key : demoNames[r],
    email: mailRole[r] + (i ? i + 1 : "") + "@campus.test",
  }));
const demo = () => identities(choice)[whoIndex];
const titleOf = (u) => u.name + (u.r >= 3 ? " · " + u.key : "");
const baseDate = dow(today) > 4 ? add(today, 2) : today;
let hub = JSON.parse(localStorage.campusHub || "null") || {
  profiles: [],
  prefs: {},
  news: [],
  messages: [],
  events: [
    [
      "Дизайн-система колледжа",
      "Практикум по созданию компонентов интерфейса.",
      add(today, 2),
      "15:30",
      "Студия 305",
      18,
    ],
    [
      "Собираем веб-приложение",
      "Работа с запросами и ответами JSON.",
      add(today, 4),
      "14:00",
      "Аудитория 201",
      24,
    ],
    [
      "Бренд колледжа",
      "Разработка концепции для социальных сетей.",
      add(today, 7),
      "16:00",
      "Лекторий 101",
      30,
    ],
  ].map((x, i) => ({
    id: i + 1,
    title: x[0],
    text: x[1],
    day: x[2],
    at: x[3],
    place: x[4],
    limit: x[5],
    members: [],
    kind: ["Мастер-класс", "Факультатив", "Встреча"][i],
  })),
  tasks: D.c.map((c, i) => ({
    id: i + 1,
    group: c[0],
    title:
      ["Схема базы данных", "Макет приложения", "Анализ аудитории"][i] ||
      "Практическая работа",
    text:
      [
        "Опишите связи между группами, парами и аудиториями.",
        "Подготовьте три экрана и опишите переходы.",
        "Составьте портрет целевой аудитории проекта.",
      ][i] || "Подготовьте материалы к занятию.",
    day: add(today, 2 + i),
    at: "23:59",
    author: D.p.find((p) => p[0] === c[0])?.[2] || "",
    done: [],
  })),
};
function storeHub() {
  try {
    localStorage.campusHub = JSON.stringify(hub);
  } catch {
    toast("Не удалось сохранить данные. Проверьте свободное место.");
  }
}
const uid = () => account.email;
function pref() {
  return (hub.prefs[uid()] ??= { read: [], about: "", city: "", sub: "" });
}
function startLogin(r = choice, i = 0) {
  account = null;
  choice = r;
  whoIndex = i;
  dlg.close();
  document.body.classList.add("entry");
  $("main").innerHTML =
    "<section class=sky>" +
    logo +
    "<h1>Колледж в одном месте</h1><small>Пары, задания и события</small>" +
    art +
    "</section>" +
    "<form id=signin class=paper><h2>Вход в jornal_sw</h2><small>Локальный деморежим</small>" +
    '<label>Профиль<select id="loginProfile" onchange="selectLoginRole(choice,this.selectedIndex)"></select></label>' +
    '<label>Учебная почта<input type=email required id=email autocomplete=off value="' +
    esc(demo()?.email || "") +
    '"></label><label>Пароль<div class=pwd><input required id=pass type=password autocomplete=off value=""><button type=button aria-label="Показать пароль" onclick="reveal()">' +
    icon("eye") +
    '</button></div></label><div id=fail></div><button class="primary wide">Войти</button>' +
    row(
      btn("Создать профиль", "registerView()", "link"),
      btn("Забыли пароль?", "helpLogin()", "link"),
    ) +
    "</form>" +
    "<div class=phead><b>Выбрать роль</b><small>Демопрофили</small></div><div class=picker>" +
    roles
      .map((x, i) => btn(x, "selectLoginRole(" + i + ")", i === r ? "selected" : ""))
      .join("") +
    "</div>";
  $("#signin").onsubmit = signIn;
  selectLoginRole(r,i);
}
function selectLoginRole(r,i=0){
  const profiles=identities(r), field=$("#loginProfile");
  const changed=choice!==r;
  choice=r;
  whoIndex=profiles[i]?i:0;
  if(changed||!field.options.length){
    field.replaceChildren(...profiles.map((u,n)=>new Option(titleOf(u),String(n))));
    if(!profiles.length)field.add(new Option("Нет профилей",""));
  }
  field.selectedIndex=whoIndex;
  field.disabled=profiles.length<=1;
  $("#email").value=profiles[whoIndex]?.email||"";
  $("#pass").type="password";
  $("#pass").value="";
  $("#fail").replaceChildren();
  document.querySelectorAll(".picker button").forEach((button,n)=>{
    button.classList.toggle("selected",n===r);
    button.setAttribute("aria-pressed",String(n===r));
  });
}
function reveal() {
  let p = $("#pass");
  p.type = p.type === "password" ? "text" : "password";
}
function helpLogin() {
  modal(
    "Вход в деморежиме",
    card(
      "Выберите роль внизу экрана. Для демонстрации выберите гостевой режим. Восстановление пароля по почте пока недоступно.",
    ),
  );
}
async function digest(pass, salt) {
  const data = new TextEncoder(),
    key = await crypto.subtle.importKey(
      "raw",
      data.encode(pass),
      "PBKDF2",
      false,
      ["deriveBits"],
    );
  return btoa(
    String.fromCharCode(
      ...new Uint8Array(
        await crypto.subtle.deriveBits(
          {
            name: "PBKDF2",
            salt: data.encode(salt),
            iterations: 150000,
            hash: "SHA-256",
          },
          key,
          256,
        ),
      ),
    ),
  );
}
function registerView() {
  modal(
    "Локальный профиль",
    "<form id=signup><small>Для учебных данных. Не используйте пароль от других сервисов.</small><label>Имя и фамилия<input required maxlength=60></label><label>Учебная почта<input required type=email></label><label>Пароль от 8 символов<input type=password required minlength=8 autocomplete=new-password></label><label>Роль" +
      select(["Студент", "Родитель"], "Студент") +
      "</label><label>Группа" +
      select(names("c"), names("c")[0]) +
      '</label><div id=regerr></div><button class="primary wide">Создать профиль</button></form>',
  );
  $("#signup").onsubmit = async (e) => {
    e.preventDefault();
    let [n, m, p, r, g] = e.target.elements,
      email = m.value.trim().toLowerCase();
    if (
      !n.value.trim() ||
      !g.value ||
      email.endsWith("@campus.test") ||
      hub.profiles.some((a) => a.email === email)
    ) {
      $("#regerr").innerHTML = bad(
        "Проверьте имя, группу и адрес. Демоадреса зарезервированы.",
      );
      return;
    }
    const salt = Array.from(crypto.getRandomValues(new Uint8Array(16))).join(
      "-",
    );
    try {
      const hash = await digest(p.value, salt);
      let user = {
        r: r.selectedIndex + 4,
        name: n.value.trim(),
        email,
        key: g.value,
        salt,
        hash,
      };
      hub.profiles.push(user);
      storeHub();
      enter(user);
    } catch {
      $("#regerr").innerHTML = bad(
        "Регистрация на этом устройстве недоступна.",
      );
    }
  };
}
async function signIn(e) {
  e.preventDefault();
  const email = $("#email").value.trim().toLowerCase(),
    pass = $("#pass").value;
  let u = roles.flatMap((_, i) => identities(i)).find((x) => x.email === email);

  u = hub.profiles.find((x) => x.email === email);
  if (u && crypto.subtle && (await digest(pass, u.salt)) === u.hash)
    return enter(u);
  $("#fail").innerHTML = bad("Проверьте почту и пароль.");
}
function enter(u) {
  dlg.close();
  account = u;
  role = u.r;
  choice = role;
  document.body.classList.remove("entry");
  cls = role >= 3 ? u.key : names("c")[0] || "Все";
  teacher = role === 2 ? u.key : "Все";
  if (role === 2) cls = "Все";
  group = role >= 4 ? pref().sub : "";
  if (
    role >= 4 &&
    group !== "Все" &&
    !list(find("c", cls)?.[2]).includes(group)
  )
    group = "";
  date = baseDate;
  full = false;
  onlyMine = taskFilter = unreadOnly = false;
  thread = "";
  go(5);
}
function profile() {
  go(10);
}
function hubBack() {
  if (dlg.open) dlg.close();
  else if (!account) return;
  else if (kind) {
    kind = "";
    render();
  } else if (page === 5) go(10);
  else go(5);
}
const block = (name, action = "", label = "Все") =>
  "<div class=section><h2>" +
  esc(name) +
  "</h2>" +
  (action ? btn(label, action) : "") +
  "</div>";
const tile = (label, k, id, hint = "") =>
  btn(
    icon(k) + label + (hint ? "<small>" + esc(hint) + "</small>" : ""),
    "go(" + id + ")",
  );
const groupList = () =>
  role === 2
    ? [
        ...new Set([
          ...D.p.filter((x) => x[2] === teacher).map((x) => x[0]),
          ...D.pub.filter((x) => x[4] === teacher).map((x) => x[2]),
        ]),
      ]
    : staff()
      ? names("c")
      : [cls];
const allowedPage = (i) => staff() || ![1, 3, 4].includes(i);
function render() {
  if (!account) return;
  if (!allowedPage(page)) page = 5;
  $("body>header").innerHTML =
    logo +
    "<div class=hbuttons>" +
    btn(
      icon("bell") +
        (inbox().some((x) => !pref().read.includes(x.id))
          ? "<i class=dot></i>"
          : ""),
      "go(9)",
    ) +
    btn(esc(account.name.slice(0, 1)), "profile()", "avatar") +
    "</div>";
  $("nav").innerHTML = [
    [5, "home", "Главная"],
    [0, "calendar", "Пары"],
    [6, "tasks", "Задания"],
    [7, "events", "События"],
    [8, "menu", "Меню"],
  ]
    .map(([id, k, l]) =>
      btn(
        icon(k) + l,
        "go(" + id + ")",
        id === page || (id === 8 && ![5, 0, 6, 7].includes(page))
          ? "active"
          : "",
      ),
    )
    .join("");
  $("main").innerHTML = [
    schedule,
    catalog,
    changes,
    reports,
    api,
    home,
    taskPage,
    eventPage,
    menuPage,
    newsPage,
    accountPage,
    departments,
    chatPage,
    studyPage,
  ][page]();
}
function menuPage() {
  return (
    "<h1>Меню</h1><div class=tilegrid>" +
    tile("Профиль", "person", 10, roles[role]) +
    tile("Уведомления", "bell", 9) +
    tile("Отделения", "dept", 11) +
    tile("Учебный план", "tasks", 13) +
    tile("Замены", "change", 2) +
    tile("Мои записи", "events", 7, "Записи на мероприятия").replace(
      "go(7)",
      "onlyMine=true;go(7)",
    ) +
    (staff()
      ? tile("Справочники", "menu", 1) +
        tile("Отчёты", "chart", 3) +
        tile("Запросы к API", "api", 4) +
        btn(icon("edit") + "Версии расписания", "versions()")
      : "") +
    (role >= 3 ? tile("Связь с куратором", "chat", 12) : "") +
    "</div>" +
    btn("Выйти из аккаунта", "startLogin(role)", "wide")
  );
}
function home() {
  const todayRows = visible()
    .filter((x) => shown(x) && x[0] === today && active(x))
    .sort((a, b) => a[1] - b[1]);
  let next = taskList().find((t) => !t.done.includes(uid()) && t.day >= today);
  let soon = eventList().find((t) => t.day >= today);
  return (
    "<section class=sky><small>" +
    esc(roles[role] + (role >= 3 ? " / " + cls : "")) +
    "</small><h1>Привет, " +
    esc((pref().display || account.name).split(" ")[0]) +
    "!</h1><small>" +
    esc(fmt(today)) +
    " · " +
    (todayRows.length
      ? "Пар сегодня — " + todayRows.length
      : "Нет пар на сегодня") +
    "</small>" +
    art +
    "</section>" +
    "<label class=searchbox>" +
    icon("search") +
    '<input type=search placeholder="Найти пару или событие" oninput="searchCampus(this.value)"></label><div id=hits></div><div id=overview><div class=tilegrid>' +
    tile(
      "Задания",
      "tasks",
      6,
      next ? fmt(next.day) + " · " + next.title : "Нет новых заданий",
    ) +
    (staff()
      ? tile("Расписание", "edit", 0, D.status)
      : tile(
          "Мои записи",
          "events",
          7,
          hub.events.filter((x) => x.members.includes(uid())).length +
            " событий",
        ).replace("go(7)", "onlyMine=true;go(7)")) +
    "</div>" +
    block("Сегодня", "date=today;go(0)", "Расписание") +
    (todayRows.map(lesson).join("") ||
      card("В расписании на сегодня нет пар.")) +
    (soon
      ? block("Ближайшее событие", "onlyMine=false;go(7)") + eventCard(soon)
      : "") +
    "</div>"
  );
}
function searchCampus(s) {
  s = s.trim().toLowerCase();
  $("#overview").hidden = !!s;
  $("#hits").innerHTML = !s
    ? ""
    : visible()
        .filter((x) => shown(x) && x.join(" ").toLowerCase().includes(s))
        .slice(0, 20)
        .map((x) => "<small>" + fmt(x[0]) + "</small>" + lesson(x))
        .join("") +
        eventList()
          .filter((x) => (x.title + x.place + x.text).toLowerCase().includes(s))
          .map(eventCard)
          .join("") || card("Совпадений нет");
}
const taskList = () =>
  hub.tasks
    .filter(
      (t) =>
        groupList().includes(t.group) && (role !== 2 || t.author === teacher),
    )
    .sort(byDay);
const byDay = (a, b) => (a.day + a.at).localeCompare(b.day + b.at);
const eventList = () => hub.events.slice().sort(byDay);
const manageTask = (t) =>
  edit() ||
  (role === 2 && t.author === teacher) ||
  (role === 3 && t.group === cls);
function taskPage() {
  let tasks = taskList().filter((t) => !taskFilter || !t.done.includes(uid()));
  return (
    "<h1>Задания и сроки</h1>" +
    ([0, 2, 3].includes(role)
      ? btn("＋ Добавить задание", "editItem(false)", "primary wide")
      : "") +
    (role === 4
      ? btn(
          taskFilter ? "Все задания" : "Только невыполненные",
          "taskFilter=!taskFilter;render()",
          "wide",
        )
      : "") +
    (tasks
      .map((t) => {
        let done = t.done.includes(uid());
        return card(
          "<span class=tag>" +
            esc(t.group) +
            "</span><h2>" +
            esc(t.title) +
            "</h2><p>" +
            esc(t.text) +
            "</p><small>" +
            esc(t.author) +
            "</small><b>До " +
            shortDay(t.day) +
            " в " +
            esc(t.at) +
            "</b>" +
            (role === 4
              ? btn(
                  done ? "Выполнено ✓" : "Отметить выполненным",
                  "toggleTask(" + t.id + ")",
                  done ? "done wide" : "active wide",
                )
              : "") +
            (manageTask(t)
              ? btn("Редактировать", "editItem(false," + t.id + ")", "wide")
              : ""),
        );
      })
      .join("") || card("Заданий пока нет."))
  );
}
function toggleTask(id) {
  const t = hub.tasks.find((x) => x.id === id);
  t.done = t.done.includes(uid())
    ? t.done.filter((x) => x !== uid())
    : t.done.concat(uid());
  storeHub();
  render();
}
function eventCard(t) {
  let enrolled = t.members.includes(uid());
  return (
    '<div class=card><div class="eventart v' +
    (t.id % 3) +
    '"><small>' +
    shortDay(t.day) +
    " · " +
    esc(t.at) +
    "</small><strong>" +
    esc(t.title) +
    "</strong></div><span class=tag>" +
    esc(t.kind || "Встреча") +
    "</span> <b>" +
    esc(t.place) +
    "</b><small>" +
    esc(t.text) +
    "</small><small>Свободно мест — " +
    (t.limit - t.members.length) +
    " из " +
    t.limit +
    "</small>" +
    row(
      btn(
        enrolled ? "Отменить запись" : "Записаться",
        "enroll(" + t.id + ")",
        enrolled ? "active" : "primary",
      ),
      edit() ? btn("Изменить", "editItem(true," + t.id + ")") : "",
    ) +
    (enrolled
      ? btn("Добавить в календарь", "eventCalendar(" + t.id + ")", "wide link")
      : "") +
    "</div>"
  );
}
function eventPage() {
  return (
    "<h1>События</h1>" +
    row(
      btn("Все события", "onlyMine=false;render()", !onlyMine ? "active" : ""),
      btn("Мои записи", "onlyMine=true;render()", onlyMine ? "active" : ""),
    ) +
    (edit()
      ? btn("＋ Создать событие", "editItem(true)", "wide primary")
      : "") +
    "<h2>" +
    (onlyMine ? "Мои записи" : "Афиша колледжа") +
    "</h2>" +
    (eventList()
      .filter((t) => !onlyMine || t.members.includes(uid()))
      .map(eventCard)
      .join("") || card("Записей нет."))
  );
}
function enroll(id) {
  let t = hub.events.find((x) => x.id === id),
    cancel = t.members.includes(uid());
  if (!cancel && t.members.length >= t.limit)
    return toast("Свободных мест нет");
  if (
    !cancel &&
    t.day + "T" + t.at < today + "T" + campusTime()
  )
    return toast("Событие уже началось");
  if (
    !confirm(
      (cancel ? "Отменить запись" : "Записаться") + " на «" + t.title + "»?",
    )
  )
    return;
  if (cancel) t.members = t.members.filter((x) => x !== uid());
  else t.members.push(uid());
  news((cancel ? "Запись отменена · " : "Вы записаны · ") + t.title, "", uid());
  storeHub();
  render();
}
function editItem(isEvent, id = 0) {
  let set = isEvent ? hub.events : hub.tasks,
    t = set.find((x) => x.id === id) || {},
    groups = groupList();
  if (isEvent ? !edit() : id ? !manageTask(t) : ![0, 2, 3].includes(role))
    return;
  if (!isEvent && !groups.length) return toast("Нет закреплённых групп");
  const input = (name, value, type = "text") =>
    "<label>" +
    name +
    '<input required maxlength=110 type="' +
    type +
    '" value="' +
    esc(value) +
    '"></label>';
  modal(
    isEvent ? "Событие" : "Задание для группы",
    "<form id=item>" +
      input("Название", t.title) +
      "<label>Описание<textarea rows=3 required maxlength=800>" +
      esc(t.text) +
      "</textarea></label>" +
      input(isEvent ? "Дата" : "Сдать до", t.day || add(today, 1), "date") +
      input("Время", t.at || "16:00", "time") +
      (isEvent
        ? input("Место", t.place) +
          input("Число мест", t.limit || 20, "number") +
          "<label>Тип события" +
          select(
            ["Встреча", "Мастер-класс", "Факультатив", "Секция"],
            t.kind || "Встреча",
          ) +
          "</label>"
        : "<label>Группа" + select(groups, t.group) + "</label>") +
      '<button class="primary wide">Сохранить и уведомить</button></form>' +
      (id
        ? btn("Удалить", "deleteItem(" + isEvent + "," + id + ")", "bad wide")
        : ""),
  );
  $("#item").onsubmit = (e) => {
    e.preventDefault();
    let [title, text, day, at, a, b, category] = Array.from(
      e.target.elements,
      (x) => x.value.trim(),
    );
    if (
      !title ||
      !text ||
      !a ||
      (isEvent &&
        (!Number.isInteger(+b) || +b < Math.max(1, t.members?.length || 0)))
    )
      return alert("Проверьте поля и количество мест");
    let obj = {
      id: id || Date.now(),
      title,
      text,
      day,
      at,
      ...(isEvent
        ? { place: a, limit: +b, members: t.members || [], kind: category }
        : { group: a, author: t.author || account.name, done: t.done || [] }),
    };
    if (id) Object.assign(t, obj);
    else set.push(obj);
    news(
      (isEvent ? "Событие" : "Задание") +
        " · " +
        title +
        " · " +
        shortDay(day) +
        " " +
        at,
      isEvent ? "" : a,
    );
    storeHub();
    dlg.close();
    render();
  };
}
function deleteItem(eventMode, id) {
  let list = eventMode ? hub.events : hub.tasks,
    i = list.findIndex((x) => x.id === id);
  if (i === -1 || !confirm("Удалить запись?")) return;
  let item = list.splice(i, 1)[0];
  news("Удалено · " + item.title, item.group || "");
  storeHub();
  dlg.close();
  render();
}
function news(text, target = "", user = "") {
  hub.news.unshift({
    id: Date.now() + "-" + Math.random(),
    text,
    target,
    user,
    at: stamp(),
  });
  hub.news = hub.news.slice(0, 200);
}
function inbox() {
  let groups = groupList();
  return [
    ...hub.news.filter((n) =>
      n.user ? n.user === uid() : !n.target || groups.includes(n.target),
    ),
    ...(D.feed || [])
      .filter((x) => staff() || shown(x))
      .map((x) => ({
        id: JSON.stringify(x),
        text: [x[10], x[2], x[3], x[7]].join(" · "),
        at: x[0] + " " + x[9],
      })),
  ];
}
function newsPage() {
  const list = inbox();
  return (
    "<h1>Уведомления</h1>" +
    row(
      btn(
        unreadOnly ? "Показать все" : "Непрочитанные",
        "unreadOnly=!unreadOnly;render()",
      ),
      btn("Прочитать все", "markRead()", "active"),
    ) +
    "<h2>Лента изменений</h2>" +
    (list
      .map((n, i) => {
        let read = pref().read.includes(n.id);
        return read && unreadOnly
          ? ""
          : btn(
              esc(n.text) +
                "<small>" +
                esc(n.at) +
                (read ? "" : " · новое") +
                "</small>",
              "markRead(" + i + ")",
              read ? "card" : "card note",
            );
      })
      .join("") || card("Новых уведомлений нет."))
  );
}
function markRead(i) {
  pref().read = [
    ...new Set([
      ...inbox()
        .filter((_, j) => i == null || j === i)
        .map((n) => n.id),
      ...pref().read,
    ]),
  ].slice(0, 500);
  storeHub();
  render();
}
function accountPage() {
  let p = pref();
  return (
    "<h1>Профиль</h1>" +
    card(
      "<span class=tag>" +
        roles[role] +
        "</span><h2>" +
        esc(p.display || account.name) +
        "</h2><p>" +
        esc(uid()) +
        "</p><small>" +
        esc(
          role >= 3 ? cls + " · " + (find("c", cls)?.[3] || "") : roles[role],
        ) +
        "</small>",
    ) +
    card(
      '<label>Отображаемое имя<input maxlength=55 id=display value="' +
        esc(p.display || account.name) +
        '"></label><label>Город<input id=city value="' +
        esc(p.city) +
        '"></label><label>О себе<textarea maxlength=250 id=bio>' +
        esc(p.about) +
        "</textarea></label>" +
        (role >= 4
          ? "<label>Подгруппа" +
            select(
              ["Все", ...list(find("c", cls)?.[2])],
              group,
              "",
              "subgroup",
            ) +
            "</label>"
          : "") +
        btn("Сохранить", "savePrefs()", "primary wide"),
    ) +
    btn("Сменить роль", "startLogin(role)", "wide active") +
    btn("Выйти из аккаунта", "startLogin(4)", "wide")
  );
}
function savePrefs() {
  Object.assign(pref(), {
    display: $("#display").value.trim(),
    city: $("#city").value,
    about: $("#bio").value,
  });
  if (role >= 4) pref().sub = group = $("#subgroup").value;
  storeHub();
  render();
  toast("Профиль сохранён");
}
function departments() {
  return (
    "<h1>Отделения</h1>" +
    D.c
      .filter((c) => staff() || groupList().includes(c[0]))
      .map((c) =>
        card(
          "<span class=tag>" +
            esc(c[0]) +
            "</span><h2>" +
            esc(c[3]) +
            "</h2><p>" +
            esc(c[8]) +
            " курс · " +
            esc(c[1]) +
            " студентов</p><small>Выпуск · " +
            shortDay(c[5]) +
            "</small><small>Следующая группа · " +
            esc(c[6]) +
            " с " +
            shortDay(c[7]) +
            "</small>" +
            btn("Учебный план", "go(13)", "active wide"),
        ),
      )
      .join("")
  );
}
function studyPage() {
  return (
    "<h1>Учебный план</h1>" +
    (D.p
      .filter(
        (p) =>
          groupList().includes(p[0]) &&
          (role !== 2 || p[2] === teacher) &&
          (!group || group === "Все" || !p[5] || p[5] === group),
      )
      .map((p) =>
        card(
          "<span class=tag>" +
            esc(p[0] + " · " + (p[6] === "Все" ? "Все периоды" : p[6])) +
            "</span><h2>" +
            esc(p[1]) +
            "</h2><p>" +
            esc(p[2]) +
            "</p><small>Академические часы</small><b>" +
            esc(2 * p[3]) +
            " в неделю · " +
            esc(p[7]) +
            " за семестр · " +
            esc(p[4]) +
            " в год</b><small>" +
            esc(p[8]) +
            (p[9] ? " · " + shortDay(p[9]) : "") +
            "</small>",
        ),
      )
      .join("") || card("Нет назначенных дисциплин."))
  );
}
let thread = "";
function chatPage() {
  const curator = role === 3;
  let threads = [
    ...new Set(hub.messages.filter((m) => m.group === cls).map((m) => m.owner)),
  ];
  let owner = curator
    ? threads.includes(thread)
      ? thread
      : threads[0]
    : uid();
  thread = owner || "";
  return (
    "<h1>" +
    (curator ? "Сообщения группы" : "Написать куратору") +
    "</h1><p>" +
    esc(cls) +
    " · Локальная переписка</p>" +
    (curator && threads.length
      ? "<label>Диалог" +
        select(
          threads.map((_, i) => "Диалог " + (i + 1)),
          "Диалог " + (threads.indexOf(owner) + 1),
          "switchThread(this.selectedIndex)",
        ) +
        "</label>"
      : "") +
    (hub.messages
      .filter((m) => m.group === cls && m.owner === owner)
      .map((m) =>
        card(
          "<small>" + esc(m.name + " · " + m.time) + "</small>" + esc(m.text),
        ),
      )
      .join("") || card("Нет сообщений.")) +
    (owner
      ? "<label>Сообщение<textarea maxlength=800 id=message></textarea></label>" +
        btn("Отправить", "sendLocal()", "wide primary")
      : "")
  );
}
function switchThread(i) {
  thread = [
    ...new Set(hub.messages.filter((m) => m.group === cls).map((m) => m.owner)),
  ][i];
  render();
}
function sendLocal() {
  let text = $("#message").value.trim();
  if (!text || !thread) return;
  hub.messages.push({
    text,
    name: account.name,
    group: cls,
    owner: thread,
    time: stamp(),
  });
  news(
    "Новое сообщение · " + cls,
    "",
    role === 3 ? thread : identities(3).find((u) => u.key === cls)?.email || "",
  );
  storeHub();
  render();
}
startLogin();
function meetingInfo(i) {
  const [, platform, link] = visible()[i][5].split(" · ");
  modal(
    "Дистанционная пара",
    card("<b>" + esc(platform) + "</b><pre>" + esc(link) + "</pre>") +
      btn("Открыть встречу", "openMeeting(" + i + ")", "primary wide"),
  );
}
function openMeeting(i) {
  const link = visible()[i][5].split(" · ")[2];
  if (!validMeeting(link)) return alert("Ссылка недоступна");
  if (window.College) College.meeting(link);
  else window.open(link, "_blank", "noopener,noreferrer");
}
function remoteDay() {
  const platform = prompt("Платформа", "Видеовстреча"),
    url = prompt("Ссылка HTTPS для занятий на день");
  if (!platform || !validMeeting(url))
    return alert("Проверьте ссылку и платформу");
  const items = D.l.filter((x) => x[0] === date && shown(x) && active(x));
  if (
    !items.length ||
    !confirm("Перевести в онлайн пар — " + items.length + "?")
  )
    return;
  items.forEach((x) => (x[5] = "Онлайн · " + platform + " · " + url));
  commit("Дистанционный день · " + date + " · " + cls);
}
function myEvents() {
  return eventList().filter((t) => t.members.includes(uid()));
}
function personalEvents(day) {
  return myEvents()
    .filter((t) => t.day === day)
    .map((t) =>
      btn(
        "<span class=tag>" +
          esc(t.kind || "Событие") +
          "</span><br>" +
          esc(t.at + " · " + t.title) +
          "<small>" +
          esc(t.place) +
          "</small>",
        "onlyMine=true;go(7)",
        "card note",
      ),
    )
    .join("");
}
function eventLines(t) {
  const clean = (s) =>
    s
      .replace(/[\r\n]/g, " ")
      .replaceAll(",", "\\,")
      .replaceAll(";", "\\;");
  return [
    "BEGIN:VEVENT",
    "UID:campus-event-" + t.id + "@college.local",
    "DTSTAMP:" +
      new Date().toISOString().replace(/[-:]/g, "").split(".")[0] +
      "Z",
    "DTSTART:" + t.day.replaceAll("-", "") + "T" + t.at.replace(":", "") + "00",
    "SUMMARY:" + clean(t.title),
    "LOCATION:" + clean(t.place),
    "DESCRIPTION:" + clean(t.text),
    "END:VEVENT",
  ];
}
function eventCalendar(id) {
  const t = myEvents().find((x) => x.id === id);
  if (t)
    download(
      "jornal_sw-event.ics",
      "text/calendar",
      encode(
        [
          "BEGIN:VCALENDAR",
          "VERSION:2.0",
          "PRODID:-//jornal_sw//Events//RU",
          ...eventLines(t),
          "END:VCALENDAR",
          "",
        ].join("\r\n"),
      ),
    );
}

