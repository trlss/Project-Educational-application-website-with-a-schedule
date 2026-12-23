// Android only. Shared scheduling and storage functions live in app.js and campus.js.
const original = {
  login: startLogin,
  render,
  profile: accountPage,
  signup: registerView,
  enroll,
  back: hubBack,
  go,
  schedule,
  news: newsPage,
};
const glyph = (k) =>
  '<i class="symbol" aria-hidden="true">' + mobileIcons[k] + "</i>";
const tool = (k, fn, label) =>
  '<button type=button class=tool aria-label="' +
  label +
  '" onclick="' +
  fn +
  '">' +
  glyph(k) +
  "</button>";
let stage = "",
  slide = 0,
  detail = 0,
  query = "",
  favorites = false,
  filterKind = [],
  freeOnly = false,
  hideBooked = false,
  when = "Все даты",
  dept = "Все",
  lessonFilter = 0;
const initials = () =>
  esc(
    (pref().display || account.name)
      .split(" ")
      .map((n) => n[0])
      .join("")
      .slice(0, 2),
  );
const avatar = () => btn(initials(), "go(10)", "face");
const bell = () =>
  tool("bell", "go(9)", "Уведомления").replace(
    "class=tool",
    'class="' +
      (inbox().some((n) => !pref().read.includes(n.id))
        ? "tool unread"
        : "tool") +
      '"',
  );
