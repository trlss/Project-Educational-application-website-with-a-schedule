const $ = (q) => document.querySelector(q),
  dlg = $("dialog"),
  esc = (s) =>
    String(s ?? "")
      .replaceAll("&", "&amp;")
      .replaceAll("<", "&lt;")
      .replaceAll(">", "&gt;")
      .replaceAll('"', "&quot;")
      .replaceAll("'", "&#39;");
const btn = (s, f, k = "") =>
    '<button type="button" class="' +
    k +
    '" onclick="' +
    f +
    '">' +
    s +
    "</button>",
  row = (...a) => "<div class=row>" + a.join("") + "</div>",
  card = (s) => "<div class=card>" + s + "</div>",
  bad = (s) => (s ? "<div class=bad>" + esc(s) + "</div>" : "");
const select = (values, v, fn = "", id = "") =>
  '<select id="' +
  id +
  '" onchange="' +
  fn +
  '">' +
  values
    .map(
      (x) =>
        "<option " + (x == v ? "selected" : "") + ">" + esc(x) + "</option>",
    )
    .join("") +
  "</select>";
const roles = [
  "Диспетчер",
  "Зав. отделением",
  "Преподаватель",
  "Куратор",
  "Студент",
  "Родитель",
];
let page = 0,
  role = 0,
  date = dow(today) > 4 ? add(today, 2) : today,
  cls = names("c")[0] || "Все",
  teacher = "Все",
  group = "",
  full = false,
  kind = "",
  timer,
  loading = false;
let edit = () => role === 0,
  staff = () => role < 2;
if (!localStorage.college) {
  build(date);
  D.pub = D.l.map((x) => [...x.slice(0, 9), time(x)]);
  localStorage.college = JSON.stringify(D);
}
function toast(s) {
  $("#toast").textContent = s;
  clearTimeout(timer);
  timer = setTimeout(() => ($("#toast").textContent = ""), 3600);
}
function modal(title, html) {
  dlg.innerHTML =
    "<header><strong>" +
    esc(title) +
    "</strong>" +
    btn("✕", "dlg.close()") +
    "</header>" +
    html;
  if (!dlg.open) dlg.showModal();
  dlg.scrollTop = 0;
}
function back() {
  hubBack();
}
function commit(msg, change = true) {
  if (change) D.status = "Черновик";
  let prev = JSON.parse(localStorage.college),
    snap = JSON.parse(localStorage.historyCollege || "[]");
  delete prev.log;
  delete prev.api;
  snap.unshift([new Date().toLocaleString("ru"), msg, prev]);
  D.log.unshift([
    new Date().toLocaleString("ru"),
    roles[role] + " · " + account.name,
    msg,
  ]);
  try {
    localStorage.college = JSON.stringify(D);
    localStorage.historyCollege = JSON.stringify(snap.slice(0, 15));
  } catch {
    toast("Недостаточно памяти для сохранения");
  }
  dlg.close();
  render();
}
function go(i) {
  if (!account || !allowedPage(i)) return;
  if (i === 7 && page !== 8 && page !== 5) onlyMine = false;
  if (i === 4) {
    apiDay = date;
    if (apiGroup !== "Все" && !find("c", apiGroup)) apiGroup = "Все";
  }
  page = i;
  kind = "";
  render();
  scrollTo(0, 0);
}
const visible = () => (staff() ? D.l : D.pub);
const shown = (x) =>
  (cls === "Все" || x[2] === cls) &&
  (teacher === "Все" || x[4] === teacher) &&
  (!group || group === "Все" || !x[6] || x[6] === group);
const fmt = (d) =>
  new Date(d + "T12:00").toLocaleDateString("ru", {
    day: "numeric",
    month: "long",
  });
