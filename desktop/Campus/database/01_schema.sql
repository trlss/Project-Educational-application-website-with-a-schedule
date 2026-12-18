BEGIN;
CREATE SCHEMA campus;
SET LOCAL search_path=campus,pg_catalog;
CREATE FUNCTION touch() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 NEW.updated_at=clock_timestamp();
 NEW.revision=OLD.revision+1;
 RETURN NEW;
END $$;

CREATE TABLE users (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  email text NOT NULL,
  password_hash text,
  display_name text NOT NULL,
  photo_key text,
  city text,
  bio text,
  interests text[] NOT NULL,
  status text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON users FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE roles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL,
  name text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (code)
);
CREATE TRIGGER revision BEFORE UPDATE ON roles FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE user_roles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES users NOT NULL,
  role_id uuid REFERENCES roles NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (user_id,role_id)
);
CREATE TRIGGER revision BEFORE UPDATE ON user_roles FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES users NOT NULL,
  token_hash text NOT NULL,
  expires_at timestamptz NOT NULL,
  revoked_at timestamptz,
  last_seen_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (token_hash)
);
CREATE TRIGGER revision BEFORE UPDATE ON sessions FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE departments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL,
  name text NOT NULL,
  description text NOT NULL,
  color_key text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (code)
);
CREATE TRIGGER revision BEFORE UPDATE ON departments FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE study_groups (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL,
  department_id uuid REFERENCES departments NOT NULL,
  admission_year integer NOT NULL,
  course_year integer NOT NULL,
  planned_size integer NOT NULL,
  active boolean NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (code),
  CHECK (planned_size>0)
);
CREATE TRIGGER revision BEFORE UPDATE ON study_groups FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE subgroups (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id uuid REFERENCES study_groups NOT NULL,
  name text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (group_id,name),
  UNIQUE (id,group_id)
);
CREATE TRIGGER revision BEFORE UPDATE ON subgroups FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE students (
  user_id uuid REFERENCES users PRIMARY KEY,
  student_number text NOT NULL,
  enrolled_on date NOT NULL,
  status text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (student_number)
);
CREATE TRIGGER revision BEFORE UPDATE ON students FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE enrollments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  student_id uuid REFERENCES students NOT NULL,
  group_id uuid REFERENCES study_groups NOT NULL,
  subgroup_id uuid REFERENCES subgroups,
  valid_from date NOT NULL,
  valid_to date,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  CHECK (valid_to IS NULL OR valid_to>valid_from),
  FOREIGN KEY (subgroup_id,group_id) REFERENCES subgroups(id,group_id)
);
CREATE TRIGGER revision BEFORE UPDATE ON enrollments FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE teachers (
  user_id uuid REFERENCES users PRIMARY KEY,
  department_id uuid REFERENCES departments NOT NULL,
  qualification text NOT NULL,
  contract_hours_week integer NOT NULL,
  max_hours_week integer NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  CHECK (contract_hours_week>0),
  CHECK (max_hours_week>0)
);
CREATE TRIGGER revision BEFORE UPDATE ON teachers FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE guardian_students (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  guardian_id uuid REFERENCES users NOT NULL,
  student_id uuid REFERENCES students NOT NULL,
  relationship text NOT NULL,
  verified_at timestamptz,
  valid_to date,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (guardian_id,student_id)
);
CREATE TRIGGER revision BEFORE UPDATE ON guardian_students FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE group_curators (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id uuid REFERENCES study_groups NOT NULL,
  curator_id uuid REFERENCES users NOT NULL,
  valid_from date NOT NULL,
  valid_to date,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (group_id,curator_id,valid_from),
  CHECK (valid_to IS NULL OR valid_to>valid_from)
);
CREATE TRIGGER revision BEFORE UPDATE ON group_curators FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE consents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  subject_id uuid REFERENCES users NOT NULL,
  signed_by_id uuid REFERENCES users NOT NULL,
  purpose text NOT NULL,
  document_version text NOT NULL,
  accepted_at timestamptz NOT NULL,
  revoked_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON consents FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE subjects (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL,
  title text NOT NULL,
  short_title text,
  department_id uuid REFERENCES departments NOT NULL,
  is_difficult boolean NOT NULL,
  prefer_double boolean NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (code)
);
CREATE TRIGGER revision BEFORE UPDATE ON subjects FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE teacher_subjects (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  teacher_id uuid REFERENCES teachers NOT NULL,
  subject_id uuid REFERENCES subjects NOT NULL,
  valid_from date NOT NULL,
  valid_to date,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (teacher_id,subject_id,valid_from),
  CHECK (valid_to IS NULL OR valid_to>valid_from)
);
CREATE TRIGGER revision BEFORE UPDATE ON teacher_subjects FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE teacher_constraints (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  teacher_id uuid REFERENCES teachers NOT NULL,
  weekday integer,
  slot_no integer,
  valid_from date NOT NULL,
  valid_to date,
  kind text NOT NULL,
  hard boolean NOT NULL,
  weight integer,
  reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  CHECK (slot_no>0),
  CHECK (valid_to IS NULL OR valid_to>valid_from)
);
CREATE TRIGGER revision BEFORE UPDATE ON teacher_constraints FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE room_types (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL,
  name text NOT NULL,
  equipment text[] NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (code)
);
CREATE TRIGGER revision BEFORE UPDATE ON room_types FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE rooms (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  building text NOT NULL,
  number text NOT NULL,
  floor integer NOT NULL,
  room_type_id uuid REFERENCES room_types NOT NULL,
  capacity integer NOT NULL,
  max_parallel_groups integer NOT NULL,
  active boolean NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (building,number),
  CHECK (capacity>0),
  CHECK (max_parallel_groups>0)
);
CREATE TRIGGER revision BEFORE UPDATE ON rooms FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE subject_room_types (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  subject_id uuid REFERENCES subjects NOT NULL,
  room_type_id uuid REFERENCES room_types NOT NULL,
  format text,
  priority integer NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON subject_room_types FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE academic_periods (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  parent_id uuid REFERENCES academic_periods,
  kind text NOT NULL,
  title text NOT NULL,
  starts_on date NOT NULL,
  ends_on date NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON academic_periods FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE bell_schedules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  active_from date NOT NULL,
  active_to date,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON bell_schedules FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE bell_slots (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  bell_schedule_id uuid REFERENCES bell_schedules NOT NULL,
  slot_no integer NOT NULL,
  starts_at time NOT NULL,
  ends_at time NOT NULL,
  academic_hours integer NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (bell_schedule_id,slot_no),
  CHECK (slot_no>0),
  CHECK (academic_hours>0),
  CHECK (ends_at>starts_at)
);
CREATE TRIGGER revision BEFORE UPDATE ON bell_slots FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE calendar_days (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  day date NOT NULL,
  group_id uuid REFERENCES study_groups,
  mode text NOT NULL,
  bell_schedule_id uuid REFERENCES bell_schedules,
  reason text,
  transfer_to date,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON calendar_days FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE curriculum_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  period_id uuid REFERENCES academic_periods NOT NULL,
  group_id uuid REFERENCES study_groups NOT NULL,
  subgroup_id uuid REFERENCES subgroups,
  subject_id uuid REFERENCES subjects NOT NULL,
  weekly_hours integer NOT NULL,
  total_hours integer NOT NULL,
  kind text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  CHECK (weekly_hours>0),
  CHECK (total_hours>0),
  FOREIGN KEY (subgroup_id,group_id) REFERENCES subgroups(id,group_id)
);
CREATE TRIGGER revision BEFORE UPDATE ON curriculum_items FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE teaching_assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  curriculum_item_id uuid REFERENCES curriculum_items NOT NULL,
  teacher_id uuid REFERENCES teachers NOT NULL,
  assigned_hours integer NOT NULL,
  format text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  CHECK (assigned_hours>0)
);
CREATE TRIGGER revision BEFORE UPDATE ON teaching_assignments FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE assessments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  curriculum_item_id uuid REFERENCES curriculum_items NOT NULL,
  kind text NOT NULL,
  scheduled_on date NOT NULL,
  room_id uuid REFERENCES rooms,
  examiner_id uuid REFERENCES teachers,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON assessments FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE elective_enrollments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  curriculum_item_id uuid REFERENCES curriculum_items NOT NULL,
  student_id uuid REFERENCES students NOT NULL,
  valid_from date NOT NULL,
  valid_to date,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  CHECK (valid_to IS NULL OR valid_to>valid_from)
);
CREATE TRIGGER revision BEFORE UPDATE ON elective_enrollments FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE schedule_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  period_id uuid REFERENCES academic_periods NOT NULL,
  parent_version_id uuid REFERENCES schedule_versions,
  version_no integer NOT NULL,
  status text NOT NULL,
  author_id uuid REFERENCES users NOT NULL,
  approved_by_id uuid REFERENCES users,
  approved_at timestamptz,
  published_at timestamptz,
  published_by_id uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (period_id,version_no)
);
CREATE TRIGGER revision BEFORE UPDATE ON schedule_versions FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE lessons (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  curriculum_item_id uuid REFERENCES curriculum_items NOT NULL,
  origin_lesson_id uuid REFERENCES lessons,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON lessons FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE lesson_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  version_id uuid REFERENCES schedule_versions NOT NULL,
  lesson_id uuid REFERENCES lessons NOT NULL,
  teaching_assignment_id uuid REFERENCES teaching_assignments,
  teacher_id uuid REFERENCES teachers,
  room_id uuid REFERENCES rooms,
  day date NOT NULL,
  bell_slot_id uuid REFERENCES bell_slots NOT NULL,
  starts_at time NOT NULL,
  ends_at time NOT NULL,
  academic_hours integer NOT NULL,
  format text NOT NULL,
  status text NOT NULL,
  platform text,
  meeting_url text,
  locked boolean NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (version_id,lesson_id),
  CHECK (academic_hours>0),
  CHECK (ends_at>starts_at)
);
CREATE TRIGGER revision BEFORE UPDATE ON lesson_versions FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE schedule_changes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  version_id uuid REFERENCES schedule_versions NOT NULL,
  lesson_id uuid REFERENCES lessons NOT NULL,
  actor_id uuid REFERENCES users NOT NULL,
  action text NOT NULL,
  previous_values jsonb NOT NULL,
  new_values jsonb NOT NULL,
  reason text,
  batch_id uuid,
  changed_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  FOREIGN KEY (version_id,lesson_id) REFERENCES lesson_versions(version_id,lesson_id)
);
CREATE TRIGGER revision BEFORE UPDATE ON schedule_changes FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE audit_log (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id uuid REFERENCES users NOT NULL,
  action text NOT NULL,
  entity_type text NOT NULL,
  entity_id uuid NOT NULL,
  before_json jsonb,
  after_json jsonb,
  occurred_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON audit_log FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE teacher_absences (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  teacher_id uuid REFERENCES teachers NOT NULL,
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL,
  reason text NOT NULL,
  created_by_id uuid REFERENCES users NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  CHECK (ends_at>starts_at)
);
CREATE TRIGGER revision BEFORE UPDATE ON teacher_absences FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE teacher_presence (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  teacher_id uuid REFERENCES teachers NOT NULL,
  building text NOT NULL,
  observed_at timestamptz NOT NULL,
  expires_at timestamptz NOT NULL,
  status text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON teacher_presence FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE substitutions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  version_id uuid REFERENCES schedule_versions NOT NULL,
  lesson_id uuid REFERENCES lessons NOT NULL,
  absence_id uuid REFERENCES teacher_absences,
  original_teacher_id uuid REFERENCES teachers NOT NULL,
  substitute_id uuid REFERENCES teachers,
  alternate_subject_id uuid REFERENCES subjects,
  action text NOT NULL,
  agreed_at timestamptz,
  assigned_by_id uuid REFERENCES users NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  FOREIGN KEY (version_id,lesson_id) REFERENCES lesson_versions(version_id,lesson_id)
);
CREATE TRIGGER revision BEFORE UPDATE ON substitutions FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE scheduling_rules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  period_id uuid REFERENCES academic_periods NOT NULL,
  group_id uuid REFERENCES study_groups,
  rule_code text NOT NULL,
  hard boolean NOT NULL,
  weight integer NOT NULL,
  parameters_json jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON scheduling_rules FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE generation_runs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  input_version_id uuid REFERENCES schedule_versions NOT NULL,
  output_version_id uuid REFERENCES schedule_versions,
  initiated_by_id uuid REFERENCES users NOT NULL,
  scope_json jsonb NOT NULL,
  rules_snapshot jsonb NOT NULL,
  status text NOT NULL,
  score_before integer NOT NULL,
  score_after integer NOT NULL,
  started_at timestamptz NOT NULL,
  finished_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON generation_runs FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE schedule_issues (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  version_id uuid REFERENCES schedule_versions NOT NULL,
  run_id uuid REFERENCES generation_runs,
  lesson_id uuid REFERENCES lessons,
  conflicting_lesson_id uuid REFERENCES lessons,
  rule_code text NOT NULL,
  severity text NOT NULL,
  weight integer,
  message text NOT NULL,
  state text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON schedule_issues FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE lesson_records (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  lesson_id uuid REFERENCES lessons NOT NULL,
  version_id uuid REFERENCES schedule_versions NOT NULL,
  actual_teacher_id uuid REFERENCES teachers NOT NULL,
  actual_subject_id uuid REFERENCES subjects NOT NULL,
  actual_hours integer NOT NULL,
  topic text NOT NULL,
  conducted_at timestamptz NOT NULL,
  recorded_by_id uuid REFERENCES users NOT NULL,
  substitution_id uuid REFERENCES substitutions,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (lesson_id),
  CHECK (actual_hours>0),
  FOREIGN KEY (version_id,lesson_id) REFERENCES lesson_versions(version_id,lesson_id)
);
CREATE TRIGGER revision BEFORE UPDATE ON lesson_records FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE attendance (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  lesson_record_id uuid REFERENCES lesson_records NOT NULL,
  student_id uuid REFERENCES students NOT NULL,
  status text NOT NULL,
  comment text,
  marked_by_id uuid REFERENCES users NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (lesson_record_id,student_id)
);
CREATE TRIGGER revision BEFORE UPDATE ON attendance FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE grades (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  lesson_record_id uuid REFERENCES lesson_records,
  assessment_id uuid REFERENCES assessments,
  assignment_id uuid,
  student_id uuid REFERENCES students NOT NULL,
  value text NOT NULL,
  category text NOT NULL,
  comment text,
  graded_by_id uuid REFERENCES users NOT NULL,
  graded_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON grades FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  author_id uuid REFERENCES users NOT NULL,
  group_id uuid REFERENCES study_groups NOT NULL,
  subgroup_id uuid REFERENCES subgroups,
  subject_id uuid REFERENCES subjects,
  lesson_id uuid REFERENCES lessons,
  title text NOT NULL,
  details text NOT NULL,
  due_at timestamptz NOT NULL,
  status text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  FOREIGN KEY (subgroup_id,group_id) REFERENCES subgroups(id,group_id)
);
CREATE TRIGGER revision BEFORE UPDATE ON assignments FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE assignment_submissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  assignment_id uuid REFERENCES assignments NOT NULL,
  student_id uuid REFERENCES students NOT NULL,
  submitted_at timestamptz NOT NULL,
  attempt integer NOT NULL,
  answer text,
  file_key text,
  status text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (assignment_id,student_id,attempt),
  CHECK (attempt>0)
);
CREATE TRIGGER revision BEFORE UPDATE ON assignment_submissions FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  type text NOT NULL,
  department_id uuid REFERENCES departments NOT NULL,
  organizer_id uuid REFERENCES users NOT NULL,
  speaker_id uuid REFERENCES users,
  external_speaker text,
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL,
  room_id uuid REFERENCES rooms,
  location_text text,
  meeting_url text,
  capacity integer NOT NULL,
  description text NOT NULL,
  outcomes text[] NOT NULL,
  audience text[] NOT NULL,
  status text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  CHECK (capacity>0),
  CHECK (ends_at>starts_at)
);
CREATE TRIGGER revision BEFORE UPDATE ON events FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE event_bookings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id uuid REFERENCES events NOT NULL,
  student_id uuid REFERENCES students NOT NULL,
  confirmation_code text NOT NULL,
  booked_at timestamptz NOT NULL,
  status text NOT NULL,
  cancelled_at timestamptz,
  remind_before_minutes integer,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (confirmation_code)
);
CREATE TRIGGER revision BEFORE UPDATE ON event_bookings FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  recipient_id uuid REFERENCES users NOT NULL,
  category text NOT NULL,
  title text NOT NULL,
  body text NOT NULL,
  source_type text,
  source_id uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  read_at timestamptz,
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON notifications FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE notification_preferences (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES users NOT NULL,
  category text NOT NULL,
  channel text NOT NULL,
  enabled boolean NOT NULL,
  lead_minutes integer,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (user_id,category,channel)
);
CREATE TRIGGER revision BEFORE UPDATE ON notification_preferences FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  sender_id uuid REFERENCES users NOT NULL,
  recipient_id uuid REFERENCES users NOT NULL,
  group_id uuid REFERENCES study_groups NOT NULL,
  body text NOT NULL,
  sent_at timestamptz NOT NULL,
  read_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON messages FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE notification_endpoints (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES users NOT NULL,
  channel text NOT NULL,
  endpoint text NOT NULL,
  verified_at timestamptz,
  disabled_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1
);
CREATE TRIGGER revision BEFORE UPDATE ON notification_endpoints FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE notification_outbox (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  notification_id uuid REFERENCES notifications NOT NULL,
  endpoint_id uuid REFERENCES notification_endpoints NOT NULL,
  deduplication_key text NOT NULL,
  scheduled_at timestamptz NOT NULL,
  state text NOT NULL,
  attempts integer NOT NULL,
  next_attempt_at timestamptz,
  sent_at timestamptz,
  last_error text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (deduplication_key)
);
CREATE TRIGGER revision BEFORE UPDATE ON notification_outbox FOR EACH ROW EXECUTE FUNCTION touch();

