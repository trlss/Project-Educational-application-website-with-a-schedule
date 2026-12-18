BEGIN;
SET LOCAL search_path=campus,pg_catalog;
SET LOCAL TIME ZONE 'Europe/Moscow';
UPDATE assignments a SET details = CASE
 WHEN s.title='Основы дизайна' THEN 'Соберите композицию из трёх геометрических фигур. Объясните, как выделен главный объект.'
 WHEN s.title='Программирование' THEN 'Напишите функцию для подсчёта среднего балла. Покажите пример для пустой группы и для трёх студентов.'
 WHEN s.title='Базы данных' THEN 'Спроектируйте связь между студентами и группами. Укажите ключи и приведите пример запроса.'
 WHEN s.title='Цветоведение' THEN 'Подберите две палитры для одного плаката. Запишите коды цветов и сравните читаемость заголовков.'
 WHEN s.title='Математика' THEN 'Решите систему двух линейных уравнений двумя способами. Проверьте ответ подстановкой.'
 WHEN s.title='Анимация' THEN 'Подготовьте раскадровку на шесть кадров. Опишите темп движения и переход между ключевыми позами.'
 WHEN s.title='Рисунок' THEN 'Нарисуйте натюрморт из трёх предметов при боковом освещении. Обозначьте границы собственной и падающей тени.'
 ELSE format('Подготовьте разбор по теме «%s». Приведите пример из практики, объясните ход решения и способ проверки результата. Вариант %s.',s.title,right(s.code,1)::int+1)
 END FROM subjects s WHERE a.subject_id=s.id AND a.details='Решите задачи и приложите отчёт.';
WITH candidates AS (
 SELECT a.id, e.student_id, a.due_at, a.title, s.title subject,
 row_number() over(order by a.due_at,a.id,e.student_id)::int n
 FROM assignments a join subjects s on s.id=a.subject_id join enrollments e on e.group_id=a.group_id and e.valid_to is null
 WHERE a.title like 'Практикум. %' and a.due_at<now()
)
INSERT INTO assignment_submissions(assignment_id,student_id,submitted_at,attempt,answer,status,points,feedback)
 SELECT id,student_id,due_at-make_interval(hours=>1+n%44),1,
 CASE subject
 WHEN 'Основы дизайна' THEN 'Главный объект — крупный круг. Два меньших треугольника направляют взгляд к его центру.'
 WHEN 'Программирование' THEN 'Для пустого списка возвращаю null. Для оценок 3, 4 и 5 сумма равна 12, среднее значение равно 4.'
 WHEN 'Рисунок' THEN 'Источник света слева. Самая тёмная область находится у основания кувшина, падающая тень уходит вправо.'
 ELSE format('%s. Вариант %s. %s',subject,1+n%10,(ARRAY['Сравнил два способа решения и указал ограничения каждого.','Проверила результат на трёх примерах и исправила ошибку в первом варианте.','Выполнил практическую часть и подготовил выводы по каждому этапу.','Разобрала пример из занятия и проверила выводы на собственных данных.'])[1+n%4]) END,
 CASE WHEN n%7=0 THEN 'submitted' ELSE 'graded' END,
 CASE WHEN n%7<>0 THEN (ARRAY[5,4,5,4,3,5,4,5,3,2,4])[1+n%11] END,
 CASE WHEN n%7=0 THEN '' ELSE (ARRAY['Добавьте вывод и пример проверки.','Уточните второй этап решения.','Хорошая работа. Приведите ещё один пример.','Задание выполнено полностью.'])[ (ARRAY[5,4,5,4,3,5,4,5,3,2,4])[1+n%11]-1 ] END
 FROM candidates WHERE n%9<>0
 ON CONFLICT(assignment_id,student_id,attempt) DO NOTHING;
UPDATE events SET type=(ARRAY['workshop','masterclass','talk','consultation'])[1+get_byte(uuid_send(id),0)%4],
 description=format('%s. Преподаватель покажет рабочий пример, затем участники выполнят мини-задание и получат обратную связь. Возьмите ноутбук.',title)
 WHERE description='Учебное мероприятие';
UPDATE lesson_versions draft SET bell_slot_id=live.bell_slot_id,starts_at=live.starts_at,ends_at=live.ends_at
 FROM live JOIN lesson_records lr ON lr.lesson_id=live.lesson_id JOIN schedule_versions v ON v.status='draft'
 WHERE draft.version_id=v.id AND draft.lesson_id=live.lesson_id AND draft.bell_slot_id<>live.bell_slot_id;
UPDATE api_workspace SET revision=revision+1;
SELECT count(*),count(points) FROM assignment_submissions;
COMMIT;