function pickDate() {
  modal(
    "Перейти к дате",
    '<label>Дата<input id=pick type=date value="' +
      date +
      '"></label>' +
      btn("Показать", "jump()", "primary wide"),
  );
}
function jump() {
  let d = $("#pick").value;
  if (d) {
    date = d;
    dlg.close();
    render();
  }
}
function shift(n) {
  date = add(date, n);
  render();
}
function lesson(x) {
  let i = visible().indexOf(x),
    [d, n, c, s, t, r, g, z] = x,
    [a, b] = (x[9] || time(x)).split("-"),
    color = ["#7286ed", "#efab54", "#7bc7af", "#c790ee", "#47b3da", "#ed8198"][
      Math.max(0, names("s").indexOf(s)) % 6
    ];
  return (
    '<div class=lesson style="--tone:' +
    color +
    '" data-slot="' +
    n +
    '" data-date="' +
    d +
    '"><div class=time><small>' +
    esc(n) +
    "-я пара</small>" +
    esc(a || "—") +
    "<small>" +
    esc(b) +
    '</small></div><div class=grow onclick="' +
    (edit() ? "editRecord('l'," + i + ")" : "") +
    '"><b>' +
    esc(s) +
    "</b><small>" +
    esc(z === "Самоподготовка" ? "Без преподавателя" : t) +
    "</small><small>" +
    esc(
      [
        cls === "Все" ? c : "",
        g ? "Подгруппа " + g : "",
        z !== "Пара" ? z : "",
        x[8] === "Да" ? "Закреплён" : "",
      ]
        .filter(Boolean)
        .join(" · "),
    ) +
    "</small>" +
    (staff() ? bad(check(x).join(", ")) : "") +
    "</div><span class=room>" +
    (online(r) ? btn("Онлайн", "meetingInfo(" + i + ")", "active") : esc(r)) +
    "</span>" +
    (edit()
      ? '<span class=handle onpointerdown="drag(event,' + i + ')">⠿</span>'
      : "") +
    "</div>"
  );
}
function schedule() {
  let dates = week(date),
    view = full ? dates : [date];
  let html =
    "<h1>Расписание</h1><p class=track>" +
    esc(find("c", cls)?.[3] || (role === 2 ? teacher : "Все направления")) +
    "</p><div class=hero>" +
    row(
      staff()
        ? select(["Все", ...names("c")], cls, "cls=this.value;render()")
        : "<b>" + esc(role === 2 ? teacher : cls) + "</b>",
      btn("‹", "shift(-7)"),
      "<b onclick=pickDate()>" + fmt(date) + "</b>",
      btn("›", "shift(7)"),
    ) +
    "<div class=days>" +
    dates
      .map((d, i) =>
        btn(
          days[i] + "<b>" + Number(d.slice(-2)) + "</b>",
          "date='" + d + "';full=false;render()",
          date === d ? "active" : "",
        ),
      )
      .join("") +
    "</div></div>";
  html +=
    "<div class=tools>" +
    row(
      btn(full ? "День" : "Неделя", "full=!full;render()"),
      btn("Сегодня", "date=today;render()"),
      btn("Экспорт", "exportsMenu()"),
    ) +
    (staff()
      ? "<label>Преподаватель" +
        select(["Все", ...names("t")], teacher, "teacher=this.value;render()") +
        "</label>"
      : "") +
    "</div>";
  html += row(
    "<b>" + (staff() ? D.status : "Опубликовано") + "</b>",
    edit() ? btn("＋ Пара", "editRecord('l')", "primary") : "",
  );
  for (let d of view) {
    let lessons = visible()
      .filter((x) => x[0] === d && shown(x))
      .sort((a, b) => a[1] - b[1]);
    html +=
      "<h2>" +
      days[dow(d)] +
      ", " +
      fmt(d) +
      " <small>" +
      lessons.length +
      " " +
      (lessons.length === 1
        ? "пара"
        : lessons.length >= 2 && lessons.length <= 4
          ? "пары"
          : "пар") +
      "</small></h2>";
    if (closed(d, cls)) html += card(esc(closed(d, cls)));
    html += personalEvents(d);
    html +=
      lessons.map(lesson).join("") ||
      (!closed(d, cls) ? card("Нет занятий") : "");
  }
  return (
    html +
    "<div class=tools>" +
    (edit()
      ? btn("Построить расписание", "generate()", "wide primary") +
        row(
          btn("Скопировать неделю", "copyWeek()"),
          btn("Изменить день", "bulk()"),
        )
      : "") +
    (staff() ? btn("Версии и публикация", "versions()", "wide") : "") +
    "</div>"
  );
}
function drag(e, i) {
  let h = e.currentTarget,
    x = D.l[i],
    dest;
  h.setPointerCapture(e.pointerId);
  h.onpointermove = (ev) => {
    document
      .querySelectorAll(".drop")
      .forEach((n) => n.classList.remove("drop"));
    dest = document
      .elementFromPoint(ev.clientX, ev.clientY)
      ?.closest(".lesson");
    if (dest) {
      dest.classList.add("drop");
      let y = [...x];
      y[0] = dest.dataset.date;
      y[1] = +dest.dataset.slot;
      toast(check(y, D.l, x).join(", ") || "Свободно");
    }
  };
  h.onpointerup = () => {
    h.onpointermove = null;
    if (dest) {
      let y = [...x];
      y[0] = dest.dataset.date;
      y[1] = +dest.dataset.slot;
      editRecord("l", i, y);
    }
    render();
  };
}
function catalog() {
  if (kind) return directory(kind);
  return (
    "<h1>Данные колледжа</h1>" +
    Object.keys(fields)
      .filter((k) => k !== "l")
      .map((k) =>
        btn(
          fields[k][0] + "　·　" + D[k].length,
          "kind='" + k + "';render()",
          "card",
        ),
      )
      .join("") +
    btn("История изменений", "versions()", "wide")
  );
}
function directory(k) {
  return (
    btn("‹ Данные", "kind='';render()") +
    "<h2>" +
    fields[k][0] +
    "</h2>" +
    row(
      edit() && k !== "w"
        ? btn("＋ Добавить", "editRecord('" + k + "')", "primary")
        : "",
      btn("Excel", "tableFile(kind)"),
      btn("CSV", "tableFile(kind,true)"),
    ) +
    (edit() && k !== "w"
      ? '<label>Добавить строки из Excel / CSV<input type=file onchange="importFile(this.files[0])"></label>'
      : "") +
    D[k]
      .map((x, i) =>
        btn(
          esc(x[0]) +
            "<small>" +
            esc(
              x
                .slice(1)
                .filter((v) => v !== "")
                .join(" · "),
            ) +
            "</small>",
          edit() ? "editRecord('" + k + "'," + i + ")" : "",
          "card",
        ),
      )
      .join("")
  );
}
const refs = {
  p0: "c",
  p1: "s",
  p2: "t",
  p6: "v",
  l2: "c",
  l3: "s",
  l4: "t",
  l5: "r",
  a0: "t",
  b1: "c",
  h3: "c",
};
const dates = [
    "p9",
    "c4",
    "c5",
    "c7",
    "l0",
    "a1",
    "a2",
    "h0",
    "h1",
    "v1",
    "v2",
  ],
  nums = ["p7", "c1", "r1", "t3", "p3", "p4", "w1", "l1"];