CREATE TABLE import_batches (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_by_id uuid REFERENCES users NOT NULL,
  entity_type text NOT NULL,
  file_name text NOT NULL,
  checksum text NOT NULL,
  state text NOT NULL,
  row_count integer NOT NULL,
  totals_json jsonb NOT NULL,
  errors_json jsonb NOT NULL,
  applied_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revision bigint NOT NULL DEFAULT 1,
  UNIQUE (entity_type,checksum)
);
CREATE TRIGGER revision BEFORE UPDATE ON import_batches FOR EACH ROW EXECUTE FUNCTION touch();

ALTER TABLE grades ADD FOREIGN KEY (assignment_id) REFERENCES assignments;
ALTER TABLE academic_periods ADD CHECK(ends_on>=starts_on);
ALTER TABLE schedule_versions ADD CHECK(status IN ('draft','review','approved','published','archived')), ADD COLUMN snapshot jsonb;
ALTER TABLE lesson_versions ADD CHECK(format<>'Онлайн' OR (room_id IS NULL AND meeting_url IS NOT NULL AND meeting_url LIKE 'https://_%'));
ALTER TABLE grades ADD CHECK(num_nonnulls(lesson_record_id,assessment_id,assignment_id)=1),
 ADD CHECK(value IN ('2','3','4','5','зачёт','незачёт'));