function landing(html, s) {
  stage = s;
  document.body.className = "entry " + s;
  $("main").innerHTML = html;
  scrollTo(0, 0);
}
function intro(n = 0) {
  slide = n;
  const content = [
    [
      "Всё расписание —<br>в одном приложении",
      "Пары, дедлайны, мастер-классы и записи на события отделения — без чатов и скриншотов.",
    ],
    [
      "События<br>колледжа",
      "Выбирайте встречи своего отделения и записывайтесь на мастер-классы.",
    ],
    [
      "Не пропускайте<br>важные даты",
      "Следите за сроками заданий, изменениями расписания и своими записями.",
    ],
  ][n];
  const tickets = [
    [
      "СЕЙЧАС · 09:30 — 10:50",
      "UX/UI-дизайн: проектирование",
      "ауд. 214 · Соколова А. В.",
    ],
    [
      "ДАЛЕЕ · 11:10 — 12:30",
      "Типографика и вёрстка",
      "ауд. 208 · Морозов П. И.",
    ],
    ["МАСТЕР-КЛАСС", "Дизайн-система колледжа", "Студия 305"],
    ["ДЕДЛАЙН", "Макет приложения", "Сдать до 23:59"],
  ];
  landing(
    "<div class=introArt>" +
      tickets
        .slice(n, n + 2)
        .map(
          (t) =>
            "<article><small>" +
            t[0] +
            "</small><b>" +
            t[1] +
            "</b><small>" +
            t[2] +
            "</small></article>",
        )
        .join("") +
      "<div class=subjects><span>IT</span><span>Дизайн</span><span>Маркетинг</span></div></div><section class=copy><h1>" +
      content[0] +
      "</h1><p>" +
      content[1] +
      "</p><div class=dots>" +
      [0, 1, 2]
        .map((i) => btn("", "intro(" + i + ")", i === n ? "on" : ""))
        .join("") +
      "</div>" +
      btn(
        n === 0 ? "Начать" : n === 2 ? "Войти" : "Далее",
        n !== 1 ? "startLogin(4)" : "intro(" + (n + 1) + ")",
        "primary wide",
      ) +
      btn("У меня уже есть аккаунт", "startLogin(4)", "link wide") +
      "</section>",
    "intro",
  );
}
startLogin = function (r = 4, i = 0) {
  document.body.className = "entry auth";
  stage = "auth";
  detail = 0;
  localStorage.campusIntro = "1";
  original.login(r, i);
  $(".sky").remove();
  $("#signin h2").outerHTML =
    tool("arrowLeft", "intro()", "Назад") +
    "<h1>С возвращением</h1><p>Войдите, чтобы увидеть своё расписание и записи</p><div class=seg>" +
    [4, 2]
      .map((x) =>
        btn(roles[x], "selectLoginRole(" + x + ")", r === x ? "on" : ""),
      )
      .join("") +
    "</div>";
  document.querySelectorAll("#signin>small").forEach((el) => el.remove());
  $("#loginProfile").parentElement.style.display = "none";
  $("#signin .row").remove();
  $("#signin").insertAdjacentHTML(
    "beforeend",
    "<div class=divider>или</div>" +
      btn("Продолжить как гость", "enter({...identities(4)[0],name:'Гость',email:'guest@campus.test'})", "secondary wide") +
      (window.CampusWindows?.canPreview()?btn("Сохранённая неделя","CampusWindows.preview()","secondary wide"):"")+
      btn("Масштаб интерфейса","scaleDialog()","link wide")+
      btn("Другие роли", "otherLogin()", "link wide") +
      btn("Пользовательское соглашение", "termsView()", "link wide") +
      "<div class=regline>Нет аккаунта? " +
      btn("Зарегистрироваться", "registerView()", "link") +
      "</div>",
  );
  $("#email").insertAdjacentHTML("beforebegin", glyph("mail"));
  $("#email").parentElement.classList.add("emailField");
  $("#signin .primary").insertAdjacentHTML(
    "beforebegin",
    btn("Забыли пароль?", "helpLogin()", "link forgot"),
  );
  $(".phead").remove();
  $(".picker").remove();
  selectLoginRole(r,i);
  scrollTo(0, 0);
};
const oldSelect = selectLoginRole;
selectLoginRole = function (r, i = 0) {
  if (!$(".seg")) return oldSelect(r, i);
  $(".seg + small")?.remove();
  choice = r;
  whoIndex = i;
  const profiles = identities(r),
    field = $("#loginProfile");
  field.replaceChildren(...profiles.map((u, n) => new Option(titleOf(u), n)));
  field.disabled = profiles.length <= 1;
  field.selectedIndex = i;
  $("#pass").type = "password";
  const apiDemo = window.CampusWindows && (r===4 || r===2) && !i;
  $("#pass").value = "";
  $("#email").value = apiDemo ? (r===4?"":"") : profiles[i]?.email || "";
  $("#fail").innerHTML = "";
  document
    .querySelectorAll(".seg button")
    .forEach((b, n) => b.classList.toggle("on", r === [4, 2][n]));
};
helpLogin = function () {
  modal(
    "Вход в jornal_sw",
    card(
      "За паролем обратитесь к администратору. Восстановление по почте пока недоступно.",
    ),
  );
};
registerView = function () {
  original.signup();
  dlg.classList.add("registration");
  setupSignup();
  dlg.addEventListener("close", () => dlg.classList.remove("registration"), {
    once: true,
  });
};
const baseEnter = enter;
enter = function (u) {
  stage = "";
  document.body.className = "";
  query = "";
  favorites = false;
  lessonFilter = 0;
  noticeGroup = 0;
  resetFilters();
  baseEnter(u);
  full = true;
};
go = function (i) {
  detail = 0;

  if (i === 7 && account && allowedPage(i)) {
    page = i;
    kind = "";
    render();
    scrollTo(0, 0);
    return;
  }
  original.go(i);
};
hubBack = function () {
  if (dlg.open) return dlg.close();
  if (stage === "auth") return intro();
  if (stage === "intro") return slide ? intro(slide - 1) : startLogin();
  if (detail) return go(7);
  original.back();
};
const tabs = [
  [5, "home", "Главная"],
  [0, "calendar", "Расписание"],
  [6, "book", "Учёба"],
  [7, "sparkles", "События"],
  [9, "bell", "Уведомления"],
  [10, "user", "Профиль"],

];
render = function () {
  if (!account) return;
  if (page === 8) page = 10;
  document.body.dataset.page = page;
  if (!Number.isInteger(page) || page < 0 || page > 13) {
    $("main").innerHTML = missingPage();
    $("nav").hidden = true;
    scrollTo(0, 0);
    return;
  }
  if(remoteSession?.offline)page=0;
  original.render();
  if(page===10&&!detail)scaleEntry();
  if(remoteSession&&!detail)tools65();
  $("body>header").innerHTML =
    "<div class=mobileTop>" + bell() + avatar() + "</div>";
  $("nav").innerHTML = tabs
    .map(([i, k, t]) =>
      btn(
        glyph(k) + t,
        i === 7 ? "resetFilters();onlyMine=false;go(7)" : "go(" + i + ")",
        page === i
          ? "active"
          : "",
      ),
    )
    .join("");
  $("nav").hidden = !!detail||!!remoteSession?.offline;
};
const lessonTime = (x) => x[9] || time(x);
function formatLesson(x) {
  if (x.remoteType) return x.remoteType;
  if (x[7] !== "Пара") return x[7];
  const explicit = x.format || find("s", x[3])?.[1] || find("r", x[5])?.[2];
  if (["Лекция", "Практика", "Семинар"].includes(x.format)) return x.format;
  const samples = {
    Композиция: "Лекция",
    "Векторная графика": "Лекция",
    Типографика: "Практика",
    "Дизайн интерфейсов": "Семинар",
    "Базы данных": "Практика",
    Алгоритмы: "Семинар",
    "Программирование на Python": "Лекция",
    "Маркетинговые исследования": "Семинар",
  };
  return (
    samples[x[3]] ||
    {
      ПК: "Практика",
      Графика: "Практика",
      Студия: "Практика",
      Лекция: "Лекция",
      Семинар: "Семинар",
    }[explicit] ||
    "Пара"
  );
}
function teacherShort(t, initials = true) {
  const words = t.trim().split(/\s+/);
  if (words.length !== 2 || words.some((w) => w.includes("."))) return t;
  return words[1] + (initials ? " " + words[0][0] + "." : "");
}
function untilPair(a, now) {
  const minutes = (s) => Number(s.slice(0, 2)) * 60 + Number(s.slice(3, 5));
  const d = minutes(a) - minutes(now);
  if (d <= 0 || d > 150) return "далее";
  if (d < 60) return "через " + d + " мин";
  return d < 90 ? "через час" : "через 2 часа";
}
function pairLine(x) {
  const [a, b] = lessonTime(x).split("-"),
    now = campusTime(),
    live = x[0] === today && a <= now && b > now;
  return btn(
    "<div><b>" +
      esc(lessonTime(x).replace("-", " — ")) +
      "</b><em>" +
      (x[7] !== "Пара"
        ? esc(x[7])
        : live
          ? "идёт сейчас"
          : x[0] === today && b <= now
            ? "завершена"
            : untilPair(a, now)) +
      "</em></div><strong>" +
      esc(x[3]) +
      "</strong><small>" +
      esc(
        (x.status==="online"||online(x[5]) ? "Онлайн" : "ауд. " + x[5]) + " · " + teacherShort(x[4]),
      ) +
      "</small>",
    "date='" + x[0] + "';full=false;go(0)",
    live ? "pairLine livePair" : "pairLine",
  );
}
home = function () {
  let rows = mobileRows()
    .filter((x) => mobileShown(x) && active(x) && x[0] >= today)
    .sort((x, y) => x[0].localeCompare(y[0]) || x[1] - y[1]);
  const now = campusTime(),
    x = rows.find((t) => t[0] > today || lessonTime(t).split("-")[1] > now),
    soon = eventList().find(upcoming);
  const day = new Date().toLocaleDateString("ru", {timeZone:"Europe/Moscow",
    weekday: "long",
    day: "numeric",
    month: "long",
  });
  return (
    "<section class=heroMobile><div class=greet>" +
    avatar() +
    "<div><small>" +
    esc(day[0].toUpperCase() + day.slice(1)) +
    "</small><h1>Привет, " +
    esc((pref().display || account.name).split(" ")[0]) +
    "!</h1></div>" +
    bell() +
    "</div><div class=next><small>БЛИЖАЙШАЯ ПАРА" +
    (x && x[0] !== today ? " · " + fmt(x[0]) : "") +
    "</small>" +
    (x
      ? "<b>" +
        esc(lessonTime(x).replace("-", " — ")) +
        "</b><strong>" +
        esc(x[3]) +
        "</strong><small>" +
        esc(
          (x.status==="online"||online(x[5]) ? "Онлайн" : "ауд. " + x[5]) +
            " · " +
            teacherShort(x[4]),
        ) +
        "</small>" +
        btn("Открыть", "date='" + x[0] + "';full=false;go(0)")
      : "<strong>"+(remoteSession?.loadingHome?"Загружаем расписание…":remoteSession?.weekError?"Не удалось загрузить расписание":"Нет предстоящих пар")+"</strong>" + btn("Открыть", "go(0)")) +
    "</div></section><div class=quick>" +
    [
      ["calendar", "Расписание", "full=true;go(0)"],
      ["sparkles", "События", "resetFilters();onlyMine=false;go(7)"],
      ["flag", "Дедлайны", "semester(17)"],
      ["ticket", "Мои записи", "resetFilters();onlyMine=true;go(7)"],
    ]
      .map(([k, t, fn]) => btn(glyph(k) + t, fn))
      .join("") +
    "</div>" +
    block("Сегодня", "date=today;full=true;go(0)", "Всё расписание") +
    (rows
      .filter((t) => t[0] === today)
      .map(pairLine)
      .join("") || card(remoteSession?.loadingHome?"Загружаем расписание…":remoteSession?.weekError?"Откройте расписание и нажмите «Обновить»":"Сегодня занятий нет")) +
    (remoteSession?mobileRows().filter(t=>t[0]===today&&!active(t)).map(mobilePair).join(""):"")+
    personalEvents(today) +
    (soon
      ? block("Ближайшее событие") +
        btn(
          "<small>" +
            esc(eventDate(soon)) +
            "</small><strong>" +
            esc(soon.title) +
            "</strong><small>" +
            esc(soon.kind + " · " + soon.place) +
            "</small>",
          "openEvent(" + soon.id + ")",
          "eventMini",
        )
      : "")
  );
};
function mobilePair(x) {
  const i = mobileRows().indexOf(x),
    room = x.status==="online"||online(x[5]) ? "Онлайн" : "ауд. " + x[5];
  const detail = [
    room,
    x[7] === "Самоподготовка" ? "" : teacherShort(x[4], false),
    cls === "Все" ? x[2] : "",
    x[6] ? "Подгруппа " + x[6] : "",
  ]
    .filter(Boolean)
    .join(" · ");
  return btn(
    "<time>" +
      esc(lessonTime(x).split("-")[0]) +
      "</time><strong>" +
      esc(x[3]) +
      (formatLesson(x).length > 8
        ? "</strong><span class=longStatus>"
        : "</strong><span>") +
      esc(formatLesson(x)) +
      "</span><small>" +
      esc(detail) +
      "</small>",
    "pairDetails(" + i + ")",
    "mPair " +
      ({ Лекция: "lecture", Практика: "practice", Семинар: "seminar" }[
        formatLesson(x)
      ] || ""),
  );
}
function pairDetails(i) {
  const x = mobileRows()[i];
  modal(
    (x.remoteType?x.remoteType+" · ":"")+x[3],
    card(
      "<b>" +
        esc(fmt(x[0]) + " · " + lessonTime(x).replace("-", " — ")) +
        "</b><p>" +
        esc([x[2], x[4], formatLesson(x)].filter(Boolean).join(" · ")) +
        "</p>" +
        (x.status==="online" ? meeting65(x,i) : online(x[5])
          ? btn("Онлайн", "meetingInfo(" + i + ")", "primary wide")
          : esc("ауд. " + x[5])),
    ),
  );
}
schedule = function () {
  if (staff() && !remoteSession) return original.schedule();
  if(remoteSession) ensureWeek(date);
  const ds = week(date),
    ts = mobileRows().filter((x) => mobileShown(x) && sameWeek(x, date));
  return (
    '<div class="scheduleTitle"><h1>Расписание</h1>' + avatar() + '</div><div class="weekbar"><div class="seg">' +
    btn("Неделя", "full=true;render()", full ? "on" : "") +
    btn("День", "full=false;render()", !full ? "on" : "") +
    "</div><div class=dateControl>" +
    tool("chevronLeft", "shift(full?-7:-1)", "Назад") +
    btn(
      full
        ? ds[0].slice(8) + " — " + fmt(ds[6]).slice(0, 6)
        : fmt(date).slice(0, 6),
      "pickDate()",
    ) +
    tool("chevronRight", "shift(full?7:1)", "Вперёд") +
    "</div></div><div class=chips>" +
    ["Все пары", "Моё отделение", "С преподавателем"]
      .map((t, i) =>
        btn(
          t,
          "lessonFilter=" + i + ";render()",
          lessonFilter === i ? "on" : "",
        ),
      )
      .join("") +
    "</div>" +
    (remoteSession?weekButtons(ts):"")+
    (full ? ds : [date])
      .map((d) => {
        const rows = ts
          .filter(
            (x) =>
              x[0] === d &&
              (lessonFilter === 0 ||
                (lessonFilter === 1 && (remoteSession ? x.dept===remoteSession.profile.departmentId : groupList().includes(x[2]))) ||
                (lessonFilter === 2 && (!remoteSession||!window.teacherFilter||x[4]===window.teacherFilter) && active(x) && x[7] !== "Самоподготовка")),
          )
          .sort((a, b) => a[1] - b[1]);
        return (
          "<section class=weekDay><h2" +
          (d === today ? " class=current" : "") +
          ">" +
          days[dow(d)] +
          "<span>" +
          fmt(d) +
          (d === today ? " · сегодня" : "") +
          "</span></h2>" +
          (rows.map(mobilePair).join("") ||
            "<small>" + esc(remoteSession ? remoteEmpty(d) : closed(d, cls) || "Нет пар") + "</small>") +
          personalEvents(d) +
          "</section>"
        );
      })
      .join("") +
    row(btn("Сегодня", "date=today;render()"), remoteSession ? btn("Экспорт","serverExport()") : btn("Экспорт", "exportsMenu()"))
  );
};
const depts = ["Все", "IT", "Дизайн", "Маркетинг"];
const area = (t) =>
  t.department || ["Дизайн", "IT", "Маркетинг"][t.id - 1] || "Все";
