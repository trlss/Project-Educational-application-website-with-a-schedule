-- Execute on a fresh fixture. All changes roll back.
BEGIN;
SET LOCAL search_path=campus,pg_catalog;
DO $$
DECLARE
 v uuid:=(SELECT id FROM schedule_versions WHERE status='draft');
 oldv uuid:=(SELECT id FROM schedule_versions WHERE status='published');
 actor uuid:=(SELECT id FROM users WHERE email='d1@example.test');
 boss uuid:=(SELECT id FROM users WHERE email='v1@example.test');
 parent uuid:=(SELECT id FROM users WHERE email='p1@example.test');
 child uuid:=(SELECT id FROM users WHERE email='s1@example.test');
 sibling uuid:=(SELECT id FROM users WHERE email='s2@example.test');
 hall uuid:=(SELECT id FROM rooms WHERE capacity=50 LIMIT 1);
 x timetable; y timetable; restored uuid; baseline int; moved uuid; was time;
BEGIN
 SELECT * INTO STRICT x FROM timetable WHERE version_id=v AND slot_no=2 ORDER BY day DESC,group_code LIMIT 1;
 SELECT * INTO STRICT y FROM timetable WHERE version_id=v AND day=x.day AND slot_no=x.slot_no AND group_id<>x.group_id LIMIT 1;
 UPDATE lesson_versions SET teacher_id=y.teacher_id WHERE id=x.id;
 IF NOT EXISTS(SELECT FROM conflicts(v) WHERE rule='teacher') THEN RAISE EXCEPTION 'teacher conflict missed'; END IF;
 BEGIN
 PERFORM advance(v,actor);
 RAISE EXCEPTION 'invalid schedule accepted';
 EXCEPTION WHEN SQLSTATE 'P0409' THEN NULL; END;
 UPDATE lesson_versions SET teacher_id=x.teacher_id,room_id=hall WHERE id=x.id;
 UPDATE lesson_versions SET room_id=hall WHERE id=y.id;
 UPDATE study_groups SET planned_size=25 WHERE id IN (x.group_id,y.group_id);
 IF EXISTS(SELECT FROM conflicts(v) WHERE rule='room') THEN RAISE EXCEPTION '25+25'; END IF;
 UPDATE study_groups SET planned_size=26 WHERE id=x.group_id;
 IF NOT EXISTS(SELECT FROM conflicts(v) WHERE rule='room') THEN RAISE EXCEPTION '25+26'; END IF;
 UPDATE lesson_versions SET format='Онлайн',room_id=NULL,meeting_url='https://example.test/lesson' WHERE id=x.id;
 IF EXISTS(SELECT FROM conflicts(v) WHERE rule='room') THEN RAISE EXCEPTION 'room still occupied'; END IF;
 UPDATE study_groups SET planned_size=x.planned_size WHERE id IN (x.group_id,y.group_id);
 UPDATE lesson_versions SET format=x.format,room_id=x.room_id,meeting_url=NULL WHERE id=x.id;
 UPDATE lesson_versions SET room_id=y.room_id WHERE id=y.id;
 IF NOT EXISTS(SELECT FROM journal(parent,child)) OR NOT EXISTS(SELECT FROM journal(parent,sibling))
 OR EXISTS(SELECT FROM journal(sibling,child)) THEN RAISE EXCEPTION 'journal visibility'; END IF;
 SELECT count(*) INTO baseline FROM journal(parent,child);
 UPDATE users SET display_name='Новое имя',email='new@example.test',photo_key='test/avatar' WHERE id=child;
 IF (SELECT count(*) FROM journal(parent,child))<>baseline OR NOT EXISTS(SELECT FROM event_bookings WHERE student_id=child) THEN RAISE EXCEPTION 'profile'; END IF;
 SELECT lesson_id INTO STRICT moved FROM schedule_changes WHERE version_id=v;
 SELECT starts_at INTO STRICT was FROM live WHERE lesson_id=moved;
 IF was=(SELECT starts_at FROM lesson_versions WHERE version_id=v AND lesson_id=moved) THEN RAISE EXCEPTION 'draft leak'; END IF;
 PERFORM advance(v,actor);
 PERFORM advance(v,boss);
 PERFORM advance(v,actor);
 IF (SELECT count(*) FROM notifications WHERE source_id=v AND recipient_id=child)<>1
 OR (SELECT starts_at FROM live WHERE lesson_id=moved)=was
 OR NOT EXISTS(SELECT FROM notification_outbox o JOIN notifications n ON n.id=o.notification_id WHERE n.source_id=v AND recipient_id=child)
 THEN RAISE EXCEPTION 'publish'; END IF;
 restored:=restore_draft(oldv,actor);
 IF (SELECT count(*) FROM lesson_versions WHERE version_id=restored)<>(SELECT count(*) FROM live)
 OR EXISTS(SELECT FROM lesson_records WHERE version_id<>oldv)
 OR EXISTS(SELECT FROM live WHERE version_id<>v) THEN RAISE EXCEPTION 'restore'; END IF;
 INSERT INTO import_batches(created_by_id,entity_type,file_name,checksum,state,row_count,totals_json,errors_json)
 SELECT actor,'plan','sample.csv','test-checksum','applied',0,'{}','[]' FROM generate_series(1,2)
 ON CONFLICT(entity_type,checksum) DO NOTHING;
 IF (SELECT count(*) FROM import_batches WHERE checksum='test-checksum')<>1 THEN RAISE EXCEPTION 'duplicate import'; END IF;
END $$;
SELECT 'PASS' AS acceptance;
ROLLBACK;