ALTER TABLE attendance ADD CHECK(status IN ('present','absent','excused','late'));
ALTER TABLE event_bookings ADD CHECK(status IN ('active','cancelled'));
CREATE UNIQUE INDEX email_ci ON users(lower(email));
CREATE UNIQUE INDEX active_version ON schedule_versions(period_id) WHERE status='published';
CREATE UNIQUE INDEX active_ticket ON event_bookings(event_id,student_id) WHERE status='active';
CREATE UNIQUE INDEX calendar_key ON calendar_days(day,group_id) NULLS NOT DISTINCT;
CREATE UNIQUE INDEX item_key ON curriculum_items(group_id,period_id,subgroup_id,subject_id) NULLS NOT DISTINCT;
CREATE INDEX ON lesson_versions(version_id,day,teacher_id);
CREATE INDEX ON lesson_versions(version_id,day,room_id);
CREATE INDEX ON lesson_versions(lesson_id);
CREATE INDEX ON lessons(curriculum_item_id);
CREATE INDEX ON enrollments(student_id,valid_from);
CREATE INDEX ON enrollments(group_id,valid_from);
CREATE INDEX ON notifications(recipient_id,created_at);
CREATE INDEX ON grades(student_id,graded_at);
CREATE INDEX ON events(starts_at,department_id);
CREATE INDEX ON event_bookings(student_id);
CREATE INDEX ON attendance(student_id);
COMMIT;