const liked = (t) => (pref().likes || []).includes(t.id);
function like(id) {
  let u = pref();
  u.likes ??= [];
  u.likes = u.likes.includes(id)
    ? u.likes.filter((i) => i !== id)
    : u.likes.concat(id);
  storeHub();
  render();
}
function openEvent(id) {
  page = 7;
  detail = id;
  render();
  scrollTo(0, 0);
}
function resetFilters() {
  dept = "Все";
  when = "Все даты";
  filterKind = [];
  freeOnly = hideBooked = false;
  query = "";
  favorites = false;
}
function clearEvents() {
  resetFilters();
  onlyMine = false;
  dlg.close();
  render();
}
function bookEvent(id) {
  let t = hub.events.find((t) => t.id === id),
    was = t.members.includes(uid());
  original.enroll(id);
  if (!was && t.members.includes(uid())) {
    t.refs ??= {};
    hub.bookingSequence = (hub.bookingSequence || 0) + 1;
    t.refs[uid()] =
      "КМП-" +
      new Date().getFullYear() +
      "-" +
      String(hub.bookingSequence).padStart(4, "0");
    storeHub();
    detail = -id;
    render();
    scrollTo(0, 0);
  }
}
const baseItem = editItem;
editItem = function (e, id) {
  baseItem(e, id);
  if (!e || !$("#item")) return;
  let form = $("#item"),
    old = form.onsubmit,
    t = hub.events.find((x) => x.id === id);
  const type = form.querySelector("select");
  for (const k of new Set([...kinds, t?.kind].filter(Boolean)))
    if (!Array.from(type.options).some((o) => o.value === k))
      type.add(new Option(k, k));
  if (t) type.value = t.kind;
  form.insertAdjacentHTML(
    "beforeend",
    '<label>Ведущий<input id=hostName maxlength=75 value="' +
      esc(t?.host || "") +
      '"></label><label>Отделение' +
      select(depts, t ? area(t) : "Все", "", "department") +
      "</label>",
  );
  form.append(form.querySelector("button.primary"));
  form.onsubmit = (ev) => {
    let dep = $("#department").value,
      host = $("#hostName").value.trim();
    old(ev);
    if (!dlg.open) {
      Object.assign(t || hub.events.at(-1), { department: dep, host });
      storeHub();
      render();
    }
  };
};
function settingsProfile() {
  modal(
    "Настройки",
    original.profile().replace("savePrefs()", "savePrefs();dlg.close()"),
  );
}
function toggleReminder(i, v) {
  let p = pref();
  p.alerts ??= [true, true, true];
  p.alerts[i] = v;
  storeHub();
  render();
}
const initialInbox = inbox;
inbox = function () {
  let toggles = pref().alerts || [true, true, true];
  const now = Date.now();
  const reminders = myEvents().flatMap((t) => {
    const start = new Date(t.day + "T" + t.at).getTime(),
      trigger = start - 3600000;
    if (!Number.isFinite(start) || now < trigger || now >= start) return [];
    return [
      {
        id: "event-" + t.id + "-" + start,
        text:
          "Событие скоро начнётся · " +
          t.title +
          " · " +
          t.at +
          " · " +
          t.place,
        at: new Date(trigger).toLocaleTimeString("ru", {
          hour: "2-digit",
          minute: "2-digit",
        }),
      },
    ];
  });
  if (toggles[0] && new Date().getHours() >= 18) {
    const tomorrow = add(today, 1),
      rows = mobileRows()
        .filter((t) => t[0] === tomorrow && mobileShown(t) && active(t))
        .sort((a, b) => a[1] - b[1]);
    if (rows.length)
      reminders.push({
        id: "schedule-" + tomorrow,
        text:
          "Расписание на завтра · " +
          fmt(tomorrow) +
          ", " +
          lessonTime(rows[0]).split("-")[0] +
          " · " +
          rows[0][3],
        at: "18:00",
      });
  }
  return reminders
    .concat(initialInbox())
    .filter(
      (n) =>
        toggles[
          n.text.includes("Задание") || n.text.includes("Аттестация")
            ? 1
            : /запис|Событие|Запись/.test(n.text)
              ? 2
              : 0
        ] !== false,
    );
};
function profileLine() {
  if(remoteSession){const p=remoteSession.profile;return [remoteSession.depts.get(p.departmentId)||roles[role],p.group,p.year&&p.year+" курс"].filter(Boolean).join(" · ")}
  if (role !== 4) return roles[role] + (role >= 3 ? " · " + cls : "");
  const area = /^ГД|^ДИ/.test(cls)
    ? "Дизайн"
    : /^М/.test(cls)
      ? "Маркетинг"
      : /^РПО|^ИТ|^ИС/.test(cls)
        ? "IT"
        : "Студент";
  const year = cls.match(/-([1-6])\d/);
  return [area, cls, year ? year[1] + " курс" : ""].filter(Boolean).join(" · ");
}
function countWord(n, one, few, many) {
  return n % 100 >= 11 && n % 100 <= 14
    ? many
    : n % 10 === 1
      ? one
      : n % 10 >= 2 && n % 10 <= 4
        ? few
        : many;
}
accountPage = function () {
  let mine = myEvents(),
    tasks = mobileTasks().filter((t) => !t.done.includes(uid())),
    p = pref();
  return (
    "<section class=profileHead>" +
    tool("settings", "settingsProfile()", "Настройки") +
    avatar() +
    "<h2>" +
    esc(p.display || account.name) +
    "</h2><small>" +
    esc(profileLine()) +
    "</small><span class=profileBadge>Активна</span></section><div class=stats>" +
    [
      [
        mine.length,
        countWord(mine.length, "запись", "записи", "записей"),
        "clearEvents();onlyMine=true;go(7)",
      ],
      [
        tasks.length,
        countWord(tasks.length, "дедлайн", "дедлайна", "дедлайнов"),
        "semester(17)",
      ],
      [
        hub.events.filter(liked).length,
        "в избранном",
        "clearEvents();favorites=true;go(7)",
      ],
    ]
      .map(([v, t, fn]) => btn("<b>" + v + "</b><small>" + t + "</small>", fn))
      .join("") +
    "</div>" +
    block("Мои записи", "clearEvents();onlyMine=true;go(7)") +
    (mine
      .slice(0, 2)
      .map((t) => miniEvent(t))
      .join("") || card("Записей пока нет")) +
    block("Напоминания") +
    card(
      ["Расписание на завтра", "Дедлайны и сдача работ", "Записи на события"]
        .map(
          (t, i) =>
            "<label class=setting>" +
            t +
            "<input type=checkbox " +
            (p.alerts?.[i] === false ? "" : "checked") +
            ' onchange="toggleReminder(' +
            i +
            ',this.checked)"></label>',
        )
        .join(""),
    ) +
    btn("Пользовательское соглашение","termsView()","secondary wide")+
    btn(
      glyph("logout") + "Выйти из аккаунта",
      "startLogin(4)",
      "logoutRow wide",
    )
  );
};
function splash() {
  landing(
    logo +
      "<p>Расписание колледжа в одном месте</p><progress max=100 value=60></progress><small>Загружаем расписание…</small><footer>IT · Дизайн · Маркетинг</footer>",
    "splash",
  );
}
splash();
setTimeout(() => {
  if (stage === "splash") window.CampusWindows?.hasSession() ? resumeCampus() : localStorage.campusIntro ? startLogin(4) : intro();
}, 700);

