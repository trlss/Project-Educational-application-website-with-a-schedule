BEGIN;
SET LOCAL search_path=campus,pg_catalog;
CREATE TABLE IF NOT EXISTS mobile_grade_changes (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 lesson uuid NOT NULL, student uuid NOT NULL, actor uuid,
 changed_at timestamptz NOT NULL DEFAULT clock_timestamp(), before_mark text, after_mark text
);
CREATE INDEX IF NOT EXISTS mobile_history_idx ON mobile_grade_changes(student, changed_at DESC);
CREATE INDEX IF NOT EXISTS mobile_history_lesson_idx ON mobile_grade_changes(lesson, changed_at DESC);
GRANT SELECT ON mobile_grade_changes TO campus_web;
CREATE OR REPLACE FUNCTION mobile_grade_log() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,campus AS $$
BEGIN
 IF TG_OP='UPDATE' AND NEW.value IS NOT DISTINCT FROM OLD.value THEN RETURN NULL; END IF;
 INSERT INTO campus.mobile_grade_changes(lesson,student,actor,before_mark,after_mark)
 SELECT lesson_id,coalesce(NEW.student_id,OLD.student_id),nullif(current_setting('campus.actor',true),'')::uuid,OLD.value,NEW.value
 FROM campus.lesson_records WHERE id=coalesce(NEW.lesson_record_id,OLD.lesson_record_id);
 RETURN NULL;
END $$;
DROP TRIGGER IF EXISTS mobile_grade_log ON grades;
CREATE TRIGGER mobile_grade_log AFTER INSERT OR UPDATE OR DELETE ON grades FOR EACH ROW EXECUTE FUNCTION mobile_grade_log();
CREATE OR REPLACE FUNCTION mobile_notice() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 PERFORM pg_notify('jornal_mobile', NEW.recipient_id::text);
 RETURN NULL;
END $$;
DROP TRIGGER IF EXISTS mobile_notice ON notifications;
CREATE TRIGGER mobile_notice AFTER INSERT ON notifications FOR EACH ROW EXECUTE FUNCTION mobile_notice();
COMMIT;
