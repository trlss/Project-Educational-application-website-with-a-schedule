BEGIN;
SET LOCAL search_path=campus,pg_catalog;

CREATE VIEW timetable AS
SELECT lv.*,v.status version_status,v.period_id,c.id curriculum_item_id,c.group_id,g.code group_code,
 g.course_year,g.planned_size,c.subgroup_id,sg.name subgroup_name,c.subject_id,s.title subject,
 s.department_id,d.color_key,u.display_name teacher,t.qualification,t.max_hours_week,
 r.number room,r.room_type_id,r.capacity,r.max_parallel_groups,b.slot_no,c.total_hours,
 (lv.day+lv.starts_at) AT TIME ZONE 'Europe/Moscow' begins,
 (lv.day+lv.ends_at) AT TIME ZONE 'Europe/Moscow' finishes
FROM lesson_versions lv JOIN schedule_versions v ON v.id=lv.version_id
JOIN lessons l ON l.id=lv.lesson_id JOIN curriculum_items c ON c.id=l.curriculum_item_id
JOIN study_groups g ON g.id=c.group_id LEFT JOIN subgroups sg ON sg.id=c.subgroup_id
JOIN subjects s ON s.id=c.subject_id JOIN departments d ON d.id=s.department_id
LEFT JOIN teachers t ON t.user_id=lv.teacher_id LEFT JOIN users u ON u.id=t.user_id
LEFT JOIN rooms r ON r.id=lv.room_id JOIN bell_slots b ON b.id=lv.bell_slot_id;
CREATE VIEW live AS SELECT * FROM timetable WHERE version_status='published';
CREATE VIEW guest_schedule AS SELECT group_code,subgroup_name,day,slot_no,starts_at,ends_at,subject,room,format,status,color_key FROM live;
CREATE VIEW event_seats AS SELECT e.id,e.title,e.status,e.capacity,count(b.id) taken,e.capacity-count(b.id) free
 FROM events e LEFT JOIN event_bookings b ON b.event_id=e.id AND b.status='active' GROUP BY e.id;
CREATE VIEW unread AS SELECT recipient_id,count(*) total FROM notifications WHERE read_at IS NULL GROUP BY recipient_id;
CREATE VIEW payroll AS SELECT actual_teacher_id,actual_subject_id,sum(actual_hours) hours,
 count(substitution_id) substitutions FROM lesson_records GROUP BY 1,2;
CREATE VIEW room_load AS SELECT room_id,day,sum(academic_hours) group_hours,
 range_agg(tstzrange(begins,finishes)) occupied FROM live WHERE status<>'cancelled' AND room_id IS NOT NULL GROUP BY 1,2;
CREATE VIEW teacher_load AS WITH daily AS (
 SELECT teacher_id,day,sum(academic_hours) hours,max(slot_no)-min(slot_no)+1-count(*) gaps
 FROM live WHERE status<>'cancelled' AND teacher_id IS NOT NULL GROUP BY 1,2)
 SELECT teacher_id,date_trunc('week',day::timestamp)::date monday,sum(hours) hours,max(hours) peak_day,sum(gaps) gaps,
 t.contract_hours_week,t.max_hours_week FROM daily JOIN teachers t ON t.user_id=teacher_id GROUP BY 1,2,t.user_id;
CREATE VIEW plan_balance AS
 SELECT v.id version_id,c.id item_id,c.group_id,c.subject_id,c.total_hours,
 coalesce(sum(lv.academic_hours),0) scheduled,c.total_hours-coalesce(sum(lv.academic_hours),0) remaining
 FROM schedule_versions v JOIN curriculum_items c ON c.period_id=v.period_id
 LEFT JOIN lessons l ON l.curriculum_item_id=c.id
 LEFT JOIN lesson_versions lv ON lv.version_id=v.id AND lv.lesson_id=l.id AND lv.status<>'cancelled' GROUP BY v.id,c.id;
