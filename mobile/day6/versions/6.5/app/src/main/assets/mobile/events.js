// Demo entries supplement the three original local examples once per installation.
if (!hub.mobileCatalog && hub.events.some((t) => [1, 2, 3].includes(t.id))) {
  const samples = [
    [
      "Дизайн-система в Figma",
      "Мастер-класс",
      "Дизайн",
      2,
      "15:00",
      "214",
      "Алина Соколова",
      "Разберём, как устроена дизайн-система колледжа: от токенов и типографической шкалы до готовых компонентов — и соберём карточку события в Figma.",
    ],
    [
      "Портфолио без ступора",
      "Воркшоп",
      "Дизайн",
      3,
      "16:30",
      "305",
      "Алина Соколова",
      "Отберём работы для портфолио и опишем ход работы над проектом.",
    ],
    [
      "Дизайн в продукте: опыт Яндекса",
      "Лекция-встреча",
      "Маркетинг",
      4,
      "12:00",
      "101",
      "Мария Лебедева",
      "Обсудим, как продуктовые команды проверяют идеи с помощью прототипов.",
    ],
    [
      "Анимация интерфейсов",
      "Мастер-класс",
      "IT",
      2,
      "13:00",
      "404",
      "Артём Власов",
      "Соберём плавный переход между экранами мобильного приложения.",
    ],
    [
      "Защита проекта: вопросы и ответы",
      "Консультация",
      "Дизайн",
      4,
      "10:00",
      "214",
      "Алина Соколова",
      "Разберём структуру презентации и вопросы комиссии.",
    ],
    [
      "Запросы к API на Python",
      "Воркшоп",
      "IT",
      5,
      "12:00",
      "201",
      "Артём Власов",
      "Получим данные о праздниках и обработаем ответ JSON.",
    ],
    [
      "Анализ аудитории",
      "Консультация",
      "Маркетинг",
      6,
      "11:30",
      "301",
      "Мария Лебедева",
      "Составим вопросы для интервью с пользователями.",
    ],
    [
      "Типографика плаката",
      "Мастер-класс",
      "Дизайн",
      8,
      "14:00",
      "305",
      "Алина Соколова",
      "Подберём шрифт и выстроим визуальную иерархию.",
    ],
    [
      "Как презентовать приложение",
      "Лекция-встреча",
      "IT",
      9,
      "11:00",
      "404",
      "Артём Власов",
      "Подготовим сценарий демонстрации мобильного проекта.",
    ],
  ];
  samples.forEach(([title, kind, department, d, at, room, host, text], i) => {
    if (!hub.events.some((t) => t.title === title || t.id === 101 + i))
      hub.events.push({
        id: 101 + i,
        title,
        kind,
        department,
        day: add(today, d),
        at,
        place: "ауд. " + room,
        host,
        text,
        members: [],
        limit: 30,
        rank: i,
      });
  });
  hub.mobileCatalog = true;
  storeHub();
}
function eventDate(t, short = false) {
  return (
    days[dow(t.day)] +
    " · " +
    (short ? fmt(t.day).replace(/([а-яё]{3})[а-яё]+/i, "$1") : fmt(t.day)) +
    " · " +
    t.at
  );
}
function eventIcon(t) {
  return t.kind === "Лекция-встреча" || area(t) === "Маркетинг"
    ? "megaphone"
    : area(t) === "IT"
      ? "code"
      : "palette";
}
function miniEvent(t, feat = false) {
  const icon = eventIcon(t),
    kind = t.kind || "Встреча";
  return btn(
    (feat
      ? ""
      : '<span class="tileIcon ' + icon + '">' + glyph(icon) + "</span>") +
      "<span class=category>" +
      esc(kind + (feat ? " · " + area(t) : "")) +
      "</span><strong>" +
      esc(t.title) +
      "</strong><small>" +
      esc(eventDate(t, !feat) + " · " + t.place) +
      "</small>" +
      (feat ? "<b>Подробнее</b>" : ""),
    "openEvent(" + t.id + ")",
    feat ? "feature" : "eventRow",
  );
}
const kinds = [
  "Мастер-класс",
  "Лекция-встреча",
  "Воркшоп",
  "Консультация",
  "Дедлайн",
];
function filters() {
  function choices(name, title, list, selected, multi = false) {
    return (
      "<fieldset><legend>" +
      title +
      "</legend>" +
      list
        .map(
          (x) =>
            "<label><input type=" +
            (multi ? "checkbox" : "radio") +
            ' name="' +
            name +
            '" value="' +
            esc(x) +
            '" ' +
            ((multi ? selected.includes(x) : selected === x) ? "checked" : "") +
            "><span>" +
            esc(x) +
            "</span></label>",
        )
        .join("") +
      "</fieldset>"
    );
  }
  modal(
    "Фильтры",
    "<div class=filterForm>" +
      choices("department", "Отделение", depts, dept) +
      choices("kind", "Тип события", kinds, filterKind, true) +
      choices(
        "period",
        "Когда",
        ["Все даты", "Сегодня", "На неделе", "На выходных"],
        when,
      ) +
      [["free", "Только со свободными местами", freeOnly]]
        .map(
          ([id, title, val]) =>
            "<label class=setting>" +
            title +
            "<input type=checkbox id=" +
            id +
            (val ? " checked" : "") +
            "></label>",
        )
        .join("") +
      row(
        btn("Сбросить", "clearEvents()"),
        btn("Применить", "applyEvents()", "primary"),
      ) +
      "</div>",
  );
  const form = dlg.querySelector(".filterForm"),
    header = dlg.querySelector("header");
  header
    .querySelector("strong")
    .insertAdjacentHTML("afterend", btn("Сбросить", "clearEvents()", "link"));
  for (const el of form.querySelectorAll("[name=period]")) {
    if (el.value === "Все даты") el.parentElement.hidden = true;
    else
      el.addEventListener("click", () => {
        if (el.value === form.dataset.period) {
          form.querySelector("[name=period]").checked = true;
          form.dataset.period = "Все даты";
        } else form.dataset.period = el.value;
      });
  }
  form.dataset.period = when;
  form
    .querySelector("#free")
    .insertAdjacentHTML(
      "beforebegin",
      "<small>Скрыть события, куда уже нельзя записаться</small>",
    );
  function updateCount(){
    const count=matchingEvents({
      dept:form.querySelector("[name=department]:checked").value,
      filterKind:Array.from(form.querySelectorAll("[name=kind]:checked"),e=>e.value),
      when:form.querySelector("[name=period]:checked").value,
      freeOnly:$("#free").checked,
      hideBooked:$("#free").checked&&!onlyMine
    }).length;
    form.querySelector(".row .primary").textContent="Показать "+count+" "+countWord(count,"событие","события","событий");
  }
  form.addEventListener("change",updateCount);
  form.addEventListener("click",()=>queueMicrotask(updateCount));
  updateCount();
  dlg.classList.add("sheet");
  dlg.addEventListener("close", () => dlg.classList.remove("sheet"), {
    once: true,
  });
}
function applyEvents() {
  dept = dlg.querySelector("[name=department]:checked").value;
  filterKind = Array.from(
    dlg.querySelectorAll("[name=kind]:checked"),
    (e) => e.value,
  );
  when = dlg.querySelector("[name=period]:checked").value;
  freeOnly = $("#free").checked;
  hideBooked = freeOnly && !onlyMine;
  dlg.close();
  render();
}
const upcoming = (t) =>
  t.day + "T" + t.at >= today + "T" + campusTime();
