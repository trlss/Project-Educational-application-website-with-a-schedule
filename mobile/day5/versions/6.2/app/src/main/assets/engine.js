const iso = (d) =>
  [
    d.getFullYear(),
    String(d.getMonth() + 1).padStart(2, "0"),
    String(d.getDate()).padStart(2, "0"),
  ].join("-");
// Campus API wall-clock times are Moscow time, including on travelling devices.
const campusNow = () => new Date(Date.now()+3*3600000).toISOString().slice(0,16);
const campusTime = () => campusNow().slice(11);
const today = window.CampusWindows ? campusNow().slice(0,10) : iso(new Date()),
  add = (d, n) => {
    let x = new Date(d + "T12:00");
    x.setDate(x.getDate() + n);
    return iso(x);
  };
const dow = (d) => (new Date(d + "T12:00").getDay() + 6) % 7,
  mon = (d) => add(d, -dow(d)),
  week = (d) => Array.from({ length: 7 }, (_, i) => add(mon(d), i));
const days = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"],
  list = (s) =>
    String(s || "")
      .split(",")
      .map((x) => x.trim())
      .filter(Boolean);
const fields = {
  c: [
    "Группы",
    "Группа",
    "Студентов",
    "Подгруппы через запятую",
    "Направление",
    "Начало обучения",
    "Выпуск",
    "Следующая группа",
    "Дата нового набора",
    "Курс",
  ],
  t: [
    "Преподаватели",
    "ФИО",
    "Дисциплины через запятую",
    "Квалификация",
    "Максимум пар в неделю",
    "Запреты (Пн, 2, Ср-3)",
    "В здании (да/нет)",
  ],
  r: ["Аудитории", "Номер", "Мест", "Тип", "Две группы"],
  s: [
    "Дисциплины",
    "Название",
    "Тип аудитории",
    "Сложный (да/нет)",
    "Сдвоенный (да/нет)",
    "Запреты (Пн, 2, Ср-3)",
  ],
  p: [
    "Учебный план",
    "Группа",
    "Дисциплина",
    "Преподаватель",
    "Пар в неделю",
    "Академических часов в год",
    "Подгруппа",
    "Период",
    "Академических часов в семестре",
    "Аттестация",
    "Дата аттестации",
  ],
  b: ["Звонки", "День", "Группа", "Начало и конец через запятую"],
  h: ["Выходные и каникулы", "С", "По", "Название", "Группа"],
  a: ["Отсутствия", "Преподаватель", "С", "По", "Причина"],
  v: ["Периоды", "Название", "С", "По"],
  w: ["Ограничения", "Правило", "Значение"],
  l: [
    "Пара",
    "Дата",
    "Номер пары",
    "Группа",
    "Дисциплина",
    "Преподаватель",
    "Аудитория",
    "Подгруппа",
    "Статус",
    "Закрепить",
  ],
};
// Название группы, численность, направление, дисциплины и пары в неделю.
const programs = [
  [
    "РПО-21",
    24,
    "Разработка ПО",
    [
      ["Программирование на Python", 4, "Артём Власов", "ПК"],
      ["Базы данных", 3, "Ирина Смирнова", "ПК"],
      ["Веб-разработка", 3, "Лев Соколов", "ПК"],
      ["Тестирование ПО", 2, "Нина Ким", "ПК"],
      ["Алгоритмы", 3, "Алексей Морозов", "Лекция"],
    ],
  ],
  [
    "ГД-21",
    20,
    "Графический дизайн",
    [
      ["Типографика", 3, "Вера Белова", "Студия"],
      ["Векторная графика", 4, "Денис Орлов", "Графика"],
      ["Композиция", 3, "Алиса Жукова", "Студия"],
      ["Дизайн интерфейсов", 3, "Зоя Никитина", "Графика"],
      ["Айдентика", 2, "Максим Серов", "Студия"],
    ],
  ],
  [
    "МР-21",
    22,
    "Маркетинг",
    [
      ["Основы маркетинга", 3, "Лилия Романова", "Лекция"],
      ["Маркетинговые исследования", 3, "Сергей Фомин", "Лекция"],
      ["Интернет-маркетинг", 4, "Полина Крылова", "ПК"],
      ["Аналитика продаж", 3, "Вадим Петров", "ПК"],
      ["Брендинг", 2, "Олеся Тихонова", "Лекция"],
    ],
  ],
];
function seed() {
  const start = mon(dow(today) > 4 ? add(today, 2) : today);
  const db = {
    c: [],
    t: [],
    p: [],
    s: [],
    r: [
      ["201", 28, "ПК"],
      ["202", 26, "ПК"],
      ["305", 24, "Студия"],
      ["306", 24, "Графика"],
      ["101", 32, "Лекция"],
      ["102", 30, "Лекция"],
    ],
    b: [
      [
        "Все",
        "Все",
        "08:30-10:00, 10:10-11:40, 12:10-13:40, 13:50-15:20, 15:30-17:00",
      ],
      ["Пт", "Все", "08:30-10:00, 10:10-11:40, 12:00-13:30, 13:40-15:10"],
    ],
    h: [],
    a: [],
    v: [["Семестр 1", start, add(start, 118)]],
    w: [
      ["Пар подряд у группы", 4],
      ["Пар в день у преподавателя", 4],
      ["Вес окон", 5],
      ["Вес повторов", 12],
      ["Вес сложных в конце", 8],
      ["Вес перегрузки", 10],
      ["Вес сдвоенных", 6],
      ["Допуск в парах", 0],
    ],
    l: [],
    pub: [],
    status: "Черновик",
    log: [],
    api: {},
  };
  for (const [code, size, program, courses] of programs) {
    db.c.push([code, size, "А, Б", program]);
    for (const [name, n, teacher, type] of courses) {
      db.s.push([name, type, n === 4 ? "да" : "нет", "нет", ""]);
      db.t.push([teacher, name, "Преподаватель", 18, "", "да"]);
      db.p.push([code, name, teacher, n, n * 68, "", "Все"]);
    }
    db.t.push([
      {
        "РПО-21": "Антон Белов",
        "ГД-21": "Дарья Юдина",
        "МР-21": "Виктор Лапин",
      }[code],
      courses.map((c) => c[0]).join(", "),
      "Замена · " + program,
      12,
      "",
      "да",
    ]);
  }
  return db;
}
let D = JSON.parse(localStorage.college || "null") || seed();
function addDates() {
  const y = +today.slice(0, 4) + (today.slice(5) >= "07-01" ? 1 : 0);
  D.c.forEach((c, i) => {
    if (!c[4]) {
      const end = y + (i % 3);
      c.splice(
        4,
        4,
        end - 3 + "-09-01",
        end + "-06-30",
        c[0].split("-")[0] + "-11/" + String(end).slice(-2),
        end + "-09-01",
      );
    }
  });
}
addDates();
function extendCollege() {
  D.c.forEach((c) => {
    if (!c[8])
      c[8] = String(
        Math.max(
          1,
          Math.min(
            4,
            1 +
              Number(today.slice(0, 4)) -
              Number(c[4].slice(0, 4)) -
              (today.slice(5) < "09-01" ? 1 : 0),
          ),
        ),
      );
  });
  D.r.forEach((r) => {
    if (!r[3]) r[3] = "Нет";
  });
  D.p.forEach((p, i) => {
    if (!p[7])
      p.push(
        +p[3] * 34,
        ["Экзамен", "Зачёт", "Дифференцированный зачёт"][i % 3],
        D.v[0] ? add(D.v[0][2], -2 - (i % 5)) : "",
      );
  });
}
extendCollege();
const online = (r) => String(r || "").startsWith("Онлайн · ");
function validMeeting(s) {
  try {
    return new URL(s).protocol === "https:";
  } catch {
    return false;
  }
}
const find = (k, n) => D[k].find((x) => x[0] === n),
  names = (k) => D[k].map((x) => x[0]);