CREATE FUNCTION directory_snapshot() RETURNS jsonb LANGUAGE sql SET search_path=campus,pg_catalog AS $$
 SELECT jsonb_build_object('teachers',(SELECT jsonb_agg(jsonb_build_object('id',user_id,'name',display_name,'qualification',qualification,'max_hours',max_hours_week)) FROM teachers JOIN users ON id=user_id),
 'departments',(SELECT jsonb_agg(x) FROM departments x),
 'subjects',(SELECT jsonb_agg(x) FROM subjects x),
 'study_groups',(SELECT jsonb_agg(x) FROM study_groups x),
 'subgroups',(SELECT jsonb_agg(x) FROM subgroups x),
 'rooms',(SELECT jsonb_agg(x) FROM rooms x),
 'room_types',(SELECT jsonb_agg(x) FROM room_types x),
 'bell_schedules',(SELECT jsonb_agg(x) FROM bell_schedules x),
 'bell_slots',(SELECT jsonb_agg(x) FROM bell_slots x),
 'calendar_days',(SELECT jsonb_agg(x) FROM calendar_days x),
 'academic_periods',(SELECT jsonb_agg(x) FROM academic_periods x),
 'curriculum_items',(SELECT jsonb_agg(x) FROM curriculum_items x),
 'teaching_assignments',(SELECT jsonb_agg(x) FROM teaching_assignments x))
$$;

CREATE FUNCTION conflicts(ver uuid) RETURNS TABLE(lesson uuid,rule text)
LANGUAGE sql STABLE SET search_path=campus,pg_catalog AS $$
 WITH a AS MATERIALIZED (
 SELECT t.*,greatest(CASE WHEN t.subgroup_id IS NULL THEN planned_size ELSE 0 END,
 (SELECT count(*) FROM enrollments e WHERE e.group_id=t.group_id AND (t.subgroup_id IS NULL OR e.subgroup_id=t.subgroup_id)
 AND e.valid_from<=t.day AND (e.valid_to IS NULL OR e.valid_to>t.day))) seats
 FROM timetable t WHERE version_id=ver AND status<>'cancelled'),
 pairs AS (SELECT x.lesson_id,x.teacher_id=y.teacher_id same_teacher,
 x.group_id=y.group_id AND (x.subgroup_id IS NULL OR y.subgroup_id IS NULL OR x.subgroup_id=y.subgroup_id) same_group
 FROM a x JOIN a y ON x.day=y.day AND x.lesson_id<>y.lesson_id AND x.starts_at<y.ends_at AND y.starts_at<x.ends_at)
 SELECT lesson_id,'teacher' FROM pairs WHERE same_teacher
 UNION ALL SELECT lesson_id,'group' FROM pairs WHERE same_group
 UNION ALL SELECT x.lesson_id,'room' FROM a x JOIN a y ON x.room_id=y.room_id AND x.day=y.day
 AND y.starts_at<=x.starts_at AND y.ends_at>x.starts_at GROUP BY x.lesson_id,x.capacity,x.max_parallel_groups
 HAVING sum(y.seats)>x.capacity OR count(*)>x.max_parallel_groups
 UNION ALL SELECT x.lesson_id,'event' FROM a x JOIN events e ON e.room_id=x.room_id AND e.status<>'cancelled'
 AND e.starts_at<x.finishes AND e.ends_at>x.begins
 UNION ALL SELECT x.lesson_id,'absence' FROM a x JOIN teacher_absences e ON e.teacher_id=x.teacher_id
 AND e.starts_at<x.finishes AND e.ends_at>x.begins
 UNION ALL SELECT x.lesson_id,'room_type' FROM a x WHERE x.format<>'Онлайн' AND NOT EXISTS
 (SELECT FROM subject_room_types f JOIN rooms r ON r.room_type_id=f.room_type_id WHERE r.id=x.room_id AND r.active
 AND f.subject_id=x.subject_id AND (f.format IS NULL OR f.format=x.format))
 UNION ALL SELECT x.lesson_id,'qualification' FROM a x WHERE x.format<>'Самоподготовка' AND NOT EXISTS
 (SELECT FROM teacher_subjects ts WHERE ts.teacher_id=x.teacher_id AND ts.subject_id=x.subject_id
 AND ts.valid_from<=x.day AND (ts.valid_to IS NULL OR x.day<ts.valid_to))
 UNION ALL SELECT x.lesson_id,'calendar' FROM a x JOIN bell_slots b ON b.id=x.bell_slot_id
 JOIN academic_periods p ON p.id=x.period_id JOIN curriculum_items ci ON ci.id=x.curriculum_item_id
 LEFT JOIN LATERAL (SELECT * FROM calendar_days c WHERE c.day=x.day AND (c.group_id IS NULL OR c.group_id=x.group_id)
 ORDER BY c.group_id NULLS LAST LIMIT 1) cal ON true
 WHERE cal.mode IS NULL OR cal.mode NOT IN ('study','online') OR (cal.mode='online' AND x.format<>'Онлайн')
 OR cal.bell_schedule_id IS DISTINCT FROM b.bell_schedule_id OR x.day NOT BETWEEN p.starts_on AND p.ends_on
 OR ci.period_id<>x.period_id OR (x.starts_at,x.ends_at,x.academic_hours)<>(b.starts_at,b.ends_at,b.academic_hours)
 UNION ALL SELECT x.lesson_id,'unavailable' FROM a x JOIN teacher_constraints tc ON tc.teacher_id=x.teacher_id
 WHERE tc.hard AND tc.kind='unavailable' AND (tc.weekday IS NULL OR tc.weekday=extract(isodow FROM x.day))
 AND (tc.slot_no IS NULL OR tc.slot_no=x.slot_no) AND x.day>=tc.valid_from AND (tc.valid_to IS NULL OR x.day<tc.valid_to)
 UNION ALL SELECT NULL::uuid,'hours' FROM plan_balance WHERE version_id=ver AND remaining<>0
 UNION ALL SELECT NULL::uuid,'weekly_limit' FROM a WHERE teacher_id IS NOT NULL GROUP BY teacher_id,date_trunc('week',day::timestamp)
 HAVING sum(academic_hours)>max(max_hours_week)
