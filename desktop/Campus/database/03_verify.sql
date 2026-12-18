CREATE FUNCTION campus.verify_fixture(mode text) RETURNS text LANGUAGE plpgsql SET search_path=campus,pg_catalog AS $$
DECLARE big boolean:=mode='full'; v uuid; errors text;
BEGIN
 IF (SELECT count(*) FROM departments)<>(CASE WHEN big THEN 3 ELSE 3 END) THEN RAISE EXCEPTION 'departments count'; END IF;
 IF (SELECT count(*) FROM study_groups)<>(CASE WHEN big THEN 20 ELSE 3 END) THEN RAISE EXCEPTION 'study_groups count'; END IF;
 IF (SELECT count(*) FROM subgroups)<>(CASE WHEN big THEN 40 ELSE 6 END) THEN RAISE EXCEPTION 'subgroups count'; END IF;
 IF (SELECT count(*) FROM students)<>(CASE WHEN big THEN 500 ELSE 30 END) THEN RAISE EXCEPTION 'students count'; END IF;
 IF (SELECT count(*) FROM enrollments)<>(CASE WHEN big THEN 505 ELSE 30 END) THEN RAISE EXCEPTION 'enrollments count'; END IF;
 IF (SELECT count(*) FROM teachers)<>(CASE WHEN big THEN 25 ELSE 6 END) THEN RAISE EXCEPTION 'teachers count'; END IF;
 IF (SELECT count(*) FROM group_curators)<>(CASE WHEN big THEN 20 ELSE 3 END) THEN RAISE EXCEPTION 'group_curators count'; END IF;
 IF (SELECT count(*) FROM rooms)<>(CASE WHEN big THEN 30 ELSE 8 END) THEN RAISE EXCEPTION 'rooms count'; END IF;
 IF (SELECT count(*) FROM subjects)<>(CASE WHEN big THEN 40 ELSE 12 END) THEN RAISE EXCEPTION 'subjects count'; END IF;
 IF (SELECT count(*) FROM teacher_subjects)<>(CASE WHEN big THEN 80 ELSE 18 END) THEN RAISE EXCEPTION 'teacher_subjects count'; END IF;
 IF (SELECT count(*) FROM bell_slots)<>(CASE WHEN big THEN 10 ELSE 10 END) THEN RAISE EXCEPTION 'bell_slots count'; END IF;
 IF (SELECT count(*) FROM curriculum_items)<>(CASE WHEN big THEN 200 ELSE 18 END) THEN RAISE EXCEPTION 'curriculum_items count'; END IF;
 IF (SELECT count(*) FROM lessons)<>(CASE WHEN big THEN 5100 ELSE 120 END) THEN RAISE EXCEPTION 'lessons count'; END IF;
 IF (SELECT count(*) FROM live)<>(CASE WHEN big THEN 5100 ELSE 120 END) THEN RAISE EXCEPTION 'live count'; END IF;
 IF (SELECT count(*) FROM teacher_absences)<>(CASE WHEN big THEN 15 ELSE 2 END) THEN RAISE EXCEPTION 'teacher_absences count'; END IF;
 IF (SELECT count(*) FROM substitutions)<>(CASE WHEN big THEN 30 ELSE 3 END) THEN RAISE EXCEPTION 'substitutions count'; END IF;
 IF (SELECT count(*) FROM lesson_records)<>(CASE WHEN big THEN 1200 ELSE 30 END) THEN RAISE EXCEPTION 'lesson_records count'; END IF;
 IF (SELECT count(*) FROM attendance)<>(CASE WHEN big THEN 30000 ELSE 300 END) THEN RAISE EXCEPTION 'attendance count'; END IF;
 IF (SELECT count(*) FROM grades)<>(CASE WHEN big THEN 10000 ELSE 100 END) THEN RAISE EXCEPTION 'grades count'; END IF;
 IF (SELECT count(*) FROM assignments)<>(CASE WHEN big THEN 200 ELSE 12 END) THEN RAISE EXCEPTION 'assignments count'; END IF;
 IF (SELECT count(*) FROM events)<>(CASE WHEN big THEN 120 ELSE 8 END) THEN RAISE EXCEPTION 'events count'; END IF;
 IF (SELECT count(*) FROM event_bookings)<>(CASE WHEN big THEN 1200 ELSE 60 END) THEN RAISE EXCEPTION 'event_bookings count'; END IF;
 IF (SELECT count(*) FROM notifications)<>(CASE WHEN big THEN 3000 ELSE 50 END) THEN RAISE EXCEPTION 'notifications count'; END IF;
 IF EXISTS(SELECT FROM live GROUP BY group_id,date_trunc('week',day::timestamp) HAVING sum(academic_hours)<>CASE WHEN big THEN 30 ELSE 20 END)
 OR (SELECT sum(academic_hours) FROM live)<>(CASE WHEN big THEN 10200 ELSE 240 END) THEN RAISE EXCEPTION 'hours'; END IF;
 IF EXISTS(SELECT FROM lesson_records lr JOIN substitutions s ON s.id=lr.substitution_id WHERE lr.actual_teacher_id<>s.substitute_id)
 OR (SELECT count(substitution_id) FROM lesson_records)<>(SELECT count(*) FROM substitutions) THEN RAISE EXCEPTION 'replacement'; END IF;
 FOR v IN SELECT id FROM schedule_versions WHERE status IN ('published','draft') LOOP
 SELECT string_agg(DISTINCT rule,',') INTO errors FROM conflicts(v);
 IF errors IS NOT NULL THEN RAISE EXCEPTION 'conflicts %',errors; END IF;
 END LOOP;
 RETURN 'PASS '||mode;
END $$;
