-- Запросы для демонстрации в pgAdmin. Выполняйте по одному.
SELECT group_code,course_year,day,slot_no,starts_at,ends_at,subject,teacher,room,color_key
FROM campus.live WHERE group_code='ДИ-31' AND day BETWEEN '2026-12-14' AND '2026-12-20' ORDER BY day,slot_no;

SELECT l.group_code,l.subject,l.day,l.starts_at AS опубликовано,d.starts_at AS черновик
FROM campus.live l JOIN campus.timetable d USING(lesson_id)
WHERE d.version_status='draft' AND d.starts_at<>l.starts_at;

SELECT u.display_name,p.hours,p.substitutions,s.title FROM campus.payroll p
JOIN campus.users u ON u.id=p.actual_teacher_id JOIN campus.subjects s ON s.id=p.actual_subject_id
WHERE p.substitutions>0 ORDER BY 1;

SELECT title,status,capacity,taken,free FROM campus.event_seats ORDER BY free LIMIT 10;

SELECT student_id,value,graded_at FROM campus.journal(
 (SELECT id FROM campus.users WHERE email='p1@example.test'),
 (SELECT id FROM campus.users WHERE email='s1@example.test'));

SELECT group_code,count(*) AS пары,sum(academic_hours) AS часы FROM campus.live GROUP BY group_code ORDER BY group_code;
SELECT * FROM campus.conflicts((SELECT id FROM campus.schedule_versions WHERE status='published'));