$$;

CREATE FUNCTION reserve_seat() RETURNS trigger LANGUAGE plpgsql SET search_path=campus,pg_catalog AS $$
DECLARE e events;
BEGIN
 IF NEW.status='active' THEN
 SELECT * INTO STRICT e FROM events WHERE id=NEW.event_id FOR UPDATE;
 IF e.status<>'scheduled' OR e.starts_at<=now() OR
 (SELECT count(*) FROM event_bookings WHERE event_id=e.id AND status='active' AND id<>NEW.id)>=e.capacity
 THEN RAISE EXCEPTION 'booking_conflict' USING ERRCODE='P0409'; END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER reserve BEFORE INSERT OR UPDATE ON event_bookings FOR EACH ROW EXECUTE FUNCTION reserve_seat();
CREATE FUNCTION book(ev uuid,student uuid) RETURNS event_bookings LANGUAGE plpgsql SET search_path=campus,pg_catalog AS $$
DECLARE ticket event_bookings;
BEGIN
 INSERT INTO event_bookings(event_id,student_id,confirmation_code,booked_at,status)
 VALUES(ev,student,gen_random_uuid()::text,now(),'active') RETURNING * INTO ticket;
 RETURN ticket;
END $$;

CREATE FUNCTION journal(viewer uuid,child uuid) RETURNS SETOF grades LANGUAGE sql STABLE SET search_path=campus,pg_catalog AS $$
 SELECT g.* FROM grades g WHERE g.student_id=child AND
 (viewer=child OR EXISTS(SELECT FROM guardian_students gs WHERE gs.guardian_id=viewer AND gs.student_id=child
 AND gs.verified_at<=now() AND (gs.valid_to IS NULL OR gs.valid_to>current_date)))
$$;