let noticeGroup = 0;
newsPage = function () {
  const groups = ["Все", "Пары", "События"];
  return (
    "<section class=noticeTop><h1>Уведомления</h1>" +
    btn("Прочитать все", "markRead()", "link") +
    "<div class=chips>" +
    groups
      .map((t, i) =>
        btn(t, "noticeGroup=" + i + ";render()", i === noticeGroup ? "on" : ""),
      )
      .join("") +
    "</div></section>" +
    (inbox()
      .map((n, i) => {
        const seen = pref().read.includes(n.id),
          group = n.type ? ({event:2,schedule:1}[n.type]||0) : /запис|событи/i.test(n.text)
            ? 2
            : /пар[аыу]|расписан|замен/i.test(n.text)
              ? 1
              : 0;
        if (noticeGroup === 3 ? seen : noticeGroup && noticeGroup !== group)
          return "";
        const parts = n.text.split(" · ");
        const confirmed = /^Вы записаны|^Запись подтверждена/.test(parts[0]);
        if (confirmed) {
          parts[0] = "Запись подтверждена";
          const event = hub.events.find((t) => t.title === parts[1]);
          if (event) parts.push(fmt(event.day) + ", " + event.at + ".");
        }
        const symbol = confirmed
          ? "sparkles"
          : group === 2
            ? "ticket"
            : group === 1
              ? "calendar"
              : /дедлайн|задани/i.test(n.text)
                ? "flag"
                : "bell";
        return btn(
          glyph(symbol) +
            "<span>" +
            esc(parts.shift()) +
            "<small>" +
            esc(parts.join(" · ")) +
            "</small><small>" +
            esc(String(n.at).match(/\d{2}:\d{2}/)?.[0] || n.at) +
            "</small></span>",
          "markRead(" + i + ")",
          "notice n" + group + " " + symbol + (seen ? "" : " fresh"),
        );
      })
      .join("") || card("Новых уведомлений нет."))
  );
};