function matchingEvents({dept,filterKind,when,freeOnly,hideBooked}) {
  return eventList().filter(
    (t) =>
      (!onlyMine || t.members.includes(uid())) &&
      (!favorites || liked(t)) &&
      (dept === "Все" || area(t) === dept) &&
      (!filterKind.length || filterKind.includes(t.kind || "Встреча")) &&
      (!freeOnly || (upcoming(t) && (t.available??(t.limit-t.members.length))>0 && (!t.status||t.status==="scheduled"))) &&
      (!hideBooked || !t.members.includes(uid())) &&
      (when === "Все даты" ||
        (when === "Сегодня" && t.day === today) ||
        (when === "На неделе" && sameWeek(t.day, today)) ||
        (when === "На выходных" &&
          dow(t.day) >= 5 &&
          between(t.day, today, add(today, 6)))) &&
      [t.title, t.text, t.place, t.host, t.kind]
        .join(" ")
        .toLowerCase()
        .includes(query.toLowerCase().trim()),
  );
 }
function results() {
  const items=matchingEvents({dept,filterKind,when,freeOnly,hideBooked});
  items.sort(
    (a, b) =>
      Number(upcoming(b)) - Number(upcoming(a)) ||
      (a.rank ?? 99) - (b.rank ?? 99),
  );
  if (
    !items.length &&
    !query &&
    dept === "Все" &&
    !filterKind.length &&
    when === "Все даты" &&
    !freeOnly &&
    !hideBooked &&
    (onlyMine || favorites)
  ) {
    return (
      "<div class=empty>" +
      glyph("bookmark") +
      "<h2>" +
      (onlyMine ? "Записей пока нет" : "В избранном пока нет событий") +
      "</h2>" +
      btn("Все события", "clearEvents()", "primary wide") +
      "</div>"
    );
  }
  return (
    items.map((t, i) => miniEvent(t, i === 0)).join("") ||
    '<div class="empty noMatch"><div class=searchArt>' +
      glyph("search") +
      "<span></span>" +
      glyph("sparkles") +
      glyph("sparkles") +
      "</div>" +
      "<h2>Ничего не найдено</h2><p>" +
      (query ? "По запросу «" + esc(query) + "» событий нет. " : "") +
      "Проверьте раскладку или попробуйте другое слово.</p>" +
      btn("Сбросить фильтры", "clearEvents()", "primary wide") +
      "<small>Популярные запросы</small>" +
      ["мастер-класс", "Figma", "портфолио", "анимация"]
        .map((t, i) => btn(t, "suggestEvent(" + i + ")"))
        .join("") +
      "</div>"
  );
}
function catalog() {
  const count = eventList().filter(
    (t) =>
      upcoming(t) && (t.available??(t.limit-t.members.length))>0 && (!t.status||t.status==="scheduled") && !t.members.includes(uid()),
  ).length;
  return (
    "<div class=catalog><div class=catalogTop><h1>" +
    (onlyMine ? "Мои записи" : favorites ? "Избранное" : "События") +
    "</h1>" +
    avatar() +
    tool("x", "clearEvents()", "Закрыть поиск").replace(
      "class=tool",
      "class=closeSearch",
    ) +
    "<small>" +
    (onlyMine
      ? "Всего записей · " + myEvents().length
      : favorites
        ? "В избранном · " + hub.events.filter(liked).length
        : count +
          " " +
          (count % 10 === 1 && count % 100 !== 11 ? "доступно" : "доступны") +
          " для записи") +
    "</small></div><div class=find>" +
    glyph("search") +
    '<input type=search aria-label="Поиск событий" placeholder="Найти событие или мастера" value="' +
    esc(query) +
    '" oninput="query=this.value;document.getElementById(\'matches\').innerHTML=results()">' +
    tool("sliders", "filters()", "Фильтры") +
    tool("x", "clearQuery()", "Очистить поиск").replace(
      "class=tool",
      "class=clearQuery",
    ) +
    "</div><div class=chips>" +
    depts
      .map((t, i) =>
        btn(t, "dept=depts[" + i + "];render()", dept === t ? "on" : ""),
      )
      .join("") +
    "</div>" +
    (onlyMine ||
    favorites ||
    freeOnly ||
    hideBooked ||
    filterKind.length ||
    when !== "Все даты"
      ? btn("Сбросить фильтры", "clearEvents()", "link")
      : "") +
    (!remoteSession && edit() ? btn("Создать событие", "editItem(true)", "wide primary") : "") +
    "<div id=matches>" +
    results() +
    "</div></div>"
  );
}