CREATE FUNCTION advance(ver uuid,actor uuid) RETURNS text LANGUAGE plpgsql SET search_path=campus,pg_catalog AS $$
DECLARE v schedule_versions; prev uuid; target text;
BEGIN
 LOCK TABLE lesson_versions,events,teacher_absences,calendar_days,curriculum_items,rooms,study_groups,enrollments,
 teacher_subjects,teachers,subject_room_types,teacher_constraints,bell_slots,lessons,academic_periods IN SHARE MODE;
 SELECT * INTO STRICT v FROM schedule_versions WHERE id=ver FOR UPDATE;
 PERFORM 1 FROM academic_periods WHERE id=v.period_id FOR UPDATE;
 target:=CASE v.status WHEN 'draft' THEN 'review' WHEN 'review' THEN 'approved' WHEN 'approved' THEN 'published' END;
 IF target IS NULL OR NOT EXISTS(SELECT FROM user_roles ur JOIN roles r ON r.id=ur.role_id
 WHERE ur.user_id=actor AND r.code=CASE WHEN target='approved' THEN 'director' ELSE 'dispatcher' END)
 THEN RAISE EXCEPTION 'invalid_transition_or_role'; END IF;
 IF EXISTS(SELECT FROM conflicts(ver)) OR NOT EXISTS(SELECT FROM lesson_versions WHERE version_id=ver)
 THEN RAISE EXCEPTION 'schedule_conflict' USING ERRCODE='P0409'; END IF;
 IF target='published' THEN
 UPDATE schedule_versions SET status='archived' WHERE period_id=v.period_id AND status='published' RETURNING id INTO prev;
 UPDATE schedule_versions SET published_at=now(),published_by_id=actor,snapshot=directory_snapshot() WHERE id=ver;
 WITH diff AS (
 SELECT coalesce(n.lesson_id,o.lesson_id) lid,coalesce(n.day,o.day) dt,n.teacher_id nt,o.teacher_id ot
 FROM (SELECT * FROM lesson_versions WHERE version_id=ver) n FULL JOIN
 (SELECT * FROM lesson_versions WHERE version_id=prev) o USING(lesson_id)
 WHERE (n.day,n.starts_at,n.ends_at,n.teacher_id,n.room_id,n.format,n.status,n.meeting_url)
 IS DISTINCT FROM (o.day,o.starts_at,o.ends_at,o.teacher_id,o.room_id,o.format,o.status,o.meeting_url)),
 affected AS (SELECT d.*,c.group_id,c.subgroup_id FROM diff d JOIN lessons l ON l.id=d.lid JOIN curriculum_items c ON c.id=l.curriculum_item_id),
 pupils AS (SELECT DISTINCT e.student_id,dt FROM affected a JOIN enrollments e USING(group_id)
 WHERE (a.subgroup_id IS NULL OR a.subgroup_id=e.subgroup_id) AND e.valid_from<=dt AND (e.valid_to IS NULL OR e.valid_to>dt)),
 recipients AS (SELECT student_id uid FROM pupils UNION SELECT nt FROM diff UNION SELECT ot FROM diff
 UNION SELECT guardian_id FROM pupils JOIN guardian_students USING(student_id) WHERE verified_at<=now() AND (valid_to IS NULL OR valid_to>dt)
 UNION SELECT curator_id FROM affected JOIN group_curators USING(group_id) WHERE valid_from<=dt AND (valid_to IS NULL OR valid_to>dt)),
 notices AS (INSERT INTO notifications(recipient_id,category,title,body,source_type,source_id)
 SELECT uid,'schedule','Расписание изменилось','Откройте актуальную версию','version',ver FROM recipients WHERE uid IS NOT NULL RETURNING *)
 INSERT INTO notification_outbox(notification_id,endpoint_id,deduplication_key,scheduled_at,state,attempts)
 SELECT n.id,e.id,n.id::text||':'||e.id,now(),CASE WHEN e.channel='test' THEN 'test' ELSE 'pending' END,0
 FROM notices n JOIN notification_endpoints e ON e.user_id=n.recipient_id
 LEFT JOIN notification_preferences p ON p.user_id=e.user_id AND p.channel=e.channel AND p.category=n.category
 WHERE e.verified_at IS NOT NULL AND e.disabled_at IS NULL AND coalesce(p.enabled,true);
 ELSIF target='approved' THEN
 UPDATE schedule_versions SET approved_at=now(),approved_by_id=actor WHERE id=ver;
 END IF;
 UPDATE schedule_versions SET status=target WHERE id=ver;
 INSERT INTO audit_log(actor_id,action,entity_type,entity_id,occurred_at) VALUES(actor,target,'schedule_versions',ver,now());
 RETURN target;
END $$;