function editRecord(k, i = -1, initial) {
  let x =
    initial ||
    D[k][i] ||
    {
      l: [date, 1, cls, ...Array(3).fill(""), "", "Пара", "Нет"],
      a: ["", date, date],
      h: [date, date, "", "Все"],
      v: ["", date, add(date, 27)],
      p: ["", "", "", 1, 68, "", "Все", 34, "Зачёт", ""],
    }[k] ||
    [];
  let inputs = fields[k]
    .slice(1)
    .map((label, j) => {
      let key = k + j,
        v = x[j] ?? "",
        choices = refs[key]
          ? names(refs[key])
          : {
              b0: ["Все", ...days],
              c8: ["1", "2", "3", "4"],
              r3: ["Нет", "Да"],
              p8: [
                "Зачёт",
                "Дифференцированный зачёт",
                "Экзамен",
                "Без аттестации",
              ],
              l7: [
                "Пара",
                "Замена",
                "Самоподготовка",
                "Отмена",
                "Проведена",
                "Замена проведена",
              ],
              l8: ["Нет", "Да"],
              s2: ["нет", "да"],
              s3: ["нет", "да"],
              t5: ["да", "нет"],
            }[key];
      if (key === "l5") {
        choices.push("Онлайн");
        if (online(v)) v = "Онлайн";
      }
      if (["p6", "b1", "h3"].includes(key)) choices.unshift("Все");
      let optional = ["p9", "p5", "l6", "t4", "s4", "c2", "t2"].includes(key);
      return (
        "<label>" +
        label +
        (choices
          ? select(choices, v)
          : "<input " +
            (optional ? "" : "required ") +
            (key === "w0" ? "readonly " : "") +
            'type="' +
            (dates.includes(key)
              ? "date"
              : nums.includes(key)
                ? "number"
                : "text") +
            '" min="' +
            (k === "w" ? 0 : 1) +
            '" value="' +
            esc(v) +
            '">') +
        "</label>"
      );
    })
    .join("");
  modal(
    fields[k][0],
    "<form>" +
      inputs +
      '<div id=warn></div><button class="wide primary">Сохранить</button></form>' +
      (i >= 0 && k !== "w"
        ? btn("Удалить", "removeRow('" + k + "'," + i + ")", "bad wide")
        : ""),
  );
  const f = $("form"),
    read = () => {
      let values = [...f.querySelectorAll("input:not(.remote),select")].map(
        (el) => (el.type === "number" ? +el.value : el.value.trim()),
      );
      if (k === "l" && values[5] === "Онлайн")
        values[5] =
          "Онлайн · " +
          $("#platform").value.trim() +
          " · " +
          $("#meeting").value.trim();
      return values;
    };
  // Подставляем данные из учебного плана, оставляя поля редактируемыми.
  if (k === "l") {
    const inputs = f.querySelectorAll("input,select");
    let details = String(x[5] || "").split(" · ");
    inputs[5].parentElement.insertAdjacentHTML(
      "afterend",
      '<div id=onlineBox><label>Платформа<input class=remote id=platform value="' +
        esc(details[1] || "Видеовстреча") +
        '"></label><label>Ссылка на занятие<input type=url class=remote id=meeting placeholder="https://" value="' +
        esc(details[2] || "") +
        '"></label></div>',
    );
    function fromPlan(byGroup) {
      const matches = plans(inputs[0].value).filter(
        (p) => p[0] === inputs[2].value,
      );
      if (byGroup && matches.length) inputs[3].value = matches[0][1];
      const subject = inputs[3].value;
      const plan = matches.find((p) => p[1] === subject);
      const teacher =
        plan?.[2] || D.t.find((t) => list(t[1]).includes(subject))?.[0];
      if (teacher) inputs[4].value = teacher;
      inputs[6].value = plan?.[5] || "";
      const rooms = D.r.filter((r) => r[2] === find("s", subject)?.[1]);
      const free = rooms.find((r) => {
        let candidate = read();
        candidate[5] = r[0];
        return !check(candidate, D.l, D.l[i]).length;
      });
      if (rooms.length) inputs[5].value = (free || rooms[0])[0];
    }
    if (i < 0) fromPlan(true);
    inputs[2].oninput = () => fromPlan(true);
    inputs[3].oninput = () => fromPlan(false);
  }
  f.oninput = () => {
    if (k === "l") {
      let remote = f.querySelectorAll("select")[3].value === "Онлайн";
      $("#onlineBox").hidden = !remote;
      for (let el of f.querySelectorAll(".remote")) el.disabled = !remote;
    }
    if (k === "l")
      $("#warn").innerHTML = bad(check(read(), D.l, D.l[i]).join(", "));
  };
  f.oninput();
  f.onsubmit = (e) => {
    e.preventDefault();
    let y = read(),
      old = D[k][i],
      problem = validate(k, y, i);
    if (problem) {
      $("#warn").innerHTML = bad(problem);
      return;
    }
    if (
      k === "l" &&
      check(y, D.l, old).length &&
      !confirm("Оставить конфликт в черновике? Публикация будет недоступна.")
    )
      return;
    if (old && old[0] !== y[0]) {
      for (let [ref, target] of Object.entries(refs))
        if (target === k)
          for (let a of D[ref[0]]) if (a[ref[1]] === old[0]) a[ref[1]] = y[0];
      if (k === "s")
        for (let a of D.t)
          a[1] = list(a[1])
            .map((s) => (s === old[0] ? y[0] : s))
            .join(", ");
      if (k === "c") {
        for (let t of [...hub.tasks, ...hub.messages])
          if (t.group === old[0]) t.group = y[0];
        for (let u of hub.profiles) if (u.key === old[0]) u.key = y[0];
        storeHub();
      }
      if (k === "t") {
        for (let item of hub.tasks)
          if (item.author === old[0]) item.author = y[0];
        storeHub();
      }
      if (k === "c" && cls === old[0]) cls = y[0];
      if (k === "c" && apiGroup === old[0]) apiGroup = y[0];
      if (k === "t" && teacher === old[0]) teacher = y[0];
    }
    if (i < 0) D[k].push(y);
    else D[k][i] = y;
    if (k === "l") {
      date = y[0];
      if (page === 5) page = 0;
    }
    if (k === "p" && y[9])
      news("Аттестация · " + y[1] + " · " + shortDay(y[9]), y[0]);
    if (k === "p") storeHub();
    commit(
      fields[k][0] +
        " · " +
        (old ? old.join(" / ") + " → " : "") +
        y.join(" / "),
    );
  };
}
function validate(k, y, i) {
  if (k === "r" && !["Да", "Нет"].includes(y[3]))
    return "Укажите, можно ли разместить две группы";
  if (k === "c" && !["1", "2", "3", "4"].includes(y[8]))
    return "Выберите курс от 1 до 4";
  if (k === "p" && y[9] && !/^\d{4}-\d{2}-\d{2}$/.test(y[9]))
    return "Дата аттестации должна быть в формате ГГГГ-ММ-ДД";
  if (k === "c") {
    if (
      ![y[4], y[5], y[7]].every(
        (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v)),
      ) ||
      !y[6]
    )
      return "Укажите даты и следующую группу";
    if (y[4] > y[5]) return "Дата выпуска раньше начала обучения";
  }
  if (!y[0]) return "Заполните первое поле";
  if ("ctrsv".includes(k) && D[k].some((x, j) => j !== i && x[0] === y[0]))
    return "Уже существует";
  if (
    k === "p" &&
    D.p.some((p, j) => j !== i && [0, 1, 5, 6].every((n) => p[n] === y[n]))
  )
    return "Такая строка плана уже есть";
  if (k === "b") {
    let end = "";
    for (let t of list(y[2])) {
      let [a, b] = t.split("-");
      if (
        ![a, b].every((v) => /^([01]\d|2[0-3]):[0-5]\d$/.test(v)) ||
        a >= b ||
        end > a
      )
        return "Проверьте интервалы, например 08:30-10:00, 10:10-11:40";
      end = b;
    }
  }
  if (((k === "a" || k === "v") && y[1] > y[2]) || (k === "h" && y[0] > y[1]))
    return "Начало позже окончания";
  for (let j = 0; j < y.length; j++) {
    let r = refs[k + j];
    if (k === "l" && j === 5 && online(y[j])) {
      const [, platform, link] = y[j].split(" · ");
      if (!platform || !link || !validMeeting(link))
        return "Укажите платформу и ссылку HTTPS";
      continue;
    }
    if (r && y[j] !== "Все" && !find(r, y[j]))
      return "Проверьте поле «" + fields[k][j + 1] + "»";
  }
  return "";
}
function removeRow(k, i) {
  let x = D[k][i];
  for (let [ref, target] of Object.entries(refs))
    if (target === k && D[ref[0]].some((a) => a[ref[1]] === x[0])) {
      alert("Запись используется в разделе «" + fields[ref[0]][0] + "»");
      return;
    }
  if (confirm("Удалить запись?")) {
    D[k].splice(i, 1);
    commit("Удалено · " + fields[k][0] + " · " + x.join(" / "));
  }
}
function generate() {
  modal(
    "Автоподбор",
    "<p>Незакреплённые обычные пары будут расставлены заново. Замены сохранятся.</p><label>Группа" +
      select(["Все", ...names("c")], cls, "", "scope") +
      "</label><label>Интервал" +
      select(["Неделя", "День", ...names("v")], "Неделя", "", "period") +
      "</label>" +
      btn("Построить", "runBuild()", "primary wide"),
  );
}
function runBuild() {
  let n = $("#period").selectedIndex,
    c = $("#scope").value,
    v = D.v[n - 2],
    issues = [];
  if (v) date = v[1];
  modal("Подбор пар", "Идёт расчёт…");
  setTimeout(() => {
    for (let d = date; d <= (v ? v[2] : date); d = add(d, 7))
      issues.push(...build(d, c, n === 1, v));
    commit("Построение · " + c + " · " + date);
    modal(
      "Результат",
      issues.length
        ? bad("Не размещено пар — " + issues.length) +
            [...new Set(issues)].map((x) => card(esc(x))).join("")
        : card("Все пары размещены.") +
            btn("Проверить отчёт", "dlg.close();go(3)", "primary wide"),
    );
  }, 60);
}
function copyWeek() {
  modal(
    "Копирование",
    '<label>Любая дата исходной недели<input id=from type=date value="' +
      add(date, -7) +
      '"></label><p>Заменить незакреплённые пары текущей недели для ' +
      esc(cls) +
      "?</p>" +
      btn("Скопировать", "doCopy()", "primary wide"),
  );
}
function doCopy() {
  let d = $("#from").value;
  if (!d) return;
  let scope = (x) => cls === "Все" || x[2] === cls;
  let copies = D.l
    .filter((x) => sameWeek(x, d) && scope(x))
    .map((x) => [add(mon(date), dow(x[0])), ...x.slice(1, 7), "Пара", "Нет"]);
  if (!copies.length) {
    alert("Нет пар для копирования");
    return;
  }
  D.l = D.l
    .filter((x) => !sameWeek(x, date) || !scope(x) || x[8] === "Да")
    .concat(copies);
  commit("Копия недели " + d + " → " + date);
}
function bulk() {
  modal(
    "Изменить день",
    "<p>" +
      esc(cls) +
      " · " +
      fmt(date) +
      '</p><label>Новая дата<input id=to type=date value="' +
      add(date, 1) +
      '"></label>' +
      row(
        btn("Перенести", "moveAll(true)", "primary"),
        btn("Отменить пары", "moveAll(false)"),
        btn("Онлайн", "remoteDay()"),
      ),
  );
}
function moveAll(move) {
  let d = $("#to").value;
  if (!d || !confirm("Изменить все видимые занятия за выбранный день?")) return;
  D.l
    .filter((x) => x[0] === date && shown(x))
    .forEach((x) => (move ? (x[0] = d) : (x[7] = "Отмена")));
  commit(
    "Массовое изменение " + date + " · " + cls + " · " + (move ? d : "отмена"),
  );
}
function changes() {
  let rows = visible()
    .filter((x) => shownForChange(x))
    .sort((a, b) => a[0].localeCompare(b[0]));
  return (
    "<h1>Замены</h1>" +
    ((D.feed || []).filter((x) => staff() || shown(x)).length
      ? "<details class=card><summary>Уведомления о публикациях</summary>" +
        (D.feed || [])
          .filter((x) => staff() || shown(x))
          .map(
            (x) =>
              "<p>" +
              esc(
                [x[10], x[0], x[9], x[2], x[3], x[4], x[5], x[7]].join(" · "),
              ) +
              "</p>",
          )
          .join("") +
        "</details>"
      : "") +
    (edit()
      ? btn("＋ Отметить отсутствие", "editRecord('a')", "wide primary")
      : "") +
    (staff()
      ? D.a
          .map((a, i) =>
            btn(
              esc(a.join(" · ")),
              edit() ? "editRecord('a'," + i + ")" : "",
              "card",
            ),
          )
          .join("")
      : "") +
    "<h2>Изменения и отсутствия</h2>" +
    (rows
      .map((x) =>
        card(
          "<b>" +
            fmt(x[0]) +
            " · " +
            esc(x[2]) +
            " · " +
            x[1] +
            "-я пара</b><p>" +
            esc(x[3] + " · " + x[4] + " · " + x[7]) +
            "</p>" +
            (edit()
              ? btn(
                  "Подобрать замену",
                  "replaceLesson(" + D.l.indexOf(x) + ")",
                  "wide active",
                )
              : ""),
        ),
      )
      .join("") || card("Изменений пока нет"))
  );
}
function shownForChange(x) {
  return (
    (staff() || shown(x)) &&
    ((staff() && absent(x[4], x[0])) || !["Пара", "Проведена"].includes(x[7]))
  );
}
function replaceLesson(i) {
  let x = D.l[i],
    html = "";
  D.t.forEach(([t, , , , , here], j) => {
    let y = [...x];
    y[4] = t;
    y[7] = "Замена";
    if (t === x[4] || check(y, D.l, x).length) return;
    html += btn(
      esc(t) +
        "<small>" +
        D.l.filter((a) => sameWeek(a, x[0]) && a[4] === t && active(a)).length +
        " пар · в здании — " +
        esc(here) +
        " · " +
        (D.p.some((p) => p[2] === t && p[0] === x[2])
          ? "ведёт группу"
          : "новый для группы") +
        "</small>",
      "sub(" + i + "," + j + ")",
      "card",
    );
  });
  modal(
    "Свободные преподаватели",
    (html || "<p>Свободных преподавателей по дисциплине нет.</p>") +
      btn(
        "Изменить дисциплину или статус",
        "editRecord('l'," + i + ")",
        "primary wide",
      ),
  );
}
function sub(i, j) {
  let x = D.l[i],
    old = x[4];
  x[4] = D.t[j][0];
  x[7] = "Замена";
  commit("Замена " + old + " → " + x[4] + " · " + x[0]);
}
function audit(d) {
  let rows = D.l.filter((x) => sameWeek(x, d)),
    res = [];
  for (let p of plans(d)) {
    let n = count(p, rows);
    if (Math.abs(n - p[3]) > weight(7))
      res.push(p[0] + " " + p[1] + " " + p[5] + " · " + n + " из " + p[3]);
  }
  for (let x of rows) {
    if (
      active(x) &&
      !plans(d).some((p) => p[0] === x[2] && p[1] === x[3] && p[5] === x[6])
    )
      res.push("Вне плана · " + x[3]);
    let err = check(x);
    if (err.length)
      res.push(x[0] + " · " + x[2] + " · " + x[3] + " — " + err.join(", "));
  }
  return res;
}
function versions() {
  modal(
    "Версии и публикация",
    card(
      "<b>" +
        D.status +
        "</b><small>Проверяются все недели с парами. До публикации участники видят предыдущую версию.</small>",
    ) +
      (edit() && D.status === "Черновик"
        ? btn("На согласование", "publish(1)", "wide primary")
        : role === 1 && D.status === "На согласовании"
          ? btn("Утвердить и опубликовать", "publish(2)", "wide primary")
          : edit()
            ? btn("Вернуть в черновик", "commit('Возврат в черновик')", "wide")
            : "") +
      "<h2>Журнал</h2>" +
      D.log
        .map(([dt, r, msg], i) =>
          card(
            "<small>" +
              esc(dt + " · " + r) +
              "</small>" +
              esc(msg) +
              (edit() && i < 15
                ? btn("Восстановить до правки", "restore(" + i + ")", "wide")
                : ""),
          ),
        )
        .join(""),
  );
}
function restore(i) {
  let snap = JSON.parse(localStorage.historyCollege || "[]")[i];
  if (snap && confirm("Вернуть данные на выбранный момент в черновик?")) {
    let pub = D.pub,
      feed = D.feed;
    Object.assign(D, snap[2], { pub, feed });
    addDates();
    extendCollege();
    cls = "Все";
    teacher = "Все";
    commit("Восстановлено до " + snap[0]);
  }
}
function publish(n) {
  let errors = [...new Set(D.l.map((x) => mon(x[0])))].flatMap(audit);
  if (!D.l.length || errors.length) {
    modal("Нужны исправления", bad(errors.join(" • ") || "Нет пар"));
    return;
  }
  D.status = n === 1 ? "На согласовании" : "Опубликовано";
  if (n === 2) {
    const old = new Set(D.pub.map((x) => JSON.stringify(x)));
    const current = new Set(
      D.l.map((x) => JSON.stringify([...x.slice(0, 9), time(x)])),
    );
    D.feed = [
      ...D.l
        .filter((x) => !old.has(JSON.stringify([...x.slice(0, 9), time(x)])))
        .map((x) => [...x.slice(0, 9), time(x), "Обновлено"]),
      ...D.pub
        .filter((x) => !current.has(JSON.stringify(x)))
        .map((x) => [...x, "Снято"]),
    ]
      .concat(D.feed || [])
      .slice(0, 200);
  }
  if (n === 2) {
    D.pub = D.l.map((x) => [...x.slice(0, 9), time(x)]);
    for (const g of names("c")) news("Расписание опубликовано · " + g, g);
    storeHub();
  }
  commit(D.status, false);
}
function reportData() {
  let rows = D.l.filter((x) => sameWeek(x, date) && active(x)),
    out = [["Раздел", "Название", "Пары", "План / максимум", "Детали"]];
  for (let [t, , , max] of D.t) {
    let a = rows.filter((x) => x[4] === t && x[7] !== "Самоподготовка"),
      by = week(date).map((d) => a.filter((x) => x[0] === d));
    out.push([
      "Преподаватель",
      t,
      a.length,
      +max,
      "Окна " +
        by.reduce((n, l) => n + gaps(l), 0) +
        " · пик " +
        Math.max(...by.map((l) => l.length)) +
        " · проведено " +
        a.filter((x) => /провед/i.test(x[7])).length +
        " · замен " +
        a.filter((x) => x[7].startsWith("Замена")).length +
        " · " +
        [...new Set(a.map((x) => x[3]))]
          .map((s) => s + " " + a.filter((x) => x[3] === s).length)
          .join(", "),
    ]);
  }
  for (let [r] of D.r)
    out.push([
      "Аудитория",
      r,
      rows.filter((x) => x[5] === r).length,
      "",
      rows
        .filter((x) => x[5] === r)
        .map((x) => days[dow(x[0])] + " " + x[1])
        .join(", "),
    ]);
  for (let p of plans(date))
    out.push([
      "План",
      p[0] + " " + p[1] + " " + p[5],
      count(p, rows),
      +p[3],
      p[4] + " акад. ч в год",
    ]);
  return out;
}
function quality(all) {
  let rows = all.filter((x) => sameWeek(x, date) && active(x)),
    issues = [];
  function note(what, n, i) {
    if (n > 0) issues.push([what, n, weight(i)]);
  }
  for (let d of week(date)) {
    let day = rows.filter((x) => x[0] === d);
    for (let [t] of D.t) {
      let tr = day.filter((x) => x[4] === t && x[7] !== "Самоподготовка");
      note(t + " · " + fmt(d) + " · окна", gaps(tr), 2);
      note(t + " · " + fmt(d) + " · сверх лимита", tr.length - weight(1), 5);
    }
    for (let [c] of D.c) {
      let cl = day.filter((x) => x[2] === c).sort((a, b) => a[1] - b[1]),
        last = -1,
        run = 0;
      for (let n of new Set(cl.map((x) => +x[1]))) {
        run = n === last + 1 ? run + 1 : 1;
        last = n;
        if (run > weight(0)) note(c + " · " + fmt(d) + " · подряд", 1, 5);
      }
      for (let [s, , hard, pair] of D.s) {
        let lessons = cl.filter((x) => x[3] === s),
          name = c + " · " + fmt(d) + " · " + s;
        if (pair === "да")
          note(
            name + " · без пары",
            lessons.filter(
              (x) => !lessons.some((y) => Math.abs(x[1] - y[1]) === 1),
            ).length,
            6,
          );
        else
          note(
            name + " · повтор",
            lessons.length - new Set(lessons.map((x) => x[6])).size,
            3,
          );
        if (hard === "да")
          note(
            name + " · последняя пара",
            lessons.filter((x) => x[1] === bells(d, c).length).length,
            4,
          );
      }
    }
  }
  return { total: issues.reduce((n, x) => n + x[1] * x[2], 0), issues };
}
function qualityCard() {
  let q = quality(D.l);
  return card(
    "<details><summary>Штраф за нагрузку · " +
      q.total +
      "</summary><small>Опубликовано — " +
      quality(D.pub).total +
      " баллов. Меньше — лучше.</small>" +
      q.issues
        .map(([s, n, w]) => "<p>" + esc(s) + " · " + n + " × " + w + "</p>")
        .join("") +
      "</details>",
  );
}
function reports() {
  let data = reportData(),
    errors = audit(date);
  return (
    "<h1>Отчёты</h1>" +
    row(
      btn("‹", "shift(-7)"),
      "<b>" + fmt(mon(date)) + "</b>",
      btn("›", "shift(7)"),
    ) +
    btn("Скачать Excel", "sheet(reportData(),'Отчёт')", "wide primary") +
    (errors.length
      ? bad(errors.join(" • "))
      : card("План выполнен · конфликтов нет")) +
    qualityCard() +
    data
      .slice(1)
      .map(([k, s, n, m, info]) =>
        card(
          "<small>" +
            k +
            "</small><b>" +
            esc(s) +
            " · пар " +
            n +
            (m ? " / " + m : "") +
            " · " +
            2 * n +
            " акад. ч</b>" +
            (m
              ? '<progress value="' + n + '" max="' + m + '"></progress>'
              : "") +
            "<small>" +
            esc(info) +
            "</small>",
        ),
      )
      .join("")
  );
}
const endpoint = (y) =>
  "https://date.nager.at/api/v3/PublicHolidays/" + y + "/RU";