function bells(d, c) {
  let day = days[dow(d)];
  for (let [a, b] of [
    [day, c],
    [day, "Все"],
    ["Все", c],
    ["Все", "Все"],
  ]) {
    let row = D.b.find((x) => x[0] === a && x[1] === b);
    if (row) return list(row[2]);
  }
  return [];
}
const time = (x) => bells(x[0], x[2])[x[1] - 1] || "",
  active = (x) => x[7] !== "Отмена",
  between = (d, a, b) => a <= d && d <= b;
function closed(d, c) {
  const course = find("c", c);
  if (course && d < course[4]) return "Обучение ещё не началось";
  if (course && d > course[5]) return "Группа выпущена";

  return (
    D.h.find((x) => between(d, x[0], x[1]) && ["Все", c].includes(x[3]))?.[2] ||
    (dow(d) > 4 ? "Выходной" : "")
  );
}
const absent = (t, d) => D.a.find((x) => x[0] === t && between(d, x[1], x[2]));
const banned = (s, d, n) =>
  list(s).some((x) =>
    [days[dow(d)], String(n), days[dow(d)] + "-" + n].includes(x),
  );
const sameWeek = (x, d) => between(x[0], mon(d), add(mon(d), 6));
function check(x, rows = D.l, skip = x) {
  if (!active(x)) return [];
  let [d, n, c, s, t, r, g, status] = x,
    T = find("t", t),
    S = find("s", s),
    R = find("r", r),
    C = find("c", c),
    err = new Set(),
    self = status === "Самоподготовка";
  if (!S || !C || (!R && !online(r)) || !T) return ["Проверьте справочники"];
  if (closed(d, c)) err.add(closed(d, c));
  if (!D.v.some((v) => between(d, v[1], v[2]))) err.add("Вне периода");
  if (!time(x)) err.add("Вне сетки звонков");
  if (g && !list(C[2]).includes(g)) err.add("Нет подгруппы");
  if (!self) {
    if (absent(t, d)) err.add("Отсутствует " + t);
    if (!list(T[1]).includes(s)) err.add("Преподаватель не ведёт дисциплину");
    if (banned(T[4], d, n) || banned(S[4], d, n)) err.add("Запрет на время");
    if (
      rows.filter(
        (y) =>
          y !== skip &&
          active(y) &&
          y[7] !== "Самоподготовка" &&
          y[4] === t &&
          sameWeek(y, d),
      ).length >= +T[3]
    )
      err.add("Превышена ставка");
  }
  if (!online(r) && S[1] !== R[2]) err.add("Нужна аудитория типа " + S[1]);
  let otherGroups = new Set();
  if (!online(r) && +C[1] > +R[1]) err.add("Мало мест");
  let [a, b] = time(x).split("-");
  for (let y of rows) {
    if (y === skip || !active(y) || y[0] !== d) continue;
    let [u, v] = time(y).split("-");
    if (!(a < v && u < b)) continue;
    if (!self && y[7] !== "Самоподготовка" && y[4] === t)
      err.add("Занят преподаватель");
    if (!online(r) && y[5] === r) {
      otherGroups.add(y[2]);
      if (R[3] !== "Да" || otherGroups.size > 1 || y[2] === c)
        err.add("Занята аудитория");
      else if (+C[1] + Number(find("c", y[2])?.[1] || 0) > +R[1])
        err.add("Недостаточно мест для двух групп");
    }
    if (y[2] === c && (!g || !y[6] || g === y[6])) err.add("Занята группа");
  }
  return [...err];
}
const plans = (d) =>
  D.p.filter(
    (p) =>
      p[6] === "Все" ||
      D.v.some((v) => v[0] === p[6] && between(d, v[1], v[2])),
  );