CREATE FUNCTION restore_draft(src uuid,actor uuid) RETURNS uuid LANGUAGE plpgsql SET search_path=campus,pg_catalog AS $$
DECLARE p uuid; dest uuid;
BEGIN
 SELECT period_id INTO STRICT p FROM schedule_versions WHERE id=src AND status IN ('published','archived');
 PERFORM 1 FROM academic_periods WHERE id=p FOR UPDATE;
 INSERT INTO schedule_versions(period_id,parent_version_id,version_no,status,author_id,snapshot)
 SELECT p,src,max(version_no)+1,'draft',actor,(SELECT snapshot FROM schedule_versions WHERE id=src) FROM schedule_versions WHERE period_id=p RETURNING id INTO dest;
 INSERT INTO lesson_versions(version_id,lesson_id,teaching_assignment_id,teacher_id,room_id,day,bell_slot_id,starts_at,ends_at,academic_hours,format,status,platform,meeting_url,locked)
 SELECT dest,lesson_id,teaching_assignment_id,teacher_id,room_id,day,bell_slot_id,starts_at,ends_at,academic_hours,format,status,platform,meeting_url,locked FROM lesson_versions WHERE version_id=src;
 RETURN dest;
END $$;

CREATE VIEW api_schedule AS
 SELECT l.lesson_id id,l.department_id "departmentId",l.group_code "group",l.subject title,
 CASE l.format WHEN 'Практика' THEN 'practice' WHEN 'Семинар' THEN 'seminar' WHEN 'Проект' THEN 'project' ELSE 'lecture' END type,
 l.begins "startsAt",l.finishes "endsAt",l.room,l.teacher,l.group_id "groupId",l.subject_id "subjectId",
 l.teacher_id "teacherId",l.room_id "roomId",l.version_id "versionId",l.format,l.status,l.color_key "colorKey",
 l.subgroup_id "subgroupId",l.slot_no "slotNo",ta.teacher_id IS DISTINCT FROM l.teacher_id AS "isReplacement"
 FROM live l LEFT JOIN teaching_assignments ta ON ta.id=l.teaching_assignment_id;
CREATE VIEW api_events AS
 SELECT e.id,e.department_id "departmentId",e.title,e.type,e.starts_at "startsAt",e.ends_at "endsAt",
 coalesce(e.location_text,r.building||'-'||r.number,'Онлайн') venue,coalesce(u.display_name,e.external_speaker) speaker,
 e.capacity,s.free "availableSeats",e.status
 FROM events e JOIN event_seats s USING(id) LEFT JOIN rooms r ON r.id=e.room_id LEFT JOIN users u ON u.id=e.speaker_id;

CREATE FUNCTION draft_only() RETURNS trigger LANGUAGE plpgsql SET search_path=campus,pg_catalog AS $$
BEGIN
 IF TG_OP<>'INSERT' THEN
 PERFORM 1 FROM schedule_versions WHERE id=OLD.version_id AND status='draft' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'immutable version'; END IF;
 END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 PERFORM 1 FROM schedule_versions WHERE id=NEW.version_id AND status='draft' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'immutable version'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER draft_only BEFORE INSERT OR UPDATE OR DELETE ON lesson_versions FOR EACH ROW EXECUTE FUNCTION draft_only();

CREATE FUNCTION recorded_lesson() RETURNS trigger LANGUAGE plpgsql SET search_path=campus,pg_catalog AS $$
BEGIN
 IF NOT EXISTS(SELECT FROM lesson_versions lv JOIN schedule_versions v ON v.id=lv.version_id
 WHERE lv.lesson_id=NEW.lesson_id AND lv.version_id=NEW.version_id AND v.status IN ('published','archived')
 AND lv.status<>'cancelled' AND lv.teacher_id=NEW.actual_teacher_id)
 OR (NEW.substitution_id IS NOT NULL AND NOT EXISTS(SELECT FROM substitutions s WHERE s.id=NEW.substitution_id
 AND s.version_id=NEW.version_id AND s.lesson_id=NEW.lesson_id AND s.substitute_id=NEW.actual_teacher_id))
 THEN RAISE EXCEPTION 'invalid lesson record'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER recorded BEFORE INSERT OR UPDATE ON lesson_records FOR EACH ROW EXECUTE FUNCTION recorded_lesson();
COMMIT;