function missingPage() {
  return (
    "<section class=missing>" +
    logo +
    "<div class=digits>404<article><small>09:30 · ауд. 404</small>Страница не найдена<small>как и эта пара в расписании</small></article></div><small>Ошибка 404</small><h1>Такой страницы нет в расписании</h1><p>Возможно, ссылка устарела или в адресе опечатка. Вернитесь на главную или загляните в расписание.</p>" +
    btn(glyph("home") + "На главную", "go(5)", "wide") +
    btn(glyph("calendar") + "Расписание", "go(0)", "wide outline") +
    "<small>Может быть, вы искали</small>" +
    btn(
      "События" + glyph("arrowRight"),
      "resetFilters();onlyMine=false;go(7)",
      "hint",
    ) +
    btn("Профиль" + glyph("arrowRight"), "go(10)", "hint") +
    "</section>"
  );
}
function setupSignup() {
  const f = $("#signup"),
    labels = f.querySelectorAll("label");
  dlg.querySelector("header").innerHTML =
    tool("arrowLeft", "dlg.close()", "Назад") +
    "<h1>Создать аккаунт</h1><p>Понадобится учебная почта колледжа</p>";
  f.querySelector("small").remove();
  labels[2].firstChild.nodeValue = "Пароль";
  ["user", "mail", "eye"].forEach((key, i) => {
    labels[i].classList.add("signupInput");
    const field = labels[i].querySelector("input");
    field.placeholder = ["Имя и фамилия", "name@college.ru", "Введите пароль"][
      i
    ];
    labels[i].insertAdjacentHTML("beforeend", glyph(key));
  });
  labels[2].querySelector("i").onclick = () => {
    const input = labels[2].querySelector("input");
    input.type = input.type === "password" ? "text" : "password";
  };
  labels[2].insertAdjacentHTML(
    "afterend",
    "<small>Не короче 8 символов</small>",
  );
  const group = labels[4].querySelector("select"),
    all = names("c");
  labels[3].classList.add("extraField");
  labels[4].classList.add("extraField");
  const map = [
    ["IT", /^(РПО|ИС|ИТ)/i],
    ["Дизайн", /^(ГД|ДИ)/i],
    ["Маркетинг", /^М/i],
  ];
  const departments = document.createElement("div");
  departments.className = "departments";
  departments.innerHTML =
    "Ваше отделение<div>" +
    map
      .map(
        ([title], i) =>
          '<button type=button data-dep="' + i + '">' + title + "</button>",
      )
      .join("") +
    "</div>";
  labels[4].after(departments);
  function choose(i) {
    const matches = all.filter((n) => map[i][1].test(n));
    group.replaceChildren(
      ...(matches.length ? matches : all).map((n) => new Option(n, n)),
    );
    labels[4].classList.toggle("extraField", matches.length === 1);
    departments
      .querySelectorAll("button")
      .forEach((el, k) => el.classList.toggle("on", i === k));
  }
  departments
    .querySelectorAll("button")
    .forEach((el, k) => (el.onclick = () => choose(k)));
  choose(1);
  $("#regerr").insertAdjacentHTML(
    "beforebegin",
    "<details><summary>Пользовательское соглашение</summary>"+termsHtml()+"</details><label class=consent><input type=checkbox required>Согласен(на) с правилами колледжа и обработкой данных</label>",
  );
  f.querySelector(".primary").textContent = "Создать аккаунт";
  f.insertAdjacentHTML(
    "beforeend",
    "<div class=signFoot>Уже есть аккаунт? " +
      btn("Войти", "dlg.close()", "link") +
      "</div><small>Регистрация для преподавателей — через деканат</small>" +
      btn(
        "Профиль родителя или другая группа",
        "expandSignup()",
        "link extraToggle",
      ),
  );
}
function expandSignup() {
  const f = $("#signup"),
    group = f.querySelectorAll("select")[1],
    val = group.value;
  group.replaceChildren(...names("c").map((n) => new Option(n, n)));
  group.value = val;
  f.querySelectorAll(".extraField").forEach((el) =>
    el.classList.remove("extraField"),
  );
  f.querySelector(".departments").hidden = true;
  f.querySelector(".extraToggle").hidden = true;
}
let lastMode = -1;
function syncBars() {
  const mode =
    stage === "splash"
      ? 3
      : stage === "intro"
        ? 1
        : stage
          ? 0
          : document.querySelector(".missing")
            ? 4
            : document.querySelector(".evHero")
              ? 2
              : document.querySelector(".okHead,.successM")
                ? 5
                : document.querySelector(".heroMobile")
                  ? 6
                  : document.querySelector(".profileHead")
                    ? 7
                    : 0;
  if (mode !== lastMode) {
    lastMode = mode;
    window.College?.barTheme?.(mode);
  }
}
new MutationObserver(syncBars).observe($("main"), { childList: true });
syncBars();

