BEGIN;
SET LOCAL search_path=campus,pg_catalog;
CREATE OR REPLACE FUNCTION api_advance(actor uuid, target text, items jsonb) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path=campus,pg_catalog AS $$
DECLARE v schedule_versions; total integer;
BEGIN
 SELECT sv.* INTO STRICT v FROM schedule_versions sv JOIN schedule_versions published
 ON published.period_id=sv.period_id AND published.status='published'
 WHERE sv.status IN ('draft','review','approved') ORDER BY sv.version_no DESC LIMIT 1 FOR UPDATE OF sv;
 IF target='draft' AND v.status IN ('review','approved') THEN
   IF NOT EXISTS(SELECT FROM user_roles ur JOIN roles r ON ur.role_id=r.id WHERE ur.user_id=actor AND r.code IN ('director','dispatcher')) THEN
     RAISE EXCEPTION 'forbidden' USING ERRCODE='P0409';
   END IF;
   UPDATE schedule_versions SET status='draft',approved_by_id=NULL,approved_at=NULL WHERE id=v.id;
   RETURN;
 END IF;
 IF target='review' AND v.status='draft' THEN
   DELETE FROM lesson_versions WHERE version_id=v.id AND lesson_id NOT IN (SELECT (e->>'id')::uuid FROM jsonb_array_elements(items) e);
   INSERT INTO lessons(id,curriculum_item_id)
   SELECT (j->>'id')::uuid,c.id FROM jsonb_array_elements(items) j
   JOIN study_groups g ON g.code=j->>'group' JOIN subjects s ON s.title=j->>'subject'
   JOIN curriculum_items c ON c.group_id=g.id AND c.subject_id=s.id AND c.period_id=v.period_id
   LEFT JOIN subgroups sg ON sg.id=c.subgroup_id
   WHERE coalesce(sg.name,'')=coalesce(j->>'subgroup','') ON CONFLICT(id) DO NOTHING;
   INSERT INTO lesson_versions(version_id,lesson_id,teaching_assignment_id,teacher_id,room_id,day,bell_slot_id,
     starts_at,ends_at,academic_hours,format,status,meeting_url,locked)
   SELECT v.id,l.id,ta.id,u.id,r.id,dt.day,b.id,b.starts_at,b.ends_at,b.academic_hours,j->>'format',
     CASE WHEN j->>'format'='Отмена' THEN 'cancelled' ELSE 'scheduled' END,nullif(j->>'link',''),(j->>'locked')::bool
   FROM jsonb_array_elements(items) j
   CROSS JOIN LATERAL (SELECT (j->>'day')::date AS day) dt
   JOIN lessons l ON l.id=(j->>'id')::uuid
   JOIN curriculum_items c ON c.id=l.curriculum_item_id AND c.period_id=v.period_id
   JOIN subjects s ON s.id=c.subject_id AND s.title=j->>'subject'
   JOIN study_groups g ON g.id=c.group_id AND g.code=j->>'group'
   JOIN teaching_assignments ta ON ta.curriculum_item_id=c.id
   JOIN calendar_days cd ON cd.day=dt.day AND cd.group_id IS NULL
   JOIN bell_slots b ON b.bell_schedule_id=cd.bell_schedule_id AND b.slot_no=(j->>'slot')::int
   LEFT JOIN users u ON u.display_name=j->>'teacher'
   LEFT JOIN rooms r ON r.number=j->>'room'
   ON CONFLICT(version_id,lesson_id) DO UPDATE SET teacher_id=excluded.teacher_id,room_id=excluded.room_id,
   day=excluded.day,bell_slot_id=excluded.bell_slot_id,starts_at=excluded.starts_at,ends_at=excluded.ends_at,
   format=excluded.format,status=excluded.status,meeting_url=excluded.meeting_url,locked=excluded.locked;
   GET DIAGNOSTICS total=ROW_COUNT;
   IF total<>jsonb_array_length(items) THEN RAISE EXCEPTION 'unmatched directory' USING ERRCODE='P0409'; END IF;
 END IF;
 IF advance(v.id,actor)<>target THEN RAISE EXCEPTION 'wrong transition' USING ERRCODE='P0409'; END IF;
 IF target='published' THEN
    INSERT INTO schedule_versions(period_id,parent_version_id,version_no,status,author_id)
    VALUES(v.period_id,v.id,v.version_no+1,'draft',actor);
 END IF;
END $$;
REVOKE ALL ON FUNCTION api_advance(uuid,text,jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION api_advance(uuid,text,jsonb) TO campus_web;
COMMIT;
