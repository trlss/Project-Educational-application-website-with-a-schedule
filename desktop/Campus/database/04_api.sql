BEGIN;
SET LOCAL search_path=campus,pg_catalog;
ALTER TABLE assignments ADD COLUMN max_points int NOT NULL DEFAULT 5 CHECK(max_points between 1 and 100),
 ADD COLUMN attachment_key text NOT NULL DEFAULT '', ADD COLUMN attachment_name text NOT NULL DEFAULT '',
 ADD COLUMN subject_label text;
ALTER TABLE assignment_submissions ADD COLUMN points int, ADD COLUMN feedback text NOT NULL DEFAULT '';
ALTER TABLE attendance ADD COLUMN note text NOT NULL DEFAULT '';
CREATE TABLE api_files(id uuid primary key default gen_random_uuid(), owner_id uuid references users, content bytea not null);
CREATE TABLE api_settings(user_id uuid primary key references users, options jsonb not null);
CREATE TABLE api_workspace(id int primary key check(id=1), revision bigint not null, planning jsonb);
INSERT INTO api_workspace VALUES(1,1,null);
CREATE VIEW api_people AS
SELECT u.id,u.email,u.display_name name,u.photo_key photo,u.bio,u.city,array_to_string(u.interests,', ') interests,
r.code role_code,r.name role,g.code cohort,g.department_id,sg.name subgroup,child.email child
FROM users u join user_roles ur on ur.user_id=u.id join roles r on ur.role_id=r.id and r.code<>'curator'
left join lateral (select student_id from guardian_students where guardian_id=u.id and valid_to is null and verified_at is not null order by student_id limit 1) family on true
left join users child on child.id=family.student_id
left join enrollments en on en.student_id=coalesce(child.id,u.id) and en.valid_to is null
left join study_groups g on en.group_id=g.id left join subgroups sg on sg.id=en.subgroup_id
where u.status='active';
CREATE INDEX api_marks ON attendance(student_id,lesson_record_id);
CREATE INDEX api_grades ON grades(student_id,lesson_record_id);
CREATE INDEX api_notices ON notifications(recipient_id);
GRANT USAGE ON SCHEMA campus TO campus_web;
GRANT SELECT ON ALL TABLES IN SCHEMA campus TO campus_web;
GRANT UPDATE(display_name,email,bio,city,interests,photo_key) ON users TO campus_web;
GRANT INSERT,UPDATE,DELETE ON sessions,assignments,assignment_submissions,attendance,grades,lesson_records,
 event_bookings,api_settings,notifications TO campus_web;
GRANT INSERT ON events,api_files TO campus_web;
-- reserve_seat locks the event row with SELECT FOR UPDATE.
GRANT UPDATE(updated_at) ON events TO campus_web;
GRANT UPDATE ON api_workspace TO campus_web;
COMMIT;