const collegeURL = "http://127.0.0.1:18746/api/college";
let year = +date.slice(0, 4),
  apiDay = date,
  apiGroup = "Все",
  tab = 0,
  flight = null;
let journal = JSON.parse(
  localStorage.collegeRequests || '{"total":0,"rows":[]}',
);
function keep() {
  try {
    localStorage.collegeRequests = JSON.stringify(journal);
  } catch {
    toast("Недостаточно места для истории запросов");
  }
}
function stamp() {
  let t = new Date();
  return (
    t.toLocaleString("ru-RU") +
    "." +
    String(t.getMilliseconds()).padStart(3, "0")
  );
}
function jsonBox(obj, label = "Ответ JSON", open = false) {
  return (
    "<details " +
    (open ? "open" : "") +
    "><summary>" +
    label +
    "</summary><pre>" +
    esc(JSON.stringify(obj, null, 2)) +
    "</pre></details>"
  );
}
function codeLabel(item) {
  return item.code
    ? "HTTP " + item.code
    : item.error
      ? "Ошибка сети"
      : "Выполняется";
}
function requestLabel(item) {
  return (
    "<b>№ " +
    item.id +
    " · " +
    codeLabel(item) +
    "</b><small>" +
    esc(item.at) +
    " · " +
    (item.ms ?? "…") +
    " мс</small>"
  );
}
function showHistory() {
  return (
    "<h2>Последние 20 запросов</h2>" +
    (journal.rows
      .map((it) =>
        card(
          "<details><summary>" +
            requestLabel(it) +
            "<small>" +
            esc(it.method + " · " + it.filter) +
            "</small></summary><pre>" +
            esc(it.url) +
            "</pre>" +
            bad(it.error) +
            (it.body ? jsonBox(it.body, "Тело запроса") : "") +
            (it.answer ? jsonBox(it.answer, "Ответ JSON", true) : "") +
            "</details>",
        ),
      )
      .join("") || card("Здесь появятся результаты запросов."))
  );
}
function switchApi(n) {
  tab = n;
  render();
}
function api() {
  const local = tab === 0;
  const top =
    '<h1>Запросы к API</h1><div class="hero meter"><span>Всего запросов</span><strong>' +
    journal.total +
    "</strong><small>Колледж · " +
    (journal.local || 0) +
    "　 Праздники · " +
    (journal.total - (journal.local || 0)) +
    "</small></div>" +
    row(
      ...["Колледж", "Праздники", "История"].map((t, i) =>
        btn(t, "switchApi(" + i + ")", tab === i ? "active" : ""),
      ),
    );
  if (tab === 2) return top + showHistory();
  const url = local ? collegeURL : endpoint(year);
  const filter = local ? apiDay + " · " + apiGroup : "Россия · " + year;
  const it = journal.rows.find((x) => x.url === url && x.filter === filter);
  const request = card(
    "<span class=chip>" +
      (local ? "POST" : "GET") +
      "</span><h2>" +
      (local ? "Пары, выпуск и набор" : "Праздники России · Nager.Date") +
      "</h2><pre>" +
      url +
      "</pre>" +
      (local
        ? row(
            '<label>На дату<input type=date value="' +
              apiDay +
              '" onchange="if(this.value)apiDay=this.value;render()"></label>',
            "<label>Группа" +
              select(
                ["Все", ...names("c")],
                apiGroup,
                "apiGroup=this.value;render()",
              ) +
              "</label>",
          )
        : "<label>Год" +
          select(
            Array.from({ length: 11 }, (_, i) => +today.slice(0, 4) - 5 + i),
            year,
            "year=+this.value;render()",
          ) +
          "</label>") +
      (loading
        ? '<button class="wide primary" disabled>Запрос № ' +
          flight.id +
          "…</button>"
        : btn("Отправить запрос", "requestApi()", "primary wide")) +
      "<small>" +
      (local
        ? "Учебные данные с этого устройства. Даты и группы можно изменить в разделе «Данные»."
        : "На внешний сервер передаются только год и код страны.") +
      "</small>",
  );
  let result = "";
  if (it) {
    result = card(
      requestLabel(it) +
        bad(it.error) +
        (it.answer ? jsonBox(it.answer, "Ответ JSON", !local) : ""),
    );
    if (it.answer && !it.error) {
      if (local)
        result +=
          (JSON.stringify(it.body) !== JSON.stringify(collegeInput())
            ? bad(
                "Данные изменились. Отправьте запрос заново для обновления сводки.",
              )
            : "") + collegeView(it.answer);
      else
        result +=
          (edit()
            ? btn(
                "Добавить выходные в календарь",
                "useHolidays()",
                "wide active",
              )
            : "") +
          "<h2>Праздники · " +
          it.answer.length +
          "</h2>" +
          it.answer
            .map((x) =>
              card(
                "<b>" +
                  esc(x.localName) +
                  "</b><small>" +
                  esc(x.date) +
                  "</small>",
              ),
            )
            .join("");
    }
  }
  return top + '<div style="height:12px"></div>' + request + result;
}
function shortDay(d) {
  return esc(d.split("-").reverse().join("."));
}
function until(n) {
  return n === 0
    ? "сегодня"
    : n > 0
      ? "через " + n + " дн."
      : -n + " дн. назад";
}
function collegeView(report) {
  return (
    "<h2>Сводка на " +
    shortDay(report.date) +
    "</h2>" +
    report.groups
      .map((g) => {
        const index = names("c").indexOf(g.code);
        return card(
          "<span class=chip>" +
            esc(g.status) +
            "</span><h2>" +
            esc(g.code) +
            " · " +
            esc(g.program) +
            "</h2>" +
            (g.holiday ? bad(g.holiday) : "") +
            "<b>" +
            (g.finish
              ? "Пар за день — " + g.pairCount + " · до " + esc(g.finish)
              : "Занятий в расписании нет") +
            "</b>" +
            g.pairs
              .map(
                (p) =>
                  "<div class=pairline><b>" +
                  esc(p.time) +
                  " · " +
                  esc(p.subject) +
                  "</b><small>Ауд. " +
                  esc(p.room) +
                  " · " +
                  esc(p.phase || p.status) +
                  "</small></div>",
              )
              .join("") +
            "<div class=pairline>Выпуск " +
            esc(g.code) +
            "<b> · " +
            shortDay(g.graduation) +
            "</b><small>" +
            until(g.daysToGraduation) +
            "</small></div>" +
            "<div class=pairline>Набор " +
            esc(g.nextGroup) +
            "<b> · " +
            shortDay(g.intake) +
            "</b><small>" +
            until(g.daysToIntake) +
            "</small></div>" +
            (edit() && index >= 0
              ? btn(
                  "Изменить группу и даты",
                  "editRecord('c'," + index + ")",
                  "wide active",
                )
              : ""),
        );
      })
      .join("")
  );
}
function collegeInput() {
  return {
    date: apiDay,
    groups: D.c
      .filter((x) => apiGroup === "Все" || x[0] === apiGroup)
      .map(([code, , , program, start, graduation, nextGroup, intake]) => ({
        code,
        program,
        start,
        graduation,
        nextGroup,
        intake,
        holiday: closed(apiDay, code),
        pairs: D.l
          .filter((x) => x[0] === apiDay && x[2] === code)
          .sort((a, b) => a[1] - b[1])
          .map((x) => ({
            number: x[1],
            time: time(x),
            subject: x[3],
            room: x[5],
            status: x[7],
          })),
      })),
  };
}
async function requestApi() {
  if (loading) return;
  const local = tab === 0,
    y = year;
  const req = {
    id: ++journal.total,
    at: stamp(),
    method: local ? "POST" : "GET",
    url: local ? collegeURL : endpoint(y),
    filter: local ? apiDay + " · " + apiGroup : "Россия · " + y,
  };
  if (local) {
    journal.local = (journal.local || 0) + 1;
    req.body = collegeInput();
  }
  flight = req;
  loading = true;
  journal.rows.unshift(req);
  journal.rows.length = Math.min(20, journal.rows.length);
  keep();
  render();
  req.begin = performance.now();
  if (window.College)
    return local
      ? College.requestCollege(JSON.stringify(req.body))
      : College.holidays(y);
  const controller = new AbortController(),
    timeout = setTimeout(() => controller.abort(), 15000);
  try {
    const r = await fetch(req.url, {
      method: req.method,
      cache: "no-store",
      signal: controller.signal,
      ...(local
        ? {
            body: JSON.stringify(req.body),
            headers: { "Content-Type": "text/plain;charset=UTF-8" },
          }
        : {}),
    });
    req.code = r.status;
    if (!r.ok) throw Error("HTTP " + r.status);
    received(y, await r.json());
  } catch (e) {
    received(
      y,
      null,
      (local
        ? "Проверьте локальный сервер. В Edge перезапустите College Preview. "
        : "") + String(e),
    );
  } finally {
    clearTimeout(timeout);
  }
}
function received(y, items, error) {
  let it = flight;
  if (!it) return;
  it.ms = Math.round(performance.now() - it.begin);
  delete it.begin;
  it.code =
    it.code ||
    (items ? 200 : Number(String(error).match(/HTTP (\d+)/)?.[1]) || 0);
  if (items) {
    it.answer = items;
    if (it.method === "GET") {
      D.api[y] = { items, dt: it.at, ms: it.ms };
      try {
        localStorage.college = JSON.stringify(D);
      } catch {
        toast("Не удалось сохранить праздники");
      }
    }
  } else it.error = error || "Нет ответа";
  loading = false;
  flight = null;
  keep();
  if (page === 4) render();
}
function useHolidays() {
  let n = 0;
  for (let x of D.api[year].items)
    if (!D.h.some((h) => h[0] === x.date && h[3] === "Все")) {
      D.h.push([x.date, x.date, x.localName, "Все"]);
      n++;
    }
  if (n) commit("Праздники из API · " + year);
  toast("Добавлено дат — " + n);
}
function download(name, mime, b64) {
  if (window.College) return College.save(name, mime, b64);
  let a = document.createElement("a");
  a.href = "data:" + mime + ";base64," + b64;
  a.download = name;
  a.click();
}
function encode(s) {
  return btoa(unescape(encodeURIComponent(s)));
}
function sheet(rows, name, csv = false) {
  let ws = XLSX.utils.aoa_to_sheet(rows),
    book = XLSX.utils.book_new();
  ws["!cols"] = rows[0].map(() => ({ wch: 26 }));
  XLSX.utils.book_append_sheet(book, ws, "Колледж");
  if (csv)
    return download(
      name + ".csv",
      "text/csv",
      encode("\ufeff" + XLSX.utils.sheet_to_csv(ws, { FS: ";" })),
    );
  download(
    name + ".xlsx",
    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    XLSX.write(book, { bookType: "xlsx", type: "base64" }),
  );
}
function tableFile(k, csv) {
  sheet([fields[k].slice(1), ...D[k]], fields[k][0], csv);
}
async function importFile(file) {
  if (!file) return;
  let k = kind,
    old = D[k].slice();
  try {
    if (file.size > 5000000) throw Error("Файл больше 5 МБ");
    let book = XLSX.read(await file.arrayBuffer(), {
        type: "array",
        raw: true,
        codepage: 65001,
      }),
      [head, ...rows] = XLSX.utils.sheet_to_json(
        book.Sheets[book.SheetNames[0]],
        { header: 1, defval: "", blankrows: false, raw: false },
      );
    if (head.join("|") !== fields[k].slice(1).join("|"))
      throw Error("Используйте заголовки из экспорта раздела");
    for (let a of rows) {
      let y = head.map((_, j) =>
          nums.includes(k + j) ? Number(a[j]) : String(a[j] ?? "").trim(),
        ),
        err = validate(k, y, -1);
      if (
        err ||
        y.some(
          (v, j) => nums.includes(k + j) && (!Number.isInteger(v) || v < 1),
        )
      )
        throw Error(err || "Проверьте числа");
      D[k].push(y);
    }
    commit("Импорт · " + fields[k][0] + " · " + rows.length);
  } catch (e) {
    D[k] = old;
    alert("Импорт отменён. " + e.message);
  }
}
function exportsMenu() {
  modal(
    "Расписание на неделю",
    btn("Excel", "exportWeek(false)", "wide primary") +
      btn("Календарь iCal", "exportWeek(true)", "wide") +
      btn("Печать / PDF", "printWeek()", "wide"),
  );
}
function printWeek() {
  dlg.close();
  full = true;
  render();
  setTimeout(() => (window.College ? College.print() : window.print()), 250);
}
function exportWeek(ics) {
  let rows = visible()
    .filter((x) => sameWeek(x, date) && shown(x))
    .sort((a, b) => a[0].localeCompare(b[0]) || a[1] - b[1]);
  if (!ics)
    return sheet(
      [
        fields.l.slice(1).concat("Время"),
        ...rows.map((x) => x.slice(0, 9).concat(x[9] || time(x))),
        ...myEvents()
          .filter((t) => sameWeek([t.day], date))
          .map((t) => [
            t.day,
            "",
            "",
            t.title,
            "",
            t.place,
            "",
            t.kind || "Встреча",
            "",
            t.at,
          ]),
      ],
      "Расписание",
    );
  let lines = [
    "BEGIN:VCALENDAR",
    "VERSION:2.0",
    "PRODID:-//College//Calendar//RU",
  ];
  rows
    .filter((x) => active(x) && time(x))
    .forEach((x, i) => {
      let stamp = (t) =>
          x[0].replaceAll("-", "") + "T" + t.replace(":", "") + "00",
        [a, b] = (x[9] || time(x)).split("-");
      lines.push(
        "BEGIN:VEVENT",
        "UID:" + x[0] + "-" + i + "@college.local",
        "DTSTAMP:" +
          new Date().toISOString().replace(/[-:]/g, "").split(".")[0] +
          "Z",
        "DTSTART:" + stamp(a),
        "DTEND:" + stamp(b),
        "SUMMARY:" + x[3] + " " + x[2],
        "LOCATION:" + x[5],
        "END:VEVENT",
      );
    });
  for (let t of myEvents().filter((t) => sameWeek([t.day], date)))
    lines.push(...eventLines(t));
  download(
    "college.ics",
    "text/calendar",
    encode([...lines, "END:VCALENDAR", ""].join("\r\n")),
  );
}
for (const it of journal.rows)
  if (!it.code && !it.error) it.error = "Запрос прерван при закрытии окна";