const count = (p, rows) =>
  rows.filter(
    (x) =>
      active(x) &&
      x[7] !== "Самоподготовка" &&
      x[2] === p[0] &&
      x[3] === p[1] &&
      x[6] === p[5],
  ).length;
function gaps(rows) {
  let n = [...new Set(rows.map((x) => +x[1]))];
  return n.length ? Math.max(...n) - Math.min(...n) + 1 - n.length : 0;
}
const weight = (i) => +D.w[i][1];
function score(x, rows) {
  let [d, n, c, s, t] = x,
    day = rows.filter((y) => y[0] === d && active(y)),
    cl = day.filter((y) => y[2] === c),
    tr = day.filter((y) => y[4] === t),
    rep = cl.filter((y) => y[3] === s && y[6] === x[6]),
    S = find("s", s);
  let pair = S[3] === "да" && rep.some((y) => Math.abs(y[1] - n) === 1);
  return (
    cl.length * 4 +
    n +
    gaps([...cl, x]) * 4 +
    gaps([...tr, x]) * weight(2) +
    (pair ? -weight(6) : rep.length * weight(3)) +
    (S[2] === "да" && n === bells(d, c).length ? weight(4) : 0) +
    ((cl.length >= weight(0)) + (tr.length >= weight(1))) * weight(5)
  );
}
function build(d, cls = "Все", one = false, period) {
  let dates = (one ? [d] : week(d)).filter(
      (day) => !period || between(day, period[1], period[2]),
    ),
    rest = D.l.filter(
      (x) =>
        !dates.includes(x[0]) ||
        (cls !== "Все" && x[2] !== cls) ||
        x[8] === "Да" ||
        x[7] !== "Пара" ||
        online(x[5]),
    );
  let rows = rest.filter((x) => sameWeek(x, d)),
    fixed = rows.length,
    issues = [],
    jobs = [];
  for (let p of plans(d)) {
    if (cls !== "Все" && cls !== p[0]) continue;
    for (let i = count(p, rows); i < +p[3]; i++) jobs.push(p);
  }
  jobs.sort((a, b) => Number(!!b[5]) - Number(!!a[5]) || b[3] - a[3]);
  for (let p of jobs) {
    let [c, s, t, , , g] = p,
      best,
      low = Infinity,
      reasons = new Set();
    for (let day of dates) {
      if (closed(day, c)) continue;
      for (let i = 1; i <= bells(day, c).length; i++) {
        for (let [room] of D.r) {
          let x = [day, i, c, s, t, room, g, "Пара", "Нет"],
            e = check(x, rows);
          if (e.length) {
            e.forEach((m) => reasons.add(m));
            continue;
          }
          let val = score(x, rows);
          if (val < low) {
            best = x;
            low = val;
          }
          break;
        }
      }
    }
    if (best) rows.push(best);
    else
      issues.push(
        c +
          " · " +
          s +
          " — " +
          ([...reasons].join(", ") || "нет доступных слотов"),
      );
  }
  D.l = rest.concat(rows.slice(fixed));
  return issues;
}