function eventInfo(icon, title, val) {
  return (
    "<div class=infoLine>" +
    glyph(icon) +
    "<small>" +
    title +
    "</small><strong>" +
    esc(val) +
    "</strong></div>"
  );
}
function bookedScreen(t) {
  const fig = t.id === 101 && t.title === "Дизайн-система в Figma";
  const number =
    t.refs?.[uid()] || "КМП-" + t.id + "-" + (1 + t.members.indexOf(uid()));
  return (
    "<section class=okHead>" +
    glyph("check") +
    "<h1>Вы записаны!</h1><p>Ждём вас " +
    esc(fmt(t.day) + " в " + t.at) +
    "</p></section><article class=okCard><h2>" +
    esc(t.title) +
    (fig ? ": от токенов до компонентов" : "") +
    "</h2>" +
    eventInfo(
      "calendar",
      "Когда",
      eventDate(t) + (fig && t.at === "15:00" ? " — 17:00" : ""),
    ) +
    eventInfo(
      "pin",
      "Где",
      t.id === 101 && t.place === "ауд. 214"
        ? "Аудитория 214, корпус Б, 2 этаж"
        : t.place,
    ) +
    eventInfo(
      "ticket",
      "Номер записи",
      number + (number.length > 14 ? "" : " · покажите на входе"),
    ) +
    "<div class=okNote>" +
    glyph("bell") +
    (pref().alerts?.[2] === false
      ? "Запись сохранена в профиле<small>Напоминания отключены</small>"
      : (new Date(t.day + "T" + t.at).getTime() - Date.now() > 3600000
          ? "Напомним за час до начала"
          : "Событие скоро начнётся") +
        "<small>Уведомление придёт в раздел «Уведомления»</small>") +
    "</div></article>" +
    btn("Готово", "resetFilters();onlyMine=false;go(7)", "primary wide") + btn("Мои записи", "resetFilters();onlyMine=true;go(7)", "secondary wide") + "<details><summary>Дополнительно</summary>" +
    btn(
      "В расписание",
      "date='" + t.day + "';full=false;go(0)",
      "secondary wide",
    ) +
    btn(
      "+ Добавить в календарь (.ics)",
      "eventCalendar(" + t.id + ")",
      "link wide",
    ) +
    "</details>"
  );
}
eventPage = function () {
  const t = hub.events.find((x) => x.id === Math.abs(detail));
  if (!detail || !t) {
    detail = 0;
    return catalog();
  }
  const booked = t.members.includes(uid()),
    pct = Math.round(100*(t.limit-(t.available??(t.limit-t.members.length)))/Math.max(1,t.limit));
  if (detail < 0 && booked) return bookedScreen(t);
  const fig = t.id === 101 && t.title === "Дизайн-система в Figma";
  return (
    "<section class=evHero><div class=eventActions>" +
    tool("arrowLeft", "go(7)", "Назад") +
    tool(liked(t) ? "heart" : "bookmark", "like(" + t.id + ")", "Избранное") +
    "</div><span>" +
    esc(t.kind) +
    "</span><span>" +
    esc(area(t)) +
    "</span><h1>" +
    esc(t.title) +
    (fig ? ": от токенов до компонентов" : "") +
    "</h1><p>" +
    esc(
      eventDate(t) +
        (fig && t.at === "15:00" ? " — 17:00" : "") +
        " · " +
        t.place,
    ) +
    "</p></section>" +
    "<div class=evBody><div class=evFacts>" +
    eventInfo("clock", "Когда", fmt(t.day) + ", " + t.at) +
    eventInfo(
      "pin",
      "Где",
      t.id === 101 && t.place === "ауд. 214" ? t.place + ", корпус Б" : t.place,
    ) +
    "</div><h2>О событии</h2><p>" +
    esc(t.text) +
    "</p>" +
    (t.outcomes?.length ? "<strong>Чему научитесь</strong>"+t.outcomes.map(o=>"<p>"+glyph("check")+esc(o)+"</p>").join("") : fig
      ? "<strong>Чему научитесь</strong><p>" +
        glyph("check") +
        " Собирать палитру и проверять контраст по WCAG</p><p>" +
        glyph("check") +
        " Настраивать компоненты и авто-лейаут в Figma</p>"
      : "") +
    "<div class=capacity><small>" +
    pct +
    "% уже занято</small>Осталось " +
    (t.available??(t.limit - t.members.length)) +
    " из " +
    t.limit +
    ' мест<progress max="100" value="' +
    pct +
    '"></progress></div>' +
    (t.host
      ? "<div class=host><span>" +
        esc(
          t.host
            .split(/\s+/)
            .map((w) => w[0])
            .join("")
            .slice(0, 2),
        ) +
        "</span>" +
        esc(t.host) +
        "<small>" +
        (fig && t.host === "Алина Соколова"
          ? "Преподаватель отделения «" + esc(area(t)) + "»"
          : "Ведущий · " + esc(area(t))) +
        "</small></div>"
      : "") +
    (booked
      ? btn("Добавить в календарь", "eventCalendar(" + t.id + ")", "wide")
      : "") +
    (!remoteSession && edit()
      ? btn("Редактировать", "editItem(true," + t.id + ")", "wide")
      : "") +
    "</div>" +
    "<div class=cta><div>Бесплатно<small>" +
    (!remoteSession&&account.email==="guest@campus.test"?"Войдите для записи":booked ? "Вы записаны" : "отмена в один клик") +
    "</small></div>" +
    (!remoteSession&&account.email==='guest@campus.test'?'Только просмотр':btn(
      booked ? "Отменить запись" : "Записаться",
      "bookEvent(" + t.id + ")",
      "primary",
    )) +
    "</div>"
  );
};

function suggestEvent(i) {
  resetFilters();
  onlyMine = false;
  query = ["мастер-класс", "Figma", "портфолио", "анимация"][i];
  render();
}

function clearQuery() {
  query = "";
  const input = $(".find input");
  input.value = "";
  $("#matches").innerHTML = results();
  input.focus();
}
