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

BEGIN;
ALTER TABLE campus.event_bookings DISABLE TRIGGER reserve;
ALTER TABLE campus.lesson_versions DISABLE TRIGGER draft_only;
SET LOCAL search_path=campus,pg_catalog;
SET LOCAL TIME ZONE 'Europe/Moscow';
INSERT INTO users (id,email,password_hash,display_name,photo_key,city,bio,interests,status) VALUES
('d28d28f2-3ddd-b840-9604-56d6c984421c','d1@example.test','scrypt$16384$8$1$98db06b2a9a3bc784ae484585ed6c517$2442e99e8679d6fe52c00447697ddd04205dcb00a0bca0888ed5c02d9f53b357','Антон Волков',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('d5389093-b0c5-338e-9cdf-d29d42602f02','v1@example.test','scrypt$16384$8$1$f5475283a3055050f7de5f0ae1f501d4$6193f99e5e0c2e9015672ce7af5cd8a1eef9d7332f6ecf0c3847b7768b4d112e','Мария Лебедева',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('33d48191-d6cf-964e-71f8-66e845d59590','t1@example.test','scrypt$16384$8$1$64a5125f8f2cae102685bf912508d786$24e81c17398fb6baf506887cb3d9baa4cefe3047374557e13d84e22022b2f9f3','Ирина Романова',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('c30d1600-4923-2c99-6a25-c11612ad0faa','t2@example.test','scrypt$16384$8$1$8347aa707528a5ab196b937ce97583ff$3ec3a5df36aaea0bbf7f3deb43951ecf8da198fc4d956bb5c19ad6b760fe6421','Елена Соколова',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('db41113e-95f9-2f72-2020-418caefd434d','t3@example.test',NULL,'Олег Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('76cadce8-e71a-a459-67d0-bc9fcf887d99','t4@example.test',NULL,'Максим Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','t5@example.test',NULL,'Антон Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('869561a4-d3cb-2ead-e29a-2dfbb03893f2','t6@example.test',NULL,'Иван Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('304a88f9-dad8-d604-f26b-654f79f86412','s1@example.test','scrypt$16384$8$1$b709ae921e5c1ded8dea8628248da3fe$907738a1299750675ab29d14e2a98cebfe45a85af457b85aa95908110b3c5c5e','Даша Ковалёва',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('cbd06c5a-dbde-306d-8081-89e1ee42e779','s2@example.test','scrypt$16384$8$1$51237f879d41fc67b20ab3f82cd50ba2$2c590f5adaf80d24dcbaf3aeadfde1267931fa178d03d90c740fed7b029b9391','Олег Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('205e1e0b-cd95-3fed-5d8e-851c97647e7e','s3@example.test',NULL,'Олег Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('4aa2350e-257f-15dd-f543-66ec025f3aec','s4@example.test',NULL,'Максим Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','s5@example.test',NULL,'Антон Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('fab9de72-61b4-45f3-17c8-c8eee68708e9','s6@example.test',NULL,'Иван Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','s7@example.test',NULL,'Семён Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','s8@example.test',NULL,'Павел Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('37b829f3-24bb-21ba-3620-7549075e28dc','s9@example.test',NULL,'Тимур Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('dc2e565b-7e63-242f-00cd-240e47448419','s10@example.test',NULL,'Михаил Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('32119274-977e-034f-a735-e03c616e926b','s11@example.test',NULL,'Никита Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','s12@example.test',NULL,'Матвей Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('7cd8d181-d10b-b031-9240-a21cd056ffeb','s13@example.test',NULL,'Илья Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('5effaba2-f93c-3637-121b-7f58ae205249','s14@example.test',NULL,'Роман Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('d90f79a8-c0ae-8267-ec24-72bd3c01c297','s15@example.test',NULL,'Юрий Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('59205ff8-fc38-e46f-568c-04bd038c2084','s16@example.test',NULL,'Пётр Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('db666e5d-83b5-7b3c-622b-158bba571ab5','s17@example.test',NULL,'Ярослав Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','s18@example.test',NULL,'Данил Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('4a3f976e-ea62-1e61-8bce-bac215b29ba8','s19@example.test',NULL,'Артур Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('a7f47d34-d61f-60f3-5f4a-b265473cc408','s20@example.test',NULL,'Лев Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('f25078c6-3dad-48f9-7178-c11c6f1192db','s21@example.test',NULL,'Алексей Петров',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('7d135216-a78f-412b-9867-ac863bbd3ea6','s22@example.test',NULL,'Денис Петров',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('ed3046eb-621d-cda8-7474-836b6902e59a','s23@example.test',NULL,'Олег Петров',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('84171aff-45de-93cd-d5f1-83c61fac0e76','s24@example.test',NULL,'Максим Петров',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','s25@example.test',NULL,'Антон Петров',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('d3e52e71-c8a0-72be-6650-c5616803dc4a','s26@example.test',NULL,'Иван Петров',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('f20375a1-3689-9bb6-b0f3-3d48a936ea67','s27@example.test',NULL,'Семён Петров',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('58330a8b-ac0e-71b5-d02b-39b492fd304d','s28@example.test',NULL,'Павел Петров',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('054670d1-1eb0-e656-d868-81f109b034bf','s29@example.test',NULL,'Тимур Петров',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('bcae6441-42bf-a873-cdbc-267de3858607','s30@example.test',NULL,'Михаил Петров',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('0f194d5d-7f89-f3dd-7ac6-a3aad1642b83','p1@example.test','scrypt$16384$8$1$bda7db98c69372ab918f633ddde9f143$ed894ef874086460bcb6f56a9692aa1f2d6e89bced0a0f6b03bec8bb69ec89e5','Вера Ковалёва',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('0491b0b7-f0ab-a75f-b69c-f90db776aa23','p2@example.test','scrypt$16384$8$1$c2f3252441fe8821b8254dbbd5fc3c5f$91595268c9ef51dcbbd898ccd235ee20b97bf68674f180bd989547c62314fa64','Денис Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('0902e5b9-74c2-3ba8-b6e5-4bddb0ff434e','p3@example.test',NULL,'Олег Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('d6b6ee81-d98d-dbba-70e1-d13f2963fcb6','p4@example.test',NULL,'Максим Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active'),
('08f1a771-bcbc-5c06-5cbd-af9dc0d4572f','p5@example.test',NULL,'Антон Смирнов',NULL,'Москва','Учебный профиль','{Музыка,Спорт}','active');
INSERT INTO roles (id,code,name) VALUES
('1a504bb1-909f-38c5-3256-b5a9272688bb','student','Студент'),
('bbf28c42-a21d-eaa0-2171-6f34bfe7c03b','teacher','Преподаватель'),
('b0d0616b-62c8-5042-27f0-3426d2619b9a','parent','Родитель'),
('868de04a-0a01-da31-0d29-84784af72d76','curator','Куратор'),
('6fd3b698-a2bc-0470-0fb1-c479e0aa6601','dispatcher','Диспетчер'),
('ecfdefe4-3730-94c0-7598-b74bf419bf7a','director','Завуч');
INSERT INTO user_roles (id,user_id,role_id) VALUES
('26f0f522-2e88-bea0-4cd6-568b06aff010','d28d28f2-3ddd-b840-9604-56d6c984421c','6fd3b698-a2bc-0470-0fb1-c479e0aa6601'),
('1d6e37ac-bf40-aa26-8074-f800ce1c1dde','d5389093-b0c5-338e-9cdf-d29d42602f02','ecfdefe4-3730-94c0-7598-b74bf419bf7a'),
('e98f283c-c8b9-816e-d707-27e571a0ec4e','33d48191-d6cf-964e-71f8-66e845d59590','bbf28c42-a21d-eaa0-2171-6f34bfe7c03b'),
('5146c139-29d0-20b9-5a41-c0e1a9a7ef6d','c30d1600-4923-2c99-6a25-c11612ad0faa','bbf28c42-a21d-eaa0-2171-6f34bfe7c03b'),
('ce2ebc14-9c16-f2db-224d-d953c206d529','db41113e-95f9-2f72-2020-418caefd434d','bbf28c42-a21d-eaa0-2171-6f34bfe7c03b'),
('f5668060-585f-71cc-aaed-877bae0ea790','76cadce8-e71a-a459-67d0-bc9fcf887d99','bbf28c42-a21d-eaa0-2171-6f34bfe7c03b'),
('8ed59a1d-a6f0-5d2d-bc0d-c079c8cf93a4','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','bbf28c42-a21d-eaa0-2171-6f34bfe7c03b'),
('d33da626-c9ee-7f84-d703-5e506db32011','869561a4-d3cb-2ead-e29a-2dfbb03893f2','bbf28c42-a21d-eaa0-2171-6f34bfe7c03b'),
('1ffe9b9a-b67e-0278-5d4e-68d978e19cc3','33d48191-d6cf-964e-71f8-66e845d59590','868de04a-0a01-da31-0d29-84784af72d76'),
('4e57510f-9ab2-2d48-abc6-02d2ca367a16','c30d1600-4923-2c99-6a25-c11612ad0faa','868de04a-0a01-da31-0d29-84784af72d76'),
('dd269ba5-434a-f2fb-910b-1b977b2850a0','db41113e-95f9-2f72-2020-418caefd434d','868de04a-0a01-da31-0d29-84784af72d76'),
('2b275a27-f3d6-0211-cb11-595ce753e445','304a88f9-dad8-d604-f26b-654f79f86412','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('65d24b41-d47f-e718-2ca0-a4f123e1718a','cbd06c5a-dbde-306d-8081-89e1ee42e779','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('1e03d3e0-5764-aa36-4e7b-14639e7531c9','205e1e0b-cd95-3fed-5d8e-851c97647e7e','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('38d1c54e-5e62-167d-a8bf-303a41b3154c','4aa2350e-257f-15dd-f543-66ec025f3aec','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('64e7d99b-032a-5fe9-f1ca-777071dee13c','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('16066b11-8820-1026-3955-136bb468a2c8','fab9de72-61b4-45f3-17c8-c8eee68708e9','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('590af9a4-c5da-f409-fdc1-0ec01da35897','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('b0862c82-0da4-c127-4cd0-8c9c08ea1fdf','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('2ce5ae83-de97-2e42-9e77-32a144c847d2','37b829f3-24bb-21ba-3620-7549075e28dc','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('7ca25d00-2f02-cdfd-9625-2962e7fd0b7c','dc2e565b-7e63-242f-00cd-240e47448419','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('a972eb0f-31ea-61c6-cba2-8e3e496d9d35','32119274-977e-034f-a735-e03c616e926b','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('3e47fdac-0482-5e8e-aad2-bc46bfa364aa','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('dee04c1c-47a5-d8a2-18c9-c6b7a414e9a7','7cd8d181-d10b-b031-9240-a21cd056ffeb','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('ceb45faa-43dd-35fb-7409-58b10e112abb','5effaba2-f93c-3637-121b-7f58ae205249','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('549ea3ec-9c8c-a4c2-dbad-846bc8f23885','d90f79a8-c0ae-8267-ec24-72bd3c01c297','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('729e244d-2197-6a00-3e44-55925382bb60','59205ff8-fc38-e46f-568c-04bd038c2084','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('40fea085-6ca0-0754-5852-1c81b15392a8','db666e5d-83b5-7b3c-622b-158bba571ab5','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('1d8e7dcc-4234-c75c-e2d3-9b9ffb85cbab','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('3f1d1807-598e-2e72-6836-e58508bc43e8','4a3f976e-ea62-1e61-8bce-bac215b29ba8','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('e62cba21-5492-c9a0-7f8a-6a8fc131dbf2','a7f47d34-d61f-60f3-5f4a-b265473cc408','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('6e0dcfef-76eb-03e7-d58c-d684c960cd8b','f25078c6-3dad-48f9-7178-c11c6f1192db','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('3e5af6b5-529f-904f-7ac6-b69dc171e08e','7d135216-a78f-412b-9867-ac863bbd3ea6','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('1ddd8626-d14a-6b09-b183-b31461f1198c','ed3046eb-621d-cda8-7474-836b6902e59a','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('0d044632-7681-74e5-1d4d-562bf6652e9b','84171aff-45de-93cd-d5f1-83c61fac0e76','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('33dc80e6-9a36-3b8b-e7b2-c2e22a78952b','bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('751c4125-8101-315f-3193-a8d74b66420b','d3e52e71-c8a0-72be-6650-c5616803dc4a','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('42002d8d-3b4b-6795-9379-1fc4d3407951','f20375a1-3689-9bb6-b0f3-3d48a936ea67','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('0223320c-ef76-9e99-57c3-6b502441f122','58330a8b-ac0e-71b5-d02b-39b492fd304d','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('c4899cfd-ccb0-6251-c173-de484e7ea3fd','054670d1-1eb0-e656-d868-81f109b034bf','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('280714b5-d0aa-8651-6f8f-8af9a3839646','bcae6441-42bf-a873-cdbc-267de3858607','1a504bb1-909f-38c5-3256-b5a9272688bb'),
('529a7a85-2c9b-099a-7ba9-765d6e30c411','0f194d5d-7f89-f3dd-7ac6-a3aad1642b83','b0d0616b-62c8-5042-27f0-3426d2619b9a'),
('3e15d040-45ea-4ae4-478f-8d2afac860dc','0491b0b7-f0ab-a75f-b69c-f90db776aa23','b0d0616b-62c8-5042-27f0-3426d2619b9a'),
('d1e64500-5b7b-17ee-64f6-85bf3bd5de63','0902e5b9-74c2-3ba8-b6e5-4bddb0ff434e','b0d0616b-62c8-5042-27f0-3426d2619b9a'),
('92e6086c-dc97-93f3-1c7f-be071ae0a8a6','d6b6ee81-d98d-dbba-70e1-d13f2963fcb6','b0d0616b-62c8-5042-27f0-3426d2619b9a'),
('4d8ff0f9-988b-3e04-18d5-fc7cc981fff6','08f1a771-bcbc-5c06-5cbd-af9dc0d4572f','b0d0616b-62c8-5042-27f0-3426d2619b9a');
INSERT INTO departments (id,code,name,description,color_key) VALUES
('e98d9a5b-b4e0-8bef-a788-2aad3ff8184c','DI','Дизайн','Отделение Дизайн','design'),
('1b756d8c-665e-c5cd-52fb-3a4eafaa09a2','IT','IT и разработка','Отделение IT и разработка','it'),
('050ad3c0-d994-693e-1784-1791823e5279','MR','Маркетинг','Отделение Маркетинг','marketing');
INSERT INTO study_groups (id,code,department_id,admission_year,course_year,planned_size,active) VALUES
('ce9102fd-d507-551b-16dc-5ec097b68408','ДИ-31','e98d9a5b-b4e0-8bef-a788-2aad3ff8184c',2024,3,10,true),
('c3ba624a-3180-bbc2-2bcc-01342aae446a','ИТ-21','1b756d8c-665e-c5cd-52fb-3a4eafaa09a2',2025,2,10,true),
('59547914-e76e-bc9a-20e2-1a5371c05b85','МР-11','050ad3c0-d994-693e-1784-1791823e5279',2026,1,10,true);
INSERT INTO subgroups (id,group_id,name) VALUES
('6adf1ffc-9e7c-c190-466a-f3e8ac9360b9','ce9102fd-d507-551b-16dc-5ec097b68408','А'),
('a6f3e092-423b-18e3-a631-5c8da8d19755','ce9102fd-d507-551b-16dc-5ec097b68408','Б'),
('aa12d559-74d3-3e07-a92a-5613970a54f6','c3ba624a-3180-bbc2-2bcc-01342aae446a','А'),
('2d29f4a4-68f4-9ddf-b917-a119d9c9da22','c3ba624a-3180-bbc2-2bcc-01342aae446a','Б'),
('4c063d37-3fc9-1c12-a0a2-e47cc9cb11f4','59547914-e76e-bc9a-20e2-1a5371c05b85','А'),
('225bf9cf-5d86-a9ad-28a4-dcb39b2c7f01','59547914-e76e-bc9a-20e2-1a5371c05b85','Б');
INSERT INTO students (user_id,student_number,enrolled_on,status) VALUES
('304a88f9-dad8-d604-f26b-654f79f86412','ST-1000','2026-12-07','active'),
('cbd06c5a-dbde-306d-8081-89e1ee42e779','ST-1001','2026-12-07','active'),
('205e1e0b-cd95-3fed-5d8e-851c97647e7e','ST-1002','2026-12-07','active'),
('4aa2350e-257f-15dd-f543-66ec025f3aec','ST-1003','2026-12-07','active'),
('724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','ST-1004','2026-12-07','active'),
('fab9de72-61b4-45f3-17c8-c8eee68708e9','ST-1005','2026-12-07','active'),
('e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','ST-1006','2026-12-07','active'),
('7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','ST-1007','2026-12-07','active'),
('37b829f3-24bb-21ba-3620-7549075e28dc','ST-1008','2026-12-07','active'),
('dc2e565b-7e63-242f-00cd-240e47448419','ST-1009','2026-12-07','active'),
('32119274-977e-034f-a735-e03c616e926b','ST-1010','2026-12-07','active'),
('9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','ST-1011','2026-12-07','active'),
('7cd8d181-d10b-b031-9240-a21cd056ffeb','ST-1012','2026-12-07','active'),
('5effaba2-f93c-3637-121b-7f58ae205249','ST-1013','2026-12-07','active'),
('d90f79a8-c0ae-8267-ec24-72bd3c01c297','ST-1014','2026-12-07','active'),
('59205ff8-fc38-e46f-568c-04bd038c2084','ST-1015','2026-12-07','active'),
('db666e5d-83b5-7b3c-622b-158bba571ab5','ST-1016','2026-12-07','active'),
('62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','ST-1017','2026-12-07','active'),
('4a3f976e-ea62-1e61-8bce-bac215b29ba8','ST-1018','2026-12-07','active'),
('a7f47d34-d61f-60f3-5f4a-b265473cc408','ST-1019','2026-12-07','active'),
('f25078c6-3dad-48f9-7178-c11c6f1192db','ST-1020','2026-12-07','active'),
('7d135216-a78f-412b-9867-ac863bbd3ea6','ST-1021','2026-12-07','active'),
('ed3046eb-621d-cda8-7474-836b6902e59a','ST-1022','2026-12-07','active'),
('84171aff-45de-93cd-d5f1-83c61fac0e76','ST-1023','2026-12-07','active'),
('bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','ST-1024','2026-12-07','active'),
('d3e52e71-c8a0-72be-6650-c5616803dc4a','ST-1025','2026-12-07','active'),
('f20375a1-3689-9bb6-b0f3-3d48a936ea67','ST-1026','2026-12-07','active'),
('58330a8b-ac0e-71b5-d02b-39b492fd304d','ST-1027','2026-12-07','active'),
('054670d1-1eb0-e656-d868-81f109b034bf','ST-1028','2026-12-07','active'),
('bcae6441-42bf-a873-cdbc-267de3858607','ST-1029','2026-12-07','active');
INSERT INTO enrollments (id,student_id,group_id,subgroup_id,valid_from,valid_to) VALUES
('26985f46-d902-27ad-f439-0c727cbcba6d','304a88f9-dad8-d604-f26b-654f79f86412','ce9102fd-d507-551b-16dc-5ec097b68408','6adf1ffc-9e7c-c190-466a-f3e8ac9360b9','2026-12-07',NULL),
('3cb31309-f8be-a179-e4e0-b0015c2ac0b3','cbd06c5a-dbde-306d-8081-89e1ee42e779','ce9102fd-d507-551b-16dc-5ec097b68408','6adf1ffc-9e7c-c190-466a-f3e8ac9360b9','2026-12-07',NULL),
('69955a5a-baae-5b84-42f0-10da17df73b2','205e1e0b-cd95-3fed-5d8e-851c97647e7e','ce9102fd-d507-551b-16dc-5ec097b68408','6adf1ffc-9e7c-c190-466a-f3e8ac9360b9','2026-12-07',NULL),
('57b011f5-6ff4-927a-8a0e-307e83c33dca','4aa2350e-257f-15dd-f543-66ec025f3aec','ce9102fd-d507-551b-16dc-5ec097b68408','6adf1ffc-9e7c-c190-466a-f3e8ac9360b9','2026-12-07',NULL),
('abf61bb9-1df0-cfdc-6d83-2b7b55508aa8','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','ce9102fd-d507-551b-16dc-5ec097b68408','6adf1ffc-9e7c-c190-466a-f3e8ac9360b9','2026-12-07',NULL),
('e7c55098-4af2-8984-75d3-dc6108c955a0','fab9de72-61b4-45f3-17c8-c8eee68708e9','ce9102fd-d507-551b-16dc-5ec097b68408','a6f3e092-423b-18e3-a631-5c8da8d19755','2026-12-07',NULL),
('cb1bd843-e799-3636-ea42-db32cc5ffce3','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','ce9102fd-d507-551b-16dc-5ec097b68408','a6f3e092-423b-18e3-a631-5c8da8d19755','2026-12-07',NULL),
('6c7ebb17-2a58-7796-7133-df393abff06a','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','ce9102fd-d507-551b-16dc-5ec097b68408','a6f3e092-423b-18e3-a631-5c8da8d19755','2026-12-07',NULL),
('be8b0f04-a6ad-2ea5-2ffd-cc9210ff86b3','37b829f3-24bb-21ba-3620-7549075e28dc','ce9102fd-d507-551b-16dc-5ec097b68408','a6f3e092-423b-18e3-a631-5c8da8d19755','2026-12-07',NULL),
('7c9cb8f7-1666-2734-decb-1d7da03a6294','dc2e565b-7e63-242f-00cd-240e47448419','ce9102fd-d507-551b-16dc-5ec097b68408','a6f3e092-423b-18e3-a631-5c8da8d19755','2026-12-07',NULL),
('ce8180ee-ca9a-f487-904a-efbd24bb6aa4','32119274-977e-034f-a735-e03c616e926b','c3ba624a-3180-bbc2-2bcc-01342aae446a','aa12d559-74d3-3e07-a92a-5613970a54f6','2026-12-07',NULL),
('e067c2f7-8014-c310-235c-b4905c794a18','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','c3ba624a-3180-bbc2-2bcc-01342aae446a','aa12d559-74d3-3e07-a92a-5613970a54f6','2026-12-07',NULL),
('2443735f-ebd0-6365-697b-68ac253c9572','7cd8d181-d10b-b031-9240-a21cd056ffeb','c3ba624a-3180-bbc2-2bcc-01342aae446a','aa12d559-74d3-3e07-a92a-5613970a54f6','2026-12-07',NULL),
('e6fb27b7-c551-a255-c18e-aa13bec080fa','5effaba2-f93c-3637-121b-7f58ae205249','c3ba624a-3180-bbc2-2bcc-01342aae446a','aa12d559-74d3-3e07-a92a-5613970a54f6','2026-12-07',NULL),
('2e8a5995-a26c-cc7e-20e9-de9a158559d8','d90f79a8-c0ae-8267-ec24-72bd3c01c297','c3ba624a-3180-bbc2-2bcc-01342aae446a','aa12d559-74d3-3e07-a92a-5613970a54f6','2026-12-07',NULL),
('d7666051-5e2f-6190-b2e6-a669bc3a7a7c','59205ff8-fc38-e46f-568c-04bd038c2084','c3ba624a-3180-bbc2-2bcc-01342aae446a','2d29f4a4-68f4-9ddf-b917-a119d9c9da22','2026-12-07',NULL),
('91f5dde4-9774-ff7e-fbce-0fa04acdc376','db666e5d-83b5-7b3c-622b-158bba571ab5','c3ba624a-3180-bbc2-2bcc-01342aae446a','2d29f4a4-68f4-9ddf-b917-a119d9c9da22','2026-12-07',NULL),
('40b19626-f15e-ca4b-7879-6814017c30bc','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','c3ba624a-3180-bbc2-2bcc-01342aae446a','2d29f4a4-68f4-9ddf-b917-a119d9c9da22','2026-12-07',NULL),
('ad1e209a-b434-40e2-a20c-f4414d8426c6','4a3f976e-ea62-1e61-8bce-bac215b29ba8','c3ba624a-3180-bbc2-2bcc-01342aae446a','2d29f4a4-68f4-9ddf-b917-a119d9c9da22','2026-12-07',NULL),
('5ee5218e-a3f2-c91c-6d88-2f13726b7184','a7f47d34-d61f-60f3-5f4a-b265473cc408','c3ba624a-3180-bbc2-2bcc-01342aae446a','2d29f4a4-68f4-9ddf-b917-a119d9c9da22','2026-12-07',NULL),
('43d22367-6bf5-f551-c0a1-147851b6a7f5','f25078c6-3dad-48f9-7178-c11c6f1192db','59547914-e76e-bc9a-20e2-1a5371c05b85','4c063d37-3fc9-1c12-a0a2-e47cc9cb11f4','2026-12-07',NULL),
('bd4d7c9d-2845-8aad-be10-b408580fd924','7d135216-a78f-412b-9867-ac863bbd3ea6','59547914-e76e-bc9a-20e2-1a5371c05b85','4c063d37-3fc9-1c12-a0a2-e47cc9cb11f4','2026-12-07',NULL),
('d8b1820f-cb7d-566f-dda1-37f79b2419f4','ed3046eb-621d-cda8-7474-836b6902e59a','59547914-e76e-bc9a-20e2-1a5371c05b85','4c063d37-3fc9-1c12-a0a2-e47cc9cb11f4','2026-12-07',NULL),
('fe9d87ad-64f1-25c4-a06e-e2b66d1cb36d','84171aff-45de-93cd-d5f1-83c61fac0e76','59547914-e76e-bc9a-20e2-1a5371c05b85','4c063d37-3fc9-1c12-a0a2-e47cc9cb11f4','2026-12-07',NULL),
('5b27a989-be6e-2755-316b-cd2566ce7f4f','bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','59547914-e76e-bc9a-20e2-1a5371c05b85','4c063d37-3fc9-1c12-a0a2-e47cc9cb11f4','2026-12-07',NULL),
('6955bfac-14ec-9c4a-f915-f5a946f34202','d3e52e71-c8a0-72be-6650-c5616803dc4a','59547914-e76e-bc9a-20e2-1a5371c05b85','225bf9cf-5d86-a9ad-28a4-dcb39b2c7f01','2026-12-07',NULL),
('0a3ab068-a5be-4af8-37de-e29de26e8e1e','f20375a1-3689-9bb6-b0f3-3d48a936ea67','59547914-e76e-bc9a-20e2-1a5371c05b85','225bf9cf-5d86-a9ad-28a4-dcb39b2c7f01','2026-12-07',NULL),
('994238c6-cbc7-c564-8f68-ad9b89de0417','58330a8b-ac0e-71b5-d02b-39b492fd304d','59547914-e76e-bc9a-20e2-1a5371c05b85','225bf9cf-5d86-a9ad-28a4-dcb39b2c7f01','2026-12-07',NULL),
('d2ed524f-56d7-9d53-2dcd-9a7572cd6bcd','054670d1-1eb0-e656-d868-81f109b034bf','59547914-e76e-bc9a-20e2-1a5371c05b85','225bf9cf-5d86-a9ad-28a4-dcb39b2c7f01','2026-12-07',NULL),
('d7623327-2ebc-e2bf-6435-e67a4cbe4794','bcae6441-42bf-a873-cdbc-267de3858607','59547914-e76e-bc9a-20e2-1a5371c05b85','225bf9cf-5d86-a9ad-28a4-dcb39b2c7f01','2026-12-07',NULL);
INSERT INTO teachers (user_id,department_id,qualification,contract_hours_week,max_hours_week) VALUES
('33d48191-d6cf-964e-71f8-66e845d59590','e98d9a5b-b4e0-8bef-a788-2aad3ff8184c','Высшая категория',24,30),
('c30d1600-4923-2c99-6a25-c11612ad0faa','1b756d8c-665e-c5cd-52fb-3a4eafaa09a2','Высшая категория',24,30),
('db41113e-95f9-2f72-2020-418caefd434d','050ad3c0-d994-693e-1784-1791823e5279','Высшая категория',24,30),
('76cadce8-e71a-a459-67d0-bc9fcf887d99','e98d9a5b-b4e0-8bef-a788-2aad3ff8184c','Высшая категория',24,30),
('01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','1b756d8c-665e-c5cd-52fb-3a4eafaa09a2','Высшая категория',24,30),
('869561a4-d3cb-2ead-e29a-2dfbb03893f2','050ad3c0-d994-693e-1784-1791823e5279','Высшая категория',24,30);
INSERT INTO guardian_students (id,guardian_id,student_id,relationship,verified_at,valid_to) VALUES
('049b53a9-d74c-2290-a83d-38038d24f26e','0f194d5d-7f89-f3dd-7ac6-a3aad1642b83','304a88f9-dad8-d604-f26b-654f79f86412','Представитель','2026-12-07 08:00+03',NULL),
('4530ff1b-df84-2192-7cbb-0094c4f6bdb2','0f194d5d-7f89-f3dd-7ac6-a3aad1642b83','cbd06c5a-dbde-306d-8081-89e1ee42e779','Представитель','2026-12-07 08:00+03',NULL),
('366e0f88-b21f-2d44-99ef-d1a05baab1b3','0491b0b7-f0ab-a75f-b69c-f90db776aa23','cbd06c5a-dbde-306d-8081-89e1ee42e779','Представитель','2026-12-07 08:00+03',NULL),
('0a664e17-c270-66ce-efd8-50ac47a24d58','0902e5b9-74c2-3ba8-b6e5-4bddb0ff434e','205e1e0b-cd95-3fed-5d8e-851c97647e7e','Представитель','2026-12-07 08:00+03',NULL),
('69cd20c1-e2c8-3c2f-0a01-babb597ff26b','d6b6ee81-d98d-dbba-70e1-d13f2963fcb6','4aa2350e-257f-15dd-f543-66ec025f3aec','Представитель','2026-12-07 08:00+03',NULL),
('6114dae7-8e41-aa64-7533-82fe6b351ff5','08f1a771-bcbc-5c06-5cbd-af9dc0d4572f','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','Представитель','2026-12-07 08:00+03',NULL);
INSERT INTO group_curators (id,group_id,curator_id,valid_from,valid_to) VALUES
('c37822db-b881-d811-d15c-496f71f9854e','ce9102fd-d507-551b-16dc-5ec097b68408','33d48191-d6cf-964e-71f8-66e845d59590','2026-12-07',NULL),
('38060d27-d8a6-a670-db04-bf70c78a244d','c3ba624a-3180-bbc2-2bcc-01342aae446a','c30d1600-4923-2c99-6a25-c11612ad0faa','2026-12-07',NULL),
('691a5213-f338-4cd3-704a-29b0ea97b0d7','59547914-e76e-bc9a-20e2-1a5371c05b85','db41113e-95f9-2f72-2020-418caefd434d','2026-12-07',NULL);
INSERT INTO subjects (id,code,title,short_title,department_id,is_difficult,prefer_double) VALUES
('d55e5c02-0364-063a-f9fb-f122fb779fa1','S1','Основы дизайна',NULL,'e98d9a5b-b4e0-8bef-a788-2aad3ff8184c',false,true),
('2c8c96ac-623e-de81-1272-50e8e6c5bf9e','S2','Программирование',NULL,'1b756d8c-665e-c5cd-52fb-3a4eafaa09a2',true,false),
('2e7b92c4-5853-9d74-70f3-6e3f530a28fe','S3','Маркетинг',NULL,'050ad3c0-d994-693e-1784-1791823e5279',false,false),
('e9c00653-8e6b-6058-541b-b884b9fd7c77','S4','Композиция',NULL,'e98d9a5b-b4e0-8bef-a788-2aad3ff8184c',false,false),
('a9154e56-af3e-aecb-a17a-443e068e5854','S5','Базы данных',NULL,'1b756d8c-665e-c5cd-52fb-3a4eafaa09a2',true,true),
('da5e7e51-9127-06b5-ab1b-248f0a2f887c','S6','Аналитика',NULL,'050ad3c0-d994-693e-1784-1791823e5279',false,false),
('680aabcb-fb7a-24f9-819f-322d74b41e1f','S7','Типографика',NULL,'e98d9a5b-b4e0-8bef-a788-2aad3ff8184c',false,false),
('071b7924-97d3-de22-ab11-2cad0207d331','S8','Веб-разработка',NULL,'1b756d8c-665e-c5cd-52fb-3a4eafaa09a2',true,false),
('dac4cc00-3f25-9432-3f88-6bde6f025be7','S9','Продажи',NULL,'050ad3c0-d994-693e-1784-1791823e5279',false,true),
('ae6117df-c47d-7616-d75f-51c0bc3fc9ed','S10','Живопись',NULL,'e98d9a5b-b4e0-8bef-a788-2aad3ff8184c',false,false),
('084f76b1-e3f2-0b5b-6d3c-8f254f7c5ccb','S11','Информатика',NULL,'1b756d8c-665e-c5cd-52fb-3a4eafaa09a2',true,false),
('8610deeb-3df3-aeb9-0750-6a78fb82c0d0','S12','Экономика',NULL,'050ad3c0-d994-693e-1784-1791823e5279',false,false);
INSERT INTO teacher_subjects (id,teacher_id,subject_id,valid_from,valid_to) VALUES
('2c18d53a-69bb-6a6e-c94f-2382785a30aa','33d48191-d6cf-964e-71f8-66e845d59590','d55e5c02-0364-063a-f9fb-f122fb779fa1','2026-12-07',NULL),
('e4997c5a-ed66-e452-981a-f38d3c485f94','76cadce8-e71a-a459-67d0-bc9fcf887d99','d55e5c02-0364-063a-f9fb-f122fb779fa1','2026-12-07',NULL),
('10e61821-b9c7-f0fb-4409-8b03cfdf754b','c30d1600-4923-2c99-6a25-c11612ad0faa','2c8c96ac-623e-de81-1272-50e8e6c5bf9e','2026-12-07',NULL),
('1e726b59-4b41-5131-3430-d180ecde01d9','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2c8c96ac-623e-de81-1272-50e8e6c5bf9e','2026-12-07',NULL),
('0414ea58-c56e-fe17-0a86-a37226e1ef9f','db41113e-95f9-2f72-2020-418caefd434d','2e7b92c4-5853-9d74-70f3-6e3f530a28fe','2026-12-07',NULL),
('35ff1c76-8dc4-37ca-0b9c-4ef5f0f9039d','869561a4-d3cb-2ead-e29a-2dfbb03893f2','2e7b92c4-5853-9d74-70f3-6e3f530a28fe','2026-12-07',NULL),
('c2705c3a-8373-039b-1321-e56db60b01e4','76cadce8-e71a-a459-67d0-bc9fcf887d99','e9c00653-8e6b-6058-541b-b884b9fd7c77','2026-12-07',NULL),
('b2c78e37-49af-d72c-1a5f-90c74414cddd','33d48191-d6cf-964e-71f8-66e845d59590','e9c00653-8e6b-6058-541b-b884b9fd7c77','2026-12-07',NULL),
('47e4e7ef-e36e-875d-ca22-c1bf182068f0','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','a9154e56-af3e-aecb-a17a-443e068e5854','2026-12-07',NULL),
('0883018e-1e2e-0ede-cfd8-bb1060470e03','c30d1600-4923-2c99-6a25-c11612ad0faa','a9154e56-af3e-aecb-a17a-443e068e5854','2026-12-07',NULL),
('75c2693a-dfb7-1b3b-41c1-ca3918397cd5','869561a4-d3cb-2ead-e29a-2dfbb03893f2','da5e7e51-9127-06b5-ab1b-248f0a2f887c','2026-12-07',NULL),
('7041b414-3083-e4ba-4c08-947d77b1ee02','db41113e-95f9-2f72-2020-418caefd434d','da5e7e51-9127-06b5-ab1b-248f0a2f887c','2026-12-07',NULL),
('df9d1c39-968a-43e3-a7ed-f22243a1b3de','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','680aabcb-fb7a-24f9-819f-322d74b41e1f','2026-12-07',NULL),
('b60fa68d-3eef-9499-0cb7-8e7229dec7b1','869561a4-d3cb-2ead-e29a-2dfbb03893f2','071b7924-97d3-de22-ab11-2cad0207d331','2026-12-07',NULL),
('481e6b3f-db66-1cd7-d12c-98d798fa8cb2','869561a4-d3cb-2ead-e29a-2dfbb03893f2','dac4cc00-3f25-9432-3f88-6bde6f025be7','2026-12-07',NULL),
('94977bc8-b41f-518e-b911-57be1d03736b','33d48191-d6cf-964e-71f8-66e845d59590','ae6117df-c47d-7616-d75f-51c0bc3fc9ed','2026-12-07',NULL),
('b137faa4-9593-0367-4571-9c4409842311','33d48191-d6cf-964e-71f8-66e845d59590','084f76b1-e3f2-0b5b-6d3c-8f254f7c5ccb','2026-12-07',NULL),
('c0230e76-7084-890c-710d-1903479c501b','c30d1600-4923-2c99-6a25-c11612ad0faa','8610deeb-3df3-aeb9-0750-6a78fb82c0d0','2026-12-07',NULL);
INSERT INTO teacher_constraints (id,teacher_id,weekday,slot_no,valid_from,valid_to,kind,hard,weight,reason) VALUES
('a75582f5-cd5e-d371-9f8c-e59acffa7179','33d48191-d6cf-964e-71f8-66e845d59590',6,NULL,'2026-12-07',NULL,'unavailable',true,NULL,'Методический день'),
('16dcd3c7-a2ad-743b-fe80-28cf3adbde5e','c30d1600-4923-2c99-6a25-c11612ad0faa',6,NULL,'2026-12-07',NULL,'unavailable',true,NULL,'Методический день'),
('632f0155-5c41-5c9c-b2cc-f3dc5ad72ecf','db41113e-95f9-2f72-2020-418caefd434d',6,NULL,'2026-12-07',NULL,'unavailable',true,NULL,'Методический день'),
('2c11dc9a-a961-da99-7175-97fde4f41e53','76cadce8-e71a-a459-67d0-bc9fcf887d99',6,NULL,'2026-12-07',NULL,'unavailable',true,NULL,'Методический день'),
('e676f7b2-bcc2-3e34-7f25-870b4fe50844','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a',6,NULL,'2026-12-07',NULL,'unavailable',true,NULL,'Методический день'),
('b51424e4-332b-f130-8d4c-edb7a31b963a','869561a4-d3cb-2ead-e29a-2dfbb03893f2',6,NULL,'2026-12-07',NULL,'unavailable',true,NULL,'Методический день');
INSERT INTO room_types (id,code,name,equipment) VALUES
('e13dd252-d889-699c-20cb-ffa5b901cc60','R0','Аудитория','{Проектор}'),
('1e74f6d7-df86-6940-ce1e-b09b8c064959','R1','Компьютерный класс','{Проектор}'),
('9364d36f-c46d-74b1-655e-2f8f2bbcc718','R2','3D','{Проектор}'),
('202b0e0e-b359-e7ed-45c1-7ef907d19990','R3','Виртуальные машины','{Проектор}'),
('998a34e7-16e6-ef46-877f-78b0f3dedcf8','R4','Мастерская','{Проектор}'),
('1f347b7c-d6c2-85e4-2236-23a713ffcec9','R5','Спортзал','{Проектор}');
INSERT INTO rooms (id,building,number,floor,room_type_id,capacity,max_parallel_groups,active) VALUES
('8c3ccf34-b48c-bfce-0b08-39ca07092946','А','101',1,'e13dd252-d889-699c-20cb-ffa5b901cc60',30,1,true),
('11dce521-79c5-14f4-69df-3a5971398cb4','А','102',1,'1e74f6d7-df86-6940-ce1e-b09b8c064959',30,1,true),
('ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','А','103',1,'9364d36f-c46d-74b1-655e-2f8f2bbcc718',30,1,true),
('6429fb30-a2ba-977d-48b9-52af829a9923','А','104',1,'202b0e0e-b359-e7ed-45c1-7ef907d19990',30,1,true),
('0b99d05d-bc1c-e5e6-2dcf-8d53dbc474dc','А','105',1,'998a34e7-16e6-ef46-877f-78b0f3dedcf8',30,1,true),
('756fdcaf-b2ca-be74-0224-c6eeefe4a93a','А','106',1,'1f347b7c-d6c2-85e4-2236-23a713ffcec9',30,1,true),
('6213a2d4-b4fb-3a0e-36cf-b5c41b052906','А','107',1,'1f347b7c-d6c2-85e4-2236-23a713ffcec9',50,2,true),
('bdf05557-deae-90d7-1174-608aa70449b9','А','108',1,'1f347b7c-d6c2-85e4-2236-23a713ffcec9',50,2,true);
INSERT INTO subject_room_types (id,subject_id,room_type_id,format,priority) VALUES
('9b08a93b-9257-73e3-97a0-849ad48d1109','d55e5c02-0364-063a-f9fb-f122fb779fa1','e13dd252-d889-699c-20cb-ffa5b901cc60',NULL,1),
('ddc78e51-130d-36ee-a274-847e93a6c66d','d55e5c02-0364-063a-f9fb-f122fb779fa1','1e74f6d7-df86-6940-ce1e-b09b8c064959',NULL,2),
('3882be8c-944f-50fe-95e1-70fa4a7c1e4c','d55e5c02-0364-063a-f9fb-f122fb779fa1','9364d36f-c46d-74b1-655e-2f8f2bbcc718',NULL,3),
('30c1a0be-9869-daaf-96de-0d01a7d45d0a','d55e5c02-0364-063a-f9fb-f122fb779fa1','202b0e0e-b359-e7ed-45c1-7ef907d19990',NULL,4),
('6b8c7ed3-f97c-bd3c-8075-9092995166f5','d55e5c02-0364-063a-f9fb-f122fb779fa1','998a34e7-16e6-ef46-877f-78b0f3dedcf8',NULL,5),
('3e00c6f3-a4a8-a636-4cea-5f358852947d','d55e5c02-0364-063a-f9fb-f122fb779fa1','1f347b7c-d6c2-85e4-2236-23a713ffcec9',NULL,6),
('2f8c71fd-68db-4898-b631-566e7ab20ec0','2c8c96ac-623e-de81-1272-50e8e6c5bf9e','e13dd252-d889-699c-20cb-ffa5b901cc60',NULL,1),
('5932ad02-dbe7-d8a4-729d-e1ec60c9a02e','2c8c96ac-623e-de81-1272-50e8e6c5bf9e','1e74f6d7-df86-6940-ce1e-b09b8c064959',NULL,2),
('89dceb12-aa08-a5c6-18b2-a7116c78f7d7','2c8c96ac-623e-de81-1272-50e8e6c5bf9e','9364d36f-c46d-74b1-655e-2f8f2bbcc718',NULL,3),
('a7f9a560-de30-0259-1959-17cc8ed64f18','2c8c96ac-623e-de81-1272-50e8e6c5bf9e','202b0e0e-b359-e7ed-45c1-7ef907d19990',NULL,4),
('c357b3ed-5e24-427b-4d82-d9c5c78a71e3','2c8c96ac-623e-de81-1272-50e8e6c5bf9e','998a34e7-16e6-ef46-877f-78b0f3dedcf8',NULL,5),
('96d25c23-a0b7-4b9d-2489-bee5eb2de223','2c8c96ac-623e-de81-1272-50e8e6c5bf9e','1f347b7c-d6c2-85e4-2236-23a713ffcec9',NULL,6),
('b56aa123-741b-4992-4381-51f8c4d45eed','2e7b92c4-5853-9d74-70f3-6e3f530a28fe','e13dd252-d889-699c-20cb-ffa5b901cc60',NULL,1),
('3bcf7790-ac92-3afd-9973-3f5bbc8cf948','2e7b92c4-5853-9d74-70f3-6e3f530a28fe','1e74f6d7-df86-6940-ce1e-b09b8c064959',NULL,2),
('eb411657-2f9a-f6e6-936f-ad8ad97e62f8','2e7b92c4-5853-9d74-70f3-6e3f530a28fe','9364d36f-c46d-74b1-655e-2f8f2bbcc718',NULL,3),
('4a69cf00-e97a-e1d6-ada6-320ef9c4c6cd','2e7b92c4-5853-9d74-70f3-6e3f530a28fe','202b0e0e-b359-e7ed-45c1-7ef907d19990',NULL,4),
('83930285-3d80-0f7a-76b2-729211e94fe3','2e7b92c4-5853-9d74-70f3-6e3f530a28fe','998a34e7-16e6-ef46-877f-78b0f3dedcf8',NULL,5),
('90d79eb1-c81f-ac9b-92ac-03b86acdd089','2e7b92c4-5853-9d74-70f3-6e3f530a28fe','1f347b7c-d6c2-85e4-2236-23a713ffcec9',NULL,6),
('b882b04e-03af-8016-c5c9-761241dbf377','e9c00653-8e6b-6058-541b-b884b9fd7c77','e13dd252-d889-699c-20cb-ffa5b901cc60',NULL,1),
('9b4a610e-28fd-875c-5d3b-1a625f2032e3','e9c00653-8e6b-6058-541b-b884b9fd7c77','1e74f6d7-df86-6940-ce1e-b09b8c064959',NULL,2),
('7a2d2b99-95c3-a8d5-29dd-2b695ce1753b','e9c00653-8e6b-6058-541b-b884b9fd7c77','9364d36f-c46d-74b1-655e-2f8f2bbcc718',NULL,3),
('bd5f83a8-0bf3-4607-5581-5980ab55c9b6','e9c00653-8e6b-6058-541b-b884b9fd7c77','202b0e0e-b359-e7ed-45c1-7ef907d19990',NULL,4),
('5729e21c-0b49-394b-f383-16c9d9a59657','e9c00653-8e6b-6058-541b-b884b9fd7c77','998a34e7-16e6-ef46-877f-78b0f3dedcf8',NULL,5),
('90908acb-6649-eb39-f3f7-d94b3cf9c3cc','e9c00653-8e6b-6058-541b-b884b9fd7c77','1f347b7c-d6c2-85e4-2236-23a713ffcec9',NULL,6),
('ba59d1b9-83c0-34ba-c28b-840e3fe9b969','a9154e56-af3e-aecb-a17a-443e068e5854','e13dd252-d889-699c-20cb-ffa5b901cc60',NULL,1),
('2861a171-d6d8-52d5-8769-23b94fe26476','a9154e56-af3e-aecb-a17a-443e068e5854','1e74f6d7-df86-6940-ce1e-b09b8c064959',NULL,2),
('a41d5c00-9eac-f16d-9f5f-9349d7cd4d11','a9154e56-af3e-aecb-a17a-443e068e5854','9364d36f-c46d-74b1-655e-2f8f2bbcc718',NULL,3),
('2b23b587-ad58-f669-9ec0-5d2e4b79e0c8','a9154e56-af3e-aecb-a17a-443e068e5854','202b0e0e-b359-e7ed-45c1-7ef907d19990',NULL,4),
('5562da86-7c51-cc06-26ae-9eee77f8d9f0','a9154e56-af3e-aecb-a17a-443e068e5854','998a34e7-16e6-ef46-877f-78b0f3dedcf8',NULL,5),
('df4698aa-d911-af73-4d31-5d11d7bc4570','a9154e56-af3e-aecb-a17a-443e068e5854','1f347b7c-d6c2-85e4-2236-23a713ffcec9',NULL,6),
('15a7b32e-85ae-06bc-1df4-b1a09955febe','da5e7e51-9127-06b5-ab1b-248f0a2f887c','e13dd252-d889-699c-20cb-ffa5b901cc60',NULL,1),
('6a3fc665-7830-7591-7a97-e4822314c3d6','da5e7e51-9127-06b5-ab1b-248f0a2f887c','1e74f6d7-df86-6940-ce1e-b09b8c064959',NULL,2),
('4a749c92-e0ea-85c0-8164-5df00a851fc7','da5e7e51-9127-06b5-ab1b-248f0a2f887c','9364d36f-c46d-74b1-655e-2f8f2bbcc718',NULL,3),
('b2529344-b0b4-de04-c8ce-bf7d931a08ae','da5e7e51-9127-06b5-ab1b-248f0a2f887c','202b0e0e-b359-e7ed-45c1-7ef907d19990',NULL,4),
('1b9d9d5b-b1de-6c83-d560-fe14a50e7987','da5e7e51-9127-06b5-ab1b-248f0a2f887c','998a34e7-16e6-ef46-877f-78b0f3dedcf8',NULL,5),
('111e952e-b509-aaea-6878-e9bea78893c1','da5e7e51-9127-06b5-ab1b-248f0a2f887c','1f347b7c-d6c2-85e4-2236-23a713ffcec9',NULL,6),
('af750412-4422-6cac-efd6-386d7c073a22','680aabcb-fb7a-24f9-819f-322d74b41e1f','e13dd252-d889-699c-20cb-ffa5b901cc60',NULL,1),
('4440e5b2-822f-6173-0b84-de8f7057e3ba','680aabcb-fb7a-24f9-819f-322d74b41e1f','1e74f6d7-df86-6940-ce1e-b09b8c064959',NULL,2),
('a935865f-9857-c860-a695-d6ef16d7dd61','680aabcb-fb7a-24f9-819f-322d74b41e1f','9364d36f-c46d-74b1-655e-2f8f2bbcc718',NULL,3),
('9437209f-86f2-ff04-e8a0-27d5048e8ca1','680aabcb-fb7a-24f9-819f-322d74b41e1f','202b0e0e-b359-e7ed-45c1-7ef907d19990',NULL,4),
('5f716025-599c-624a-6de7-075a38f56659','680aabcb-fb7a-24f9-819f-322d74b41e1f','998a34e7-16e6-ef46-877f-78b0f3dedcf8',NULL,5),
('2b818531-99d3-f065-89e0-986221aaf6ff','680aabcb-fb7a-24f9-819f-322d74b41e1f','1f347b7c-d6c2-85e4-2236-23a713ffcec9',NULL,6),
('a61fad85-75ee-4f8e-6987-8621ed8be680','071b7924-97d3-de22-ab11-2cad0207d331','e13dd252-d889-699c-20cb-ffa5b901cc60',NULL,1),
('cc830c36-bc29-3d10-c704-3e5e5c02219a','071b7924-97d3-de22-ab11-2cad0207d331','1e74f6d7-df86-6940-ce1e-b09b8c064959',NULL,2),
('af73feca-ce5f-df71-f9a8-9466d69a1280','071b7924-97d3-de22-ab11-2cad0207d331','9364d36f-c46d-74b1-655e-2f8f2bbcc718',NULL,3),
('bab22d5e-a9d2-dbaf-6c63-2dd9bd5ffb4b','071b7924-97d3-de22-ab11-2cad0207d331','202b0e0e-b359-e7ed-45c1-7ef907d19990',NULL,4),
('2af1c072-664f-c6cd-b09a-51a71ae33e73','071b7924-97d3-de22-ab11-2cad0207d331','998a34e7-16e6-ef46-877f-78b0f3dedcf8',NULL,5),
('82814ce1-5b7f-4fd5-642b-523a448aa112','071b7924-97d3-de22-ab11-2cad0207d331','1f347b7c-d6c2-85e4-2236-23a713ffcec9',NULL,6),
('4e66e23d-5957-2eb0-c19c-cbd8fd16ffea','dac4cc00-3f25-9432-3f88-6bde6f025be7','e13dd252-d889-699c-20cb-ffa5b901cc60',NULL,1),
('8cb370dc-ad55-517f-7ef8-0077b73f9aef','dac4cc00-3f25-9432-3f88-6bde6f025be7','1e74f6d7-df86-6940-ce1e-b09b8c064959',NULL,2),
('0a5cfb99-e728-57a9-d597-925fe197efe3','dac4cc00-3f25-9432-3f88-6bde6f025be7','9364d36f-c46d-74b1-655e-2f8f2bbcc718',NULL,3),
('c4cf7e81-edb4-1b42-ed26-5b52be12af85','dac4cc00-3f25-9432-3f88-6bde6f025be7','202b0e0e-b359-e7ed-45c1-7ef907d19990',NULL,4),
('19f22347-c717-937a-dc46-c4f954aea281','dac4cc00-3f25-9432-3f88-6bde6f025be7','998a34e7-16e6-ef46-877f-78b0f3dedcf8',NULL,5),
('fa0252b0-689b-19da-926b-a2616a136aad','dac4cc00-3f25-9432-3f88-6bde6f025be7','1f347b7c-d6c2-85e4-2236-23a713ffcec9',NULL,6),
('d1316d74-70e5-080c-8f13-920583297db5','ae6117df-c47d-7616-d75f-51c0bc3fc9ed','e13dd252-d889-699c-20cb-ffa5b901cc60',NULL,1),
('4241b483-0e0b-37be-ff5f-07ccbb30eabc','ae6117df-c47d-7616-d75f-51c0bc3fc9ed','1e74f6d7-df86-6940-ce1e-b09b8c064959',NULL,2),
('e2bc9f2b-fe23-692f-2053-ae667c20fe88','ae6117df-c47d-7616-d75f-51c0bc3fc9ed','9364d36f-c46d-74b1-655e-2f8f2bbcc718',NULL,3),
('20059373-8b34-3430-6280-026f6c6cc595','ae6117df-c47d-7616-d75f-51c0bc3fc9ed','202b0e0e-b359-e7ed-45c1-7ef907d19990',NULL,4),
('22550902-4b57-f329-66fd-ce048c6da582','ae6117df-c47d-7616-d75f-51c0bc3fc9ed','998a34e7-16e6-ef46-877f-78b0f3dedcf8',NULL,5),
('f00335ef-0848-1054-663a-5e1dfd78bdfd','ae6117df-c47d-7616-d75f-51c0bc3fc9ed','1f347b7c-d6c2-85e4-2236-23a713ffcec9',NULL,6),
('fe9c257e-c584-09bd-66a8-3fe7b3fb7a20','084f76b1-e3f2-0b5b-6d3c-8f254f7c5ccb','e13dd252-d889-699c-20cb-ffa5b901cc60',NULL,1),
('7c5b94ee-fc26-f2c0-ac93-f6eda08e9178','084f76b1-e3f2-0b5b-6d3c-8f254f7c5ccb','1e74f6d7-df86-6940-ce1e-b09b8c064959',NULL,2),
('4dedab65-ac2e-926f-48ea-3f07a2706919','084f76b1-e3f2-0b5b-6d3c-8f254f7c5ccb','9364d36f-c46d-74b1-655e-2f8f2bbcc718',NULL,3),
('a9c2f96c-c240-cb9d-5676-510ea28156af','084f76b1-e3f2-0b5b-6d3c-8f254f7c5ccb','202b0e0e-b359-e7ed-45c1-7ef907d19990',NULL,4),
('a26971a8-1cfe-4c0c-060b-cb022541cef3','084f76b1-e3f2-0b5b-6d3c-8f254f7c5ccb','998a34e7-16e6-ef46-877f-78b0f3dedcf8',NULL,5),
('9c550668-1c64-42a6-3c19-36c6b54c4c4e','084f76b1-e3f2-0b5b-6d3c-8f254f7c5ccb','1f347b7c-d6c2-85e4-2236-23a713ffcec9',NULL,6),
('ec610b77-e6ae-8206-3c57-1754aeb04a31','8610deeb-3df3-aeb9-0750-6a78fb82c0d0','e13dd252-d889-699c-20cb-ffa5b901cc60',NULL,1),
('783c3159-8166-788a-2700-0f3bd14abd4b','8610deeb-3df3-aeb9-0750-6a78fb82c0d0','1e74f6d7-df86-6940-ce1e-b09b8c064959',NULL,2),
('c329a04a-ae94-2a90-108d-00822dcbc993','8610deeb-3df3-aeb9-0750-6a78fb82c0d0','9364d36f-c46d-74b1-655e-2f8f2bbcc718',NULL,3),
('26bb2122-996c-2a82-fe89-f1894a02c1e1','8610deeb-3df3-aeb9-0750-6a78fb82c0d0','202b0e0e-b359-e7ed-45c1-7ef907d19990',NULL,4),
('259012b8-7a42-2598-ecbd-eb5887c601f8','8610deeb-3df3-aeb9-0750-6a78fb82c0d0','998a34e7-16e6-ef46-877f-78b0f3dedcf8',NULL,5),
('f3d60495-061f-3f29-6c63-1b30d28246b0','8610deeb-3df3-aeb9-0750-6a78fb82c0d0','1f347b7c-d6c2-85e4-2236-23a713ffcec9',NULL,6);
INSERT INTO academic_periods (id,parent_id,kind,title,starts_on,ends_on) VALUES
('ae2395cf-9583-6772-12cb-30754893da39',NULL,'year','Учебный год','2026-12-07','2027-12-06'),
('45f743e7-cac5-3321-7d80-a5be5e8e8dff','ae2395cf-9583-6772-12cb-30754893da39','semester','Семестр 1','2026-12-07','2027-01-03');
INSERT INTO bell_schedules (id,name,active_from,active_to) VALUES
('7402c588-f733-06b2-852d-14a995379170','Обычная','2026-12-07',NULL),
('8ed1518a-a468-e01c-ad93-f560532b98bf','Сокращённая','2026-12-07',NULL);
INSERT INTO bell_slots (id,bell_schedule_id,slot_no,starts_at,ends_at,academic_hours) VALUES
('d226f7b4-825c-3dac-f425-1a20d511d504','7402c588-f733-06b2-852d-14a995379170',1,'09:00','10:30',2),
('eca3942e-e87a-376b-67fb-0c272961a75d','7402c588-f733-06b2-852d-14a995379170',2,'10:40','12:10',2),
('dfb9b119-a336-e690-485b-46384025eafa','7402c588-f733-06b2-852d-14a995379170',3,'12:20','13:50',2),
('fa3e25b1-9f91-cd4a-0ab8-ed4d67f6a31f','7402c588-f733-06b2-852d-14a995379170',4,'14:00','15:30',2),
('71f98468-b5ab-3bb4-3b3e-6f7b61290426','7402c588-f733-06b2-852d-14a995379170',5,'15:40','17:10',2),
('09a58f0b-fde7-848f-fc15-36c0386e40d9','8ed1518a-a468-e01c-ad93-f560532b98bf',1,'09:00','10:10',2),
('8fe8a7f3-5f4f-5b19-1f38-990388bf979c','8ed1518a-a468-e01c-ad93-f560532b98bf',2,'10:20','11:30',2),
('d53f3bfa-fe81-68de-1b26-2071f971d93a','8ed1518a-a468-e01c-ad93-f560532b98bf',3,'11:40','12:50',2),
('e89b84e2-529f-6fdd-9260-d85ddebbeec7','8ed1518a-a468-e01c-ad93-f560532b98bf',4,'13:00','14:10',2),
('6d3cfd0f-322b-bc64-f3d1-5eb0e2d5f85d','8ed1518a-a468-e01c-ad93-f560532b98bf',5,'14:20','15:30',2);
INSERT INTO calendar_days (id,day,group_id,mode,bell_schedule_id,reason,transfer_to) VALUES
('09533867-3093-c972-12f3-2bfa73d2a174','2026-12-07',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('55cb9bce-0fc5-e451-ea97-b72d67e79c1c','2026-12-08',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('a3959bd2-afb7-1e8b-0e56-9aef0fe7d1d9','2026-12-09',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('24acf2c2-b1e0-1904-1c96-2987c726a110','2026-12-10',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('23576864-c05a-10b1-8eac-c39c23a53074','2026-12-11',NULL,'study','8ed1518a-a468-e01c-ad93-f560532b98bf',NULL,NULL),
('929462f9-0837-1f36-2f0d-5e51f2c51d7d','2026-12-12',NULL,'weekend',NULL,NULL,NULL),
('d725de90-bb09-6062-39fc-a7c13e82f61b','2026-12-13',NULL,'weekend',NULL,NULL,NULL),
('4a7bc940-2b38-3fbc-86c5-ce6462e42b30','2026-12-14',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('80895a69-d6c8-2f6a-997c-db72093b96c8','2026-12-15',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('ea704167-7277-2c79-8140-93c10338ea86','2026-12-16',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('069e7656-8a74-6e82-f709-ccae4fe9e748','2026-12-17',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('c83a4ed7-44f3-3ea0-4aa3-0d084e663d01','2026-12-18',NULL,'study','8ed1518a-a468-e01c-ad93-f560532b98bf',NULL,NULL),
('3154427b-1244-8cc7-850d-4d4ce483f436','2026-12-19',NULL,'weekend',NULL,NULL,NULL),
('b3744b60-7cdc-ddef-e0eb-bf3a5a77d026','2026-12-20',NULL,'weekend',NULL,NULL,NULL),
('49473712-cca0-5998-7018-d82d883f92f1','2026-12-21',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('07c9850c-d876-a87a-d5c2-0e5c7014b564','2026-12-22',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('9097f916-b8b0-d954-9117-60f658fbecf6','2026-12-23',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('4490d3fd-3d32-5831-1fb5-06a71aa9dcbf','2026-12-24',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('a810d1b1-834d-2be6-a83f-c33088e1fd6e','2026-12-25',NULL,'study','8ed1518a-a468-e01c-ad93-f560532b98bf',NULL,NULL),
('4668e6c9-be8c-16fc-baaf-af2156158f07','2026-12-26',NULL,'weekend',NULL,NULL,NULL),
('bcefcf3c-1841-89a3-87e5-b11325c9abbe','2026-12-27',NULL,'weekend',NULL,NULL,NULL),
('dd2288b4-749b-c463-2974-7f8b4af41b0c','2026-12-28',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('0de72acf-1768-2900-4296-7418a86e5136','2026-12-29',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('2ad0647f-4f08-771e-2335-30f7f0db50bb','2026-12-30',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('410d39bc-945e-2172-8653-a172d9fe2539','2026-12-31',NULL,'study','7402c588-f733-06b2-852d-14a995379170',NULL,NULL),
('997ce739-708b-830b-4a0b-b459518d4655','2027-01-01',NULL,'study','8ed1518a-a468-e01c-ad93-f560532b98bf',NULL,NULL),
('c465c212-5fd8-c362-a169-61e8fbf38494','2027-01-02',NULL,'weekend',NULL,NULL,NULL),
('f610c447-87ed-d950-99ea-6ae6c6961618','2027-01-03',NULL,'weekend',NULL,NULL,NULL);
INSERT INTO curriculum_items (id,period_id,group_id,subgroup_id,subject_id,weekly_hours,total_hours,kind) VALUES
('5018ddf4-c2d4-98fb-80f5-3792e6082521','45f743e7-cac5-3321-7d80-a5be5e8e8dff','ce9102fd-d507-551b-16dc-5ec097b68408',NULL,'d55e5c02-0364-063a-f9fb-f122fb779fa1',4,16,'required'),
('6dfec832-d5bd-64ca-719f-9a538fd7bd98','45f743e7-cac5-3321-7d80-a5be5e8e8dff','ce9102fd-d507-551b-16dc-5ec097b68408',NULL,'2c8c96ac-623e-de81-1272-50e8e6c5bf9e',4,16,'required'),
('5947b0da-cbd7-a629-e78a-698f8ea5aafc','45f743e7-cac5-3321-7d80-a5be5e8e8dff','ce9102fd-d507-551b-16dc-5ec097b68408',NULL,'2e7b92c4-5853-9d74-70f3-6e3f530a28fe',4,16,'required'),
('35e7990f-cf5e-7ecf-ba2a-3c208845ad39','45f743e7-cac5-3321-7d80-a5be5e8e8dff','ce9102fd-d507-551b-16dc-5ec097b68408',NULL,'e9c00653-8e6b-6058-541b-b884b9fd7c77',4,16,'required'),
('d88b3e74-9657-99b8-a0a6-24968fb176b7','45f743e7-cac5-3321-7d80-a5be5e8e8dff','ce9102fd-d507-551b-16dc-5ec097b68408',NULL,'680aabcb-fb7a-24f9-819f-322d74b41e1f',2,8,'required'),
('9767176e-cce0-3790-d6c4-88e496cce134','45f743e7-cac5-3321-7d80-a5be5e8e8dff','ce9102fd-d507-551b-16dc-5ec097b68408',NULL,'071b7924-97d3-de22-ab11-2cad0207d331',2,8,'required'),
('43fb8b93-254e-14fe-521f-abd6996120e5','45f743e7-cac5-3321-7d80-a5be5e8e8dff','c3ba624a-3180-bbc2-2bcc-01342aae446a',NULL,'2c8c96ac-623e-de81-1272-50e8e6c5bf9e',4,16,'required'),
('f1ee2151-6410-30f5-7757-f8c5edeac107','45f743e7-cac5-3321-7d80-a5be5e8e8dff','c3ba624a-3180-bbc2-2bcc-01342aae446a',NULL,'2e7b92c4-5853-9d74-70f3-6e3f530a28fe',4,16,'required'),
('d2269b76-a809-ff8e-a049-175be753d76d','45f743e7-cac5-3321-7d80-a5be5e8e8dff','c3ba624a-3180-bbc2-2bcc-01342aae446a',NULL,'e9c00653-8e6b-6058-541b-b884b9fd7c77',4,16,'required'),
('7233814c-284e-6908-b9bf-16af34cb4eee','45f743e7-cac5-3321-7d80-a5be5e8e8dff','c3ba624a-3180-bbc2-2bcc-01342aae446a',NULL,'a9154e56-af3e-aecb-a17a-443e068e5854',4,16,'required'),
('f8e51df3-1a35-4b51-dc28-067c91c06945','45f743e7-cac5-3321-7d80-a5be5e8e8dff','c3ba624a-3180-bbc2-2bcc-01342aae446a',NULL,'dac4cc00-3f25-9432-3f88-6bde6f025be7',2,8,'required'),
('074f0843-a4c6-0aee-3841-d339de2197a6','45f743e7-cac5-3321-7d80-a5be5e8e8dff','c3ba624a-3180-bbc2-2bcc-01342aae446a',NULL,'ae6117df-c47d-7616-d75f-51c0bc3fc9ed',2,8,'required'),
('293575e4-d6df-fed7-37a1-8eac7b7337cc','45f743e7-cac5-3321-7d80-a5be5e8e8dff','59547914-e76e-bc9a-20e2-1a5371c05b85',NULL,'2e7b92c4-5853-9d74-70f3-6e3f530a28fe',4,16,'required'),
('14bdd8ca-529e-89be-bde8-45b55bf641be','45f743e7-cac5-3321-7d80-a5be5e8e8dff','59547914-e76e-bc9a-20e2-1a5371c05b85',NULL,'e9c00653-8e6b-6058-541b-b884b9fd7c77',4,16,'required'),
('08ba2d6f-2381-95e1-6fb9-bdfc066b0cf5','45f743e7-cac5-3321-7d80-a5be5e8e8dff','59547914-e76e-bc9a-20e2-1a5371c05b85',NULL,'a9154e56-af3e-aecb-a17a-443e068e5854',4,16,'required'),
('1d443f89-4005-fc28-a57c-12fb7060b150','45f743e7-cac5-3321-7d80-a5be5e8e8dff','59547914-e76e-bc9a-20e2-1a5371c05b85',NULL,'da5e7e51-9127-06b5-ab1b-248f0a2f887c',4,16,'required'),
('38201bc5-1b1a-fef7-b9ca-9510ed9d8593','45f743e7-cac5-3321-7d80-a5be5e8e8dff','59547914-e76e-bc9a-20e2-1a5371c05b85',NULL,'084f76b1-e3f2-0b5b-6d3c-8f254f7c5ccb',2,8,'required'),
('ea400c7f-f351-9bfe-d2e8-7011f6a91af9','45f743e7-cac5-3321-7d80-a5be5e8e8dff','59547914-e76e-bc9a-20e2-1a5371c05b85',NULL,'8610deeb-3df3-aeb9-0750-6a78fb82c0d0',2,8,'required');
INSERT INTO teaching_assignments (id,curriculum_item_id,teacher_id,assigned_hours,format) VALUES
('0760a82f-2285-89d7-1910-15f27077ce0e','5018ddf4-c2d4-98fb-80f5-3792e6082521','33d48191-d6cf-964e-71f8-66e845d59590',16,'Лекция'),
('a16e085d-05c3-f941-29c8-d2f590004677','6dfec832-d5bd-64ca-719f-9a538fd7bd98','c30d1600-4923-2c99-6a25-c11612ad0faa',16,'Лекция'),
('aedb3009-a804-bdf2-ae6b-e1978cade4d3','5947b0da-cbd7-a629-e78a-698f8ea5aafc','db41113e-95f9-2f72-2020-418caefd434d',16,'Лекция'),
('8df55b99-9619-27a5-a8f8-dc6d5802b3f4','35e7990f-cf5e-7ecf-ba2a-3c208845ad39','76cadce8-e71a-a459-67d0-bc9fcf887d99',16,'Лекция'),
('f6e54501-15a3-f6f0-3480-0b30aa2a99fb','d88b3e74-9657-99b8-a0a6-24968fb176b7','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a',8,'Лекция'),
('ef57c07b-fbcf-ef3c-7fd5-a0c41ed45fad','9767176e-cce0-3790-d6c4-88e496cce134','869561a4-d3cb-2ead-e29a-2dfbb03893f2',8,'Лекция'),
('765f0055-0a31-5b3e-3b69-6444cc1cec00','43fb8b93-254e-14fe-521f-abd6996120e5','c30d1600-4923-2c99-6a25-c11612ad0faa',16,'Лекция'),
('87630c76-57c4-ece6-7e77-3ffdda3a6816','f1ee2151-6410-30f5-7757-f8c5edeac107','db41113e-95f9-2f72-2020-418caefd434d',16,'Лекция'),
('5ba2c395-36bb-708d-81a5-cd9d507ab931','d2269b76-a809-ff8e-a049-175be753d76d','76cadce8-e71a-a459-67d0-bc9fcf887d99',16,'Лекция'),
('b60fd33f-4f9b-5240-beac-fa4c8c8d688b','7233814c-284e-6908-b9bf-16af34cb4eee','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a',16,'Лекция'),
('9113be36-3d36-93b7-f2cf-2f21344e8b79','f8e51df3-1a35-4b51-dc28-067c91c06945','869561a4-d3cb-2ead-e29a-2dfbb03893f2',8,'Лекция'),
('476f92ab-05fc-1182-aa79-8c0a2d332983','074f0843-a4c6-0aee-3841-d339de2197a6','33d48191-d6cf-964e-71f8-66e845d59590',8,'Лекция'),
('ee076c51-7f18-77cc-2eaa-c44cf1ec2908','293575e4-d6df-fed7-37a1-8eac7b7337cc','db41113e-95f9-2f72-2020-418caefd434d',16,'Лекция'),
('b46b1d02-bce4-b21f-a683-d207bf20507e','14bdd8ca-529e-89be-bde8-45b55bf641be','76cadce8-e71a-a459-67d0-bc9fcf887d99',16,'Лекция'),
('17711b2c-8e71-80f7-6f28-23f35d86c291','08ba2d6f-2381-95e1-6fb9-bdfc066b0cf5','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a',16,'Лекция'),
('e9869dd4-04b8-2774-c829-d05c70ca74c6','1d443f89-4005-fc28-a57c-12fb7060b150','869561a4-d3cb-2ead-e29a-2dfbb03893f2',16,'Лекция'),
('56b9ac2d-17b8-06e5-cbe2-59c9f095da7a','38201bc5-1b1a-fef7-b9ca-9510ed9d8593','33d48191-d6cf-964e-71f8-66e845d59590',8,'Лекция'),
('ce571129-567a-d5f0-1f71-a94dbcfb3f9e','ea400c7f-f351-9bfe-d2e8-7011f6a91af9','c30d1600-4923-2c99-6a25-c11612ad0faa',8,'Лекция');
INSERT INTO schedule_versions (id,period_id,parent_version_id,version_no,status,author_id,approved_by_id,approved_at,published_at,published_by_id) VALUES
('5ed7ad23-91eb-06b3-439c-248dea948711','45f743e7-cac5-3321-7d80-a5be5e8e8dff',NULL,1,'archived','d28d28f2-3ddd-b840-9604-56d6c984421c','d5389093-b0c5-338e-9cdf-d29d42602f02','2026-12-04 08:00+03','2026-12-05 08:00+03','d28d28f2-3ddd-b840-9604-56d6c984421c'),
('bde73ab1-7d85-a865-f692-402932bb965c','45f743e7-cac5-3321-7d80-a5be5e8e8dff','5ed7ad23-91eb-06b3-439c-248dea948711',2,'published','d28d28f2-3ddd-b840-9604-56d6c984421c','d5389093-b0c5-338e-9cdf-d29d42602f02','2026-12-05 08:00+03','2026-12-06 08:00+03','d28d28f2-3ddd-b840-9604-56d6c984421c'),
('7a79dcea-3c9e-62fa-8294-1b1f97eed704','45f743e7-cac5-3321-7d80-a5be5e8e8dff','bde73ab1-7d85-a865-f692-402932bb965c',3,'draft','d28d28f2-3ddd-b840-9604-56d6c984421c',NULL,NULL,NULL,NULL);
INSERT INTO lessons (id,curriculum_item_id,origin_lesson_id) VALUES
('575fc359-1d10-e7a1-5747-a6a1bc45d7df','5018ddf4-c2d4-98fb-80f5-3792e6082521',NULL),
('4c43bbcc-f976-1902-5801-62f2608c5afe','5018ddf4-c2d4-98fb-80f5-3792e6082521',NULL),
('dabe5155-6b19-51b9-1d85-07c375b7cc10','5018ddf4-c2d4-98fb-80f5-3792e6082521',NULL),
('b8718210-fa02-bc59-4738-d49153577f2f','5018ddf4-c2d4-98fb-80f5-3792e6082521',NULL),
('e7d572ad-223b-a895-b97b-9c17f2958339','5018ddf4-c2d4-98fb-80f5-3792e6082521',NULL),
('39a076f0-6ae6-71f7-fa3d-3c0c97ee007a','5018ddf4-c2d4-98fb-80f5-3792e6082521',NULL),
('46bd4639-8682-132a-2985-e31a61a60b09','5018ddf4-c2d4-98fb-80f5-3792e6082521',NULL),
('7897fab4-8044-69d8-9d70-e68af8097a8d','5018ddf4-c2d4-98fb-80f5-3792e6082521',NULL),
('6e29454a-874e-6c92-d104-5cdbbb0bfc28','6dfec832-d5bd-64ca-719f-9a538fd7bd98',NULL),
('f679d725-9a8d-7c87-3a73-9238567d8c4d','6dfec832-d5bd-64ca-719f-9a538fd7bd98',NULL),
('ad65abd2-de2f-ec35-5225-ac5d24b9182c','6dfec832-d5bd-64ca-719f-9a538fd7bd98',NULL),
('9dd9311f-e1ac-b402-87b8-5e0a56b55e9b','6dfec832-d5bd-64ca-719f-9a538fd7bd98',NULL),
('1c522048-dd91-fde1-43f4-5d3c0aa49f95','6dfec832-d5bd-64ca-719f-9a538fd7bd98',NULL),
('20ac463b-b504-5922-0799-98c882b57cc0','6dfec832-d5bd-64ca-719f-9a538fd7bd98',NULL),
('69b26dda-0030-10ed-4c15-3a2eef5343f6','6dfec832-d5bd-64ca-719f-9a538fd7bd98',NULL),
('7c548477-1f48-1100-84f4-3e551bbce706','6dfec832-d5bd-64ca-719f-9a538fd7bd98',NULL),
('d2a88b45-fada-c75d-153c-fdcef7b3dac8','5947b0da-cbd7-a629-e78a-698f8ea5aafc',NULL),
('e12e70e5-8889-371c-1951-d39254d4643f','5947b0da-cbd7-a629-e78a-698f8ea5aafc',NULL),
('f51fbc01-ca1f-52b0-585f-345055f281c7','5947b0da-cbd7-a629-e78a-698f8ea5aafc',NULL),
('1e2b92bf-7c3e-616a-34ce-be694d0712af','5947b0da-cbd7-a629-e78a-698f8ea5aafc',NULL),
('35c3999b-5446-620f-3ec0-0ce643c77203','5947b0da-cbd7-a629-e78a-698f8ea5aafc',NULL),
('2fa48f77-a96c-535a-60de-377fe9fa41f2','5947b0da-cbd7-a629-e78a-698f8ea5aafc',NULL),
('dd3a8a9e-3079-90ef-4119-14f0bd88d239','5947b0da-cbd7-a629-e78a-698f8ea5aafc',NULL),
('b04b930b-77f8-6782-5225-710c95f09e69','5947b0da-cbd7-a629-e78a-698f8ea5aafc',NULL),
('4c647a02-e5e2-4edb-20e7-50488ff68789','35e7990f-cf5e-7ecf-ba2a-3c208845ad39',NULL),
('1675ab2f-9d0f-a888-b8ca-27bb0ac32635','35e7990f-cf5e-7ecf-ba2a-3c208845ad39',NULL),
('3e814bef-4020-5ba0-ff34-4526a6aba59e','35e7990f-cf5e-7ecf-ba2a-3c208845ad39',NULL),
('a9cb0506-9f4b-7646-9417-c6608a6ebd56','35e7990f-cf5e-7ecf-ba2a-3c208845ad39',NULL),
('41ed1d22-c9ef-f20d-41d1-c96a768f2ea1','35e7990f-cf5e-7ecf-ba2a-3c208845ad39',NULL),
('3dbfab10-110a-a2c5-8e75-c57b3a40f8b8','35e7990f-cf5e-7ecf-ba2a-3c208845ad39',NULL),
('286f4975-c044-4288-e329-ab649d8c5331','35e7990f-cf5e-7ecf-ba2a-3c208845ad39',NULL),
('c65505a0-158e-e4e7-b7c3-275e1c6c3941','35e7990f-cf5e-7ecf-ba2a-3c208845ad39',NULL),
('bb4ae41a-1bc6-fd30-c952-45cd51f6b2c0','d88b3e74-9657-99b8-a0a6-24968fb176b7',NULL),
('0acd4a82-c8e7-779b-6924-0c4225afa9ae','d88b3e74-9657-99b8-a0a6-24968fb176b7',NULL),
('3b5bed29-eaf3-2bc0-69c5-5a0c510dca20','d88b3e74-9657-99b8-a0a6-24968fb176b7',NULL),
('a927c0f0-35ec-f7ce-0438-7f80adf790d5','d88b3e74-9657-99b8-a0a6-24968fb176b7',NULL),
('c0e122a1-eaf0-fe37-0f10-81e9403f55df','9767176e-cce0-3790-d6c4-88e496cce134',NULL),
('07a6031d-dcd1-9a68-57df-66f4c6521a71','9767176e-cce0-3790-d6c4-88e496cce134',NULL),
('cb70e375-e36d-54ce-ebf4-e1c6e99f244f','9767176e-cce0-3790-d6c4-88e496cce134',NULL),
('0365e3e7-c93d-7d5d-6ed5-b1ed06b704cb','9767176e-cce0-3790-d6c4-88e496cce134',NULL),
('9b1607c7-ceb4-da2a-8877-3b693f7cfc6a','43fb8b93-254e-14fe-521f-abd6996120e5',NULL),
('b1e224ab-bfad-3e2b-6c21-c3f9b65932c9','43fb8b93-254e-14fe-521f-abd6996120e5',NULL),
('040ea800-26e0-a018-9264-52c31c5d7351','43fb8b93-254e-14fe-521f-abd6996120e5',NULL),
('1db7c08c-dfce-901b-6928-a2cbc8f2cdde','43fb8b93-254e-14fe-521f-abd6996120e5',NULL),
('ccc2ef07-8703-db99-07a0-6e88ba501796','43fb8b93-254e-14fe-521f-abd6996120e5',NULL),
('2a093fdd-f4f7-0046-2082-e708a2f51272','43fb8b93-254e-14fe-521f-abd6996120e5',NULL),
('97390397-025f-24eb-2f14-e4bc484120e0','43fb8b93-254e-14fe-521f-abd6996120e5',NULL),
('b56ba625-e275-d8ca-54b4-085b70582c5c','43fb8b93-254e-14fe-521f-abd6996120e5',NULL),
('ac4016a1-263d-5d1e-ed79-38c06a9a21ea','f1ee2151-6410-30f5-7757-f8c5edeac107',NULL),
('6397d4ae-f249-9f13-02a7-6cf6e37ee284','f1ee2151-6410-30f5-7757-f8c5edeac107',NULL),
('e948c9d3-7b37-733a-f473-3addcb2a75b6','f1ee2151-6410-30f5-7757-f8c5edeac107',NULL),
('c720f517-5557-ba30-e02e-30b2f3cf27b5','f1ee2151-6410-30f5-7757-f8c5edeac107',NULL),
('af9fbcbd-fb5b-57ec-61a2-6b6c5a744973','f1ee2151-6410-30f5-7757-f8c5edeac107',NULL),
('f5a42f55-50eb-0033-18be-fd61e0d24cc2','f1ee2151-6410-30f5-7757-f8c5edeac107',NULL),
('03ae587e-6971-7713-abe7-f7a6433bf89a','f1ee2151-6410-30f5-7757-f8c5edeac107',NULL),
('e2ffea5f-0ddb-048f-b522-dafa5faedebd','f1ee2151-6410-30f5-7757-f8c5edeac107',NULL),
('71aeac24-ee65-11ec-d8a3-e3f3238d34f8','d2269b76-a809-ff8e-a049-175be753d76d',NULL),
('6cf7f37c-b25b-9a2d-d1c1-3df9e77a2040','d2269b76-a809-ff8e-a049-175be753d76d',NULL),
('51c98a40-9aa6-f586-c336-c5780d070fd7','d2269b76-a809-ff8e-a049-175be753d76d',NULL),
('eb88ce8a-d1b5-6307-b6de-2db65ecc2240','d2269b76-a809-ff8e-a049-175be753d76d',NULL),
('225f1f23-8880-52a2-bb6d-2d627ea25825','d2269b76-a809-ff8e-a049-175be753d76d',NULL),
('e61466d4-65f8-f5f6-1673-5af035019694','d2269b76-a809-ff8e-a049-175be753d76d',NULL),
('b374c0e6-963b-7713-096a-a395af72ceff','d2269b76-a809-ff8e-a049-175be753d76d',NULL),
('baf43929-8220-0f4d-1d37-621a3fa9c9fd','d2269b76-a809-ff8e-a049-175be753d76d',NULL),
('09430556-4f04-2aa5-19d2-ff297451e588','7233814c-284e-6908-b9bf-16af34cb4eee',NULL),
('f8c46fa5-4280-0359-2c93-32952b18666f','7233814c-284e-6908-b9bf-16af34cb4eee',NULL),
('ee51d8c9-f5b2-4c38-4642-46d9f7b4f45b','7233814c-284e-6908-b9bf-16af34cb4eee',NULL),
('3bf21d39-9803-2272-4eea-e73420cf8c83','7233814c-284e-6908-b9bf-16af34cb4eee',NULL),
('0fe59535-dc47-50b2-560d-6b729feff6fe','7233814c-284e-6908-b9bf-16af34cb4eee',NULL),
('abf160a8-f21e-4640-c674-7888b52ecc34','7233814c-284e-6908-b9bf-16af34cb4eee',NULL),
('455ca405-163d-67cd-ac46-341cb0c50e9a','7233814c-284e-6908-b9bf-16af34cb4eee',NULL),
('a88945f1-8d02-79b6-42f7-e1f6dd458da3','7233814c-284e-6908-b9bf-16af34cb4eee',NULL),
('797def37-bca2-a38a-eabd-2658cab3a75c','f8e51df3-1a35-4b51-dc28-067c91c06945',NULL),
('9e8cf0f7-2e9f-de7b-1e09-4ec69673212f','f8e51df3-1a35-4b51-dc28-067c91c06945',NULL),
('9ed07643-7aee-50c2-da94-dca9b65e8988','f8e51df3-1a35-4b51-dc28-067c91c06945',NULL),
('cbef74c4-16bc-0a36-2a44-f144b4b93f9e','f8e51df3-1a35-4b51-dc28-067c91c06945',NULL),
('14283bf5-4719-dab8-e128-2a13695761a9','074f0843-a4c6-0aee-3841-d339de2197a6',NULL),
('221b9a78-17d0-bee9-97b7-c00935643f36','074f0843-a4c6-0aee-3841-d339de2197a6',NULL),
('deced2de-f6f8-2280-3b28-e86cf0daa80b','074f0843-a4c6-0aee-3841-d339de2197a6',NULL),
('e133213b-7ca7-bd5a-919b-c5ca04d46bc3','074f0843-a4c6-0aee-3841-d339de2197a6',NULL),
('a54ae01a-8ba6-e9ce-4b8f-07aaa1a30f38','293575e4-d6df-fed7-37a1-8eac7b7337cc',NULL),
('eefc88ab-5c4b-4803-7020-fc96a1879d5d','293575e4-d6df-fed7-37a1-8eac7b7337cc',NULL),
('23ad47d4-0b3f-9eb9-c58e-2eca7712df5e','293575e4-d6df-fed7-37a1-8eac7b7337cc',NULL),
('1ea2c019-23bd-88ac-a9c1-264511ccdd9a','293575e4-d6df-fed7-37a1-8eac7b7337cc',NULL),
('d4e3c341-b9f4-f06a-27c6-f245ea6ff845','293575e4-d6df-fed7-37a1-8eac7b7337cc',NULL),
('65823541-0532-6917-3b6b-9a2ff5d1608e','293575e4-d6df-fed7-37a1-8eac7b7337cc',NULL),
('6561e4a0-8150-d757-3432-a0c817b5c226','293575e4-d6df-fed7-37a1-8eac7b7337cc',NULL),
('415efd48-12ed-cc7f-a196-a9d1dd6646a9','293575e4-d6df-fed7-37a1-8eac7b7337cc',NULL),
('477d0c45-0ebc-876a-438b-441bb6d33d3a','14bdd8ca-529e-89be-bde8-45b55bf641be',NULL),
('0914b724-17f2-7e94-6312-67d5e43fcfa6','14bdd8ca-529e-89be-bde8-45b55bf641be',NULL),
('e8b5d294-6101-32f8-93e7-32457708a13d','14bdd8ca-529e-89be-bde8-45b55bf641be',NULL),
('42a7fbef-f437-e988-df5b-be7c79c6d363','14bdd8ca-529e-89be-bde8-45b55bf641be',NULL),
('5f32889d-d273-464c-1ebf-27dac1004a50','14bdd8ca-529e-89be-bde8-45b55bf641be',NULL),
('455bea10-4414-0609-2a0a-7348ed6cab9d','14bdd8ca-529e-89be-bde8-45b55bf641be',NULL),
('87437adf-42b5-2d17-3857-bd68168f2906','14bdd8ca-529e-89be-bde8-45b55bf641be',NULL),
('464fd889-1552-45c9-7919-68da84197a56','14bdd8ca-529e-89be-bde8-45b55bf641be',NULL),
('d778a589-d1fb-5597-e4ab-8339788fdc1b','08ba2d6f-2381-95e1-6fb9-bdfc066b0cf5',NULL),
('74d99da8-133e-77f9-643f-fa7b1ed4c39b','08ba2d6f-2381-95e1-6fb9-bdfc066b0cf5',NULL),
('757c4e75-0625-2939-f5d5-f293f74523b1','08ba2d6f-2381-95e1-6fb9-bdfc066b0cf5',NULL),
('8576d7c6-b784-cea9-5fa3-5ae9979976cc','08ba2d6f-2381-95e1-6fb9-bdfc066b0cf5',NULL),
('813664c4-631e-e254-8c25-2d6aa4676498','08ba2d6f-2381-95e1-6fb9-bdfc066b0cf5',NULL),
('f7168992-ed96-ad54-63ee-b002bb6f0ca5','08ba2d6f-2381-95e1-6fb9-bdfc066b0cf5',NULL),
('cf20f5c9-daea-c896-7ad7-935d5279ea4a','08ba2d6f-2381-95e1-6fb9-bdfc066b0cf5',NULL),
('7f8e4c56-5b20-7a4d-f07a-3b8bdd62f9ad','08ba2d6f-2381-95e1-6fb9-bdfc066b0cf5',NULL),
('06fc2e56-7a51-274e-84d6-b7f6ee040aca','1d443f89-4005-fc28-a57c-12fb7060b150',NULL),
('7ce1316a-90c8-e1b8-81a2-977e65e5d06a','1d443f89-4005-fc28-a57c-12fb7060b150',NULL),
('49021b80-ff55-e085-8763-46af509cc247','1d443f89-4005-fc28-a57c-12fb7060b150',NULL),
('427c107d-747c-4661-eaec-37898a720e1b','1d443f89-4005-fc28-a57c-12fb7060b150',NULL),
('90279cba-0310-7bf3-d805-70a2a5b4ed89','1d443f89-4005-fc28-a57c-12fb7060b150',NULL),
('08893b72-fb8a-0b48-1807-8374520ee53c','1d443f89-4005-fc28-a57c-12fb7060b150',NULL),
('03fe2c6f-0cc1-f9d5-7be0-542cf618efa1','1d443f89-4005-fc28-a57c-12fb7060b150',NULL),
('8ec51e6e-be75-0f2a-edd5-f01e619c9fbe','1d443f89-4005-fc28-a57c-12fb7060b150',NULL),
('18e3a415-422a-9607-b1f1-00f7cfa47b5b','38201bc5-1b1a-fef7-b9ca-9510ed9d8593',NULL),
('208376eb-8f7e-0d09-0dd7-73f2f18b40d9','38201bc5-1b1a-fef7-b9ca-9510ed9d8593',NULL),
('df44f19d-c236-9cd1-b039-82578ca0a24a','38201bc5-1b1a-fef7-b9ca-9510ed9d8593',NULL),
('4dd3cbe6-c8f1-1e18-4ff9-98c33b3ead00','38201bc5-1b1a-fef7-b9ca-9510ed9d8593',NULL),
('19b2871a-00e4-c0d6-b1f5-1a64a3e314c5','ea400c7f-f351-9bfe-d2e8-7011f6a91af9',NULL),
('6a6cc562-aab5-bc08-8157-63537396020c','ea400c7f-f351-9bfe-d2e8-7011f6a91af9',NULL),
('6d06c115-0620-aac0-6bca-a7b1b498471f','ea400c7f-f351-9bfe-d2e8-7011f6a91af9',NULL),
('34b36e1b-e31d-f1a0-1194-a0a8277dd5ba','ea400c7f-f351-9bfe-d2e8-7011f6a91af9',NULL);
INSERT INTO lesson_versions (id,version_id,lesson_id,teaching_assignment_id,teacher_id,room_id,day,bell_slot_id,starts_at,ends_at,academic_hours,format,status,platform,meeting_url,locked) VALUES
('6431cc5f-83fb-7d2c-fd7b-558ca8f61628','5ed7ad23-91eb-06b3-439c-248dea948711','575fc359-1d10-e7a1-5747-a6a1bc45d7df','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-07','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('d9986969-acf3-eb4e-ef4f-cc63ea370e18','bde73ab1-7d85-a865-f692-402932bb965c','575fc359-1d10-e7a1-5747-a6a1bc45d7df','0760a82f-2285-89d7-1910-15f27077ce0e','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-07','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('d5302ed5-229b-41a8-7ebc-895096847ee4','7a79dcea-3c9e-62fa-8294-1b1f97eed704','575fc359-1d10-e7a1-5747-a6a1bc45d7df','0760a82f-2285-89d7-1910-15f27077ce0e','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-07','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('0b4977dc-8bb0-319e-6284-6a3e0d27b77e','5ed7ad23-91eb-06b3-439c-248dea948711','4c43bbcc-f976-1902-5801-62f2608c5afe','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-10','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('72376289-cd14-d2c3-2e3f-372ec5e057a6','bde73ab1-7d85-a865-f692-402932bb965c','4c43bbcc-f976-1902-5801-62f2608c5afe','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-10','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('62900f91-a53c-43b9-3014-ca87746d5789','7a79dcea-3c9e-62fa-8294-1b1f97eed704','4c43bbcc-f976-1902-5801-62f2608c5afe','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-10','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('69117aea-a596-d87e-cccd-5e53be5fa4cf','5ed7ad23-91eb-06b3-439c-248dea948711','dabe5155-6b19-51b9-1d85-07c375b7cc10','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-14','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('ef12ab03-226f-27a2-fcee-e3562815112a','bde73ab1-7d85-a865-f692-402932bb965c','dabe5155-6b19-51b9-1d85-07c375b7cc10','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-14','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('e0a353b9-e41d-12c6-7405-8e3ee62bb935','7a79dcea-3c9e-62fa-8294-1b1f97eed704','dabe5155-6b19-51b9-1d85-07c375b7cc10','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-14','71f98468-b5ab-3bb4-3b3e-6f7b61290426','15:40','17:10',2,'Лекция','scheduled',NULL,NULL,false),
('ca367905-a6c5-8428-c528-d8fd081b50d2','5ed7ad23-91eb-06b3-439c-248dea948711','b8718210-fa02-bc59-4738-d49153577f2f','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-17','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('13ef2a3e-6f5d-3df3-b324-4eb130c8f14b','bde73ab1-7d85-a865-f692-402932bb965c','b8718210-fa02-bc59-4738-d49153577f2f','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-17','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('8518c110-6f0c-75e6-cc8a-672f2e618678','7a79dcea-3c9e-62fa-8294-1b1f97eed704','b8718210-fa02-bc59-4738-d49153577f2f','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-17','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('0035b9d7-ac99-04f7-b58a-e08fd824e59b','5ed7ad23-91eb-06b3-439c-248dea948711','e7d572ad-223b-a895-b97b-9c17f2958339','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-21','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('80b7b861-8a23-5428-51db-c69d0b9060bd','bde73ab1-7d85-a865-f692-402932bb965c','e7d572ad-223b-a895-b97b-9c17f2958339','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-21','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('524be037-eac1-25e6-f7ba-cef5ec573392','7a79dcea-3c9e-62fa-8294-1b1f97eed704','e7d572ad-223b-a895-b97b-9c17f2958339','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-21','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('865c7adc-a008-b85c-7d85-8b17c583c7c6','5ed7ad23-91eb-06b3-439c-248dea948711','39a076f0-6ae6-71f7-fa3d-3c0c97ee007a','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-24','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('a4f47005-351d-7096-9058-be3e73acb98d','bde73ab1-7d85-a865-f692-402932bb965c','39a076f0-6ae6-71f7-fa3d-3c0c97ee007a','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-24','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('c390e4db-449b-458d-c6cc-027576ce9614','7a79dcea-3c9e-62fa-8294-1b1f97eed704','39a076f0-6ae6-71f7-fa3d-3c0c97ee007a','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-24','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('67879d73-20f3-2f54-3422-adb94319b194','5ed7ad23-91eb-06b3-439c-248dea948711','46bd4639-8682-132a-2985-e31a61a60b09','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-28','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('899f1e49-9833-aad2-fdee-15a9d9416c81','bde73ab1-7d85-a865-f692-402932bb965c','46bd4639-8682-132a-2985-e31a61a60b09','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-28','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('46dadcf6-c068-85f5-14ea-07a99968d568','7a79dcea-3c9e-62fa-8294-1b1f97eed704','46bd4639-8682-132a-2985-e31a61a60b09','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-28','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('6a133487-4449-b1a0-e9f8-2c2a167b38fb','5ed7ad23-91eb-06b3-439c-248dea948711','7897fab4-8044-69d8-9d70-e68af8097a8d','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-31','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('9e93061c-a743-1e49-5916-426d0d5bd010','bde73ab1-7d85-a865-f692-402932bb965c','7897fab4-8044-69d8-9d70-e68af8097a8d','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-31','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('aa68b08f-1542-6a07-9ab5-429f772c3173','7a79dcea-3c9e-62fa-8294-1b1f97eed704','7897fab4-8044-69d8-9d70-e68af8097a8d','0760a82f-2285-89d7-1910-15f27077ce0e','33d48191-d6cf-964e-71f8-66e845d59590','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-31','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('a45fcb23-7cdc-3432-32c0-c51653db6412','5ed7ad23-91eb-06b3-439c-248dea948711','6e29454a-874e-6c92-d104-5cdbbb0bfc28','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-07','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('90c4ec79-b6c1-f303-4081-afff1e61d60f','bde73ab1-7d85-a865-f692-402932bb965c','6e29454a-874e-6c92-d104-5cdbbb0bfc28','a16e085d-05c3-f941-29c8-d2f590004677','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-07','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('6d1916e7-112a-dcc2-40e2-0bb300837a40','7a79dcea-3c9e-62fa-8294-1b1f97eed704','6e29454a-874e-6c92-d104-5cdbbb0bfc28','a16e085d-05c3-f941-29c8-d2f590004677','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-07','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('74cf4596-7999-fddf-da5d-e1baddd43329','5ed7ad23-91eb-06b3-439c-248dea948711','f679d725-9a8d-7c87-3a73-9238567d8c4d','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-10','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('8443a3cf-b4ce-f2f3-0c2f-d68f4ab83fad','bde73ab1-7d85-a865-f692-402932bb965c','f679d725-9a8d-7c87-3a73-9238567d8c4d','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-10','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('7cdf6278-bd0b-9ea5-1664-c7f0185669bc','7a79dcea-3c9e-62fa-8294-1b1f97eed704','f679d725-9a8d-7c87-3a73-9238567d8c4d','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-10','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('4a078857-f3a6-22cd-2e10-b7425612be7b','5ed7ad23-91eb-06b3-439c-248dea948711','ad65abd2-de2f-ec35-5225-ac5d24b9182c','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-14','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('1dd92caf-5eb6-87ec-6c60-439a6646a458','bde73ab1-7d85-a865-f692-402932bb965c','ad65abd2-de2f-ec35-5225-ac5d24b9182c','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-14','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('66c14f56-8ec1-f201-a91f-de3c95dc1f99','7a79dcea-3c9e-62fa-8294-1b1f97eed704','ad65abd2-de2f-ec35-5225-ac5d24b9182c','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-14','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('226b6ecf-4916-3746-02c1-98dfa67f7f69','5ed7ad23-91eb-06b3-439c-248dea948711','9dd9311f-e1ac-b402-87b8-5e0a56b55e9b','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-17','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('2f9ae42f-eb8c-0e52-61cd-af8eb9acc2d5','bde73ab1-7d85-a865-f692-402932bb965c','9dd9311f-e1ac-b402-87b8-5e0a56b55e9b','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-17','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('a45c945a-df0a-318a-14b4-daf9cefd9430','7a79dcea-3c9e-62fa-8294-1b1f97eed704','9dd9311f-e1ac-b402-87b8-5e0a56b55e9b','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-17','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('b120315a-a71d-f064-0d67-bfe7d27e9c23','5ed7ad23-91eb-06b3-439c-248dea948711','1c522048-dd91-fde1-43f4-5d3c0aa49f95','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-21','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('860d357e-ceee-c64a-9bd3-45f17a607115','bde73ab1-7d85-a865-f692-402932bb965c','1c522048-dd91-fde1-43f4-5d3c0aa49f95','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-21','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('b99833a8-f695-6f2b-dc2f-30c0f2db16a5','7a79dcea-3c9e-62fa-8294-1b1f97eed704','1c522048-dd91-fde1-43f4-5d3c0aa49f95','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-21','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('88125108-5b42-b132-4d07-93e3d1112355','5ed7ad23-91eb-06b3-439c-248dea948711','20ac463b-b504-5922-0799-98c882b57cc0','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-24','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('4d6bf0de-4942-6a79-fabf-f8188f494374','bde73ab1-7d85-a865-f692-402932bb965c','20ac463b-b504-5922-0799-98c882b57cc0','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-24','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('917de926-0f51-e562-8221-25b1de18ed8f','7a79dcea-3c9e-62fa-8294-1b1f97eed704','20ac463b-b504-5922-0799-98c882b57cc0','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-24','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('10ef873c-3419-91f0-3b67-655d905ad151','5ed7ad23-91eb-06b3-439c-248dea948711','69b26dda-0030-10ed-4c15-3a2eef5343f6','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-28','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('d4495208-9ffa-35f8-35b7-87615d5ab67c','bde73ab1-7d85-a865-f692-402932bb965c','69b26dda-0030-10ed-4c15-3a2eef5343f6','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-28','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('19673635-ba1d-d320-b30a-fd9803b9709c','7a79dcea-3c9e-62fa-8294-1b1f97eed704','69b26dda-0030-10ed-4c15-3a2eef5343f6','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-28','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('fb4b4b22-c13a-acbb-bf66-33284f29ff7b','5ed7ad23-91eb-06b3-439c-248dea948711','7c548477-1f48-1100-84f4-3e551bbce706','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-31','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('76be0bce-4012-ccd0-f226-117ea382f570','bde73ab1-7d85-a865-f692-402932bb965c','7c548477-1f48-1100-84f4-3e551bbce706','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-31','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('34f91655-18fc-c6df-bf2f-ec3eb9ee8676','7a79dcea-3c9e-62fa-8294-1b1f97eed704','7c548477-1f48-1100-84f4-3e551bbce706','a16e085d-05c3-f941-29c8-d2f590004677','c30d1600-4923-2c99-6a25-c11612ad0faa','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-31','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('47b0ce82-5561-62bd-31e0-ccd9f5e0ebc2','5ed7ad23-91eb-06b3-439c-248dea948711','d2a88b45-fada-c75d-153c-fdcef7b3dac8','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-08','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('218b03b9-28ea-ff2e-db76-ca8ce69a1019','bde73ab1-7d85-a865-f692-402932bb965c','d2a88b45-fada-c75d-153c-fdcef7b3dac8','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-08','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('785a7e67-39b5-0f42-3f16-0c780f47860f','7a79dcea-3c9e-62fa-8294-1b1f97eed704','d2a88b45-fada-c75d-153c-fdcef7b3dac8','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-08','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('86f63188-606e-1b24-d929-3dd8f787aa0c','5ed7ad23-91eb-06b3-439c-248dea948711','e12e70e5-8889-371c-1951-d39254d4643f','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-11','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('411c6547-a4fa-d739-ae0b-c0f1ed078f98','bde73ab1-7d85-a865-f692-402932bb965c','e12e70e5-8889-371c-1951-d39254d4643f','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-11','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('76a842be-2b76-90ab-9aa7-70e0ddbe7256','7a79dcea-3c9e-62fa-8294-1b1f97eed704','e12e70e5-8889-371c-1951-d39254d4643f','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-11','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('363d0afd-d575-6f38-a6f6-6f99ee8b60da','5ed7ad23-91eb-06b3-439c-248dea948711','f51fbc01-ca1f-52b0-585f-345055f281c7','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-15','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('4ab9955c-ded9-1e63-9c39-0e1e288a837c','bde73ab1-7d85-a865-f692-402932bb965c','f51fbc01-ca1f-52b0-585f-345055f281c7','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-15','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('3e14a23f-d869-b811-7393-76aff605fcce','7a79dcea-3c9e-62fa-8294-1b1f97eed704','f51fbc01-ca1f-52b0-585f-345055f281c7','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-15','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('927fbd0b-8cb7-161a-5a0e-d7ec2b2de4e1','5ed7ad23-91eb-06b3-439c-248dea948711','1e2b92bf-7c3e-616a-34ce-be694d0712af','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-18','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('8f93e976-ab09-7d88-abc6-d4637ad21dfe','bde73ab1-7d85-a865-f692-402932bb965c','1e2b92bf-7c3e-616a-34ce-be694d0712af','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-18','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('13e99d37-bd61-ac4f-bc53-3ce4f05af4cc','7a79dcea-3c9e-62fa-8294-1b1f97eed704','1e2b92bf-7c3e-616a-34ce-be694d0712af','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-18','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('b3252002-7fda-2b51-1e0f-a434d9ac4975','5ed7ad23-91eb-06b3-439c-248dea948711','35c3999b-5446-620f-3ec0-0ce643c77203','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-22','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('452a9022-085f-c236-4692-6b66c315e7f7','bde73ab1-7d85-a865-f692-402932bb965c','35c3999b-5446-620f-3ec0-0ce643c77203','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-22','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('abbbea15-7c32-93a9-3009-2a8d05875eae','7a79dcea-3c9e-62fa-8294-1b1f97eed704','35c3999b-5446-620f-3ec0-0ce643c77203','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-22','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('8ed479ab-cfc6-0003-4d4b-ab7620a4d00e','5ed7ad23-91eb-06b3-439c-248dea948711','2fa48f77-a96c-535a-60de-377fe9fa41f2','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-25','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('3942128c-621b-e0ad-7c1c-75d2e90a939b','bde73ab1-7d85-a865-f692-402932bb965c','2fa48f77-a96c-535a-60de-377fe9fa41f2','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-25','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('c76ae4d3-3b29-2a47-fb98-a330d699f34a','7a79dcea-3c9e-62fa-8294-1b1f97eed704','2fa48f77-a96c-535a-60de-377fe9fa41f2','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-25','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('76278914-c19c-a492-00fc-fc2f90aae0b5','5ed7ad23-91eb-06b3-439c-248dea948711','dd3a8a9e-3079-90ef-4119-14f0bd88d239','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-29','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('bece0b3c-9bb9-17b7-959e-d45fbc2bb83c','bde73ab1-7d85-a865-f692-402932bb965c','dd3a8a9e-3079-90ef-4119-14f0bd88d239','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-29','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('852aad5b-b827-0fa6-2acf-1187946ab532','7a79dcea-3c9e-62fa-8294-1b1f97eed704','dd3a8a9e-3079-90ef-4119-14f0bd88d239','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-29','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('1c152f45-aa40-1524-b90f-b656b6243953','5ed7ad23-91eb-06b3-439c-248dea948711','b04b930b-77f8-6782-5225-710c95f09e69','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2027-01-01','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('f5224e5d-0acf-648c-a2f7-3dea9dc811d4','bde73ab1-7d85-a865-f692-402932bb965c','b04b930b-77f8-6782-5225-710c95f09e69','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2027-01-01','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('4fbf490c-3a01-ada6-a93f-f0c126d55576','7a79dcea-3c9e-62fa-8294-1b1f97eed704','b04b930b-77f8-6782-5225-710c95f09e69','aedb3009-a804-bdf2-ae6b-e1978cade4d3','db41113e-95f9-2f72-2020-418caefd434d','8c3ccf34-b48c-bfce-0b08-39ca07092946','2027-01-01','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('2ad1095f-1002-c4c0-7cb2-817232038848','5ed7ad23-91eb-06b3-439c-248dea948711','4c647a02-e5e2-4edb-20e7-50488ff68789','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-08','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('8bde367c-f338-981d-ced3-0d97e328de72','bde73ab1-7d85-a865-f692-402932bb965c','4c647a02-e5e2-4edb-20e7-50488ff68789','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-08','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('953d6127-acb1-7bd3-0c1c-933cf23e21ce','7a79dcea-3c9e-62fa-8294-1b1f97eed704','4c647a02-e5e2-4edb-20e7-50488ff68789','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-08','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('4c8aa792-8890-8886-47fd-31178e52f94d','5ed7ad23-91eb-06b3-439c-248dea948711','1675ab2f-9d0f-a888-b8ca-27bb0ac32635','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-11','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('651ded7b-9efd-15b7-7394-529747d5fa69','bde73ab1-7d85-a865-f692-402932bb965c','1675ab2f-9d0f-a888-b8ca-27bb0ac32635','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-11','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('0d0b4bb5-6a7c-9814-5631-ac398e91cb5f','7a79dcea-3c9e-62fa-8294-1b1f97eed704','1675ab2f-9d0f-a888-b8ca-27bb0ac32635','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-11','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('7b960f94-670a-0c60-8f0d-dede021a500a','5ed7ad23-91eb-06b3-439c-248dea948711','3e814bef-4020-5ba0-ff34-4526a6aba59e','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-15','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('a3da14c6-baa8-ae10-5d12-5a74aa565afb','bde73ab1-7d85-a865-f692-402932bb965c','3e814bef-4020-5ba0-ff34-4526a6aba59e','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-15','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('33d7d6e9-8487-da28-5dd4-b635ef2009fc','7a79dcea-3c9e-62fa-8294-1b1f97eed704','3e814bef-4020-5ba0-ff34-4526a6aba59e','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-15','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('1c75d59a-8e93-b552-3472-42ccbd74f88d','5ed7ad23-91eb-06b3-439c-248dea948711','a9cb0506-9f4b-7646-9417-c6608a6ebd56','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-18','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('9d333bf6-49d4-6779-56b7-65ab58f121c0','bde73ab1-7d85-a865-f692-402932bb965c','a9cb0506-9f4b-7646-9417-c6608a6ebd56','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-18','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('4f57ca4a-bdba-bb6f-a690-5d006bfc44f5','7a79dcea-3c9e-62fa-8294-1b1f97eed704','a9cb0506-9f4b-7646-9417-c6608a6ebd56','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-18','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('f78140b1-e173-87c5-1e8b-8feff77c89ef','5ed7ad23-91eb-06b3-439c-248dea948711','41ed1d22-c9ef-f20d-41d1-c96a768f2ea1','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-22','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('0f6d910d-a8b0-9861-b6c7-a6dad1cff421','bde73ab1-7d85-a865-f692-402932bb965c','41ed1d22-c9ef-f20d-41d1-c96a768f2ea1','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-22','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('ac0929f9-a704-8d81-24c1-b72518d84c49','7a79dcea-3c9e-62fa-8294-1b1f97eed704','41ed1d22-c9ef-f20d-41d1-c96a768f2ea1','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-22','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('cf702a78-6a79-150c-7246-cf62f0dbe424','5ed7ad23-91eb-06b3-439c-248dea948711','3dbfab10-110a-a2c5-8e75-c57b3a40f8b8','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-25','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('8976cfc4-c794-7dcb-c58e-b74c4240a682','bde73ab1-7d85-a865-f692-402932bb965c','3dbfab10-110a-a2c5-8e75-c57b3a40f8b8','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-25','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('92acdbf2-7b53-5378-a4fb-73661234e8aa','7a79dcea-3c9e-62fa-8294-1b1f97eed704','3dbfab10-110a-a2c5-8e75-c57b3a40f8b8','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-25','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('c99572b3-d2dd-5cd1-1fb2-7c72fe6bb294','5ed7ad23-91eb-06b3-439c-248dea948711','286f4975-c044-4288-e329-ab649d8c5331','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-29','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('828178c1-25a2-03a4-561d-2dfc3a5f9a61','bde73ab1-7d85-a865-f692-402932bb965c','286f4975-c044-4288-e329-ab649d8c5331','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-29','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('f4a0a245-fce5-96c7-bf96-a5d2fc2e9729','7a79dcea-3c9e-62fa-8294-1b1f97eed704','286f4975-c044-4288-e329-ab649d8c5331','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-29','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('6e01f756-8d00-104b-1239-6f3a58995f0a','5ed7ad23-91eb-06b3-439c-248dea948711','c65505a0-158e-e4e7-b7c3-275e1c6c3941','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2027-01-01','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('4f6d8e0c-1768-0f1b-18b6-288276c9d79c','bde73ab1-7d85-a865-f692-402932bb965c','c65505a0-158e-e4e7-b7c3-275e1c6c3941','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2027-01-01','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('379379b4-b69f-8c35-ab75-55843039a298','7a79dcea-3c9e-62fa-8294-1b1f97eed704','c65505a0-158e-e4e7-b7c3-275e1c6c3941','8df55b99-9619-27a5-a8f8-dc6d5802b3f4','76cadce8-e71a-a459-67d0-bc9fcf887d99','8c3ccf34-b48c-bfce-0b08-39ca07092946','2027-01-01','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('c4c9a1eb-b626-d287-6ec9-21e7b50eb6f5','5ed7ad23-91eb-06b3-439c-248dea948711','bb4ae41a-1bc6-fd30-c952-45cd51f6b2c0','f6e54501-15a3-f6f0-3480-0b30aa2a99fb','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-09','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('9d8ea160-ff30-8caf-f6e1-0e626d1616cf','bde73ab1-7d85-a865-f692-402932bb965c','bb4ae41a-1bc6-fd30-c952-45cd51f6b2c0','f6e54501-15a3-f6f0-3480-0b30aa2a99fb','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-09','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('a1ed2a93-b6a9-808e-209d-4dfef83f7cb4','7a79dcea-3c9e-62fa-8294-1b1f97eed704','bb4ae41a-1bc6-fd30-c952-45cd51f6b2c0','f6e54501-15a3-f6f0-3480-0b30aa2a99fb','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-09','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('0e1411f4-8f3f-ac7a-7b2e-6eeab3949ac3','5ed7ad23-91eb-06b3-439c-248dea948711','0acd4a82-c8e7-779b-6924-0c4225afa9ae','f6e54501-15a3-f6f0-3480-0b30aa2a99fb','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-16','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('7bf34229-b9f1-bd6f-08ef-c511f8e2dc99','bde73ab1-7d85-a865-f692-402932bb965c','0acd4a82-c8e7-779b-6924-0c4225afa9ae','f6e54501-15a3-f6f0-3480-0b30aa2a99fb','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-16','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('06b5731c-a168-8309-7b16-69607ad07f52','7a79dcea-3c9e-62fa-8294-1b1f97eed704','0acd4a82-c8e7-779b-6924-0c4225afa9ae','f6e54501-15a3-f6f0-3480-0b30aa2a99fb','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-16','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('f903d2e1-94b4-5570-5e81-58a027260e53','5ed7ad23-91eb-06b3-439c-248dea948711','3b5bed29-eaf3-2bc0-69c5-5a0c510dca20','f6e54501-15a3-f6f0-3480-0b30aa2a99fb','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-23','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('ef304b41-d96a-f2a4-4fb4-4e74a1c40cf9','bde73ab1-7d85-a865-f692-402932bb965c','3b5bed29-eaf3-2bc0-69c5-5a0c510dca20','f6e54501-15a3-f6f0-3480-0b30aa2a99fb','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-23','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('252be5fa-a1a7-12c7-d8a0-8196eff10f48','7a79dcea-3c9e-62fa-8294-1b1f97eed704','3b5bed29-eaf3-2bc0-69c5-5a0c510dca20','f6e54501-15a3-f6f0-3480-0b30aa2a99fb','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-23','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('2d69154b-0d6c-d9c6-5004-690a7257b659','5ed7ad23-91eb-06b3-439c-248dea948711','a927c0f0-35ec-f7ce-0438-7f80adf790d5','f6e54501-15a3-f6f0-3480-0b30aa2a99fb','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-30','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('d7c775a7-aabb-c310-0dba-db38ec7a5da8','bde73ab1-7d85-a865-f692-402932bb965c','a927c0f0-35ec-f7ce-0438-7f80adf790d5','f6e54501-15a3-f6f0-3480-0b30aa2a99fb','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-30','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('4ac2a6a4-849a-0262-c5ee-4d9c29fccf43','7a79dcea-3c9e-62fa-8294-1b1f97eed704','a927c0f0-35ec-f7ce-0438-7f80adf790d5','f6e54501-15a3-f6f0-3480-0b30aa2a99fb','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-30','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('8eef1e65-a51d-98d6-fbcb-75cc280d4c5d','5ed7ad23-91eb-06b3-439c-248dea948711','c0e122a1-eaf0-fe37-0f10-81e9403f55df','ef57c07b-fbcf-ef3c-7fd5-a0c41ed45fad','869561a4-d3cb-2ead-e29a-2dfbb03893f2','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-09','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('ecac841f-fc18-b382-ab0c-ab47c29d7fc2','bde73ab1-7d85-a865-f692-402932bb965c','c0e122a1-eaf0-fe37-0f10-81e9403f55df','ef57c07b-fbcf-ef3c-7fd5-a0c41ed45fad','869561a4-d3cb-2ead-e29a-2dfbb03893f2','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-09','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('bb143c33-c6c5-db8c-614b-fc59af9a8480','7a79dcea-3c9e-62fa-8294-1b1f97eed704','c0e122a1-eaf0-fe37-0f10-81e9403f55df','ef57c07b-fbcf-ef3c-7fd5-a0c41ed45fad','869561a4-d3cb-2ead-e29a-2dfbb03893f2','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-09','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('c0c4306e-1b0f-57c2-c5be-6da686a17acd','5ed7ad23-91eb-06b3-439c-248dea948711','07a6031d-dcd1-9a68-57df-66f4c6521a71','ef57c07b-fbcf-ef3c-7fd5-a0c41ed45fad','869561a4-d3cb-2ead-e29a-2dfbb03893f2','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-16','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('9d472328-a90c-8874-567e-f03e653aacea','bde73ab1-7d85-a865-f692-402932bb965c','07a6031d-dcd1-9a68-57df-66f4c6521a71','ef57c07b-fbcf-ef3c-7fd5-a0c41ed45fad','869561a4-d3cb-2ead-e29a-2dfbb03893f2','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-16','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('c00bc8a7-bae6-cce7-352d-a9274e93b7f8','7a79dcea-3c9e-62fa-8294-1b1f97eed704','07a6031d-dcd1-9a68-57df-66f4c6521a71','ef57c07b-fbcf-ef3c-7fd5-a0c41ed45fad','869561a4-d3cb-2ead-e29a-2dfbb03893f2','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-16','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('cffec886-0c8b-f3f0-8e3a-8ad7b562161d','5ed7ad23-91eb-06b3-439c-248dea948711','cb70e375-e36d-54ce-ebf4-e1c6e99f244f','ef57c07b-fbcf-ef3c-7fd5-a0c41ed45fad','869561a4-d3cb-2ead-e29a-2dfbb03893f2','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-23','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('af8cc121-2eef-2afc-a3e4-d808a2c54d17','bde73ab1-7d85-a865-f692-402932bb965c','cb70e375-e36d-54ce-ebf4-e1c6e99f244f','ef57c07b-fbcf-ef3c-7fd5-a0c41ed45fad','869561a4-d3cb-2ead-e29a-2dfbb03893f2','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-23','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('44dd41c7-697a-1584-68e0-dbde15e90e27','7a79dcea-3c9e-62fa-8294-1b1f97eed704','cb70e375-e36d-54ce-ebf4-e1c6e99f244f','ef57c07b-fbcf-ef3c-7fd5-a0c41ed45fad','869561a4-d3cb-2ead-e29a-2dfbb03893f2','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-23','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('10824587-6aa3-0ed0-2154-e197ccf42c5d','5ed7ad23-91eb-06b3-439c-248dea948711','0365e3e7-c93d-7d5d-6ed5-b1ed06b704cb','ef57c07b-fbcf-ef3c-7fd5-a0c41ed45fad','869561a4-d3cb-2ead-e29a-2dfbb03893f2','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-30','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('96cb0bd4-7f6c-625f-94ac-27aaa4663010','bde73ab1-7d85-a865-f692-402932bb965c','0365e3e7-c93d-7d5d-6ed5-b1ed06b704cb','ef57c07b-fbcf-ef3c-7fd5-a0c41ed45fad','869561a4-d3cb-2ead-e29a-2dfbb03893f2','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-30','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('0c544ff7-4131-7316-82a0-c0c3a5d13f40','7a79dcea-3c9e-62fa-8294-1b1f97eed704','0365e3e7-c93d-7d5d-6ed5-b1ed06b704cb','ef57c07b-fbcf-ef3c-7fd5-a0c41ed45fad','869561a4-d3cb-2ead-e29a-2dfbb03893f2','8c3ccf34-b48c-bfce-0b08-39ca07092946','2026-12-30','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('c7b20f34-459d-2407-80c0-0fe43c7ade86','5ed7ad23-91eb-06b3-439c-248dea948711','9b1607c7-ceb4-da2a-8877-3b693f7cfc6a','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-07','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('ac1ea58d-f202-cbf1-b9f5-1d69bcc42d0b','bde73ab1-7d85-a865-f692-402932bb965c','9b1607c7-ceb4-da2a-8877-3b693f7cfc6a','765f0055-0a31-5b3e-3b69-6444cc1cec00','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-07','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('ee787f25-840d-f198-91e9-5610eb995817','7a79dcea-3c9e-62fa-8294-1b1f97eed704','9b1607c7-ceb4-da2a-8877-3b693f7cfc6a','765f0055-0a31-5b3e-3b69-6444cc1cec00','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-07','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('20d70501-9a54-8b87-0590-88df9b2a856c','5ed7ad23-91eb-06b3-439c-248dea948711','b1e224ab-bfad-3e2b-6c21-c3f9b65932c9','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-10','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('54ac38a0-0db0-eeec-9b71-2fdf24f0d6aa','bde73ab1-7d85-a865-f692-402932bb965c','b1e224ab-bfad-3e2b-6c21-c3f9b65932c9','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-10','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('b82b568a-3739-9f15-bab2-732e9b328b14','7a79dcea-3c9e-62fa-8294-1b1f97eed704','b1e224ab-bfad-3e2b-6c21-c3f9b65932c9','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-10','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('496de6cc-9243-7771-9b80-881cfb1f6b61','5ed7ad23-91eb-06b3-439c-248dea948711','040ea800-26e0-a018-9264-52c31c5d7351','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-14','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('989e65c6-c677-22d5-3ec7-be264ee7a960','bde73ab1-7d85-a865-f692-402932bb965c','040ea800-26e0-a018-9264-52c31c5d7351','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-14','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('2778f7b5-062f-e0e0-d502-9c8880c0eba5','7a79dcea-3c9e-62fa-8294-1b1f97eed704','040ea800-26e0-a018-9264-52c31c5d7351','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-14','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('0c2abe51-0351-1bea-eb4c-af7e98e02d3d','5ed7ad23-91eb-06b3-439c-248dea948711','1db7c08c-dfce-901b-6928-a2cbc8f2cdde','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-17','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('ce0e98c6-fc8c-494e-57e9-aa57fd8f7a5d','bde73ab1-7d85-a865-f692-402932bb965c','1db7c08c-dfce-901b-6928-a2cbc8f2cdde','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-17','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('3d9f143b-881c-c40f-00c3-3a93432bdc97','7a79dcea-3c9e-62fa-8294-1b1f97eed704','1db7c08c-dfce-901b-6928-a2cbc8f2cdde','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-17','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('33bedaa4-3b84-5641-c4c0-8fdbf10fd71c','5ed7ad23-91eb-06b3-439c-248dea948711','ccc2ef07-8703-db99-07a0-6e88ba501796','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-21','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('f179ae5c-e4db-8240-cb08-9cac4f98d75a','bde73ab1-7d85-a865-f692-402932bb965c','ccc2ef07-8703-db99-07a0-6e88ba501796','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-21','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('0cf8c6e0-8bb7-92a3-b643-29c56a6f6ca9','7a79dcea-3c9e-62fa-8294-1b1f97eed704','ccc2ef07-8703-db99-07a0-6e88ba501796','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-21','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('df3d7f2c-ecc0-3be0-21cd-76f5d8657cdb','5ed7ad23-91eb-06b3-439c-248dea948711','2a093fdd-f4f7-0046-2082-e708a2f51272','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-24','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('1b727f8d-f4d6-9aed-4402-d0e1d12b6583','bde73ab1-7d85-a865-f692-402932bb965c','2a093fdd-f4f7-0046-2082-e708a2f51272','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-24','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('0bd2e4fd-ef21-7144-91aa-560ddd0f417b','7a79dcea-3c9e-62fa-8294-1b1f97eed704','2a093fdd-f4f7-0046-2082-e708a2f51272','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-24','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('1b10736e-47a3-37d6-081e-84acefbcc251','5ed7ad23-91eb-06b3-439c-248dea948711','97390397-025f-24eb-2f14-e4bc484120e0','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-28','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('f36f6bba-d982-0dc4-8e3a-6b7ba478dd8e','bde73ab1-7d85-a865-f692-402932bb965c','97390397-025f-24eb-2f14-e4bc484120e0','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-28','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('9e3ba208-1737-b3a6-3dda-24a7e33f27a8','7a79dcea-3c9e-62fa-8294-1b1f97eed704','97390397-025f-24eb-2f14-e4bc484120e0','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-28','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('5687a4e1-d27b-961e-2373-dc8bc8dd9598','5ed7ad23-91eb-06b3-439c-248dea948711','b56ba625-e275-d8ca-54b4-085b70582c5c','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-31','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('8851ba2b-e2c5-88c5-6588-4ad38b6b51b4','bde73ab1-7d85-a865-f692-402932bb965c','b56ba625-e275-d8ca-54b4-085b70582c5c','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-31','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('88bc88a5-e26f-b386-1e8b-dceb335f7a88','7a79dcea-3c9e-62fa-8294-1b1f97eed704','b56ba625-e275-d8ca-54b4-085b70582c5c','765f0055-0a31-5b3e-3b69-6444cc1cec00','c30d1600-4923-2c99-6a25-c11612ad0faa','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-31','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('76431122-fc2b-fbbb-1170-41850e65619e','5ed7ad23-91eb-06b3-439c-248dea948711','ac4016a1-263d-5d1e-ed79-38c06a9a21ea','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-07','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('8971db35-d3ff-ffaf-d342-e2d763b9ee3f','bde73ab1-7d85-a865-f692-402932bb965c','ac4016a1-263d-5d1e-ed79-38c06a9a21ea','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-07','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('26f1e575-c701-b392-a8ef-5c2021278ddd','7a79dcea-3c9e-62fa-8294-1b1f97eed704','ac4016a1-263d-5d1e-ed79-38c06a9a21ea','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-07','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('33563a97-53ed-9b6f-f358-9361b490aa82','5ed7ad23-91eb-06b3-439c-248dea948711','6397d4ae-f249-9f13-02a7-6cf6e37ee284','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-10','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('01244bac-6937-ebb5-344f-d65534e565d7','bde73ab1-7d85-a865-f692-402932bb965c','6397d4ae-f249-9f13-02a7-6cf6e37ee284','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-10','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('34d409ba-f0a4-8f4a-3707-daab87d25b2f','7a79dcea-3c9e-62fa-8294-1b1f97eed704','6397d4ae-f249-9f13-02a7-6cf6e37ee284','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-10','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('70778eb3-983e-98b1-f9cd-fa9f074d5869','5ed7ad23-91eb-06b3-439c-248dea948711','e948c9d3-7b37-733a-f473-3addcb2a75b6','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-14','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('c583f2e3-ed48-37cd-dc90-0c88cac1ed31','bde73ab1-7d85-a865-f692-402932bb965c','e948c9d3-7b37-733a-f473-3addcb2a75b6','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-14','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('90eb6529-df4b-2b9c-c155-819271584b59','7a79dcea-3c9e-62fa-8294-1b1f97eed704','e948c9d3-7b37-733a-f473-3addcb2a75b6','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-14','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('9cf26af5-276a-4dba-a8d2-98f2810500a7','5ed7ad23-91eb-06b3-439c-248dea948711','c720f517-5557-ba30-e02e-30b2f3cf27b5','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-17','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('4d8e10b8-1c82-4d8f-2001-ef608e35727c','bde73ab1-7d85-a865-f692-402932bb965c','c720f517-5557-ba30-e02e-30b2f3cf27b5','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-17','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('7a7b2333-b20f-ac1c-0d90-7f681a7c4fa4','7a79dcea-3c9e-62fa-8294-1b1f97eed704','c720f517-5557-ba30-e02e-30b2f3cf27b5','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-17','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('761f67cb-0207-9c5c-416f-6e2266380dfb','5ed7ad23-91eb-06b3-439c-248dea948711','af9fbcbd-fb5b-57ec-61a2-6b6c5a744973','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-21','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('0d2774a6-f8d2-a8b7-c96d-578b35dcaf8a','bde73ab1-7d85-a865-f692-402932bb965c','af9fbcbd-fb5b-57ec-61a2-6b6c5a744973','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-21','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('3ac1e5e1-d8f1-369b-a51a-9ec6455eef7d','7a79dcea-3c9e-62fa-8294-1b1f97eed704','af9fbcbd-fb5b-57ec-61a2-6b6c5a744973','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-21','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('537853dc-3d21-c3ce-8694-a7486d4a7ad9','5ed7ad23-91eb-06b3-439c-248dea948711','f5a42f55-50eb-0033-18be-fd61e0d24cc2','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-24','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('8d69c614-d34b-43cc-5923-73edfa6a1ecf','bde73ab1-7d85-a865-f692-402932bb965c','f5a42f55-50eb-0033-18be-fd61e0d24cc2','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-24','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('4da17407-0c77-755c-0209-bae63aa62142','7a79dcea-3c9e-62fa-8294-1b1f97eed704','f5a42f55-50eb-0033-18be-fd61e0d24cc2','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-24','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('bc959413-82e8-3cc0-eae3-4361b8a9502a','5ed7ad23-91eb-06b3-439c-248dea948711','03ae587e-6971-7713-abe7-f7a6433bf89a','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-28','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('8bc4a371-dbd6-5dbf-4cde-6f0fa32b6e5c','bde73ab1-7d85-a865-f692-402932bb965c','03ae587e-6971-7713-abe7-f7a6433bf89a','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-28','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('fb2a0eb1-a5d5-5f6a-88a2-45282aa0de54','7a79dcea-3c9e-62fa-8294-1b1f97eed704','03ae587e-6971-7713-abe7-f7a6433bf89a','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-28','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('4050ad69-804d-3828-a841-effb46aa3564','5ed7ad23-91eb-06b3-439c-248dea948711','e2ffea5f-0ddb-048f-b522-dafa5faedebd','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-31','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('3ef669e6-d172-e209-4c94-177bf3aa7a9f','bde73ab1-7d85-a865-f692-402932bb965c','e2ffea5f-0ddb-048f-b522-dafa5faedebd','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-31','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('2ef2c573-ae03-22a6-2887-73c12c2e9e92','7a79dcea-3c9e-62fa-8294-1b1f97eed704','e2ffea5f-0ddb-048f-b522-dafa5faedebd','87630c76-57c4-ece6-7e77-3ffdda3a6816','db41113e-95f9-2f72-2020-418caefd434d','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-31','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('481b2868-7e23-a99c-c06f-258b3f6ba1b7','5ed7ad23-91eb-06b3-439c-248dea948711','71aeac24-ee65-11ec-d8a3-e3f3238d34f8','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-08','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('76e7b5cb-d92b-cdc4-142d-97e7cfe63373','bde73ab1-7d85-a865-f692-402932bb965c','71aeac24-ee65-11ec-d8a3-e3f3238d34f8','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-08','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('760691e4-09c1-d9ff-c4c2-6f9cd28cf774','7a79dcea-3c9e-62fa-8294-1b1f97eed704','71aeac24-ee65-11ec-d8a3-e3f3238d34f8','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-08','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('eaa783af-4ea1-e89d-b1f9-32cacafdf809','5ed7ad23-91eb-06b3-439c-248dea948711','6cf7f37c-b25b-9a2d-d1c1-3df9e77a2040','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-11','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('81af3d6f-1390-8d30-4c20-bda9b2e11dd3','bde73ab1-7d85-a865-f692-402932bb965c','6cf7f37c-b25b-9a2d-d1c1-3df9e77a2040','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-11','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('31847775-42d4-20d9-5a12-535cbcfc56bd','7a79dcea-3c9e-62fa-8294-1b1f97eed704','6cf7f37c-b25b-9a2d-d1c1-3df9e77a2040','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-11','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('06f915aa-df3f-aa07-cb48-f7b15fcc9a94','5ed7ad23-91eb-06b3-439c-248dea948711','51c98a40-9aa6-f586-c336-c5780d070fd7','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-15','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('48cf7ba0-f02b-f0d6-e38e-b659c09a7911','bde73ab1-7d85-a865-f692-402932bb965c','51c98a40-9aa6-f586-c336-c5780d070fd7','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-15','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('184691cd-69e3-28a7-f903-a287bdb8a04e','7a79dcea-3c9e-62fa-8294-1b1f97eed704','51c98a40-9aa6-f586-c336-c5780d070fd7','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-15','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('f9d8fbab-0f16-1762-ca97-ff85d0e19828','5ed7ad23-91eb-06b3-439c-248dea948711','eb88ce8a-d1b5-6307-b6de-2db65ecc2240','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-18','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('d6d999fe-852c-37f4-783a-d5b24ff122fb','bde73ab1-7d85-a865-f692-402932bb965c','eb88ce8a-d1b5-6307-b6de-2db65ecc2240','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-18','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('5944b3d0-3749-ff7e-16d4-be34d0b1c528','7a79dcea-3c9e-62fa-8294-1b1f97eed704','eb88ce8a-d1b5-6307-b6de-2db65ecc2240','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-18','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('e9355724-2318-0812-3570-83343932be78','5ed7ad23-91eb-06b3-439c-248dea948711','225f1f23-8880-52a2-bb6d-2d627ea25825','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-22','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('1569e924-8618-c67b-6a55-140e900fac6e','bde73ab1-7d85-a865-f692-402932bb965c','225f1f23-8880-52a2-bb6d-2d627ea25825','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-22','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('9ec44297-3f2c-ecd5-1ab8-9dcee975f434','7a79dcea-3c9e-62fa-8294-1b1f97eed704','225f1f23-8880-52a2-bb6d-2d627ea25825','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-22','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('9f58af89-8014-2a17-641c-207e849a7f14','5ed7ad23-91eb-06b3-439c-248dea948711','e61466d4-65f8-f5f6-1673-5af035019694','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-25','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('bb7ecd3c-b75f-209c-9099-1b94e8724708','bde73ab1-7d85-a865-f692-402932bb965c','e61466d4-65f8-f5f6-1673-5af035019694','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-25','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('e3f28669-9f63-6c0c-7c34-bafc675879f4','7a79dcea-3c9e-62fa-8294-1b1f97eed704','e61466d4-65f8-f5f6-1673-5af035019694','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-25','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('d2159533-17aa-0566-f9b7-7c38d7ae4e0d','5ed7ad23-91eb-06b3-439c-248dea948711','b374c0e6-963b-7713-096a-a395af72ceff','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-29','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('1c2b8155-7f68-6848-11cc-7c13e1c2fe8c','bde73ab1-7d85-a865-f692-402932bb965c','b374c0e6-963b-7713-096a-a395af72ceff','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-29','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('9b925ca3-2679-a6d3-eb2c-0a06a2fb781f','7a79dcea-3c9e-62fa-8294-1b1f97eed704','b374c0e6-963b-7713-096a-a395af72ceff','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-29','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('ecb94836-ed92-436a-9685-a8a502adcd2d','5ed7ad23-91eb-06b3-439c-248dea948711','baf43929-8220-0f4d-1d37-621a3fa9c9fd','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2027-01-01','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('0c92760f-65f0-c672-cf48-652957d974a5','bde73ab1-7d85-a865-f692-402932bb965c','baf43929-8220-0f4d-1d37-621a3fa9c9fd','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2027-01-01','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('ebc303d0-53fd-89f5-562f-60eea5d14a7e','7a79dcea-3c9e-62fa-8294-1b1f97eed704','baf43929-8220-0f4d-1d37-621a3fa9c9fd','5ba2c395-36bb-708d-81a5-cd9d507ab931','76cadce8-e71a-a459-67d0-bc9fcf887d99','11dce521-79c5-14f4-69df-3a5971398cb4','2027-01-01','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('2261d8c4-fc1d-3ffd-d515-b25511861eed','5ed7ad23-91eb-06b3-439c-248dea948711','09430556-4f04-2aa5-19d2-ff297451e588','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-08','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('63d8caa4-c6a3-4aae-0f15-cac83523adc9','bde73ab1-7d85-a865-f692-402932bb965c','09430556-4f04-2aa5-19d2-ff297451e588','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-08','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('f02c8311-2c67-088b-e3d9-3a1edb219f2b','7a79dcea-3c9e-62fa-8294-1b1f97eed704','09430556-4f04-2aa5-19d2-ff297451e588','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-08','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('51706ed0-4341-69a9-b0ef-f38d663f7b00','5ed7ad23-91eb-06b3-439c-248dea948711','f8c46fa5-4280-0359-2c93-32952b18666f','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-11','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('19b12fa3-1652-8a91-b04c-bfe27507cfe8','bde73ab1-7d85-a865-f692-402932bb965c','f8c46fa5-4280-0359-2c93-32952b18666f','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-11','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('7d62c2d9-5b4a-3d5e-306a-54e6ccdaadde','7a79dcea-3c9e-62fa-8294-1b1f97eed704','f8c46fa5-4280-0359-2c93-32952b18666f','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-11','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('72771ad4-8962-45f5-5c66-7a2d1d500a9c','5ed7ad23-91eb-06b3-439c-248dea948711','ee51d8c9-f5b2-4c38-4642-46d9f7b4f45b','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-15','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('b2846fc2-7b9c-7ec2-ea5b-22a56446b947','bde73ab1-7d85-a865-f692-402932bb965c','ee51d8c9-f5b2-4c38-4642-46d9f7b4f45b','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-15','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('573a1a56-df23-9d97-4f1e-a2e58008c5da','7a79dcea-3c9e-62fa-8294-1b1f97eed704','ee51d8c9-f5b2-4c38-4642-46d9f7b4f45b','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-15','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('9ab177dd-dc38-72ea-48de-0e15a5313a67','5ed7ad23-91eb-06b3-439c-248dea948711','3bf21d39-9803-2272-4eea-e73420cf8c83','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-18','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('e5c295a8-a9dc-4b68-96a8-3a748656425e','bde73ab1-7d85-a865-f692-402932bb965c','3bf21d39-9803-2272-4eea-e73420cf8c83','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-18','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('5982295c-3d07-abdd-869e-f6277952f15b','7a79dcea-3c9e-62fa-8294-1b1f97eed704','3bf21d39-9803-2272-4eea-e73420cf8c83','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-18','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('759b8e4c-5b31-fdd3-58da-f12ba0d7be2e','5ed7ad23-91eb-06b3-439c-248dea948711','0fe59535-dc47-50b2-560d-6b729feff6fe','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-22','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('aab27182-e30e-57f3-8afe-3246c30b5620','bde73ab1-7d85-a865-f692-402932bb965c','0fe59535-dc47-50b2-560d-6b729feff6fe','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-22','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('88575343-bd77-d2a8-5abb-96614fdd032c','7a79dcea-3c9e-62fa-8294-1b1f97eed704','0fe59535-dc47-50b2-560d-6b729feff6fe','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-22','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('081a4806-5bbc-d246-2e57-19d032a96147','5ed7ad23-91eb-06b3-439c-248dea948711','abf160a8-f21e-4640-c674-7888b52ecc34','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-25','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('bf800e26-22d6-16b4-1aed-53550d6ba020','bde73ab1-7d85-a865-f692-402932bb965c','abf160a8-f21e-4640-c674-7888b52ecc34','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-25','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('ecde493e-ca2e-2f2b-f5c6-a71586310093','7a79dcea-3c9e-62fa-8294-1b1f97eed704','abf160a8-f21e-4640-c674-7888b52ecc34','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-25','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('51fdc81a-6e8c-55b8-83ed-f7d39df2cd8c','5ed7ad23-91eb-06b3-439c-248dea948711','455ca405-163d-67cd-ac46-341cb0c50e9a','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-29','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('9c327771-9115-b491-f362-46de64a36ffc','bde73ab1-7d85-a865-f692-402932bb965c','455ca405-163d-67cd-ac46-341cb0c50e9a','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-29','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('67b4c2fa-a81f-14d4-9f47-fc6c25518743','7a79dcea-3c9e-62fa-8294-1b1f97eed704','455ca405-163d-67cd-ac46-341cb0c50e9a','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-29','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('b1fe16bd-34b1-711d-e370-0d09f639d79c','5ed7ad23-91eb-06b3-439c-248dea948711','a88945f1-8d02-79b6-42f7-e1f6dd458da3','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2027-01-01','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('c99e8858-d379-44b4-de79-b466f5231a27','bde73ab1-7d85-a865-f692-402932bb965c','a88945f1-8d02-79b6-42f7-e1f6dd458da3','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2027-01-01','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('7308829a-fa98-597b-510f-0c5cf13ae4f3','7a79dcea-3c9e-62fa-8294-1b1f97eed704','a88945f1-8d02-79b6-42f7-e1f6dd458da3','b60fd33f-4f9b-5240-beac-fa4c8c8d688b','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','11dce521-79c5-14f4-69df-3a5971398cb4','2027-01-01','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('cc0cc7b3-03ec-b03d-a7be-743c4741dff8','5ed7ad23-91eb-06b3-439c-248dea948711','797def37-bca2-a38a-eabd-2658cab3a75c','9113be36-3d36-93b7-f2cf-2f21344e8b79','869561a4-d3cb-2ead-e29a-2dfbb03893f2','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-09','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('77b2f59b-985a-e962-460f-5c70a38adda6','bde73ab1-7d85-a865-f692-402932bb965c','797def37-bca2-a38a-eabd-2658cab3a75c','9113be36-3d36-93b7-f2cf-2f21344e8b79','869561a4-d3cb-2ead-e29a-2dfbb03893f2','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-09','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('c46b0204-cafc-1d02-cf44-c65ab7163dce','7a79dcea-3c9e-62fa-8294-1b1f97eed704','797def37-bca2-a38a-eabd-2658cab3a75c','9113be36-3d36-93b7-f2cf-2f21344e8b79','869561a4-d3cb-2ead-e29a-2dfbb03893f2','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-09','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('b54963de-6911-fdf6-d417-3c037878b455','5ed7ad23-91eb-06b3-439c-248dea948711','9e8cf0f7-2e9f-de7b-1e09-4ec69673212f','9113be36-3d36-93b7-f2cf-2f21344e8b79','869561a4-d3cb-2ead-e29a-2dfbb03893f2','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-16','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('19ed5476-65bf-6e4d-8028-a4807cf0fb8f','bde73ab1-7d85-a865-f692-402932bb965c','9e8cf0f7-2e9f-de7b-1e09-4ec69673212f','9113be36-3d36-93b7-f2cf-2f21344e8b79','869561a4-d3cb-2ead-e29a-2dfbb03893f2','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-16','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('d3d599e7-da35-4a2f-5e57-0708ef5d6b78','7a79dcea-3c9e-62fa-8294-1b1f97eed704','9e8cf0f7-2e9f-de7b-1e09-4ec69673212f','9113be36-3d36-93b7-f2cf-2f21344e8b79','869561a4-d3cb-2ead-e29a-2dfbb03893f2','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-16','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('262c97ec-9a2c-ae82-858b-d92565926c6e','5ed7ad23-91eb-06b3-439c-248dea948711','9ed07643-7aee-50c2-da94-dca9b65e8988','9113be36-3d36-93b7-f2cf-2f21344e8b79','869561a4-d3cb-2ead-e29a-2dfbb03893f2','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-23','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('1f51307b-c060-da93-55e9-73e4ef054e1d','bde73ab1-7d85-a865-f692-402932bb965c','9ed07643-7aee-50c2-da94-dca9b65e8988','9113be36-3d36-93b7-f2cf-2f21344e8b79','869561a4-d3cb-2ead-e29a-2dfbb03893f2','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-23','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('81976204-d1e4-d352-d174-c54316447573','7a79dcea-3c9e-62fa-8294-1b1f97eed704','9ed07643-7aee-50c2-da94-dca9b65e8988','9113be36-3d36-93b7-f2cf-2f21344e8b79','869561a4-d3cb-2ead-e29a-2dfbb03893f2','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-23','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('c4664ddc-c594-3b83-180a-eb0b256d95c0','5ed7ad23-91eb-06b3-439c-248dea948711','cbef74c4-16bc-0a36-2a44-f144b4b93f9e','9113be36-3d36-93b7-f2cf-2f21344e8b79','869561a4-d3cb-2ead-e29a-2dfbb03893f2','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-30','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('94cbe399-7822-1ea3-5583-71d36a58fc93','bde73ab1-7d85-a865-f692-402932bb965c','cbef74c4-16bc-0a36-2a44-f144b4b93f9e','9113be36-3d36-93b7-f2cf-2f21344e8b79','869561a4-d3cb-2ead-e29a-2dfbb03893f2','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-30','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('89572ee7-83e8-0c97-c650-116270533770','7a79dcea-3c9e-62fa-8294-1b1f97eed704','cbef74c4-16bc-0a36-2a44-f144b4b93f9e','9113be36-3d36-93b7-f2cf-2f21344e8b79','869561a4-d3cb-2ead-e29a-2dfbb03893f2','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-30','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('93c91a42-472a-823b-4e70-3a5ff9d536e6','5ed7ad23-91eb-06b3-439c-248dea948711','14283bf5-4719-dab8-e128-2a13695761a9','476f92ab-05fc-1182-aa79-8c0a2d332983','33d48191-d6cf-964e-71f8-66e845d59590','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-09','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('09322214-e4d9-6c8a-32de-403831f92948','bde73ab1-7d85-a865-f692-402932bb965c','14283bf5-4719-dab8-e128-2a13695761a9','476f92ab-05fc-1182-aa79-8c0a2d332983','33d48191-d6cf-964e-71f8-66e845d59590','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-09','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('cb4649de-0c5c-f6dd-4a12-caf95acc72fc','7a79dcea-3c9e-62fa-8294-1b1f97eed704','14283bf5-4719-dab8-e128-2a13695761a9','476f92ab-05fc-1182-aa79-8c0a2d332983','33d48191-d6cf-964e-71f8-66e845d59590','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-09','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('a391cd1a-4b0f-3ff3-4bc7-f793836236bc','5ed7ad23-91eb-06b3-439c-248dea948711','221b9a78-17d0-bee9-97b7-c00935643f36','476f92ab-05fc-1182-aa79-8c0a2d332983','33d48191-d6cf-964e-71f8-66e845d59590','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-16','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('4a604038-db91-d030-748a-3b805d2c2fc0','bde73ab1-7d85-a865-f692-402932bb965c','221b9a78-17d0-bee9-97b7-c00935643f36','476f92ab-05fc-1182-aa79-8c0a2d332983','33d48191-d6cf-964e-71f8-66e845d59590','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-16','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('afbf3a62-430c-81d2-196f-cb3d28a35509','7a79dcea-3c9e-62fa-8294-1b1f97eed704','221b9a78-17d0-bee9-97b7-c00935643f36','476f92ab-05fc-1182-aa79-8c0a2d332983','33d48191-d6cf-964e-71f8-66e845d59590','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-16','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('a9f99d37-bb84-b187-eb08-6e4bf4da5674','5ed7ad23-91eb-06b3-439c-248dea948711','deced2de-f6f8-2280-3b28-e86cf0daa80b','476f92ab-05fc-1182-aa79-8c0a2d332983','33d48191-d6cf-964e-71f8-66e845d59590','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-23','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('b632f005-acab-5a89-2367-30cc5ed4d31c','bde73ab1-7d85-a865-f692-402932bb965c','deced2de-f6f8-2280-3b28-e86cf0daa80b','476f92ab-05fc-1182-aa79-8c0a2d332983','33d48191-d6cf-964e-71f8-66e845d59590','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-23','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('84d8b5e6-4761-887e-61fd-c0e988adf125','7a79dcea-3c9e-62fa-8294-1b1f97eed704','deced2de-f6f8-2280-3b28-e86cf0daa80b','476f92ab-05fc-1182-aa79-8c0a2d332983','33d48191-d6cf-964e-71f8-66e845d59590','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-23','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('69608298-04d8-6a14-2efc-a1c9a4164a5b','5ed7ad23-91eb-06b3-439c-248dea948711','e133213b-7ca7-bd5a-919b-c5ca04d46bc3','476f92ab-05fc-1182-aa79-8c0a2d332983','33d48191-d6cf-964e-71f8-66e845d59590','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-30','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('9be1cdfb-2511-8ab0-06ed-ede13cde9685','bde73ab1-7d85-a865-f692-402932bb965c','e133213b-7ca7-bd5a-919b-c5ca04d46bc3','476f92ab-05fc-1182-aa79-8c0a2d332983','33d48191-d6cf-964e-71f8-66e845d59590','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-30','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('0de7cd29-faa0-d1c0-d2a1-450aaf902378','7a79dcea-3c9e-62fa-8294-1b1f97eed704','e133213b-7ca7-bd5a-919b-c5ca04d46bc3','476f92ab-05fc-1182-aa79-8c0a2d332983','33d48191-d6cf-964e-71f8-66e845d59590','11dce521-79c5-14f4-69df-3a5971398cb4','2026-12-30','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('ece2f13b-af96-a917-0a05-317484b3dd8c','5ed7ad23-91eb-06b3-439c-248dea948711','a54ae01a-8ba6-e9ce-4b8f-07aaa1a30f38','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-07','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('e023a35b-2768-6efc-c131-1cb6dab1d865','bde73ab1-7d85-a865-f692-402932bb965c','a54ae01a-8ba6-e9ce-4b8f-07aaa1a30f38','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-07','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('b9ed9e3b-78b6-1264-6324-2ddecffcaefc','7a79dcea-3c9e-62fa-8294-1b1f97eed704','a54ae01a-8ba6-e9ce-4b8f-07aaa1a30f38','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-07','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('ddef63ca-3bc9-a666-8998-5c20b65da662','5ed7ad23-91eb-06b3-439c-248dea948711','eefc88ab-5c4b-4803-7020-fc96a1879d5d','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-10','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('d973bef6-9224-7c7f-926a-e72b832ad41f','bde73ab1-7d85-a865-f692-402932bb965c','eefc88ab-5c4b-4803-7020-fc96a1879d5d','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-10','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('82c50a4f-0252-dad7-68c3-bf94d61408fa','7a79dcea-3c9e-62fa-8294-1b1f97eed704','eefc88ab-5c4b-4803-7020-fc96a1879d5d','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-10','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('2de1420f-24c0-42c3-12b5-275429ebe991','5ed7ad23-91eb-06b3-439c-248dea948711','23ad47d4-0b3f-9eb9-c58e-2eca7712df5e','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-14','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('41192a89-178f-1353-aa49-d5488c824fae','bde73ab1-7d85-a865-f692-402932bb965c','23ad47d4-0b3f-9eb9-c58e-2eca7712df5e','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-14','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('9c8daa6a-5ea6-0327-e67f-7c9195c49996','7a79dcea-3c9e-62fa-8294-1b1f97eed704','23ad47d4-0b3f-9eb9-c58e-2eca7712df5e','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-14','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('787ee355-5f4d-2dd1-2ad3-c126793985ab','5ed7ad23-91eb-06b3-439c-248dea948711','1ea2c019-23bd-88ac-a9c1-264511ccdd9a','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-17','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('8e257b39-004f-02d1-9ba5-aa41d758e84d','bde73ab1-7d85-a865-f692-402932bb965c','1ea2c019-23bd-88ac-a9c1-264511ccdd9a','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-17','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('11e71f6e-e56b-32e0-2b10-c4ed817ca2b7','7a79dcea-3c9e-62fa-8294-1b1f97eed704','1ea2c019-23bd-88ac-a9c1-264511ccdd9a','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-17','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('7e469c15-5af6-6ea9-aef9-ff7ddfe297e5','5ed7ad23-91eb-06b3-439c-248dea948711','d4e3c341-b9f4-f06a-27c6-f245ea6ff845','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-21','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('1beb9f1b-9638-ffba-ad1f-c87373746fe0','bde73ab1-7d85-a865-f692-402932bb965c','d4e3c341-b9f4-f06a-27c6-f245ea6ff845','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-21','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('f8a7e9f8-da60-490c-a37f-8e97e9b2f2cf','7a79dcea-3c9e-62fa-8294-1b1f97eed704','d4e3c341-b9f4-f06a-27c6-f245ea6ff845','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-21','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('295fcd57-8e4f-d7be-894f-fdc438ab005a','5ed7ad23-91eb-06b3-439c-248dea948711','65823541-0532-6917-3b6b-9a2ff5d1608e','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-24','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('685f3f67-3ddd-084a-dbfb-6886b41f530c','bde73ab1-7d85-a865-f692-402932bb965c','65823541-0532-6917-3b6b-9a2ff5d1608e','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-24','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('e97f2fce-f6b5-8eff-dc48-bbd35cd75487','7a79dcea-3c9e-62fa-8294-1b1f97eed704','65823541-0532-6917-3b6b-9a2ff5d1608e','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-24','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('47579f3b-d6c9-fab9-e37f-673557abe870','5ed7ad23-91eb-06b3-439c-248dea948711','6561e4a0-8150-d757-3432-a0c817b5c226','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-28','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('7d921058-7fd9-feee-7d94-d1531ccf13f8','bde73ab1-7d85-a865-f692-402932bb965c','6561e4a0-8150-d757-3432-a0c817b5c226','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-28','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('cbd739c5-8697-b19d-5e27-9b8a1bc8c861','7a79dcea-3c9e-62fa-8294-1b1f97eed704','6561e4a0-8150-d757-3432-a0c817b5c226','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-28','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('c8d94ec7-fb69-fcf1-3bb3-7e6c521d5f70','5ed7ad23-91eb-06b3-439c-248dea948711','415efd48-12ed-cc7f-a196-a9d1dd6646a9','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-31','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('f58be934-c159-f8a3-be9d-9113f8fbb364','bde73ab1-7d85-a865-f692-402932bb965c','415efd48-12ed-cc7f-a196-a9d1dd6646a9','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-31','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('5ed74fe0-8de5-c5fe-00b1-97953edf5f28','7a79dcea-3c9e-62fa-8294-1b1f97eed704','415efd48-12ed-cc7f-a196-a9d1dd6646a9','ee076c51-7f18-77cc-2eaa-c44cf1ec2908','db41113e-95f9-2f72-2020-418caefd434d','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-31','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('a88ca79a-8244-056a-8f29-b62ec6983655','5ed7ad23-91eb-06b3-439c-248dea948711','477d0c45-0ebc-876a-438b-441bb6d33d3a','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-07','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('adc2f194-93ed-6d4a-0cee-af50d5634c17','bde73ab1-7d85-a865-f692-402932bb965c','477d0c45-0ebc-876a-438b-441bb6d33d3a','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-07','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('ee99659e-4acf-1acf-0230-676cf52a9469','7a79dcea-3c9e-62fa-8294-1b1f97eed704','477d0c45-0ebc-876a-438b-441bb6d33d3a','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-07','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('bfdb2975-bc8b-9ff5-139d-685812922336','5ed7ad23-91eb-06b3-439c-248dea948711','0914b724-17f2-7e94-6312-67d5e43fcfa6','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-10','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('8ef99e68-3e51-5148-648c-9e73b33fd905','bde73ab1-7d85-a865-f692-402932bb965c','0914b724-17f2-7e94-6312-67d5e43fcfa6','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-10','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('bd849096-5de1-5972-74a9-ea9b7db216e4','7a79dcea-3c9e-62fa-8294-1b1f97eed704','0914b724-17f2-7e94-6312-67d5e43fcfa6','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-10','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('b31a28c9-929d-3373-adbb-ff566caa2113','5ed7ad23-91eb-06b3-439c-248dea948711','e8b5d294-6101-32f8-93e7-32457708a13d','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-14','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('6ddeb748-7460-91b4-416e-d4b4981b00b3','bde73ab1-7d85-a865-f692-402932bb965c','e8b5d294-6101-32f8-93e7-32457708a13d','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-14','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('5e323de7-c93f-44b0-c974-cb1851198a2a','7a79dcea-3c9e-62fa-8294-1b1f97eed704','e8b5d294-6101-32f8-93e7-32457708a13d','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-14','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('c1bd19e8-566a-1ac3-955e-d3a373467876','5ed7ad23-91eb-06b3-439c-248dea948711','42a7fbef-f437-e988-df5b-be7c79c6d363','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-17','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('b11feb91-2bbe-4809-fe9d-726fde2a896b','bde73ab1-7d85-a865-f692-402932bb965c','42a7fbef-f437-e988-df5b-be7c79c6d363','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-17','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('88d98da3-9fa4-b58b-b488-fc70e1f8e7e3','7a79dcea-3c9e-62fa-8294-1b1f97eed704','42a7fbef-f437-e988-df5b-be7c79c6d363','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-17','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('31bdcf32-2851-864b-e4d8-722d1aa04e1c','5ed7ad23-91eb-06b3-439c-248dea948711','5f32889d-d273-464c-1ebf-27dac1004a50','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-21','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('6b8ec33b-fe65-15bb-0d1c-17af213bab96','bde73ab1-7d85-a865-f692-402932bb965c','5f32889d-d273-464c-1ebf-27dac1004a50','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-21','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('0adaf9d4-b09c-a7c3-b222-f6df95be2e6a','7a79dcea-3c9e-62fa-8294-1b1f97eed704','5f32889d-d273-464c-1ebf-27dac1004a50','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-21','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('c6226aa9-770c-41ee-5591-a7b9f5c904e5','5ed7ad23-91eb-06b3-439c-248dea948711','455bea10-4414-0609-2a0a-7348ed6cab9d','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-24','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('d7194232-88b6-9c82-732e-1d31284445c7','bde73ab1-7d85-a865-f692-402932bb965c','455bea10-4414-0609-2a0a-7348ed6cab9d','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-24','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('6f77f379-2fc9-e418-4b09-d797cd2f70ee','7a79dcea-3c9e-62fa-8294-1b1f97eed704','455bea10-4414-0609-2a0a-7348ed6cab9d','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-24','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('2096b7f3-b562-c5cb-a05b-492faac1c02d','5ed7ad23-91eb-06b3-439c-248dea948711','87437adf-42b5-2d17-3857-bd68168f2906','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-28','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('92b0df68-2a90-af68-d50a-f4311736b4da','bde73ab1-7d85-a865-f692-402932bb965c','87437adf-42b5-2d17-3857-bd68168f2906','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-28','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('9dbbdcf3-e210-da00-0557-1da5cc715208','7a79dcea-3c9e-62fa-8294-1b1f97eed704','87437adf-42b5-2d17-3857-bd68168f2906','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-28','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('579f342e-7ba8-e313-bce7-bcdae91c5513','5ed7ad23-91eb-06b3-439c-248dea948711','464fd889-1552-45c9-7919-68da84197a56','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-31','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('dd4f0027-6853-9d8b-e412-cc14ab0414a2','bde73ab1-7d85-a865-f692-402932bb965c','464fd889-1552-45c9-7919-68da84197a56','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-31','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('60624ace-05be-45bb-7a68-09d56f3f23f1','7a79dcea-3c9e-62fa-8294-1b1f97eed704','464fd889-1552-45c9-7919-68da84197a56','b46b1d02-bce4-b21f-a683-d207bf20507e','76cadce8-e71a-a459-67d0-bc9fcf887d99','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-31','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('d1361548-9c8f-ee48-7654-32d66735995f','5ed7ad23-91eb-06b3-439c-248dea948711','d778a589-d1fb-5597-e4ab-8339788fdc1b','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-08','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('0c4bd073-3020-4c9f-0f03-3e45dd76307f','bde73ab1-7d85-a865-f692-402932bb965c','d778a589-d1fb-5597-e4ab-8339788fdc1b','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-08','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('5f08b853-ad2d-72fc-5bd3-abcd96129610','7a79dcea-3c9e-62fa-8294-1b1f97eed704','d778a589-d1fb-5597-e4ab-8339788fdc1b','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-08','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('625c1de5-3e0f-f43b-d7e8-84de86433a27','5ed7ad23-91eb-06b3-439c-248dea948711','74d99da8-133e-77f9-643f-fa7b1ed4c39b','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-11','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('945c1762-c239-2053-04c3-b7bede5e6d7b','bde73ab1-7d85-a865-f692-402932bb965c','74d99da8-133e-77f9-643f-fa7b1ed4c39b','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-11','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('057c7440-3634-5166-c1ae-155f11cc6852','7a79dcea-3c9e-62fa-8294-1b1f97eed704','74d99da8-133e-77f9-643f-fa7b1ed4c39b','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-11','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('6148c8b6-8dfa-2ca9-d4ea-f7de1ba68458','5ed7ad23-91eb-06b3-439c-248dea948711','757c4e75-0625-2939-f5d5-f293f74523b1','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-15','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('9ab4a64e-e665-3f26-d742-71e3f16d4d1a','bde73ab1-7d85-a865-f692-402932bb965c','757c4e75-0625-2939-f5d5-f293f74523b1','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-15','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('0e87a13e-0956-b6a7-1912-4796b4a18346','7a79dcea-3c9e-62fa-8294-1b1f97eed704','757c4e75-0625-2939-f5d5-f293f74523b1','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-15','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('427e3450-0fff-3b22-b80e-60b5f36b2cb5','5ed7ad23-91eb-06b3-439c-248dea948711','8576d7c6-b784-cea9-5fa3-5ae9979976cc','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-18','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('792630c3-501f-3fad-1ae7-49ec661be005','bde73ab1-7d85-a865-f692-402932bb965c','8576d7c6-b784-cea9-5fa3-5ae9979976cc','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-18','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('53898d8c-721f-f021-ab29-eefdca69ad39','7a79dcea-3c9e-62fa-8294-1b1f97eed704','8576d7c6-b784-cea9-5fa3-5ae9979976cc','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-18','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('4d7aa071-0b1c-62e7-36e0-9325a640288b','5ed7ad23-91eb-06b3-439c-248dea948711','813664c4-631e-e254-8c25-2d6aa4676498','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-22','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('5491bad5-f7e9-bde7-b4b3-cdec99947841','bde73ab1-7d85-a865-f692-402932bb965c','813664c4-631e-e254-8c25-2d6aa4676498','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-22','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('9d416fdf-e738-1d76-1047-77730eaa1e1a','7a79dcea-3c9e-62fa-8294-1b1f97eed704','813664c4-631e-e254-8c25-2d6aa4676498','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-22','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('999c632a-51bb-cb9a-61b1-b8f4b6ee4e8d','5ed7ad23-91eb-06b3-439c-248dea948711','f7168992-ed96-ad54-63ee-b002bb6f0ca5','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-25','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('784f8946-c36e-b3dd-f937-1a2ae7b4485f','bde73ab1-7d85-a865-f692-402932bb965c','f7168992-ed96-ad54-63ee-b002bb6f0ca5','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-25','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('dfff697e-fe7e-ffe3-af10-8ba20fff4c8e','7a79dcea-3c9e-62fa-8294-1b1f97eed704','f7168992-ed96-ad54-63ee-b002bb6f0ca5','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-25','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('4961822a-1af1-c46d-ab7e-746f47f39bcb','5ed7ad23-91eb-06b3-439c-248dea948711','cf20f5c9-daea-c896-7ad7-935d5279ea4a','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-29','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('ff35f3ae-1b73-fb07-0d0f-a6e0b0f54921','bde73ab1-7d85-a865-f692-402932bb965c','cf20f5c9-daea-c896-7ad7-935d5279ea4a','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-29','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('50e56c30-aabb-e131-50f3-f16514226588','7a79dcea-3c9e-62fa-8294-1b1f97eed704','cf20f5c9-daea-c896-7ad7-935d5279ea4a','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-29','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('4c3c9000-d54f-9d94-220a-9bb23fce4ee7','5ed7ad23-91eb-06b3-439c-248dea948711','7f8e4c56-5b20-7a4d-f07a-3b8bdd62f9ad','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2027-01-01','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('50f2b56b-9ebb-37be-5a12-604cce5243dc','bde73ab1-7d85-a865-f692-402932bb965c','7f8e4c56-5b20-7a4d-f07a-3b8bdd62f9ad','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2027-01-01','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('194829ff-8dc0-377b-b850-4332861a5c04','7a79dcea-3c9e-62fa-8294-1b1f97eed704','7f8e4c56-5b20-7a4d-f07a-3b8bdd62f9ad','17711b2c-8e71-80f7-6f28-23f35d86c291','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2027-01-01','09a58f0b-fde7-848f-fc15-36c0386e40d9','09:00','10:10',2,'Лекция','scheduled',NULL,NULL,false),
('5ebd1888-18e6-55cc-bb90-6bf566118068','5ed7ad23-91eb-06b3-439c-248dea948711','06fc2e56-7a51-274e-84d6-b7f6ee040aca','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-08','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('4c97f1fa-c46d-5b39-f339-0211be81071d','bde73ab1-7d85-a865-f692-402932bb965c','06fc2e56-7a51-274e-84d6-b7f6ee040aca','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-08','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('83d5b62f-7ed6-0e5a-1b04-4865bffdb774','7a79dcea-3c9e-62fa-8294-1b1f97eed704','06fc2e56-7a51-274e-84d6-b7f6ee040aca','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-08','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('d5eac695-50c7-a140-1dfb-083cedc97fce','5ed7ad23-91eb-06b3-439c-248dea948711','7ce1316a-90c8-e1b8-81a2-977e65e5d06a','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-11','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('96193c44-4546-b70d-8f6b-bfc7b345549f','bde73ab1-7d85-a865-f692-402932bb965c','7ce1316a-90c8-e1b8-81a2-977e65e5d06a','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-11','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('fe42c6ca-a4c9-ebac-5c1e-164e0af5111d','7a79dcea-3c9e-62fa-8294-1b1f97eed704','7ce1316a-90c8-e1b8-81a2-977e65e5d06a','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-11','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('8d883269-979d-14b7-3f32-245e5dfa34be','5ed7ad23-91eb-06b3-439c-248dea948711','49021b80-ff55-e085-8763-46af509cc247','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-15','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('fa8636ac-4e54-7aea-c1c7-1c671ec57156','bde73ab1-7d85-a865-f692-402932bb965c','49021b80-ff55-e085-8763-46af509cc247','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-15','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('9d01e569-6d9a-473b-98ce-d9334a30e117','7a79dcea-3c9e-62fa-8294-1b1f97eed704','49021b80-ff55-e085-8763-46af509cc247','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-15','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('f160245c-8577-164e-5210-7b21605e96ac','5ed7ad23-91eb-06b3-439c-248dea948711','427c107d-747c-4661-eaec-37898a720e1b','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-18','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('da3724dd-8e9a-6ed0-1284-fae96df09beb','bde73ab1-7d85-a865-f692-402932bb965c','427c107d-747c-4661-eaec-37898a720e1b','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-18','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('6e064072-879d-59f6-5fe3-30462f273a63','7a79dcea-3c9e-62fa-8294-1b1f97eed704','427c107d-747c-4661-eaec-37898a720e1b','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-18','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('30a9f7bb-3425-e86f-e2fb-0b69927c49b8','5ed7ad23-91eb-06b3-439c-248dea948711','90279cba-0310-7bf3-d805-70a2a5b4ed89','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-22','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('274a9523-eec7-31e7-13a4-1385800aca73','bde73ab1-7d85-a865-f692-402932bb965c','90279cba-0310-7bf3-d805-70a2a5b4ed89','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-22','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('5c40b329-0316-f896-03dc-c7a9ed3d8c72','7a79dcea-3c9e-62fa-8294-1b1f97eed704','90279cba-0310-7bf3-d805-70a2a5b4ed89','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-22','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('ff879795-d352-92df-5a46-fc3ad6070982','5ed7ad23-91eb-06b3-439c-248dea948711','08893b72-fb8a-0b48-1807-8374520ee53c','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-25','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('2fbb9602-07dc-6324-2006-30861f474366','bde73ab1-7d85-a865-f692-402932bb965c','08893b72-fb8a-0b48-1807-8374520ee53c','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-25','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('aea17964-2059-d152-4bcf-d382fa5a103e','7a79dcea-3c9e-62fa-8294-1b1f97eed704','08893b72-fb8a-0b48-1807-8374520ee53c','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-25','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('397cd251-c05d-9f6a-05c4-32e8e5183f04','5ed7ad23-91eb-06b3-439c-248dea948711','03fe2c6f-0cc1-f9d5-7be0-542cf618efa1','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-29','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('b6b4e88b-c362-04bb-bd77-e53b03772aa4','bde73ab1-7d85-a865-f692-402932bb965c','03fe2c6f-0cc1-f9d5-7be0-542cf618efa1','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-29','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('7c9e2e73-6abf-dc17-a088-db5ee0c7acc1','7a79dcea-3c9e-62fa-8294-1b1f97eed704','03fe2c6f-0cc1-f9d5-7be0-542cf618efa1','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-29','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('db9607c0-4a98-6772-dc95-00a0c74f425b','5ed7ad23-91eb-06b3-439c-248dea948711','8ec51e6e-be75-0f2a-edd5-f01e619c9fbe','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2027-01-01','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('cf67b9e9-7a70-a39c-f6b6-6a5123579607','bde73ab1-7d85-a865-f692-402932bb965c','8ec51e6e-be75-0f2a-edd5-f01e619c9fbe','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2027-01-01','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('387fcc93-6474-97ef-d160-5394be359a40','7a79dcea-3c9e-62fa-8294-1b1f97eed704','8ec51e6e-be75-0f2a-edd5-f01e619c9fbe','e9869dd4-04b8-2774-c829-d05c70ca74c6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2027-01-01','8fe8a7f3-5f4f-5b19-1f38-990388bf979c','10:20','11:30',2,'Лекция','scheduled',NULL,NULL,false),
('ee5abc7f-ba62-a601-d335-bcd8c0fac351','5ed7ad23-91eb-06b3-439c-248dea948711','18e3a415-422a-9607-b1f1-00f7cfa47b5b','56b9ac2d-17b8-06e5-cbe2-59c9f095da7a','33d48191-d6cf-964e-71f8-66e845d59590','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-09','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('9fd31cfc-a0fd-96ca-5718-a7c4784b31f8','bde73ab1-7d85-a865-f692-402932bb965c','18e3a415-422a-9607-b1f1-00f7cfa47b5b','56b9ac2d-17b8-06e5-cbe2-59c9f095da7a','33d48191-d6cf-964e-71f8-66e845d59590','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-09','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('8201bcd9-e71c-ee32-0b1b-362513e46553','7a79dcea-3c9e-62fa-8294-1b1f97eed704','18e3a415-422a-9607-b1f1-00f7cfa47b5b','56b9ac2d-17b8-06e5-cbe2-59c9f095da7a','33d48191-d6cf-964e-71f8-66e845d59590','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-09','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('3d46f26e-f76b-788c-8dce-a6e80e269b73','5ed7ad23-91eb-06b3-439c-248dea948711','208376eb-8f7e-0d09-0dd7-73f2f18b40d9','56b9ac2d-17b8-06e5-cbe2-59c9f095da7a','33d48191-d6cf-964e-71f8-66e845d59590','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-16','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('7cc73cee-df85-46d9-f04d-2bee6539b890','bde73ab1-7d85-a865-f692-402932bb965c','208376eb-8f7e-0d09-0dd7-73f2f18b40d9','56b9ac2d-17b8-06e5-cbe2-59c9f095da7a','33d48191-d6cf-964e-71f8-66e845d59590','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-16','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('0858363d-6a74-10de-e6ca-8dba25bb0c50','7a79dcea-3c9e-62fa-8294-1b1f97eed704','208376eb-8f7e-0d09-0dd7-73f2f18b40d9','56b9ac2d-17b8-06e5-cbe2-59c9f095da7a','33d48191-d6cf-964e-71f8-66e845d59590','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-16','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('a1c58368-5423-7a3e-e315-e7934fe37d06','5ed7ad23-91eb-06b3-439c-248dea948711','df44f19d-c236-9cd1-b039-82578ca0a24a','56b9ac2d-17b8-06e5-cbe2-59c9f095da7a','33d48191-d6cf-964e-71f8-66e845d59590','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-23','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('adec3cde-d90d-9ed2-1e55-aebdacda91a4','bde73ab1-7d85-a865-f692-402932bb965c','df44f19d-c236-9cd1-b039-82578ca0a24a','56b9ac2d-17b8-06e5-cbe2-59c9f095da7a','33d48191-d6cf-964e-71f8-66e845d59590','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-23','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('c29c7d3c-dcca-911b-aada-890eb90f4611','7a79dcea-3c9e-62fa-8294-1b1f97eed704','df44f19d-c236-9cd1-b039-82578ca0a24a','56b9ac2d-17b8-06e5-cbe2-59c9f095da7a','33d48191-d6cf-964e-71f8-66e845d59590','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-23','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('3226d852-0c50-c12e-c183-fe0e7be53711','5ed7ad23-91eb-06b3-439c-248dea948711','4dd3cbe6-c8f1-1e18-4ff9-98c33b3ead00','56b9ac2d-17b8-06e5-cbe2-59c9f095da7a','33d48191-d6cf-964e-71f8-66e845d59590','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-30','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('a004dbbd-21e8-ee5b-9fc4-a4f9204b2bb7','bde73ab1-7d85-a865-f692-402932bb965c','4dd3cbe6-c8f1-1e18-4ff9-98c33b3ead00','56b9ac2d-17b8-06e5-cbe2-59c9f095da7a','33d48191-d6cf-964e-71f8-66e845d59590','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-30','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('45435897-ec01-cc31-213f-2a748e668214','7a79dcea-3c9e-62fa-8294-1b1f97eed704','4dd3cbe6-c8f1-1e18-4ff9-98c33b3ead00','56b9ac2d-17b8-06e5-cbe2-59c9f095da7a','33d48191-d6cf-964e-71f8-66e845d59590','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-30','d226f7b4-825c-3dac-f425-1a20d511d504','09:00','10:30',2,'Лекция','scheduled',NULL,NULL,false),
('4237638f-e381-3239-821b-d88daeb36d26','5ed7ad23-91eb-06b3-439c-248dea948711','19b2871a-00e4-c0d6-b1f5-1a64a3e314c5','ce571129-567a-d5f0-1f71-a94dbcfb3f9e','c30d1600-4923-2c99-6a25-c11612ad0faa','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-09','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('e43be347-98dd-8385-6eda-7154a2d06785','bde73ab1-7d85-a865-f692-402932bb965c','19b2871a-00e4-c0d6-b1f5-1a64a3e314c5','ce571129-567a-d5f0-1f71-a94dbcfb3f9e','c30d1600-4923-2c99-6a25-c11612ad0faa','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-09','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('923b7348-ac75-fe67-abda-a27fe9b21c49','7a79dcea-3c9e-62fa-8294-1b1f97eed704','19b2871a-00e4-c0d6-b1f5-1a64a3e314c5','ce571129-567a-d5f0-1f71-a94dbcfb3f9e','c30d1600-4923-2c99-6a25-c11612ad0faa','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-09','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('e5b9320d-a60e-da26-935b-733e16fa4b54','5ed7ad23-91eb-06b3-439c-248dea948711','6a6cc562-aab5-bc08-8157-63537396020c','ce571129-567a-d5f0-1f71-a94dbcfb3f9e','c30d1600-4923-2c99-6a25-c11612ad0faa','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-16','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('52b35661-e00a-8ed4-60bb-d376074078f7','bde73ab1-7d85-a865-f692-402932bb965c','6a6cc562-aab5-bc08-8157-63537396020c','ce571129-567a-d5f0-1f71-a94dbcfb3f9e','c30d1600-4923-2c99-6a25-c11612ad0faa','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-16','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('b23dede5-1991-7e26-190d-4626365ac0d5','7a79dcea-3c9e-62fa-8294-1b1f97eed704','6a6cc562-aab5-bc08-8157-63537396020c','ce571129-567a-d5f0-1f71-a94dbcfb3f9e','c30d1600-4923-2c99-6a25-c11612ad0faa','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-16','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('48ac6ffd-0880-3c3c-e087-1eb686ba1bf2','5ed7ad23-91eb-06b3-439c-248dea948711','6d06c115-0620-aac0-6bca-a7b1b498471f','ce571129-567a-d5f0-1f71-a94dbcfb3f9e','c30d1600-4923-2c99-6a25-c11612ad0faa','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-23','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('5c5d1700-39ff-7113-e06a-c6bee0981358','bde73ab1-7d85-a865-f692-402932bb965c','6d06c115-0620-aac0-6bca-a7b1b498471f','ce571129-567a-d5f0-1f71-a94dbcfb3f9e','c30d1600-4923-2c99-6a25-c11612ad0faa','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-23','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('350896b7-b89c-39d1-929e-6b68699b443e','7a79dcea-3c9e-62fa-8294-1b1f97eed704','6d06c115-0620-aac0-6bca-a7b1b498471f','ce571129-567a-d5f0-1f71-a94dbcfb3f9e','c30d1600-4923-2c99-6a25-c11612ad0faa','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-23','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('fb257b75-a2eb-af59-da55-48975140eca6','5ed7ad23-91eb-06b3-439c-248dea948711','34b36e1b-e31d-f1a0-1194-a0a8277dd5ba','ce571129-567a-d5f0-1f71-a94dbcfb3f9e','c30d1600-4923-2c99-6a25-c11612ad0faa','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-30','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('ab573d89-7a53-da85-8a31-1d5fe0047617','bde73ab1-7d85-a865-f692-402932bb965c','34b36e1b-e31d-f1a0-1194-a0a8277dd5ba','ce571129-567a-d5f0-1f71-a94dbcfb3f9e','c30d1600-4923-2c99-6a25-c11612ad0faa','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-30','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false),
('8b92f9c5-439a-eeb0-d5a8-61ad1fa88275','7a79dcea-3c9e-62fa-8294-1b1f97eed704','34b36e1b-e31d-f1a0-1194-a0a8277dd5ba','ce571129-567a-d5f0-1f71-a94dbcfb3f9e','c30d1600-4923-2c99-6a25-c11612ad0faa','ba4cfd22-d0f8-303e-fc4d-d72eb599bc10','2026-12-30','eca3942e-e87a-376b-67fb-0c272961a75d','10:40','12:10',2,'Лекция','scheduled',NULL,NULL,false);
INSERT INTO schedule_changes (id,version_id,lesson_id,actor_id,action,previous_values,new_values,reason,batch_id,changed_at) VALUES
('4a8ef5de-60fc-f880-f137-b8012a76088f','7a79dcea-3c9e-62fa-8294-1b1f97eed704','dabe5155-6b19-51b9-1d85-07c375b7cc10','d28d28f2-3ddd-b840-9604-56d6c984421c','move','{"starts_at":"09:00"}','{"starts_at":"15:40"}','Проверка переноса',NULL,'2026-12-13 08:00+03');
INSERT INTO teacher_absences (id,teacher_id,starts_at,ends_at,reason,created_by_id) VALUES
('825c6ab9-9ec3-d611-f4fd-685612730ffa','33d48191-d6cf-964e-71f8-66e845d59590','2026-12-07 09:00+03','2026-12-07 12:10+03','Командировка','d28d28f2-3ddd-b840-9604-56d6c984421c'),
('dda60995-9d0c-3227-77d5-f5db7e53915d','c30d1600-4923-2c99-6a25-c11612ad0faa','2026-12-07 09:00+03','2026-12-07 12:10+03','Командировка','d28d28f2-3ddd-b840-9604-56d6c984421c');
INSERT INTO teacher_presence (id,teacher_id,building,observed_at,expires_at,status) VALUES
('f68f79ce-ad71-5d5d-f43c-fb8e4782a26c','33d48191-d6cf-964e-71f8-66e845d59590','А','2026-12-14 08:00+03','2026-12-14 18:00+03','present'),
('06df9cd9-2bcd-4f9c-41b8-d465fec7e786','c30d1600-4923-2c99-6a25-c11612ad0faa','А','2026-12-14 08:00+03','2026-12-14 18:00+03','present'),
('e88787cb-a021-0154-9720-d797c37db0de','db41113e-95f9-2f72-2020-418caefd434d','А','2026-12-14 08:00+03','2026-12-14 18:00+03','present'),
('3b0250c7-59b9-8063-e86b-2bbb7cc24620','76cadce8-e71a-a459-67d0-bc9fcf887d99','А','2026-12-14 08:00+03','2026-12-14 18:00+03','present'),
('df13385e-e899-6cbc-5025-f15ca3119a61','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','А','2026-12-14 08:00+03','2026-12-14 18:00+03','present'),
('a34d5eee-708e-8c64-9308-498f97a32eb6','869561a4-d3cb-2ead-e29a-2dfbb03893f2','А','2026-12-14 08:00+03','2026-12-14 18:00+03','present');
INSERT INTO substitutions (id,version_id,lesson_id,absence_id,original_teacher_id,substitute_id,alternate_subject_id,action,agreed_at,assigned_by_id) VALUES
('6bc36cd9-87a7-6334-a5e4-f12fd2c77c2d','bde73ab1-7d85-a865-f692-402932bb965c','575fc359-1d10-e7a1-5747-a6a1bc45d7df','825c6ab9-9ec3-d611-f4fd-685612730ffa','33d48191-d6cf-964e-71f8-66e845d59590','76cadce8-e71a-a459-67d0-bc9fcf887d99',NULL,'replace','2026-12-07 08:00+03','d28d28f2-3ddd-b840-9604-56d6c984421c'),
('4ea20008-fdbb-018d-7c3b-201c368ced48','bde73ab1-7d85-a865-f692-402932bb965c','6e29454a-874e-6c92-d104-5cdbbb0bfc28','dda60995-9d0c-3227-77d5-f5db7e53915d','c30d1600-4923-2c99-6a25-c11612ad0faa','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a',NULL,'replace','2026-12-07 08:00+03','d28d28f2-3ddd-b840-9604-56d6c984421c'),
('1aed40f6-8ce0-8f85-f199-dba0bb61e34c','bde73ab1-7d85-a865-f692-402932bb965c','9b1607c7-ceb4-da2a-8877-3b693f7cfc6a','dda60995-9d0c-3227-77d5-f5db7e53915d','c30d1600-4923-2c99-6a25-c11612ad0faa','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a',NULL,'replace','2026-12-07 08:00+03','d28d28f2-3ddd-b840-9604-56d6c984421c');
INSERT INTO lesson_records (id,lesson_id,version_id,actual_teacher_id,actual_subject_id,actual_hours,topic,conducted_at,recorded_by_id,substitution_id) VALUES
('30865690-e46f-676c-2548-da7db9b74d48','575fc359-1d10-e7a1-5747-a6a1bc45d7df','bde73ab1-7d85-a865-f692-402932bb965c','76cadce8-e71a-a459-67d0-bc9fcf887d99','d55e5c02-0364-063a-f9fb-f122fb779fa1',2,'Основы дизайна. Практика 1','2026-12-07 10:30+03','76cadce8-e71a-a459-67d0-bc9fcf887d99','6bc36cd9-87a7-6334-a5e4-f12fd2c77c2d'),
('054aa519-29c0-4346-0c18-b0b40918ec73','4c43bbcc-f976-1902-5801-62f2608c5afe','bde73ab1-7d85-a865-f692-402932bb965c','33d48191-d6cf-964e-71f8-66e845d59590','d55e5c02-0364-063a-f9fb-f122fb779fa1',2,'Основы дизайна. Практика 1','2026-12-10 10:30+03','33d48191-d6cf-964e-71f8-66e845d59590',NULL),
('c8da2a41-43c4-f287-3f01-22400249eeb5','6e29454a-874e-6c92-d104-5cdbbb0bfc28','bde73ab1-7d85-a865-f692-402932bb965c','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2c8c96ac-623e-de81-1272-50e8e6c5bf9e',2,'Программирование. Практика 1','2026-12-07 12:10+03','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','4ea20008-fdbb-018d-7c3b-201c368ced48'),
('dcdf8e7d-e0fa-f134-5d78-afc75bef4ca2','f679d725-9a8d-7c87-3a73-9238567d8c4d','bde73ab1-7d85-a865-f692-402932bb965c','c30d1600-4923-2c99-6a25-c11612ad0faa','2c8c96ac-623e-de81-1272-50e8e6c5bf9e',2,'Программирование. Практика 1','2026-12-10 12:10+03','c30d1600-4923-2c99-6a25-c11612ad0faa',NULL),
('0cc0badd-1957-5cba-2b13-becb5eba9d33','d2a88b45-fada-c75d-153c-fdcef7b3dac8','bde73ab1-7d85-a865-f692-402932bb965c','db41113e-95f9-2f72-2020-418caefd434d','2e7b92c4-5853-9d74-70f3-6e3f530a28fe',2,'Маркетинг. Практика 1','2026-12-08 10:30+03','db41113e-95f9-2f72-2020-418caefd434d',NULL),
('9c76dc03-1aa2-d752-f7a2-36a24672f197','e12e70e5-8889-371c-1951-d39254d4643f','bde73ab1-7d85-a865-f692-402932bb965c','db41113e-95f9-2f72-2020-418caefd434d','2e7b92c4-5853-9d74-70f3-6e3f530a28fe',2,'Маркетинг. Практика 1','2026-12-11 10:10+03','db41113e-95f9-2f72-2020-418caefd434d',NULL),
('ad3c342d-0dae-ca7e-e703-fd3b144b01ea','4c647a02-e5e2-4edb-20e7-50488ff68789','bde73ab1-7d85-a865-f692-402932bb965c','76cadce8-e71a-a459-67d0-bc9fcf887d99','e9c00653-8e6b-6058-541b-b884b9fd7c77',2,'Композиция. Практика 1','2026-12-08 12:10+03','76cadce8-e71a-a459-67d0-bc9fcf887d99',NULL),
('f6d0255f-1805-04f2-27ab-601b3db87820','1675ab2f-9d0f-a888-b8ca-27bb0ac32635','bde73ab1-7d85-a865-f692-402932bb965c','76cadce8-e71a-a459-67d0-bc9fcf887d99','e9c00653-8e6b-6058-541b-b884b9fd7c77',2,'Композиция. Практика 1','2026-12-11 11:30+03','76cadce8-e71a-a459-67d0-bc9fcf887d99',NULL),
('cf3a4365-8260-6858-2a10-c82b4a286f26','bb4ae41a-1bc6-fd30-c952-45cd51f6b2c0','bde73ab1-7d85-a865-f692-402932bb965c','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','680aabcb-fb7a-24f9-819f-322d74b41e1f',2,'Типографика. Практика 1','2026-12-09 10:30+03','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a',NULL),
('780c9520-ca7e-c9da-fb96-846065935866','c0e122a1-eaf0-fe37-0f10-81e9403f55df','bde73ab1-7d85-a865-f692-402932bb965c','869561a4-d3cb-2ead-e29a-2dfbb03893f2','071b7924-97d3-de22-ab11-2cad0207d331',2,'Веб-разработка. Практика 1','2026-12-09 12:10+03','869561a4-d3cb-2ead-e29a-2dfbb03893f2',NULL),
('780d36d2-0001-6bf3-41d0-4e28a2f8eb6b','9b1607c7-ceb4-da2a-8877-3b693f7cfc6a','bde73ab1-7d85-a865-f692-402932bb965c','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2c8c96ac-623e-de81-1272-50e8e6c5bf9e',2,'Программирование. Практика 1','2026-12-07 10:30+03','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','1aed40f6-8ce0-8f85-f199-dba0bb61e34c'),
('be230152-5a70-c5c5-a9fc-edee85838897','b1e224ab-bfad-3e2b-6c21-c3f9b65932c9','bde73ab1-7d85-a865-f692-402932bb965c','c30d1600-4923-2c99-6a25-c11612ad0faa','2c8c96ac-623e-de81-1272-50e8e6c5bf9e',2,'Программирование. Практика 1','2026-12-10 10:30+03','c30d1600-4923-2c99-6a25-c11612ad0faa',NULL),
('b3a9c38f-0102-6ed1-1268-4aabde7071a8','ac4016a1-263d-5d1e-ed79-38c06a9a21ea','bde73ab1-7d85-a865-f692-402932bb965c','db41113e-95f9-2f72-2020-418caefd434d','2e7b92c4-5853-9d74-70f3-6e3f530a28fe',2,'Маркетинг. Практика 1','2026-12-07 12:10+03','db41113e-95f9-2f72-2020-418caefd434d',NULL),
('a726ab0f-0f63-dc98-19c4-c7a8b79cfa24','6397d4ae-f249-9f13-02a7-6cf6e37ee284','bde73ab1-7d85-a865-f692-402932bb965c','db41113e-95f9-2f72-2020-418caefd434d','2e7b92c4-5853-9d74-70f3-6e3f530a28fe',2,'Маркетинг. Практика 1','2026-12-10 12:10+03','db41113e-95f9-2f72-2020-418caefd434d',NULL),
('dc98dd5c-ce03-becb-2c3f-d7fb869b77d5','71aeac24-ee65-11ec-d8a3-e3f3238d34f8','bde73ab1-7d85-a865-f692-402932bb965c','76cadce8-e71a-a459-67d0-bc9fcf887d99','e9c00653-8e6b-6058-541b-b884b9fd7c77',2,'Композиция. Практика 1','2026-12-08 10:30+03','76cadce8-e71a-a459-67d0-bc9fcf887d99',NULL),
('69ae7e7a-18f4-5c1e-b3c9-5d2404fb6471','6cf7f37c-b25b-9a2d-d1c1-3df9e77a2040','bde73ab1-7d85-a865-f692-402932bb965c','76cadce8-e71a-a459-67d0-bc9fcf887d99','e9c00653-8e6b-6058-541b-b884b9fd7c77',2,'Композиция. Практика 1','2026-12-11 10:10+03','76cadce8-e71a-a459-67d0-bc9fcf887d99',NULL),
('8425f02d-05c0-2af6-28dc-4c40c2c7e0e7','09430556-4f04-2aa5-19d2-ff297451e588','bde73ab1-7d85-a865-f692-402932bb965c','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','a9154e56-af3e-aecb-a17a-443e068e5854',2,'Базы данных. Практика 1','2026-12-08 12:10+03','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a',NULL),
('7d8d2ff9-53f4-7ab0-5f68-c7102c6e9796','f8c46fa5-4280-0359-2c93-32952b18666f','bde73ab1-7d85-a865-f692-402932bb965c','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','a9154e56-af3e-aecb-a17a-443e068e5854',2,'Базы данных. Практика 1','2026-12-11 11:30+03','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a',NULL),
('11071459-6f47-3c15-b60c-e1b48cc40d04','797def37-bca2-a38a-eabd-2658cab3a75c','bde73ab1-7d85-a865-f692-402932bb965c','869561a4-d3cb-2ead-e29a-2dfbb03893f2','dac4cc00-3f25-9432-3f88-6bde6f025be7',2,'Продажи. Практика 1','2026-12-09 10:30+03','869561a4-d3cb-2ead-e29a-2dfbb03893f2',NULL),
('f59ce1f5-aaba-1256-ead3-31bd7e7cb19b','14283bf5-4719-dab8-e128-2a13695761a9','bde73ab1-7d85-a865-f692-402932bb965c','33d48191-d6cf-964e-71f8-66e845d59590','ae6117df-c47d-7616-d75f-51c0bc3fc9ed',2,'Живопись. Практика 1','2026-12-09 12:10+03','33d48191-d6cf-964e-71f8-66e845d59590',NULL),
('aef53c12-d282-92b5-a9e1-008212366eef','a54ae01a-8ba6-e9ce-4b8f-07aaa1a30f38','bde73ab1-7d85-a865-f692-402932bb965c','db41113e-95f9-2f72-2020-418caefd434d','2e7b92c4-5853-9d74-70f3-6e3f530a28fe',2,'Маркетинг. Практика 1','2026-12-07 10:30+03','db41113e-95f9-2f72-2020-418caefd434d',NULL),
('8e9ef356-259c-80a7-959d-102df90a0ed5','eefc88ab-5c4b-4803-7020-fc96a1879d5d','bde73ab1-7d85-a865-f692-402932bb965c','db41113e-95f9-2f72-2020-418caefd434d','2e7b92c4-5853-9d74-70f3-6e3f530a28fe',2,'Маркетинг. Практика 1','2026-12-10 10:30+03','db41113e-95f9-2f72-2020-418caefd434d',NULL),
('11b45215-af70-2f3c-f9a5-7afa5369e188','477d0c45-0ebc-876a-438b-441bb6d33d3a','bde73ab1-7d85-a865-f692-402932bb965c','76cadce8-e71a-a459-67d0-bc9fcf887d99','e9c00653-8e6b-6058-541b-b884b9fd7c77',2,'Композиция. Практика 1','2026-12-07 12:10+03','76cadce8-e71a-a459-67d0-bc9fcf887d99',NULL),
('12991759-7198-12d5-303a-5d42d232a7b2','0914b724-17f2-7e94-6312-67d5e43fcfa6','bde73ab1-7d85-a865-f692-402932bb965c','76cadce8-e71a-a459-67d0-bc9fcf887d99','e9c00653-8e6b-6058-541b-b884b9fd7c77',2,'Композиция. Практика 1','2026-12-10 12:10+03','76cadce8-e71a-a459-67d0-bc9fcf887d99',NULL),
('5b153d7c-e3d0-4289-2b38-062d4ac3e7a2','d778a589-d1fb-5597-e4ab-8339788fdc1b','bde73ab1-7d85-a865-f692-402932bb965c','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','a9154e56-af3e-aecb-a17a-443e068e5854',2,'Базы данных. Практика 1','2026-12-08 10:30+03','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a',NULL),
('a3e0b105-e6c9-1d8c-cc8d-e9c68c7dc0f7','74d99da8-133e-77f9-643f-fa7b1ed4c39b','bde73ab1-7d85-a865-f692-402932bb965c','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','a9154e56-af3e-aecb-a17a-443e068e5854',2,'Базы данных. Практика 1','2026-12-11 10:10+03','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a',NULL),
('0f99bf13-8aae-f59d-4bd3-74a7aaa9748d','06fc2e56-7a51-274e-84d6-b7f6ee040aca','bde73ab1-7d85-a865-f692-402932bb965c','869561a4-d3cb-2ead-e29a-2dfbb03893f2','da5e7e51-9127-06b5-ab1b-248f0a2f887c',2,'Аналитика. Практика 1','2026-12-08 12:10+03','869561a4-d3cb-2ead-e29a-2dfbb03893f2',NULL),
('8565f59c-f1ad-1758-deb8-96fe0fb2cfa1','7ce1316a-90c8-e1b8-81a2-977e65e5d06a','bde73ab1-7d85-a865-f692-402932bb965c','869561a4-d3cb-2ead-e29a-2dfbb03893f2','da5e7e51-9127-06b5-ab1b-248f0a2f887c',2,'Аналитика. Практика 1','2026-12-11 11:30+03','869561a4-d3cb-2ead-e29a-2dfbb03893f2',NULL),
('9baed8ea-8de8-dd01-b8dd-1defa8bb20f4','18e3a415-422a-9607-b1f1-00f7cfa47b5b','bde73ab1-7d85-a865-f692-402932bb965c','33d48191-d6cf-964e-71f8-66e845d59590','084f76b1-e3f2-0b5b-6d3c-8f254f7c5ccb',2,'Информатика. Практика 1','2026-12-09 10:30+03','33d48191-d6cf-964e-71f8-66e845d59590',NULL),
('e0cea1d5-bff7-ab55-52d8-2b8563ef436d','19b2871a-00e4-c0d6-b1f5-1a64a3e314c5','bde73ab1-7d85-a865-f692-402932bb965c','c30d1600-4923-2c99-6a25-c11612ad0faa','8610deeb-3df3-aeb9-0750-6a78fb82c0d0',2,'Экономика. Практика 1','2026-12-09 12:10+03','c30d1600-4923-2c99-6a25-c11612ad0faa',NULL);
INSERT INTO attendance (id,lesson_record_id,student_id,status,comment,marked_by_id) VALUES
('f8e57413-1433-5167-5a7a-033cb88ce759','30865690-e46f-676c-2548-da7db9b74d48','304a88f9-dad8-d604-f26b-654f79f86412','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('7cff6767-0774-be11-8a3c-0308a9f53375','30865690-e46f-676c-2548-da7db9b74d48','cbd06c5a-dbde-306d-8081-89e1ee42e779','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('fee171f9-e4a1-0956-edb5-ac7191e82916','30865690-e46f-676c-2548-da7db9b74d48','205e1e0b-cd95-3fed-5d8e-851c97647e7e','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('cfb54aa9-473c-9f28-4159-a5419e3f012a','30865690-e46f-676c-2548-da7db9b74d48','4aa2350e-257f-15dd-f543-66ec025f3aec','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('6b5b46f5-bef3-e6f0-b106-a83a35855b93','30865690-e46f-676c-2548-da7db9b74d48','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('d8946dde-f5bf-9c87-14ca-407c61e9fa37','30865690-e46f-676c-2548-da7db9b74d48','fab9de72-61b4-45f3-17c8-c8eee68708e9','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('25417ff9-fe99-376a-3959-d74e13df3b59','30865690-e46f-676c-2548-da7db9b74d48','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('45c40712-ec46-fd11-49f0-908a73fb43ba','30865690-e46f-676c-2548-da7db9b74d48','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('4b8146bb-ae03-6315-afcc-0d3522bf19d7','30865690-e46f-676c-2548-da7db9b74d48','37b829f3-24bb-21ba-3620-7549075e28dc','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('adb67055-eaac-d101-14a5-127435464623','30865690-e46f-676c-2548-da7db9b74d48','dc2e565b-7e63-242f-00cd-240e47448419','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('29add630-7901-e096-4555-cb5e64be15ab','054aa519-29c0-4346-0c18-b0b40918ec73','304a88f9-dad8-d604-f26b-654f79f86412','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('fe1d68b8-369d-f8b7-19c2-a11e5bb07bc6','054aa519-29c0-4346-0c18-b0b40918ec73','cbd06c5a-dbde-306d-8081-89e1ee42e779','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('15fa5226-59b8-dde1-e415-a3c3cb8e7ef7','054aa519-29c0-4346-0c18-b0b40918ec73','205e1e0b-cd95-3fed-5d8e-851c97647e7e','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('99f2ca79-6fe3-d687-5abb-ae827f30cf9d','054aa519-29c0-4346-0c18-b0b40918ec73','4aa2350e-257f-15dd-f543-66ec025f3aec','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('048e9225-93d3-3ff0-8abe-c831f190afdb','054aa519-29c0-4346-0c18-b0b40918ec73','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('35297086-0619-3718-42f8-5530c4057bda','054aa519-29c0-4346-0c18-b0b40918ec73','fab9de72-61b4-45f3-17c8-c8eee68708e9','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('bed09ea3-1d14-9a34-ce91-b3932dbff141','054aa519-29c0-4346-0c18-b0b40918ec73','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('84423cd5-f2fb-f64e-d34c-2f8772a97ef3','054aa519-29c0-4346-0c18-b0b40918ec73','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','absent',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('88845ad6-469f-be97-8cff-139beda6565b','054aa519-29c0-4346-0c18-b0b40918ec73','37b829f3-24bb-21ba-3620-7549075e28dc','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('eb4fa812-c8a5-856d-639c-64ab9d48a8a2','054aa519-29c0-4346-0c18-b0b40918ec73','dc2e565b-7e63-242f-00cd-240e47448419','late',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('3ac37db2-3bbc-0aaa-91fd-5d9ca1d86c57','c8da2a41-43c4-f287-3f01-22400249eeb5','304a88f9-dad8-d604-f26b-654f79f86412','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('3d58edcc-ccc6-0430-3662-dc5142c71a33','c8da2a41-43c4-f287-3f01-22400249eeb5','cbd06c5a-dbde-306d-8081-89e1ee42e779','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('10f663ae-f3b5-4a09-a2dc-c7b1965a7127','c8da2a41-43c4-f287-3f01-22400249eeb5','205e1e0b-cd95-3fed-5d8e-851c97647e7e','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('048f94ad-d6db-7dd4-e6b0-1eb40c5276e8','c8da2a41-43c4-f287-3f01-22400249eeb5','4aa2350e-257f-15dd-f543-66ec025f3aec','excused',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('750776bb-f838-4432-5035-534917be7ccd','c8da2a41-43c4-f287-3f01-22400249eeb5','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('6e44c572-3b2e-c399-7a63-6f3e5b45e7ac','c8da2a41-43c4-f287-3f01-22400249eeb5','fab9de72-61b4-45f3-17c8-c8eee68708e9','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('9e2068b1-622c-0d4d-b73d-4f6134de8290','c8da2a41-43c4-f287-3f01-22400249eeb5','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('4550c628-f6f2-d262-3346-86e10e60ef8c','c8da2a41-43c4-f287-3f01-22400249eeb5','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('b1be0df3-3938-53e2-c0dd-a93343df0788','c8da2a41-43c4-f287-3f01-22400249eeb5','37b829f3-24bb-21ba-3620-7549075e28dc','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('289522b1-ea12-aa63-958c-ec626c42af9e','c8da2a41-43c4-f287-3f01-22400249eeb5','dc2e565b-7e63-242f-00cd-240e47448419','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('ccbc10d2-f1dd-238a-7ef8-8ec39216c14b','dcdf8e7d-e0fa-f134-5d78-afc75bef4ca2','304a88f9-dad8-d604-f26b-654f79f86412','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('791ecf6c-6c87-deff-19c9-3fe477ecb444','dcdf8e7d-e0fa-f134-5d78-afc75bef4ca2','cbd06c5a-dbde-306d-8081-89e1ee42e779','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('97128210-3048-386e-7bdd-f34f83c0d04d','dcdf8e7d-e0fa-f134-5d78-afc75bef4ca2','205e1e0b-cd95-3fed-5d8e-851c97647e7e','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('72b400ce-7eb5-7d8b-0df0-905ccf92e9dc','dcdf8e7d-e0fa-f134-5d78-afc75bef4ca2','4aa2350e-257f-15dd-f543-66ec025f3aec','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('abda93b5-8f5a-6b1e-51c8-a38949c39fe8','dcdf8e7d-e0fa-f134-5d78-afc75bef4ca2','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','absent',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('1c9623d8-f675-4431-3771-57965cde51d5','dcdf8e7d-e0fa-f134-5d78-afc75bef4ca2','fab9de72-61b4-45f3-17c8-c8eee68708e9','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('159bd6f0-02ad-c9f7-a23f-d591cfb759f7','dcdf8e7d-e0fa-f134-5d78-afc75bef4ca2','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('124e5dac-9622-3b2f-19ee-5ac08630d7a2','dcdf8e7d-e0fa-f134-5d78-afc75bef4ca2','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('a0d7c2ce-d3ed-f7ee-19c8-fd2982aa45bb','dcdf8e7d-e0fa-f134-5d78-afc75bef4ca2','37b829f3-24bb-21ba-3620-7549075e28dc','late',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('ea0f1d2a-6fe3-f704-da38-650520a25f27','dcdf8e7d-e0fa-f134-5d78-afc75bef4ca2','dc2e565b-7e63-242f-00cd-240e47448419','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('14117f04-ed5b-eb9d-f1d1-fafe9c300939','0cc0badd-1957-5cba-2b13-becb5eba9d33','304a88f9-dad8-d604-f26b-654f79f86412','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('a7e2c687-a17f-b056-47e4-30d30f2eb71c','0cc0badd-1957-5cba-2b13-becb5eba9d33','cbd06c5a-dbde-306d-8081-89e1ee42e779','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('8a50126a-83de-6373-890a-b39c0adac93d','0cc0badd-1957-5cba-2b13-becb5eba9d33','205e1e0b-cd95-3fed-5d8e-851c97647e7e','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('14ebc9a0-d5d6-54ad-3bd0-a0e8767393ed','0cc0badd-1957-5cba-2b13-becb5eba9d33','4aa2350e-257f-15dd-f543-66ec025f3aec','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('b0e04ff2-fc32-96db-db8a-63aa8a4decf5','0cc0badd-1957-5cba-2b13-becb5eba9d33','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('9e3e6be5-14dc-a6f6-e57e-105c01e7172e','0cc0badd-1957-5cba-2b13-becb5eba9d33','fab9de72-61b4-45f3-17c8-c8eee68708e9','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('3cfb94fb-fdd6-c742-c11a-c27cac3ae123','0cc0badd-1957-5cba-2b13-becb5eba9d33','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','excused',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('2e7b15dc-bebf-3f62-67a7-bd4e1369a1ac','0cc0badd-1957-5cba-2b13-becb5eba9d33','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('f5971008-4278-4de9-0dbc-c0e5aa66c1a3','0cc0badd-1957-5cba-2b13-becb5eba9d33','37b829f3-24bb-21ba-3620-7549075e28dc','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('4587b878-5ea9-5907-8b10-4b23b37998e1','0cc0badd-1957-5cba-2b13-becb5eba9d33','dc2e565b-7e63-242f-00cd-240e47448419','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('f7f7f0c2-5f62-b8ff-4c5b-0bcb1abe2393','9c76dc03-1aa2-d752-f7a2-36a24672f197','304a88f9-dad8-d604-f26b-654f79f86412','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('d2c40f04-fa3c-a657-3403-6d853ee4791d','9c76dc03-1aa2-d752-f7a2-36a24672f197','cbd06c5a-dbde-306d-8081-89e1ee42e779','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('d2d5aba8-12a7-2162-4029-0551f0d3eb01','9c76dc03-1aa2-d752-f7a2-36a24672f197','205e1e0b-cd95-3fed-5d8e-851c97647e7e','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('b88294f2-9b82-d01f-be74-2357dee6e4bd','9c76dc03-1aa2-d752-f7a2-36a24672f197','4aa2350e-257f-15dd-f543-66ec025f3aec','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('30b11a4f-d020-22f8-4a83-583edbd96132','9c76dc03-1aa2-d752-f7a2-36a24672f197','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('865bf2a5-b8c9-a3fe-0e21-01cecf0630a6','9c76dc03-1aa2-d752-f7a2-36a24672f197','fab9de72-61b4-45f3-17c8-c8eee68708e9','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('e420bf1d-ca5d-4f1b-f0cd-e202197640aa','9c76dc03-1aa2-d752-f7a2-36a24672f197','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('9a26cf45-c4b1-3f38-065d-833cf27007c6','9c76dc03-1aa2-d752-f7a2-36a24672f197','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('c07812c5-75d9-3478-38f9-f297133ec937','9c76dc03-1aa2-d752-f7a2-36a24672f197','37b829f3-24bb-21ba-3620-7549075e28dc','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('72bbfa54-a80b-bb26-ad62-bcdbd3c82414','9c76dc03-1aa2-d752-f7a2-36a24672f197','dc2e565b-7e63-242f-00cd-240e47448419','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('32d0487c-1e79-70fc-1c62-0b84c2f7650a','ad3c342d-0dae-ca7e-e703-fd3b144b01ea','304a88f9-dad8-d604-f26b-654f79f86412','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('d7903850-4ea9-e63a-7dcf-042a12f77658','ad3c342d-0dae-ca7e-e703-fd3b144b01ea','cbd06c5a-dbde-306d-8081-89e1ee42e779','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('b2ce6ad3-1fc9-7e76-d354-850e9d2b62b8','ad3c342d-0dae-ca7e-e703-fd3b144b01ea','205e1e0b-cd95-3fed-5d8e-851c97647e7e','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('65714150-3399-ec8e-b38d-b7bca9699e78','ad3c342d-0dae-ca7e-e703-fd3b144b01ea','4aa2350e-257f-15dd-f543-66ec025f3aec','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('623f5829-c4ae-e29a-7ea0-47a2bc9a845a','ad3c342d-0dae-ca7e-e703-fd3b144b01ea','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('6cd0594a-0d77-02d3-6d13-1f112843e291','ad3c342d-0dae-ca7e-e703-fd3b144b01ea','fab9de72-61b4-45f3-17c8-c8eee68708e9','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('d1438382-93c3-1f76-2483-8310814d0fe7','ad3c342d-0dae-ca7e-e703-fd3b144b01ea','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('cdb9f39c-7fa3-086a-dfb3-7af25f5f9e64','ad3c342d-0dae-ca7e-e703-fd3b144b01ea','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('2ef1960a-2a15-4855-c268-60fd12b15dc8','ad3c342d-0dae-ca7e-e703-fd3b144b01ea','37b829f3-24bb-21ba-3620-7549075e28dc','absent',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('1c33f064-9bbb-ef06-fbb2-d86ee4a1493c','ad3c342d-0dae-ca7e-e703-fd3b144b01ea','dc2e565b-7e63-242f-00cd-240e47448419','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('bdd02425-ec68-a1ba-12e8-b939dde40739','f6d0255f-1805-04f2-27ab-601b3db87820','304a88f9-dad8-d604-f26b-654f79f86412','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('709780ba-9385-b711-95c7-de8027ba806e','f6d0255f-1805-04f2-27ab-601b3db87820','cbd06c5a-dbde-306d-8081-89e1ee42e779','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('3ab9b218-79f2-679b-734c-cea42abacd0b','f6d0255f-1805-04f2-27ab-601b3db87820','205e1e0b-cd95-3fed-5d8e-851c97647e7e','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('06e13e79-bbc5-afe0-1c46-31eb530d97cf','f6d0255f-1805-04f2-27ab-601b3db87820','4aa2350e-257f-15dd-f543-66ec025f3aec','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('944caf1f-7da4-e27e-52b1-790618b86511','f6d0255f-1805-04f2-27ab-601b3db87820','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('e2f3fdb1-df50-f23d-78db-61eca122e6e8','f6d0255f-1805-04f2-27ab-601b3db87820','fab9de72-61b4-45f3-17c8-c8eee68708e9','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('33803da4-23ec-4fcc-8d0d-fdbac0638ef0','f6d0255f-1805-04f2-27ab-601b3db87820','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','late',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('74a7e52d-356d-986e-893b-a2bd2f2326bf','f6d0255f-1805-04f2-27ab-601b3db87820','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('479a9bdd-1691-d4ff-f577-d921d973ccae','f6d0255f-1805-04f2-27ab-601b3db87820','37b829f3-24bb-21ba-3620-7549075e28dc','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('6f79df9c-7c87-0457-234d-38faa030aafc','f6d0255f-1805-04f2-27ab-601b3db87820','dc2e565b-7e63-242f-00cd-240e47448419','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('6a097697-c263-47b5-46ca-75e4000f4821','cf3a4365-8260-6858-2a10-c82b4a286f26','304a88f9-dad8-d604-f26b-654f79f86412','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('880ddbc2-6e8f-4ec7-b823-aeaf8e681a49','cf3a4365-8260-6858-2a10-c82b4a286f26','cbd06c5a-dbde-306d-8081-89e1ee42e779','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('43ad1234-1574-9148-b5b8-775dde68ffe6','cf3a4365-8260-6858-2a10-c82b4a286f26','205e1e0b-cd95-3fed-5d8e-851c97647e7e','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('c8065f98-6f42-a62b-7d5c-b19b4e4c7efc','cf3a4365-8260-6858-2a10-c82b4a286f26','4aa2350e-257f-15dd-f543-66ec025f3aec','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('279ad908-1776-d23c-60f2-7549283c5fae','cf3a4365-8260-6858-2a10-c82b4a286f26','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('eedba783-15a3-06c7-f8d4-f70a6119ad33','cf3a4365-8260-6858-2a10-c82b4a286f26','fab9de72-61b4-45f3-17c8-c8eee68708e9','absent',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('98a71f87-16ac-8ec6-3236-6751a15b6db1','cf3a4365-8260-6858-2a10-c82b4a286f26','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('e12e6683-fa70-98bc-f89d-c5c562cc70e8','cf3a4365-8260-6858-2a10-c82b4a286f26','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('1924f45f-f217-86f6-bf2a-3762b869f34f','cf3a4365-8260-6858-2a10-c82b4a286f26','37b829f3-24bb-21ba-3620-7549075e28dc','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('51c2dd1f-b27d-3f5d-a121-9d3b117ca8a5','cf3a4365-8260-6858-2a10-c82b4a286f26','dc2e565b-7e63-242f-00cd-240e47448419','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('0ee0b2cf-f8fc-9e7c-7c55-3d959a8a79cf','780c9520-ca7e-c9da-fb96-846065935866','304a88f9-dad8-d604-f26b-654f79f86412','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('e4a702cb-856b-6902-a280-afd43a5f3052','780c9520-ca7e-c9da-fb96-846065935866','cbd06c5a-dbde-306d-8081-89e1ee42e779','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('90a9385a-6a11-9e19-1152-d59d34e5f2a5','780c9520-ca7e-c9da-fb96-846065935866','205e1e0b-cd95-3fed-5d8e-851c97647e7e','excused',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('6e5ac604-351d-0b12-5f19-dc6bd290f58a','780c9520-ca7e-c9da-fb96-846065935866','4aa2350e-257f-15dd-f543-66ec025f3aec','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('c3b1b384-a006-e0f8-11ed-61fd7c3957b8','780c9520-ca7e-c9da-fb96-846065935866','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('79e5ce44-54a1-55df-4af5-d27190cfdeae','780c9520-ca7e-c9da-fb96-846065935866','fab9de72-61b4-45f3-17c8-c8eee68708e9','late',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('1933d016-5d42-eb79-a168-196df0ddbfc7','780c9520-ca7e-c9da-fb96-846065935866','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('615e4336-0f5b-1ba2-50d6-2be112fa030e','780c9520-ca7e-c9da-fb96-846065935866','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('05361710-d32a-8a0f-f3e1-b7321c64327f','780c9520-ca7e-c9da-fb96-846065935866','37b829f3-24bb-21ba-3620-7549075e28dc','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('ebe33d24-b351-a14c-1d2b-33c24de9b69b','780c9520-ca7e-c9da-fb96-846065935866','dc2e565b-7e63-242f-00cd-240e47448419','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('e72e8c1e-66ae-b6a3-12e1-d8e6c3b62c01','780d36d2-0001-6bf3-41d0-4e28a2f8eb6b','32119274-977e-034f-a735-e03c616e926b','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('660881f7-5828-2b2c-1a38-0ff23099fc0f','780d36d2-0001-6bf3-41d0-4e28a2f8eb6b','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('84306c00-d738-c76b-6d6c-a3880231adc0','780d36d2-0001-6bf3-41d0-4e28a2f8eb6b','7cd8d181-d10b-b031-9240-a21cd056ffeb','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('66c08106-9a5b-a6e3-68c3-04b1fc661977','780d36d2-0001-6bf3-41d0-4e28a2f8eb6b','5effaba2-f93c-3637-121b-7f58ae205249','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('583da6f0-420b-24cb-eb4b-b8a33ad15265','780d36d2-0001-6bf3-41d0-4e28a2f8eb6b','d90f79a8-c0ae-8267-ec24-72bd3c01c297','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('9c2fb4a2-61e5-2d4e-d839-c6c432506ae2','780d36d2-0001-6bf3-41d0-4e28a2f8eb6b','59205ff8-fc38-e46f-568c-04bd038c2084','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('0c23ffc9-78d2-8488-d698-77592ea43230','780d36d2-0001-6bf3-41d0-4e28a2f8eb6b','db666e5d-83b5-7b3c-622b-158bba571ab5','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('0083923f-d846-2904-15b7-4bdb188aafec','780d36d2-0001-6bf3-41d0-4e28a2f8eb6b','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('c921abc1-2cfe-dfbd-e066-b2ee811b4022','780d36d2-0001-6bf3-41d0-4e28a2f8eb6b','4a3f976e-ea62-1e61-8bce-bac215b29ba8','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('72315e12-8605-9f0e-9931-121441d4ad43','780d36d2-0001-6bf3-41d0-4e28a2f8eb6b','a7f47d34-d61f-60f3-5f4a-b265473cc408','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('b2235f62-009e-c6a7-1b95-83a4f2930dbb','be230152-5a70-c5c5-a9fc-edee85838897','32119274-977e-034f-a735-e03c616e926b','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('1f815971-6ec4-ba5d-195e-4beff4ceb664','be230152-5a70-c5c5-a9fc-edee85838897','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('f63b1b78-dfea-d667-6272-934187c0403e','be230152-5a70-c5c5-a9fc-edee85838897','7cd8d181-d10b-b031-9240-a21cd056ffeb','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('d13bc69b-95b0-fd61-c44e-6e96b2af4b27','be230152-5a70-c5c5-a9fc-edee85838897','5effaba2-f93c-3637-121b-7f58ae205249','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('0fc31e26-65c1-9520-b15c-9a0f16c634ca','be230152-5a70-c5c5-a9fc-edee85838897','d90f79a8-c0ae-8267-ec24-72bd3c01c297','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('4efc77a6-8d80-12b5-b46c-c6c401340f5d','be230152-5a70-c5c5-a9fc-edee85838897','59205ff8-fc38-e46f-568c-04bd038c2084','excused',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('a564b563-bb77-cd6f-57cb-7268091e8447','be230152-5a70-c5c5-a9fc-edee85838897','db666e5d-83b5-7b3c-622b-158bba571ab5','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('9c9c3bed-2c65-d097-6553-318bd577ff51','be230152-5a70-c5c5-a9fc-edee85838897','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('6a8c1847-51f9-233b-f7d3-d9083023842c','be230152-5a70-c5c5-a9fc-edee85838897','4a3f976e-ea62-1e61-8bce-bac215b29ba8','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('e87bfffd-1a61-a13e-d023-1a8712464d2d','be230152-5a70-c5c5-a9fc-edee85838897','a7f47d34-d61f-60f3-5f4a-b265473cc408','absent',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('fb1ea132-3a1d-1bce-75cd-bfe9118a2096','b3a9c38f-0102-6ed1-1268-4aabde7071a8','32119274-977e-034f-a735-e03c616e926b','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('d255ee8a-9ebf-c178-d9e0-165aedaf0e8b','b3a9c38f-0102-6ed1-1268-4aabde7071a8','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('4cedc8f3-7ad1-6dd7-1f25-9f5127d185cd','b3a9c38f-0102-6ed1-1268-4aabde7071a8','7cd8d181-d10b-b031-9240-a21cd056ffeb','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('4fdda08a-c760-f684-74d2-7c1fb988f0f7','b3a9c38f-0102-6ed1-1268-4aabde7071a8','5effaba2-f93c-3637-121b-7f58ae205249','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('6a2c1b7f-3f8f-68aa-35f7-d367938b55c5','b3a9c38f-0102-6ed1-1268-4aabde7071a8','d90f79a8-c0ae-8267-ec24-72bd3c01c297','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('9140fa5f-e51e-4cfc-d113-08f76e1595da','b3a9c38f-0102-6ed1-1268-4aabde7071a8','59205ff8-fc38-e46f-568c-04bd038c2084','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('7a997615-6e63-5ddd-e101-bc5a99a17807','b3a9c38f-0102-6ed1-1268-4aabde7071a8','db666e5d-83b5-7b3c-622b-158bba571ab5','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('16561ccd-054e-0327-2d05-76a02b8e38e9','b3a9c38f-0102-6ed1-1268-4aabde7071a8','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('29cd19bb-35f1-4ac5-0fcb-3a51249e3ddd','b3a9c38f-0102-6ed1-1268-4aabde7071a8','4a3f976e-ea62-1e61-8bce-bac215b29ba8','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('5aee034f-d67a-eafc-83f7-af51ceed4f23','b3a9c38f-0102-6ed1-1268-4aabde7071a8','a7f47d34-d61f-60f3-5f4a-b265473cc408','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('2c25e5f9-9b31-553c-6de5-8ec90bef838e','a726ab0f-0f63-dc98-19c4-c7a8b79cfa24','32119274-977e-034f-a735-e03c616e926b','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('bfd3c38d-25b6-9546-4097-57b249bbab49','a726ab0f-0f63-dc98-19c4-c7a8b79cfa24','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('813979f1-8adf-ce81-80fe-beb5596c5ab1','a726ab0f-0f63-dc98-19c4-c7a8b79cfa24','7cd8d181-d10b-b031-9240-a21cd056ffeb','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('b36f4068-083d-7ba5-ea38-8fff88989d50','a726ab0f-0f63-dc98-19c4-c7a8b79cfa24','5effaba2-f93c-3637-121b-7f58ae205249','late',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('3337e834-16a9-085d-c88d-213df4822d66','a726ab0f-0f63-dc98-19c4-c7a8b79cfa24','d90f79a8-c0ae-8267-ec24-72bd3c01c297','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('6c1fa859-e102-a4a7-469e-f951cedaff86','a726ab0f-0f63-dc98-19c4-c7a8b79cfa24','59205ff8-fc38-e46f-568c-04bd038c2084','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('e38b0141-bc38-ae16-4ad9-768c94f007b2','a726ab0f-0f63-dc98-19c4-c7a8b79cfa24','db666e5d-83b5-7b3c-622b-158bba571ab5','absent',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('c49b7813-e59e-82f5-ef4c-fed1a4784974','a726ab0f-0f63-dc98-19c4-c7a8b79cfa24','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('039af96d-0a42-c724-666f-031206a72502','a726ab0f-0f63-dc98-19c4-c7a8b79cfa24','4a3f976e-ea62-1e61-8bce-bac215b29ba8','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('69a9024e-88ae-31f4-eee3-fd506d2459c5','a726ab0f-0f63-dc98-19c4-c7a8b79cfa24','a7f47d34-d61f-60f3-5f4a-b265473cc408','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('6bf8b910-7f81-1370-1a35-d01f16cc135e','dc98dd5c-ce03-becb-2c3f-d7fb869b77d5','32119274-977e-034f-a735-e03c616e926b','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('90915026-1cea-0fe5-d72d-bb9ceb21d7a3','dc98dd5c-ce03-becb-2c3f-d7fb869b77d5','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('c891e8a8-c7db-c01c-258e-f5f429b393f5','dc98dd5c-ce03-becb-2c3f-d7fb869b77d5','7cd8d181-d10b-b031-9240-a21cd056ffeb','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('3f1d6dde-32bb-b353-bbb4-7633985584d9','dc98dd5c-ce03-becb-2c3f-d7fb869b77d5','5effaba2-f93c-3637-121b-7f58ae205249','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('4e68b65b-6063-5963-7ea5-c78385e9486d','dc98dd5c-ce03-becb-2c3f-d7fb869b77d5','d90f79a8-c0ae-8267-ec24-72bd3c01c297','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('8013ffca-d5cf-f920-bfce-7b324156e461','dc98dd5c-ce03-becb-2c3f-d7fb869b77d5','59205ff8-fc38-e46f-568c-04bd038c2084','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('5742d91c-3f95-ba7c-06b9-5d12c6b70665','dc98dd5c-ce03-becb-2c3f-d7fb869b77d5','db666e5d-83b5-7b3c-622b-158bba571ab5','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('274394c8-8c05-2b14-5182-813eb660c0cc','dc98dd5c-ce03-becb-2c3f-d7fb869b77d5','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('b97b32a2-d27e-8ee4-f7a5-30aafa019ca0','dc98dd5c-ce03-becb-2c3f-d7fb869b77d5','4a3f976e-ea62-1e61-8bce-bac215b29ba8','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('833e2d69-db0a-683e-f375-d48329fe723e','dc98dd5c-ce03-becb-2c3f-d7fb869b77d5','a7f47d34-d61f-60f3-5f4a-b265473cc408','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('e75cfd51-e31c-4197-03c0-34dd6748145d','69ae7e7a-18f4-5c1e-b3c9-5d2404fb6471','32119274-977e-034f-a735-e03c616e926b','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('c33b1f1f-2002-7040-9ea2-24c5ac1456a9','69ae7e7a-18f4-5c1e-b3c9-5d2404fb6471','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('6c5b3262-5659-784b-abd7-21e0653ae956','69ae7e7a-18f4-5c1e-b3c9-5d2404fb6471','7cd8d181-d10b-b031-9240-a21cd056ffeb','late',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('41bdbb30-fc41-f034-e0ff-d981d035085e','69ae7e7a-18f4-5c1e-b3c9-5d2404fb6471','5effaba2-f93c-3637-121b-7f58ae205249','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('49e5c9f8-9037-f73f-3530-53d91b0ea9d5','69ae7e7a-18f4-5c1e-b3c9-5d2404fb6471','d90f79a8-c0ae-8267-ec24-72bd3c01c297','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('1bade898-cef6-801b-338b-5cd39f4420d4','69ae7e7a-18f4-5c1e-b3c9-5d2404fb6471','59205ff8-fc38-e46f-568c-04bd038c2084','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('75057aa9-6890-95a9-4eab-717842b56151','69ae7e7a-18f4-5c1e-b3c9-5d2404fb6471','db666e5d-83b5-7b3c-622b-158bba571ab5','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('87ff1e3f-1fcc-54f7-371d-08e29cf9e727','69ae7e7a-18f4-5c1e-b3c9-5d2404fb6471','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('e6fbaba4-4c90-a109-b2bd-b21f405f2230','69ae7e7a-18f4-5c1e-b3c9-5d2404fb6471','4a3f976e-ea62-1e61-8bce-bac215b29ba8','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('52a7f6bf-0868-0292-9d2c-84870d0e1902','69ae7e7a-18f4-5c1e-b3c9-5d2404fb6471','a7f47d34-d61f-60f3-5f4a-b265473cc408','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('fbf7acd9-77c9-0303-c3c7-20288f2f2f8e','8425f02d-05c0-2af6-28dc-4c40c2c7e0e7','32119274-977e-034f-a735-e03c616e926b','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('ecd25d8a-6d6e-4588-68d1-f02e6f7c686a','8425f02d-05c0-2af6-28dc-4c40c2c7e0e7','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','excused',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('7dc63805-75c4-41f1-3bf6-33bac7958b7d','8425f02d-05c0-2af6-28dc-4c40c2c7e0e7','7cd8d181-d10b-b031-9240-a21cd056ffeb','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('a47f85c0-9561-e2ca-0e42-89982ead1f88','8425f02d-05c0-2af6-28dc-4c40c2c7e0e7','5effaba2-f93c-3637-121b-7f58ae205249','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('17dfe47b-9a5f-5b2d-54ca-3533fcc74466','8425f02d-05c0-2af6-28dc-4c40c2c7e0e7','d90f79a8-c0ae-8267-ec24-72bd3c01c297','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('678d88de-83da-cc5f-df59-f1e7ce514358','8425f02d-05c0-2af6-28dc-4c40c2c7e0e7','59205ff8-fc38-e46f-568c-04bd038c2084','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('5a2a4b9a-1890-ace3-0071-553f0014d297','8425f02d-05c0-2af6-28dc-4c40c2c7e0e7','db666e5d-83b5-7b3c-622b-158bba571ab5','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('c29be335-86cf-0909-2725-bfc79ab1d6e9','8425f02d-05c0-2af6-28dc-4c40c2c7e0e7','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('9b5a90c5-9c34-2cfe-5b2e-2d66d9436218','8425f02d-05c0-2af6-28dc-4c40c2c7e0e7','4a3f976e-ea62-1e61-8bce-bac215b29ba8','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('42835019-9b9f-debe-7e72-0f751a2a8b91','8425f02d-05c0-2af6-28dc-4c40c2c7e0e7','a7f47d34-d61f-60f3-5f4a-b265473cc408','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('1c58d557-81d0-86e2-e70c-90a9fa8a18b7','7d8d2ff9-53f4-7ab0-5f68-c7102c6e9796','32119274-977e-034f-a735-e03c616e926b','absent',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('7e6b9fdc-ddcf-b082-d724-8a4d12e2e9a0','7d8d2ff9-53f4-7ab0-5f68-c7102c6e9796','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('d6fc0734-8f72-07bb-9e64-96b21ee955c9','7d8d2ff9-53f4-7ab0-5f68-c7102c6e9796','7cd8d181-d10b-b031-9240-a21cd056ffeb','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('9ad34920-6bea-7a95-5aa3-df3d673039eb','7d8d2ff9-53f4-7ab0-5f68-c7102c6e9796','5effaba2-f93c-3637-121b-7f58ae205249','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('a2bf11bf-a492-cd26-09b1-49fcffd0c23c','7d8d2ff9-53f4-7ab0-5f68-c7102c6e9796','d90f79a8-c0ae-8267-ec24-72bd3c01c297','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('6f2c81dc-3750-e5d4-ff27-5c03ce1118e4','7d8d2ff9-53f4-7ab0-5f68-c7102c6e9796','59205ff8-fc38-e46f-568c-04bd038c2084','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('27a13c2c-3fc7-3fb7-86f7-0340d32b4731','7d8d2ff9-53f4-7ab0-5f68-c7102c6e9796','db666e5d-83b5-7b3c-622b-158bba571ab5','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('130d5403-9cce-da90-a18f-cec1b30a8ddd','7d8d2ff9-53f4-7ab0-5f68-c7102c6e9796','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('2972ca14-5fa5-7f6f-67d2-07b7afb175aa','7d8d2ff9-53f4-7ab0-5f68-c7102c6e9796','4a3f976e-ea62-1e61-8bce-bac215b29ba8','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('ef4212f9-948f-dd20-2000-1c04ee6e2cf5','7d8d2ff9-53f4-7ab0-5f68-c7102c6e9796','a7f47d34-d61f-60f3-5f4a-b265473cc408','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('42bc9ae7-2e9a-3fe7-8424-71595843e4f0','11071459-6f47-3c15-b60c-e1b48cc40d04','32119274-977e-034f-a735-e03c616e926b','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('66745413-b49c-f0d8-0870-3988d42e8371','11071459-6f47-3c15-b60c-e1b48cc40d04','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('07744ced-214d-a20a-23d6-b02c467a730f','11071459-6f47-3c15-b60c-e1b48cc40d04','7cd8d181-d10b-b031-9240-a21cd056ffeb','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('78aa9dc3-9a56-f54b-dbe5-09c4aa691cf8','11071459-6f47-3c15-b60c-e1b48cc40d04','5effaba2-f93c-3637-121b-7f58ae205249','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('6fa431cb-76d1-0290-dfce-0df29759fad6','11071459-6f47-3c15-b60c-e1b48cc40d04','d90f79a8-c0ae-8267-ec24-72bd3c01c297','excused',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('31d8130f-75b1-2e08-8ab6-37e191481d4c','11071459-6f47-3c15-b60c-e1b48cc40d04','59205ff8-fc38-e46f-568c-04bd038c2084','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('4fda6efa-9951-5074-6954-863ab26e84be','11071459-6f47-3c15-b60c-e1b48cc40d04','db666e5d-83b5-7b3c-622b-158bba571ab5','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('9945a452-21b0-30e3-c4eb-61c3eab1e1ff','11071459-6f47-3c15-b60c-e1b48cc40d04','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','absent',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('0fcfd246-3071-897d-0d09-98f9f72c1bd1','11071459-6f47-3c15-b60c-e1b48cc40d04','4a3f976e-ea62-1e61-8bce-bac215b29ba8','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('0fb5536e-c92c-2985-7c6f-da6b943dfce4','11071459-6f47-3c15-b60c-e1b48cc40d04','a7f47d34-d61f-60f3-5f4a-b265473cc408','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('be3f57dd-bbd6-89cc-e170-9663b373b259','f59ce1f5-aaba-1256-ead3-31bd7e7cb19b','32119274-977e-034f-a735-e03c616e926b','late',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('154e0f23-5a32-d5ad-6228-849345f6c12b','f59ce1f5-aaba-1256-ead3-31bd7e7cb19b','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('7a8c68bb-bc3b-8617-7aa2-a32cb397fabf','f59ce1f5-aaba-1256-ead3-31bd7e7cb19b','7cd8d181-d10b-b031-9240-a21cd056ffeb','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('8002b477-e26a-d53e-7d94-5cbac69ad149','f59ce1f5-aaba-1256-ead3-31bd7e7cb19b','5effaba2-f93c-3637-121b-7f58ae205249','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('a0e36fee-d10a-bc3a-6606-d6562a664b89','f59ce1f5-aaba-1256-ead3-31bd7e7cb19b','d90f79a8-c0ae-8267-ec24-72bd3c01c297','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('709f4526-957a-1021-ae0c-26d2a20f31da','f59ce1f5-aaba-1256-ead3-31bd7e7cb19b','59205ff8-fc38-e46f-568c-04bd038c2084','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('891ac3e6-eda4-0536-c375-45a331262e2e','f59ce1f5-aaba-1256-ead3-31bd7e7cb19b','db666e5d-83b5-7b3c-622b-158bba571ab5','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('79417500-d465-8ce1-626a-e4502911891a','f59ce1f5-aaba-1256-ead3-31bd7e7cb19b','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('7a3c0b97-30a6-8cc4-caa0-96df9a92cf12','f59ce1f5-aaba-1256-ead3-31bd7e7cb19b','4a3f976e-ea62-1e61-8bce-bac215b29ba8','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('269655be-e207-8136-54a2-f2af204226f8','f59ce1f5-aaba-1256-ead3-31bd7e7cb19b','a7f47d34-d61f-60f3-5f4a-b265473cc408','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('98a07a08-7433-19b3-f576-b0d2c02b8fb6','aef53c12-d282-92b5-a9e1-008212366eef','f25078c6-3dad-48f9-7178-c11c6f1192db','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('b07f297b-78fc-424a-51bc-fb9e726d2d3c','aef53c12-d282-92b5-a9e1-008212366eef','7d135216-a78f-412b-9867-ac863bbd3ea6','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('813f9321-3327-7942-087e-0ed84b8bd210','aef53c12-d282-92b5-a9e1-008212366eef','ed3046eb-621d-cda8-7474-836b6902e59a','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('e70971ff-594f-ac10-0661-ae2622d00997','aef53c12-d282-92b5-a9e1-008212366eef','84171aff-45de-93cd-d5f1-83c61fac0e76','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('fbe4a577-ad45-1444-513f-4228735a8f99','aef53c12-d282-92b5-a9e1-008212366eef','bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('64967639-8d93-142e-e2e1-253cc1d2565f','aef53c12-d282-92b5-a9e1-008212366eef','d3e52e71-c8a0-72be-6650-c5616803dc4a','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('0dae4b2e-3b6e-7969-45bc-582bb224189b','aef53c12-d282-92b5-a9e1-008212366eef','f20375a1-3689-9bb6-b0f3-3d48a936ea67','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('7515191d-4798-ea9a-32ad-e1069375af7a','aef53c12-d282-92b5-a9e1-008212366eef','58330a8b-ac0e-71b5-d02b-39b492fd304d','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('b4fabfaa-2bfb-bf70-1470-b355e0c5331c','aef53c12-d282-92b5-a9e1-008212366eef','054670d1-1eb0-e656-d868-81f109b034bf','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('110e0842-a796-8275-74c0-2d321b21e661','aef53c12-d282-92b5-a9e1-008212366eef','bcae6441-42bf-a873-cdbc-267de3858607','late',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('c027964b-4d19-1c2b-d615-7bc6e7954573','8e9ef356-259c-80a7-959d-102df90a0ed5','f25078c6-3dad-48f9-7178-c11c6f1192db','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('ddb26d24-c558-afac-84f6-16a99aed59b9','8e9ef356-259c-80a7-959d-102df90a0ed5','7d135216-a78f-412b-9867-ac863bbd3ea6','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('f6e5cf4a-5e6d-be5d-2c1b-7fc90e4cb109','8e9ef356-259c-80a7-959d-102df90a0ed5','ed3046eb-621d-cda8-7474-836b6902e59a','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('3d3ff2ef-2bb7-a465-edb1-1997230bb2f9','8e9ef356-259c-80a7-959d-102df90a0ed5','84171aff-45de-93cd-d5f1-83c61fac0e76','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('052f20b4-c351-03f5-2655-7aa159cb47d8','8e9ef356-259c-80a7-959d-102df90a0ed5','bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('f10c7ea9-f4fe-69b4-18d3-767be3377642','8e9ef356-259c-80a7-959d-102df90a0ed5','d3e52e71-c8a0-72be-6650-c5616803dc4a','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('fdec162f-9607-7d39-53f1-4c24d7293463','8e9ef356-259c-80a7-959d-102df90a0ed5','f20375a1-3689-9bb6-b0f3-3d48a936ea67','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('fc1fd156-10ba-fb88-3e71-5ad88eadb707','8e9ef356-259c-80a7-959d-102df90a0ed5','58330a8b-ac0e-71b5-d02b-39b492fd304d','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('2f9b6eed-69eb-0c8d-a1a9-320cccfec18a','8e9ef356-259c-80a7-959d-102df90a0ed5','054670d1-1eb0-e656-d868-81f109b034bf','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('32f57ca3-9c57-19b3-d05c-54df968038a7','8e9ef356-259c-80a7-959d-102df90a0ed5','bcae6441-42bf-a873-cdbc-267de3858607','present',NULL,'db41113e-95f9-2f72-2020-418caefd434d'),
('324be2ad-a6db-4bbd-f8e2-b10a4d1781d4','11b45215-af70-2f3c-f9a5-7afa5369e188','f25078c6-3dad-48f9-7178-c11c6f1192db','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('d6ee536e-653c-8013-c2c0-6e3b16ee98de','11b45215-af70-2f3c-f9a5-7afa5369e188','7d135216-a78f-412b-9867-ac863bbd3ea6','absent',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('63d2b1e4-6504-fc03-5afe-25ecbebdc52c','11b45215-af70-2f3c-f9a5-7afa5369e188','ed3046eb-621d-cda8-7474-836b6902e59a','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('bad6dc9f-21c6-a035-44cc-f2c8377f862f','11b45215-af70-2f3c-f9a5-7afa5369e188','84171aff-45de-93cd-d5f1-83c61fac0e76','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('33c92a9d-8d68-ae8d-1acc-b9b30896c17d','11b45215-af70-2f3c-f9a5-7afa5369e188','bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('bc316e55-56f6-5678-56d8-153417621f0b','11b45215-af70-2f3c-f9a5-7afa5369e188','d3e52e71-c8a0-72be-6650-c5616803dc4a','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('034e90bf-e49f-98bd-837c-34ff9552a41b','11b45215-af70-2f3c-f9a5-7afa5369e188','f20375a1-3689-9bb6-b0f3-3d48a936ea67','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('dc91d1a3-e03a-186e-c81c-34df395d334c','11b45215-af70-2f3c-f9a5-7afa5369e188','58330a8b-ac0e-71b5-d02b-39b492fd304d','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('16ce4696-1a01-0079-99f4-22bdbb08ebc9','11b45215-af70-2f3c-f9a5-7afa5369e188','054670d1-1eb0-e656-d868-81f109b034bf','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('b90122a4-ea4a-133c-12fd-aa1556480742','11b45215-af70-2f3c-f9a5-7afa5369e188','bcae6441-42bf-a873-cdbc-267de3858607','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('a416f739-e1e8-857f-9293-6b7849b53682','12991759-7198-12d5-303a-5d42d232a7b2','f25078c6-3dad-48f9-7178-c11c6f1192db','excused',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('5663b24a-fc4d-ef81-baa7-1f26a262c672','12991759-7198-12d5-303a-5d42d232a7b2','7d135216-a78f-412b-9867-ac863bbd3ea6','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('f2b922cb-36da-604a-cbf5-ed6ca74b5247','12991759-7198-12d5-303a-5d42d232a7b2','ed3046eb-621d-cda8-7474-836b6902e59a','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('aafa5553-43cf-e781-426f-3d3c1a904c2f','12991759-7198-12d5-303a-5d42d232a7b2','84171aff-45de-93cd-d5f1-83c61fac0e76','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('59684096-89b5-ef1d-743b-e91030ca4f1a','12991759-7198-12d5-303a-5d42d232a7b2','bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('3bbc36f7-5207-57a6-646d-71186fe59890','12991759-7198-12d5-303a-5d42d232a7b2','d3e52e71-c8a0-72be-6650-c5616803dc4a','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('9a86f4af-96cb-d3ea-cc20-947efefe5722','12991759-7198-12d5-303a-5d42d232a7b2','f20375a1-3689-9bb6-b0f3-3d48a936ea67','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('a826044d-05ae-9845-faa4-b97c7d415430','12991759-7198-12d5-303a-5d42d232a7b2','58330a8b-ac0e-71b5-d02b-39b492fd304d','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('cbb4c8b8-7309-8655-750b-4d3d0b628ba2','12991759-7198-12d5-303a-5d42d232a7b2','054670d1-1eb0-e656-d868-81f109b034bf','absent',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('697deec3-4113-0c98-b8a7-bdc03c5cd866','12991759-7198-12d5-303a-5d42d232a7b2','bcae6441-42bf-a873-cdbc-267de3858607','present',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99'),
('934cb9ce-5d36-f304-d202-b2b73c64d186','5b153d7c-e3d0-4289-2b38-062d4ac3e7a2','f25078c6-3dad-48f9-7178-c11c6f1192db','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('b566577b-ebf9-d37e-9407-b91267d4ec2e','5b153d7c-e3d0-4289-2b38-062d4ac3e7a2','7d135216-a78f-412b-9867-ac863bbd3ea6','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('7e6e1e98-93d0-1b42-6d14-69ee180e7c36','5b153d7c-e3d0-4289-2b38-062d4ac3e7a2','ed3046eb-621d-cda8-7474-836b6902e59a','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('0440f67f-c711-32e9-1aa6-067d4e25a0dc','5b153d7c-e3d0-4289-2b38-062d4ac3e7a2','84171aff-45de-93cd-d5f1-83c61fac0e76','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('6ed8f23b-fbd9-d3f1-f672-02bd20d5b043','5b153d7c-e3d0-4289-2b38-062d4ac3e7a2','bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('00fc7425-358b-c607-c473-0a4635c6b0e1','5b153d7c-e3d0-4289-2b38-062d4ac3e7a2','d3e52e71-c8a0-72be-6650-c5616803dc4a','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('2c5bcdf2-9631-7bc9-6dd9-fbab6d1b9d21','5b153d7c-e3d0-4289-2b38-062d4ac3e7a2','f20375a1-3689-9bb6-b0f3-3d48a936ea67','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('ef9c07ac-d29b-d4f6-cb77-411864f178a1','5b153d7c-e3d0-4289-2b38-062d4ac3e7a2','58330a8b-ac0e-71b5-d02b-39b492fd304d','late',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('e48996b6-26cc-23d8-bf4e-34075d5f2ffc','5b153d7c-e3d0-4289-2b38-062d4ac3e7a2','054670d1-1eb0-e656-d868-81f109b034bf','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('b7ceed36-4ed8-3c62-0f52-8992d6617717','5b153d7c-e3d0-4289-2b38-062d4ac3e7a2','bcae6441-42bf-a873-cdbc-267de3858607','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('8c48170d-9c18-4a9a-43c7-bc4a9118aeca','a3e0b105-e6c9-1d8c-cc8d-e9c68c7dc0f7','f25078c6-3dad-48f9-7178-c11c6f1192db','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('4330afcb-823f-09a1-3800-819758f662ea','a3e0b105-e6c9-1d8c-cc8d-e9c68c7dc0f7','7d135216-a78f-412b-9867-ac863bbd3ea6','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('e77aba96-66ee-931d-4fbe-2ffc65ff5d04','a3e0b105-e6c9-1d8c-cc8d-e9c68c7dc0f7','ed3046eb-621d-cda8-7474-836b6902e59a','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('2c570893-f924-0fe1-4e60-84f2c5e3c78b','a3e0b105-e6c9-1d8c-cc8d-e9c68c7dc0f7','84171aff-45de-93cd-d5f1-83c61fac0e76','excused',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('7d9423a2-c72b-8a25-1282-162599055d45','a3e0b105-e6c9-1d8c-cc8d-e9c68c7dc0f7','bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('f8bd3e74-8620-a6cd-980a-f32e0e0fc86f','a3e0b105-e6c9-1d8c-cc8d-e9c68c7dc0f7','d3e52e71-c8a0-72be-6650-c5616803dc4a','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('597ee495-ef21-cb58-dfd7-0e24c8529f04','a3e0b105-e6c9-1d8c-cc8d-e9c68c7dc0f7','f20375a1-3689-9bb6-b0f3-3d48a936ea67','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('8e317b59-8a66-e390-0900-6d782f42e111','a3e0b105-e6c9-1d8c-cc8d-e9c68c7dc0f7','58330a8b-ac0e-71b5-d02b-39b492fd304d','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('42ef2621-050a-ab0f-452a-752c5111cbc2','a3e0b105-e6c9-1d8c-cc8d-e9c68c7dc0f7','054670d1-1eb0-e656-d868-81f109b034bf','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('54d992f7-e0b5-e75b-e31b-79296e5f2c13','a3e0b105-e6c9-1d8c-cc8d-e9c68c7dc0f7','bcae6441-42bf-a873-cdbc-267de3858607','present',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a'),
('94947e3d-8add-0ea7-a980-a85dec532af1','0f99bf13-8aae-f59d-4bd3-74a7aaa9748d','f25078c6-3dad-48f9-7178-c11c6f1192db','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('8a7041bc-ca4b-f605-1bdf-1995d538d8c2','0f99bf13-8aae-f59d-4bd3-74a7aaa9748d','7d135216-a78f-412b-9867-ac863bbd3ea6','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('20e37be5-b19e-f703-afae-11cd9ffa3f1f','0f99bf13-8aae-f59d-4bd3-74a7aaa9748d','ed3046eb-621d-cda8-7474-836b6902e59a','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('ef179ee2-35c2-e6ab-88af-eab4a315152f','0f99bf13-8aae-f59d-4bd3-74a7aaa9748d','84171aff-45de-93cd-d5f1-83c61fac0e76','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('b4ab730e-18fb-aab0-57bd-4f07b37808a2','0f99bf13-8aae-f59d-4bd3-74a7aaa9748d','bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('ca3f6a4a-fc0c-2ca3-a6ee-590b2f46f4c2','0f99bf13-8aae-f59d-4bd3-74a7aaa9748d','d3e52e71-c8a0-72be-6650-c5616803dc4a','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('68aed011-5b34-b8aa-3e4e-2ed1052d96e9','0f99bf13-8aae-f59d-4bd3-74a7aaa9748d','f20375a1-3689-9bb6-b0f3-3d48a936ea67','late',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('e4c54921-51fe-da2f-2d10-ddd05e09953b','0f99bf13-8aae-f59d-4bd3-74a7aaa9748d','58330a8b-ac0e-71b5-d02b-39b492fd304d','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('5f5a26dd-8399-58c7-74da-c8e26daf47c6','0f99bf13-8aae-f59d-4bd3-74a7aaa9748d','054670d1-1eb0-e656-d868-81f109b034bf','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('bf9640aa-edb7-67be-265b-12d9d7cd676c','0f99bf13-8aae-f59d-4bd3-74a7aaa9748d','bcae6441-42bf-a873-cdbc-267de3858607','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('a39168c6-eea3-4994-a52c-248081f16862','8565f59c-f1ad-1758-deb8-96fe0fb2cfa1','f25078c6-3dad-48f9-7178-c11c6f1192db','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('700dd2e0-227a-3025-6013-d81010c9275f','8565f59c-f1ad-1758-deb8-96fe0fb2cfa1','7d135216-a78f-412b-9867-ac863bbd3ea6','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('e3271a38-d170-f4cf-a417-7fc4b3cf7728','8565f59c-f1ad-1758-deb8-96fe0fb2cfa1','ed3046eb-621d-cda8-7474-836b6902e59a','absent',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('31bca67c-844b-74f4-a390-e172a525dfcc','8565f59c-f1ad-1758-deb8-96fe0fb2cfa1','84171aff-45de-93cd-d5f1-83c61fac0e76','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('530c384a-b6e4-4833-4ece-6f5f4a14effe','8565f59c-f1ad-1758-deb8-96fe0fb2cfa1','bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('588ffe2f-c49f-d579-53cb-a134b532a89d','8565f59c-f1ad-1758-deb8-96fe0fb2cfa1','d3e52e71-c8a0-72be-6650-c5616803dc4a','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('5fc0a183-db64-b369-16e5-d573ca9cb639','8565f59c-f1ad-1758-deb8-96fe0fb2cfa1','f20375a1-3689-9bb6-b0f3-3d48a936ea67','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('9296f124-1151-9a3d-5ead-db7bd2b38d2f','8565f59c-f1ad-1758-deb8-96fe0fb2cfa1','58330a8b-ac0e-71b5-d02b-39b492fd304d','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('19b04068-3a20-00e9-d388-889d00a985f9','8565f59c-f1ad-1758-deb8-96fe0fb2cfa1','054670d1-1eb0-e656-d868-81f109b034bf','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('28ef2d90-2079-fedc-8e0d-fcd7002f1e2d','8565f59c-f1ad-1758-deb8-96fe0fb2cfa1','bcae6441-42bf-a873-cdbc-267de3858607','present',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2'),
('812e2490-39ca-f5f5-04ad-2578489feaa1','9baed8ea-8de8-dd01-b8dd-1defa8bb20f4','f25078c6-3dad-48f9-7178-c11c6f1192db','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('e8974a8b-3a1d-3fe0-5d01-b9ab8ea904cd','9baed8ea-8de8-dd01-b8dd-1defa8bb20f4','7d135216-a78f-412b-9867-ac863bbd3ea6','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('cde358a9-a27b-9215-e912-5dd42e8a0078','9baed8ea-8de8-dd01-b8dd-1defa8bb20f4','ed3046eb-621d-cda8-7474-836b6902e59a','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('ea86566f-ffa2-b9ab-7853-7c5d9166da03','9baed8ea-8de8-dd01-b8dd-1defa8bb20f4','84171aff-45de-93cd-d5f1-83c61fac0e76','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('809dac90-b91d-88a1-b805-c09ee9ea0f88','9baed8ea-8de8-dd01-b8dd-1defa8bb20f4','bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('37e9d38f-4f09-f4b7-4ecf-e1673ac95e34','9baed8ea-8de8-dd01-b8dd-1defa8bb20f4','d3e52e71-c8a0-72be-6650-c5616803dc4a','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('13464821-792a-a65f-718f-d63522cae05c','9baed8ea-8de8-dd01-b8dd-1defa8bb20f4','f20375a1-3689-9bb6-b0f3-3d48a936ea67','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('14b662d5-ca42-6717-03bf-bd4d59a0d747','9baed8ea-8de8-dd01-b8dd-1defa8bb20f4','58330a8b-ac0e-71b5-d02b-39b492fd304d','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('3451758e-2f42-cc01-1a70-ceda6daa3144','9baed8ea-8de8-dd01-b8dd-1defa8bb20f4','054670d1-1eb0-e656-d868-81f109b034bf','present',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('06e2fe3c-0a26-79f3-71e0-5daf9fa10a60','9baed8ea-8de8-dd01-b8dd-1defa8bb20f4','bcae6441-42bf-a873-cdbc-267de3858607','absent',NULL,'33d48191-d6cf-964e-71f8-66e845d59590'),
('909b28c3-99f8-e998-8665-37a59f2206ba','e0cea1d5-bff7-ab55-52d8-2b8563ef436d','f25078c6-3dad-48f9-7178-c11c6f1192db','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('99045170-3613-52e0-eda5-00ed021cb00a','e0cea1d5-bff7-ab55-52d8-2b8563ef436d','7d135216-a78f-412b-9867-ac863bbd3ea6','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('e96bb138-b6a4-6413-92d5-41955956a1a0','e0cea1d5-bff7-ab55-52d8-2b8563ef436d','ed3046eb-621d-cda8-7474-836b6902e59a','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('3a54ea94-4abd-f3b2-cc21-fbadc3734ac9','e0cea1d5-bff7-ab55-52d8-2b8563ef436d','84171aff-45de-93cd-d5f1-83c61fac0e76','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('1949e19f-2b95-b570-2d36-7c4abeb8bd1d','e0cea1d5-bff7-ab55-52d8-2b8563ef436d','bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('164e60bc-bd15-bc3e-b140-7d1e46a032f2','e0cea1d5-bff7-ab55-52d8-2b8563ef436d','d3e52e71-c8a0-72be-6650-c5616803dc4a','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('2e819efe-599a-c38b-bd94-6fc0a2f4076b','e0cea1d5-bff7-ab55-52d8-2b8563ef436d','f20375a1-3689-9bb6-b0f3-3d48a936ea67','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('001b1a41-ebd5-6778-1f49-05115d91106e','e0cea1d5-bff7-ab55-52d8-2b8563ef436d','58330a8b-ac0e-71b5-d02b-39b492fd304d','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('8f78da6b-c940-27bc-1b9f-41e4ce5a17a7','e0cea1d5-bff7-ab55-52d8-2b8563ef436d','054670d1-1eb0-e656-d868-81f109b034bf','present',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa'),
('000cd933-9bb2-5b3e-a10a-41a64aef153f','e0cea1d5-bff7-ab55-52d8-2b8563ef436d','bcae6441-42bf-a873-cdbc-267de3858607','excused',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa');
INSERT INTO grades (id,lesson_record_id,assessment_id,assignment_id,student_id,value,category,comment,graded_by_id,graded_at) VALUES
('15e1e2b7-0bec-4248-6ea5-3b7b59717db4','30865690-e46f-676c-2548-da7db9b74d48',NULL,NULL,'304a88f9-dad8-d604-f26b-654f79f86412','5','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-07 10:30+03'),
('4082cf4f-fe6d-caf1-bd4e-f91cfbcdf0fd','30865690-e46f-676c-2548-da7db9b74d48',NULL,NULL,'4aa2350e-257f-15dd-f543-66ec025f3aec','4','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-07 10:30+03'),
('6da90cc7-144a-98f7-ed02-7a61afb8ac8c','30865690-e46f-676c-2548-da7db9b74d48',NULL,NULL,'e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','3','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-07 10:30+03'),
('d1e5ee7a-6ffb-a7fe-7ce4-d3fc18c0df07','30865690-e46f-676c-2548-da7db9b74d48',NULL,NULL,'dc2e565b-7e63-242f-00cd-240e47448419','2','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-07 10:30+03'),
('0197aee9-705f-b461-2a13-74ccabeff0d5','054aa519-29c0-4346-0c18-b0b40918ec73',NULL,NULL,'205e1e0b-cd95-3fed-5d8e-851c97647e7e','зачёт','practice',NULL,'33d48191-d6cf-964e-71f8-66e845d59590','2026-12-10 10:30+03'),
('3215d99f-f404-a3a8-1875-dac152568d57','054aa519-29c0-4346-0c18-b0b40918ec73',NULL,NULL,'fab9de72-61b4-45f3-17c8-c8eee68708e9','незачёт','practice',NULL,'33d48191-d6cf-964e-71f8-66e845d59590','2026-12-10 10:30+03'),
('8ea2af84-ef8d-9963-4957-ce0374dc8982','054aa519-29c0-4346-0c18-b0b40918ec73',NULL,NULL,'37b829f3-24bb-21ba-3620-7549075e28dc','5','practice',NULL,'33d48191-d6cf-964e-71f8-66e845d59590','2026-12-10 10:30+03'),
('d8a50f9f-d301-a905-aa29-289f7e960d51','c8da2a41-43c4-f287-3f01-22400249eeb5',NULL,NULL,'cbd06c5a-dbde-306d-8081-89e1ee42e779','4','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-07 12:10+03'),
('96d7d353-daad-2d9e-d68d-f2789fffaafb','c8da2a41-43c4-f287-3f01-22400249eeb5',NULL,NULL,'724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','3','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-07 12:10+03'),
('97be305e-2426-988b-57df-a23a11bf6346','c8da2a41-43c4-f287-3f01-22400249eeb5',NULL,NULL,'7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','2','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-07 12:10+03'),
('56d16a5e-77ce-c119-bdce-ce4d596773dd','dcdf8e7d-e0fa-f134-5d78-afc75bef4ca2',NULL,NULL,'304a88f9-dad8-d604-f26b-654f79f86412','зачёт','practice',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa','2026-12-10 12:10+03'),
('b19495f2-cbd2-c13b-da14-e76826b2336c','dcdf8e7d-e0fa-f134-5d78-afc75bef4ca2',NULL,NULL,'4aa2350e-257f-15dd-f543-66ec025f3aec','незачёт','practice',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa','2026-12-10 12:10+03'),
('2fdf401d-5f78-9625-225b-2ad82afa0f91','dcdf8e7d-e0fa-f134-5d78-afc75bef4ca2',NULL,NULL,'e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','5','practice',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa','2026-12-10 12:10+03'),
('9f1107ee-743d-8dc6-b462-f0888385e19e','dcdf8e7d-e0fa-f134-5d78-afc75bef4ca2',NULL,NULL,'dc2e565b-7e63-242f-00cd-240e47448419','4','practice',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa','2026-12-10 12:10+03'),
('8c8f785f-c1ce-6266-82be-eb11716e6cf4','0cc0badd-1957-5cba-2b13-becb5eba9d33',NULL,NULL,'205e1e0b-cd95-3fed-5d8e-851c97647e7e','3','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-08 10:30+03'),
('dd5cd667-63b8-3477-d97e-5f087b6cd0b3','0cc0badd-1957-5cba-2b13-becb5eba9d33',NULL,NULL,'fab9de72-61b4-45f3-17c8-c8eee68708e9','2','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-08 10:30+03'),
('51c4ab1e-152a-c4f7-7e23-ca4342d03629','0cc0badd-1957-5cba-2b13-becb5eba9d33',NULL,NULL,'37b829f3-24bb-21ba-3620-7549075e28dc','зачёт','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-08 10:30+03'),
('92385154-55a8-9343-31ec-06710010437d','9c76dc03-1aa2-d752-f7a2-36a24672f197',NULL,NULL,'cbd06c5a-dbde-306d-8081-89e1ee42e779','незачёт','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-11 10:10+03'),
('be0a8072-78fa-71db-2681-839c224f1dc9','9c76dc03-1aa2-d752-f7a2-36a24672f197',NULL,NULL,'724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','5','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-11 10:10+03'),
('98eb56c3-de51-44d5-abc1-466dc92665b0','9c76dc03-1aa2-d752-f7a2-36a24672f197',NULL,NULL,'7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','4','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-11 10:10+03'),
('bd128990-f17a-baf0-2dc5-310d26db7d5c','ad3c342d-0dae-ca7e-e703-fd3b144b01ea',NULL,NULL,'304a88f9-dad8-d604-f26b-654f79f86412','3','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-08 12:10+03'),
('90fde2d4-2187-229c-d635-85e7e57f41fa','ad3c342d-0dae-ca7e-e703-fd3b144b01ea',NULL,NULL,'4aa2350e-257f-15dd-f543-66ec025f3aec','2','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-08 12:10+03'),
('b21787bc-91c3-9fa7-c83f-88bf8ea7d748','ad3c342d-0dae-ca7e-e703-fd3b144b01ea',NULL,NULL,'e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','зачёт','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-08 12:10+03'),
('9f64b34a-8e17-a530-62a2-74fa4123cb44','ad3c342d-0dae-ca7e-e703-fd3b144b01ea',NULL,NULL,'dc2e565b-7e63-242f-00cd-240e47448419','незачёт','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-08 12:10+03'),
('031d93f8-4afb-46f8-46dd-66def4b3fa36','f6d0255f-1805-04f2-27ab-601b3db87820',NULL,NULL,'205e1e0b-cd95-3fed-5d8e-851c97647e7e','5','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-11 11:30+03'),
('3d81caac-9a43-9534-6b58-5a6f70892372','f6d0255f-1805-04f2-27ab-601b3db87820',NULL,NULL,'fab9de72-61b4-45f3-17c8-c8eee68708e9','4','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-11 11:30+03'),
('6ccf41c5-d939-f76b-6a6f-59019d815a51','f6d0255f-1805-04f2-27ab-601b3db87820',NULL,NULL,'37b829f3-24bb-21ba-3620-7549075e28dc','3','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-11 11:30+03'),
('c8f16ce2-e55f-6830-1e05-d62531b1da81','cf3a4365-8260-6858-2a10-c82b4a286f26',NULL,NULL,'cbd06c5a-dbde-306d-8081-89e1ee42e779','2','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-09 10:30+03'),
('202d90e7-f8b8-f036-c373-f221865083be','cf3a4365-8260-6858-2a10-c82b4a286f26',NULL,NULL,'724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','зачёт','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-09 10:30+03'),
('cfdd02e7-b0da-3831-0ef4-318b87ac02ac','cf3a4365-8260-6858-2a10-c82b4a286f26',NULL,NULL,'7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','незачёт','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-09 10:30+03'),
('b31bd207-60bd-7c55-77a2-e8c611460923','780c9520-ca7e-c9da-fb96-846065935866',NULL,NULL,'304a88f9-dad8-d604-f26b-654f79f86412','5','practice',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2','2026-12-09 12:10+03'),
('efb5a116-4652-c2a8-15b0-0af8918a8bbf','780c9520-ca7e-c9da-fb96-846065935866',NULL,NULL,'4aa2350e-257f-15dd-f543-66ec025f3aec','4','practice',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2','2026-12-09 12:10+03'),
('e11a2ac9-daf7-fc95-4475-40c7a3d30fad','780c9520-ca7e-c9da-fb96-846065935866',NULL,NULL,'e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','3','practice',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2','2026-12-09 12:10+03'),
('43f98609-4d67-139e-bad2-dadb3d5285a0','780c9520-ca7e-c9da-fb96-846065935866',NULL,NULL,'dc2e565b-7e63-242f-00cd-240e47448419','2','practice',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2','2026-12-09 12:10+03'),
('5de5b7fe-8722-c2bd-d49c-f6210878ba31','780d36d2-0001-6bf3-41d0-4e28a2f8eb6b',NULL,NULL,'7cd8d181-d10b-b031-9240-a21cd056ffeb','зачёт','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-07 10:30+03'),
('0b8db78d-54bd-543b-65dd-4c124a812e09','780d36d2-0001-6bf3-41d0-4e28a2f8eb6b',NULL,NULL,'59205ff8-fc38-e46f-568c-04bd038c2084','незачёт','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-07 10:30+03'),
('48ddcfd1-67c4-4240-e3ed-7daf1cb6ffb3','780d36d2-0001-6bf3-41d0-4e28a2f8eb6b',NULL,NULL,'4a3f976e-ea62-1e61-8bce-bac215b29ba8','5','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-07 10:30+03'),
('5ae54661-d93b-35bd-570f-8382fc1ffe7f','be230152-5a70-c5c5-a9fc-edee85838897',NULL,NULL,'9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','4','practice',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa','2026-12-10 10:30+03'),
('f5718d2a-dae5-633e-8d02-cf23ae85ce41','be230152-5a70-c5c5-a9fc-edee85838897',NULL,NULL,'d90f79a8-c0ae-8267-ec24-72bd3c01c297','3','practice',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa','2026-12-10 10:30+03'),
('a699465a-5951-dfae-16ab-84066d4d3d11','be230152-5a70-c5c5-a9fc-edee85838897',NULL,NULL,'62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','2','practice',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa','2026-12-10 10:30+03'),
('3583602d-0b9f-fcda-6985-2fb7a5245d5c','b3a9c38f-0102-6ed1-1268-4aabde7071a8',NULL,NULL,'32119274-977e-034f-a735-e03c616e926b','зачёт','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-07 12:10+03'),
('79145398-befb-5a3c-e9d2-e73d86ad795c','b3a9c38f-0102-6ed1-1268-4aabde7071a8',NULL,NULL,'5effaba2-f93c-3637-121b-7f58ae205249','незачёт','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-07 12:10+03'),
('b18832c5-2534-e989-d40a-67a7c9a274dd','b3a9c38f-0102-6ed1-1268-4aabde7071a8',NULL,NULL,'db666e5d-83b5-7b3c-622b-158bba571ab5','5','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-07 12:10+03'),
('890ee751-1f2a-be47-8f5f-c9c2d7c98c37','b3a9c38f-0102-6ed1-1268-4aabde7071a8',NULL,NULL,'a7f47d34-d61f-60f3-5f4a-b265473cc408','4','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-07 12:10+03'),
('aed13220-a4b5-c9e9-639b-8e110d9826d6','a726ab0f-0f63-dc98-19c4-c7a8b79cfa24',NULL,NULL,'7cd8d181-d10b-b031-9240-a21cd056ffeb','3','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-10 12:10+03'),
('4730954b-27ce-758f-bbdc-b71eeac60653','a726ab0f-0f63-dc98-19c4-c7a8b79cfa24',NULL,NULL,'59205ff8-fc38-e46f-568c-04bd038c2084','2','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-10 12:10+03'),
('bda6f7ae-5dd0-b97f-cb37-81809b2576dd','a726ab0f-0f63-dc98-19c4-c7a8b79cfa24',NULL,NULL,'4a3f976e-ea62-1e61-8bce-bac215b29ba8','зачёт','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-10 12:10+03'),
('8604b95e-989e-2ee7-2344-53704e4ecd93','dc98dd5c-ce03-becb-2c3f-d7fb869b77d5',NULL,NULL,'9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','незачёт','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-08 10:30+03'),
('04991cd2-1513-9478-d47a-647cee07965f','dc98dd5c-ce03-becb-2c3f-d7fb869b77d5',NULL,NULL,'d90f79a8-c0ae-8267-ec24-72bd3c01c297','5','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-08 10:30+03'),
('f844421b-cc9c-6a2f-1523-b6805cd60f04','dc98dd5c-ce03-becb-2c3f-d7fb869b77d5',NULL,NULL,'62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','4','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-08 10:30+03'),
('306fa366-2237-6911-b014-fcc834f4ec31','69ae7e7a-18f4-5c1e-b3c9-5d2404fb6471',NULL,NULL,'32119274-977e-034f-a735-e03c616e926b','3','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-11 10:10+03'),
('a7853b1c-0cfb-9938-7791-2970996da666','69ae7e7a-18f4-5c1e-b3c9-5d2404fb6471',NULL,NULL,'5effaba2-f93c-3637-121b-7f58ae205249','2','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-11 10:10+03'),
('84ad3004-617e-9129-909c-177f6042ef71','69ae7e7a-18f4-5c1e-b3c9-5d2404fb6471',NULL,NULL,'db666e5d-83b5-7b3c-622b-158bba571ab5','зачёт','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-11 10:10+03'),
('8f0b5112-32d5-8eea-f69c-cad5d63170de','69ae7e7a-18f4-5c1e-b3c9-5d2404fb6471',NULL,NULL,'a7f47d34-d61f-60f3-5f4a-b265473cc408','незачёт','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-11 10:10+03'),
('247306b4-b23c-477b-9dcd-1350ee8e5727','8425f02d-05c0-2af6-28dc-4c40c2c7e0e7',NULL,NULL,'7cd8d181-d10b-b031-9240-a21cd056ffeb','5','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-08 12:10+03'),
('9a19522b-04b9-8c8e-3025-8230721fd96f','8425f02d-05c0-2af6-28dc-4c40c2c7e0e7',NULL,NULL,'59205ff8-fc38-e46f-568c-04bd038c2084','4','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-08 12:10+03'),
('8fccab3c-8f7e-b3a7-4896-2d359ede9fa3','8425f02d-05c0-2af6-28dc-4c40c2c7e0e7',NULL,NULL,'4a3f976e-ea62-1e61-8bce-bac215b29ba8','3','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-08 12:10+03'),
('5429a67c-60c2-3bdf-2fbc-bcbd1bf57097','7d8d2ff9-53f4-7ab0-5f68-c7102c6e9796',NULL,NULL,'9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','2','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-11 11:30+03'),
('ed626e8c-d482-412c-5ea3-16ad8fa654eb','7d8d2ff9-53f4-7ab0-5f68-c7102c6e9796',NULL,NULL,'d90f79a8-c0ae-8267-ec24-72bd3c01c297','зачёт','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-11 11:30+03'),
('83f2cc86-4f44-28b5-ae1d-a6788015fe5d','7d8d2ff9-53f4-7ab0-5f68-c7102c6e9796',NULL,NULL,'62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','незачёт','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-11 11:30+03'),
('177353aa-4479-2fc1-bb0c-2a40c605d76a','11071459-6f47-3c15-b60c-e1b48cc40d04',NULL,NULL,'32119274-977e-034f-a735-e03c616e926b','5','practice',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2','2026-12-09 10:30+03'),
('3c464e8f-4c1c-7754-b5ab-687d2170e57a','11071459-6f47-3c15-b60c-e1b48cc40d04',NULL,NULL,'5effaba2-f93c-3637-121b-7f58ae205249','4','practice',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2','2026-12-09 10:30+03'),
('f019373e-15dc-1306-3314-b08f11dad1a1','11071459-6f47-3c15-b60c-e1b48cc40d04',NULL,NULL,'db666e5d-83b5-7b3c-622b-158bba571ab5','3','practice',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2','2026-12-09 10:30+03'),
('1327f9e5-5922-36da-9b63-8698a15d6903','11071459-6f47-3c15-b60c-e1b48cc40d04',NULL,NULL,'a7f47d34-d61f-60f3-5f4a-b265473cc408','2','practice',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2','2026-12-09 10:30+03'),
('1fd16488-80b2-1f9a-51bd-f48504458e96','f59ce1f5-aaba-1256-ead3-31bd7e7cb19b',NULL,NULL,'7cd8d181-d10b-b031-9240-a21cd056ffeb','зачёт','practice',NULL,'33d48191-d6cf-964e-71f8-66e845d59590','2026-12-09 12:10+03'),
('59638ad2-28d7-8536-ef2c-02ba501e5207','f59ce1f5-aaba-1256-ead3-31bd7e7cb19b',NULL,NULL,'59205ff8-fc38-e46f-568c-04bd038c2084','незачёт','practice',NULL,'33d48191-d6cf-964e-71f8-66e845d59590','2026-12-09 12:10+03'),
('f498571d-8f8b-6070-3aa9-5a4e9237638b','f59ce1f5-aaba-1256-ead3-31bd7e7cb19b',NULL,NULL,'4a3f976e-ea62-1e61-8bce-bac215b29ba8','5','practice',NULL,'33d48191-d6cf-964e-71f8-66e845d59590','2026-12-09 12:10+03'),
('b0112899-dc98-6e2f-e1ca-cb80a5a54c05','aef53c12-d282-92b5-a9e1-008212366eef',NULL,NULL,'7d135216-a78f-412b-9867-ac863bbd3ea6','4','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-07 10:30+03'),
('6b554adb-2baa-639d-68ee-aa872c712ab1','aef53c12-d282-92b5-a9e1-008212366eef',NULL,NULL,'bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','3','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-07 10:30+03'),
('321c40b8-b722-2655-1734-620589c118a1','aef53c12-d282-92b5-a9e1-008212366eef',NULL,NULL,'58330a8b-ac0e-71b5-d02b-39b492fd304d','2','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-07 10:30+03'),
('8121909d-b174-2967-c7f1-cf26a84d7198','8e9ef356-259c-80a7-959d-102df90a0ed5',NULL,NULL,'f25078c6-3dad-48f9-7178-c11c6f1192db','зачёт','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-10 10:30+03'),
('01d64fb3-7290-c597-cae4-d4ff516e88e2','8e9ef356-259c-80a7-959d-102df90a0ed5',NULL,NULL,'84171aff-45de-93cd-d5f1-83c61fac0e76','незачёт','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-10 10:30+03'),
('388511fa-48f6-93df-3e88-64ee00f411a7','8e9ef356-259c-80a7-959d-102df90a0ed5',NULL,NULL,'f20375a1-3689-9bb6-b0f3-3d48a936ea67','5','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-10 10:30+03'),
('0f7a2da9-e23b-138c-ed0a-a19f0486589f','8e9ef356-259c-80a7-959d-102df90a0ed5',NULL,NULL,'bcae6441-42bf-a873-cdbc-267de3858607','4','practice',NULL,'db41113e-95f9-2f72-2020-418caefd434d','2026-12-10 10:30+03'),
('8b30831c-c6a0-1fd6-a576-059778518ebd','11b45215-af70-2f3c-f9a5-7afa5369e188',NULL,NULL,'ed3046eb-621d-cda8-7474-836b6902e59a','3','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-07 12:10+03'),
('14d56ac6-3ecd-c3cc-123f-ded0d69e3d61','11b45215-af70-2f3c-f9a5-7afa5369e188',NULL,NULL,'d3e52e71-c8a0-72be-6650-c5616803dc4a','2','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-07 12:10+03'),
('1fcb0226-4a60-eba2-6394-140ac1272447','11b45215-af70-2f3c-f9a5-7afa5369e188',NULL,NULL,'054670d1-1eb0-e656-d868-81f109b034bf','зачёт','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-07 12:10+03'),
('32cb6522-b767-2b2b-c4c1-fcdc40714926','12991759-7198-12d5-303a-5d42d232a7b2',NULL,NULL,'7d135216-a78f-412b-9867-ac863bbd3ea6','незачёт','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-10 12:10+03'),
('966d10fa-0b31-01b4-e037-70fa72136d39','12991759-7198-12d5-303a-5d42d232a7b2',NULL,NULL,'bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','5','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-10 12:10+03'),
('e7586e44-6b76-4f25-c231-bbfa7c60e937','12991759-7198-12d5-303a-5d42d232a7b2',NULL,NULL,'58330a8b-ac0e-71b5-d02b-39b492fd304d','4','practice',NULL,'76cadce8-e71a-a459-67d0-bc9fcf887d99','2026-12-10 12:10+03'),
('ffb9b5b2-c439-4c73-a596-8f08c64fcd62','5b153d7c-e3d0-4289-2b38-062d4ac3e7a2',NULL,NULL,'f25078c6-3dad-48f9-7178-c11c6f1192db','3','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-08 10:30+03'),
('037768b7-467f-af55-53c5-cb3f4a6e0ddd','5b153d7c-e3d0-4289-2b38-062d4ac3e7a2',NULL,NULL,'84171aff-45de-93cd-d5f1-83c61fac0e76','2','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-08 10:30+03'),
('8f10ab72-a253-8a10-848e-7baf14fea94d','5b153d7c-e3d0-4289-2b38-062d4ac3e7a2',NULL,NULL,'f20375a1-3689-9bb6-b0f3-3d48a936ea67','зачёт','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-08 10:30+03'),
('c9da514a-386b-b2c9-b7e6-46b2da51114e','5b153d7c-e3d0-4289-2b38-062d4ac3e7a2',NULL,NULL,'bcae6441-42bf-a873-cdbc-267de3858607','незачёт','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-08 10:30+03'),
('8246d1e6-10b3-187d-90f3-a809a3c1e484','a3e0b105-e6c9-1d8c-cc8d-e9c68c7dc0f7',NULL,NULL,'ed3046eb-621d-cda8-7474-836b6902e59a','5','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-11 10:10+03'),
('ee280de6-88e7-194e-3fc5-89c7e3fba496','a3e0b105-e6c9-1d8c-cc8d-e9c68c7dc0f7',NULL,NULL,'d3e52e71-c8a0-72be-6650-c5616803dc4a','4','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-11 10:10+03'),
('5d9ad95f-c3a4-24f5-5595-ea6ec3d4e440','a3e0b105-e6c9-1d8c-cc8d-e9c68c7dc0f7',NULL,NULL,'054670d1-1eb0-e656-d868-81f109b034bf','3','practice',NULL,'01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','2026-12-11 10:10+03'),
('eef6670f-c58a-fc91-f9d3-81af51ee7b93','0f99bf13-8aae-f59d-4bd3-74a7aaa9748d',NULL,NULL,'7d135216-a78f-412b-9867-ac863bbd3ea6','2','practice',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2','2026-12-08 12:10+03'),
('4fbff6ce-f99c-9a36-d543-74b881f19403','0f99bf13-8aae-f59d-4bd3-74a7aaa9748d',NULL,NULL,'bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','зачёт','practice',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2','2026-12-08 12:10+03'),
('908a36f3-8f8d-ff81-a0a8-06091a15ef13','0f99bf13-8aae-f59d-4bd3-74a7aaa9748d',NULL,NULL,'58330a8b-ac0e-71b5-d02b-39b492fd304d','незачёт','practice',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2','2026-12-08 12:10+03'),
('a732a588-0330-a5cd-5caa-cd52e29285f8','8565f59c-f1ad-1758-deb8-96fe0fb2cfa1',NULL,NULL,'f25078c6-3dad-48f9-7178-c11c6f1192db','5','practice',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2','2026-12-11 11:30+03'),
('38beca85-c4c0-edeb-f6f7-87a1fcb08f8a','8565f59c-f1ad-1758-deb8-96fe0fb2cfa1',NULL,NULL,'84171aff-45de-93cd-d5f1-83c61fac0e76','4','practice',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2','2026-12-11 11:30+03'),
('330d54bf-38d1-223a-3393-d2fc48c33cdd','8565f59c-f1ad-1758-deb8-96fe0fb2cfa1',NULL,NULL,'f20375a1-3689-9bb6-b0f3-3d48a936ea67','3','practice',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2','2026-12-11 11:30+03'),
('80bd8601-af39-23d5-3fa4-2eaefa2ef805','8565f59c-f1ad-1758-deb8-96fe0fb2cfa1',NULL,NULL,'bcae6441-42bf-a873-cdbc-267de3858607','2','practice',NULL,'869561a4-d3cb-2ead-e29a-2dfbb03893f2','2026-12-11 11:30+03'),
('120825af-8b4d-31d0-9ecb-7e9bef023480','9baed8ea-8de8-dd01-b8dd-1defa8bb20f4',NULL,NULL,'ed3046eb-621d-cda8-7474-836b6902e59a','зачёт','practice',NULL,'33d48191-d6cf-964e-71f8-66e845d59590','2026-12-09 10:30+03'),
('beecaa3a-a2dc-1a8c-1253-a87c78af32fd','9baed8ea-8de8-dd01-b8dd-1defa8bb20f4',NULL,NULL,'d3e52e71-c8a0-72be-6650-c5616803dc4a','незачёт','practice',NULL,'33d48191-d6cf-964e-71f8-66e845d59590','2026-12-09 10:30+03'),
('93c87145-9dcf-284a-90c0-91d46b00d2c7','9baed8ea-8de8-dd01-b8dd-1defa8bb20f4',NULL,NULL,'054670d1-1eb0-e656-d868-81f109b034bf','5','practice',NULL,'33d48191-d6cf-964e-71f8-66e845d59590','2026-12-09 10:30+03'),
('49031bf6-f881-beca-519f-e56b47b0a4b2','e0cea1d5-bff7-ab55-52d8-2b8563ef436d',NULL,NULL,'7d135216-a78f-412b-9867-ac863bbd3ea6','4','practice',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa','2026-12-09 12:10+03'),
('d965cdfe-8840-cb7d-2e78-95402b3f170a','e0cea1d5-bff7-ab55-52d8-2b8563ef436d',NULL,NULL,'bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','3','practice',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa','2026-12-09 12:10+03'),
('365499b2-d832-ae96-4b33-033625b8ebbb','e0cea1d5-bff7-ab55-52d8-2b8563ef436d',NULL,NULL,'58330a8b-ac0e-71b5-d02b-39b492fd304d','2','practice',NULL,'c30d1600-4923-2c99-6a25-c11612ad0faa','2026-12-09 12:10+03');
INSERT INTO assignments (id,author_id,group_id,subgroup_id,subject_id,lesson_id,title,details,due_at,status) VALUES
('b8604233-efef-056a-3d89-891d7d762d61','33d48191-d6cf-964e-71f8-66e845d59590','ce9102fd-d507-551b-16dc-5ec097b68408',NULL,'d55e5c02-0364-063a-f9fb-f122fb779fa1',NULL,'Практикум. Основы дизайна','Решите задачи и приложите отчёт.','2026-12-12 18:00+03','published'),
('dad2978e-4c80-3d49-0b67-61e1f98e92fe','c30d1600-4923-2c99-6a25-c11612ad0faa','ce9102fd-d507-551b-16dc-5ec097b68408',NULL,'2c8c96ac-623e-de81-1272-50e8e6c5bf9e',NULL,'Практикум. Программирование','Решите задачи и приложите отчёт.','2026-12-13 18:00+03','published'),
('68a0d606-1735-1e83-7e1f-a2bf11989c35','db41113e-95f9-2f72-2020-418caefd434d','ce9102fd-d507-551b-16dc-5ec097b68408',NULL,'2e7b92c4-5853-9d74-70f3-6e3f530a28fe',NULL,'Практикум. Маркетинг','Решите задачи и приложите отчёт.','2026-12-14 18:00+03','published'),
('0260bd44-fdfd-9bd7-87e9-bb99a5f29dad','76cadce8-e71a-a459-67d0-bc9fcf887d99','ce9102fd-d507-551b-16dc-5ec097b68408',NULL,'e9c00653-8e6b-6058-541b-b884b9fd7c77',NULL,'Практикум. Композиция','Решите задачи и приложите отчёт.','2026-12-15 18:00+03','published'),
('86d88256-c035-3597-1eb6-17abd8e3f625','c30d1600-4923-2c99-6a25-c11612ad0faa','c3ba624a-3180-bbc2-2bcc-01342aae446a',NULL,'2c8c96ac-623e-de81-1272-50e8e6c5bf9e',NULL,'Практикум. Программирование','Решите задачи и приложите отчёт.','2026-12-12 18:00+03','published'),
('d4c18d27-24b3-d408-8f2e-3babbfdfda95','db41113e-95f9-2f72-2020-418caefd434d','c3ba624a-3180-bbc2-2bcc-01342aae446a',NULL,'2e7b92c4-5853-9d74-70f3-6e3f530a28fe',NULL,'Практикум. Маркетинг','Решите задачи и приложите отчёт.','2026-12-13 18:00+03','published'),
('f779b982-6065-861b-062d-a793bbbc4e02','76cadce8-e71a-a459-67d0-bc9fcf887d99','c3ba624a-3180-bbc2-2bcc-01342aae446a',NULL,'e9c00653-8e6b-6058-541b-b884b9fd7c77',NULL,'Практикум. Композиция','Решите задачи и приложите отчёт.','2026-12-14 18:00+03','published'),
('66cdda16-0c21-8e02-4cac-b5b2f78bdb94','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','c3ba624a-3180-bbc2-2bcc-01342aae446a',NULL,'a9154e56-af3e-aecb-a17a-443e068e5854',NULL,'Практикум. Базы данных','Решите задачи и приложите отчёт.','2026-12-15 18:00+03','published'),
('23a5af04-c02b-254d-b723-5e269d28edb0','db41113e-95f9-2f72-2020-418caefd434d','59547914-e76e-bc9a-20e2-1a5371c05b85',NULL,'2e7b92c4-5853-9d74-70f3-6e3f530a28fe',NULL,'Практикум. Маркетинг','Решите задачи и приложите отчёт.','2026-12-12 18:00+03','published'),
('f6af8869-0f66-85e3-6f43-060419f3d5a1','76cadce8-e71a-a459-67d0-bc9fcf887d99','59547914-e76e-bc9a-20e2-1a5371c05b85',NULL,'e9c00653-8e6b-6058-541b-b884b9fd7c77',NULL,'Практикум. Композиция','Решите задачи и приложите отчёт.','2026-12-13 18:00+03','published'),
('df34e164-3853-f93a-d4fc-05b0471762f7','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a','59547914-e76e-bc9a-20e2-1a5371c05b85',NULL,'a9154e56-af3e-aecb-a17a-443e068e5854',NULL,'Практикум. Базы данных','Решите задачи и приложите отчёт.','2026-12-14 18:00+03','published'),
('29638d0d-2a11-9ba5-83e9-746f6f61b4d7','869561a4-d3cb-2ead-e29a-2dfbb03893f2','59547914-e76e-bc9a-20e2-1a5371c05b85',NULL,'da5e7e51-9127-06b5-ab1b-248f0a2f887c',NULL,'Практикум. Аналитика','Решите задачи и приложите отчёт.','2026-12-15 18:00+03','published');
INSERT INTO events (id,title,type,department_id,organizer_id,speaker_id,external_speaker,starts_at,ends_at,room_id,location_text,meeting_url,capacity,description,outcomes,audience,status) VALUES
('d5d340d2-0bc4-e2c9-b5db-0db6ef7a092c','День открытых дверей','workshop','e98d9a5b-b4e0-8bef-a788-2aad3ff8184c','d28d28f2-3ddd-b840-9604-56d6c984421c','33d48191-d6cf-964e-71f8-66e845d59590',NULL,'2026-12-21 18:00+03','2026-12-21 19:00+03','bdf05557-deae-90d7-1174-608aa70449b9',NULL,NULL,8,'Учебное мероприятие','{Практика}','{Студенты}','scheduled'),
('65429891-4126-8d90-7c76-15b3ef712f58','Практикум по SQL','workshop','1b756d8c-665e-c5cd-52fb-3a4eafaa09a2','d28d28f2-3ddd-b840-9604-56d6c984421c','c30d1600-4923-2c99-6a25-c11612ad0faa',NULL,'2026-12-22 18:00+03','2026-12-22 19:00+03','bdf05557-deae-90d7-1174-608aa70449b9',NULL,NULL,9,'Учебное мероприятие','{Практика}','{Студенты}','scheduled'),
('3e3dad4d-a3a2-cd26-c9fa-88f86af8b564','Встреча выпускников','workshop','050ad3c0-d994-693e-1784-1791823e5279','d28d28f2-3ddd-b840-9604-56d6c984421c','db41113e-95f9-2f72-2020-418caefd434d',NULL,'2026-12-23 18:00+03','2026-12-23 19:00+03','bdf05557-deae-90d7-1174-608aa70449b9',NULL,NULL,25,'Учебное мероприятие','{Практика}','{Студенты}','cancelled'),
('af78fbef-b6aa-a6fc-ec64-bab870368cbb','Защита проектов','workshop','e98d9a5b-b4e0-8bef-a788-2aad3ff8184c','d28d28f2-3ddd-b840-9604-56d6c984421c','76cadce8-e71a-a459-67d0-bc9fcf887d99',NULL,'2026-12-13 18:00+03','2026-12-13 19:00+03','bdf05557-deae-90d7-1174-608aa70449b9',NULL,NULL,25,'Учебное мероприятие','{Практика}','{Студенты}','completed'),
('8529e0ea-5fef-3267-ca4c-79fc4d7bc4bb','Мастер-класс. Базы данных №4','workshop','1b756d8c-665e-c5cd-52fb-3a4eafaa09a2','d28d28f2-3ddd-b840-9604-56d6c984421c','01f1c60a-44c9-2b18-a219-6b6b9a2cc87a',NULL,'2026-12-25 18:00+03','2026-12-25 19:00+03','bdf05557-deae-90d7-1174-608aa70449b9',NULL,NULL,25,'Учебное мероприятие','{Практика}','{Студенты}','scheduled'),
('59b9ea79-3b3c-5e90-a8ff-6913bf8ea06e','Мастер-класс. Аналитика №5','workshop','050ad3c0-d994-693e-1784-1791823e5279','d28d28f2-3ddd-b840-9604-56d6c984421c','869561a4-d3cb-2ead-e29a-2dfbb03893f2',NULL,'2026-12-26 18:00+03','2026-12-26 19:00+03','bdf05557-deae-90d7-1174-608aa70449b9',NULL,NULL,25,'Учебное мероприятие','{Практика}','{Студенты}','scheduled'),
('453438d6-3829-3e13-ca38-2622bdef4490','Мастер-класс. Типографика №6','workshop','e98d9a5b-b4e0-8bef-a788-2aad3ff8184c','d28d28f2-3ddd-b840-9604-56d6c984421c','33d48191-d6cf-964e-71f8-66e845d59590',NULL,'2026-12-27 18:00+03','2026-12-27 19:00+03','bdf05557-deae-90d7-1174-608aa70449b9',NULL,NULL,25,'Учебное мероприятие','{Практика}','{Студенты}','scheduled'),
('bf8738a4-906b-bf97-3144-e04a1ad14a70','Мастер-класс. Веб-разработка №7','workshop','1b756d8c-665e-c5cd-52fb-3a4eafaa09a2','d28d28f2-3ddd-b840-9604-56d6c984421c','c30d1600-4923-2c99-6a25-c11612ad0faa',NULL,'2026-12-28 18:00+03','2026-12-28 19:00+03','bdf05557-deae-90d7-1174-608aa70449b9',NULL,NULL,25,'Учебное мероприятие','{Практика}','{Студенты}','scheduled');
INSERT INTO event_bookings (id,event_id,student_id,confirmation_code,booked_at,status,cancelled_at,remind_before_minutes) VALUES
('c1afd326-159d-ddc4-5684-33308b55a011','d5d340d2-0bc4-e2c9-b5db-0db6ef7a092c','304a88f9-dad8-d604-f26b-654f79f86412','C-0-0','2026-12-11 08:00+03','active',NULL,30),
('06dd321f-a3f8-130e-31f1-4a90fb264c7e','d5d340d2-0bc4-e2c9-b5db-0db6ef7a092c','cbd06c5a-dbde-306d-8081-89e1ee42e779','C-0-1','2026-12-11 08:00+03','active',NULL,30),
('17ff47ac-d707-0d45-5db7-9791c6f5e8f3','d5d340d2-0bc4-e2c9-b5db-0db6ef7a092c','205e1e0b-cd95-3fed-5d8e-851c97647e7e','C-0-2','2026-12-11 08:00+03','active',NULL,30),
('1a3c9f02-3d6b-616d-186d-23dde65b0f36','d5d340d2-0bc4-e2c9-b5db-0db6ef7a092c','4aa2350e-257f-15dd-f543-66ec025f3aec','C-0-3','2026-12-11 08:00+03','active',NULL,30),
('8bc247f1-af35-70fe-2413-08016cb6d1b1','d5d340d2-0bc4-e2c9-b5db-0db6ef7a092c','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','C-0-4','2026-12-11 08:00+03','active',NULL,30),
('9048dcee-74de-c52f-0904-159a7618918d','d5d340d2-0bc4-e2c9-b5db-0db6ef7a092c','fab9de72-61b4-45f3-17c8-c8eee68708e9','C-0-5','2026-12-11 08:00+03','active',NULL,30),
('f185d631-6b67-21b3-4d6b-9b3e782bf13d','d5d340d2-0bc4-e2c9-b5db-0db6ef7a092c','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','C-0-6','2026-12-11 08:00+03','active',NULL,30),
('c0415d61-9ebc-4d8f-125e-821fe8fffef8','d5d340d2-0bc4-e2c9-b5db-0db6ef7a092c','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','C-0-7','2026-12-11 08:00+03','active',NULL,30),
('b81da0d6-1813-a4c4-f4d2-5438598a2037','65429891-4126-8d90-7c76-15b3ef712f58','cbd06c5a-dbde-306d-8081-89e1ee42e779','C-1-0','2026-12-11 08:00+03','active',NULL,30),
('5e7e540e-27de-92a8-bee6-ea1c58405bd0','65429891-4126-8d90-7c76-15b3ef712f58','205e1e0b-cd95-3fed-5d8e-851c97647e7e','C-1-1','2026-12-11 08:00+03','active',NULL,30),
('66420298-957b-3b5a-08aa-a29127d4907d','65429891-4126-8d90-7c76-15b3ef712f58','4aa2350e-257f-15dd-f543-66ec025f3aec','C-1-2','2026-12-11 08:00+03','active',NULL,30),
('e0cdd39a-41aa-748c-db5d-534ff6ba52bd','65429891-4126-8d90-7c76-15b3ef712f58','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','C-1-3','2026-12-11 08:00+03','active',NULL,30),
('bfb8f2c3-37e5-a914-1968-222906a0b8a1','65429891-4126-8d90-7c76-15b3ef712f58','fab9de72-61b4-45f3-17c8-c8eee68708e9','C-1-4','2026-12-11 08:00+03','active',NULL,30),
('7e799752-9a50-6308-225c-55ed587dd4e7','65429891-4126-8d90-7c76-15b3ef712f58','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','C-1-5','2026-12-11 08:00+03','active',NULL,30),
('bc7fb56c-6a96-9b96-e9e6-778e9ec7c5a4','65429891-4126-8d90-7c76-15b3ef712f58','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','C-1-6','2026-12-11 08:00+03','active',NULL,30),
('47609963-c82b-7142-d3cc-9d8093fd74ad','65429891-4126-8d90-7c76-15b3ef712f58','37b829f3-24bb-21ba-3620-7549075e28dc','C-1-7','2026-12-11 08:00+03','active',NULL,30),
('41b0b81b-187b-6a29-5174-9fa7b7d4ff4c','3e3dad4d-a3a2-cd26-c9fa-88f86af8b564','205e1e0b-cd95-3fed-5d8e-851c97647e7e','C-2-0','2026-12-11 08:00+03','cancelled','2026-12-12 08:00+03',30),
('81bcec28-3a2d-cd2a-b467-b443ec126ba0','3e3dad4d-a3a2-cd26-c9fa-88f86af8b564','4aa2350e-257f-15dd-f543-66ec025f3aec','C-2-1','2026-12-11 08:00+03','cancelled','2026-12-12 08:00+03',30),
('0376bd9f-eb97-ae2a-68e8-6abbbd6b5a3b','3e3dad4d-a3a2-cd26-c9fa-88f86af8b564','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','C-2-2','2026-12-11 08:00+03','cancelled','2026-12-12 08:00+03',30),
('395404c0-cc13-4df4-ccee-609e5e3e240f','3e3dad4d-a3a2-cd26-c9fa-88f86af8b564','fab9de72-61b4-45f3-17c8-c8eee68708e9','C-2-3','2026-12-11 08:00+03','cancelled','2026-12-12 08:00+03',30),
('51568440-cb76-730d-f3d5-003d932b6f5a','3e3dad4d-a3a2-cd26-c9fa-88f86af8b564','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','C-2-4','2026-12-11 08:00+03','cancelled','2026-12-12 08:00+03',30),
('b9335db8-6c03-ba83-ac4d-a8a4b52c7dba','3e3dad4d-a3a2-cd26-c9fa-88f86af8b564','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','C-2-5','2026-12-11 08:00+03','cancelled','2026-12-12 08:00+03',30),
('5f87a646-033c-025f-8d55-ab2d5096ad4b','3e3dad4d-a3a2-cd26-c9fa-88f86af8b564','37b829f3-24bb-21ba-3620-7549075e28dc','C-2-6','2026-12-11 08:00+03','cancelled','2026-12-12 08:00+03',30),
('3829971a-f560-1c5f-179f-9407fbd9837b','3e3dad4d-a3a2-cd26-c9fa-88f86af8b564','dc2e565b-7e63-242f-00cd-240e47448419','C-2-7','2026-12-11 08:00+03','cancelled','2026-12-12 08:00+03',30),
('25d68ff3-9943-e00a-cb95-d51688d155b2','af78fbef-b6aa-a6fc-ec64-bab870368cbb','4aa2350e-257f-15dd-f543-66ec025f3aec','C-3-0','2026-12-11 08:00+03','active',NULL,30),
('3b42c242-cadb-5ec7-63bd-48303ca20a9e','af78fbef-b6aa-a6fc-ec64-bab870368cbb','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','C-3-1','2026-12-11 08:00+03','active',NULL,30),
('aa6f2dc7-0569-6631-84b3-55b3c552de57','af78fbef-b6aa-a6fc-ec64-bab870368cbb','fab9de72-61b4-45f3-17c8-c8eee68708e9','C-3-2','2026-12-11 08:00+03','active',NULL,30),
('9912fa4b-5b57-80a8-bb41-7ed57c8eed5b','af78fbef-b6aa-a6fc-ec64-bab870368cbb','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','C-3-3','2026-12-11 08:00+03','active',NULL,30),
('ab7fd8d0-5bf2-7270-ca6c-ff614c667b20','af78fbef-b6aa-a6fc-ec64-bab870368cbb','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','C-3-4','2026-12-11 08:00+03','active',NULL,30),
('8c62c909-8627-4ef1-ace6-d12307a70dae','af78fbef-b6aa-a6fc-ec64-bab870368cbb','37b829f3-24bb-21ba-3620-7549075e28dc','C-3-5','2026-12-11 08:00+03','active',NULL,30),
('e39f177f-03f0-9243-f286-508d0d10b311','af78fbef-b6aa-a6fc-ec64-bab870368cbb','dc2e565b-7e63-242f-00cd-240e47448419','C-3-6','2026-12-11 08:00+03','active',NULL,30),
('da3d5234-b582-4e5a-6b12-6c3fcde2523a','af78fbef-b6aa-a6fc-ec64-bab870368cbb','32119274-977e-034f-a735-e03c616e926b','C-3-7','2026-12-11 08:00+03','active',NULL,30),
('4667d9f2-e22c-5a0a-c595-3b57547d7397','8529e0ea-5fef-3267-ca4c-79fc4d7bc4bb','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','C-4-0','2026-12-11 08:00+03','active',NULL,30),
('16705a4b-3c51-d743-8574-5b38265c5b37','8529e0ea-5fef-3267-ca4c-79fc4d7bc4bb','fab9de72-61b4-45f3-17c8-c8eee68708e9','C-4-1','2026-12-11 08:00+03','active',NULL,30),
('8955f4bd-51c1-c1ef-6d0f-a3c8b8580471','8529e0ea-5fef-3267-ca4c-79fc4d7bc4bb','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','C-4-2','2026-12-11 08:00+03','active',NULL,30),
('32d3400f-e4e5-3136-73d0-3a13e20b8f3f','8529e0ea-5fef-3267-ca4c-79fc4d7bc4bb','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','C-4-3','2026-12-11 08:00+03','active',NULL,30),
('972b25c7-a319-93aa-6e0d-f1816069a60c','8529e0ea-5fef-3267-ca4c-79fc4d7bc4bb','37b829f3-24bb-21ba-3620-7549075e28dc','C-4-4','2026-12-11 08:00+03','active',NULL,30),
('6c668566-15d7-933b-3883-62737a627692','8529e0ea-5fef-3267-ca4c-79fc4d7bc4bb','dc2e565b-7e63-242f-00cd-240e47448419','C-4-5','2026-12-11 08:00+03','active',NULL,30),
('a23e69ca-4adb-26c2-5fc2-40409f8bd169','8529e0ea-5fef-3267-ca4c-79fc4d7bc4bb','32119274-977e-034f-a735-e03c616e926b','C-4-6','2026-12-11 08:00+03','active',NULL,30),
('78465c54-f645-ad7c-f56f-bbc51708b93e','59b9ea79-3b3c-5e90-a8ff-6913bf8ea06e','fab9de72-61b4-45f3-17c8-c8eee68708e9','C-5-0','2026-12-11 08:00+03','active',NULL,30),
('0ea6e99c-b888-5f08-4db8-99762c52a3fb','59b9ea79-3b3c-5e90-a8ff-6913bf8ea06e','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','C-5-1','2026-12-11 08:00+03','active',NULL,30),
('b1b6c636-19df-d48a-7002-402a8ea4d806','59b9ea79-3b3c-5e90-a8ff-6913bf8ea06e','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','C-5-2','2026-12-11 08:00+03','active',NULL,30),
('8e7171ff-05bf-a342-7b09-09d3c8536b64','59b9ea79-3b3c-5e90-a8ff-6913bf8ea06e','37b829f3-24bb-21ba-3620-7549075e28dc','C-5-3','2026-12-11 08:00+03','active',NULL,30),
('d5625cab-c608-8268-82e2-1efc3ee3c772','59b9ea79-3b3c-5e90-a8ff-6913bf8ea06e','dc2e565b-7e63-242f-00cd-240e47448419','C-5-4','2026-12-11 08:00+03','active',NULL,30),
('63a0ca5e-a60a-8cbb-d27f-5ba420d4c932','59b9ea79-3b3c-5e90-a8ff-6913bf8ea06e','32119274-977e-034f-a735-e03c616e926b','C-5-5','2026-12-11 08:00+03','active',NULL,30),
('b5cae3db-03d9-0383-24c2-cdebcbd04cfe','59b9ea79-3b3c-5e90-a8ff-6913bf8ea06e','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','C-5-6','2026-12-11 08:00+03','active',NULL,30),
('53602e05-ff63-2bd0-9a09-436a023bfb6a','453438d6-3829-3e13-ca38-2622bdef4490','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','C-6-0','2026-12-11 08:00+03','active',NULL,30),
('c0199d5f-b957-b6e0-ad6d-7ce62c6c665d','453438d6-3829-3e13-ca38-2622bdef4490','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','C-6-1','2026-12-11 08:00+03','active',NULL,30),
('f906a9b2-921c-6bb1-7605-eca5f56db6c4','453438d6-3829-3e13-ca38-2622bdef4490','37b829f3-24bb-21ba-3620-7549075e28dc','C-6-2','2026-12-11 08:00+03','active',NULL,30),
('268af051-0ac4-89d5-6f1f-5ae40e850a8b','453438d6-3829-3e13-ca38-2622bdef4490','dc2e565b-7e63-242f-00cd-240e47448419','C-6-3','2026-12-11 08:00+03','active',NULL,30),
('0e7a0641-e20d-8fc2-c3b2-79a80034686c','453438d6-3829-3e13-ca38-2622bdef4490','32119274-977e-034f-a735-e03c616e926b','C-6-4','2026-12-11 08:00+03','active',NULL,30),
('81b7a77c-e64d-1322-fb9e-0744e528f403','453438d6-3829-3e13-ca38-2622bdef4490','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','C-6-5','2026-12-11 08:00+03','active',NULL,30),
('093833c1-7318-0a7e-3be7-2ee2d9bfa470','453438d6-3829-3e13-ca38-2622bdef4490','7cd8d181-d10b-b031-9240-a21cd056ffeb','C-6-6','2026-12-11 08:00+03','active',NULL,30),
('80c34c14-7e50-bfaa-2a15-85000bed0be6','bf8738a4-906b-bf97-3144-e04a1ad14a70','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','C-7-0','2026-12-11 08:00+03','active',NULL,30),
('edb40f7a-62f1-5b15-d127-baf5e4b9e899','bf8738a4-906b-bf97-3144-e04a1ad14a70','37b829f3-24bb-21ba-3620-7549075e28dc','C-7-1','2026-12-11 08:00+03','active',NULL,30),
('c0027648-a871-00ed-400f-c46d5cf37735','bf8738a4-906b-bf97-3144-e04a1ad14a70','dc2e565b-7e63-242f-00cd-240e47448419','C-7-2','2026-12-11 08:00+03','active',NULL,30),
('8e6dfc35-b522-17fb-9730-da6c0a484845','bf8738a4-906b-bf97-3144-e04a1ad14a70','32119274-977e-034f-a735-e03c616e926b','C-7-3','2026-12-11 08:00+03','active',NULL,30),
('e58ffc0a-ed65-ee56-8f96-d7ddb283c2a0','bf8738a4-906b-bf97-3144-e04a1ad14a70','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','C-7-4','2026-12-11 08:00+03','active',NULL,30),
('46702d94-42e4-656b-e156-535c19e01971','bf8738a4-906b-bf97-3144-e04a1ad14a70','7cd8d181-d10b-b031-9240-a21cd056ffeb','C-7-5','2026-12-11 08:00+03','active',NULL,30),
('def559e0-5d86-8d26-73e9-9b978bd17670','bf8738a4-906b-bf97-3144-e04a1ad14a70','5effaba2-f93c-3637-121b-7f58ae205249','C-7-6','2026-12-11 08:00+03','active',NULL,30);
INSERT INTO notifications (id,recipient_id,category,title,body,source_type,source_id,created_at,read_at) VALUES
('c610c7c9-bf32-fb4b-661c-0f83c40ed098','304a88f9-dad8-d604-f26b-654f79f86412','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('7ac0de53-9528-bd2a-cf01-b4af57ee1498','cbd06c5a-dbde-306d-8081-89e1ee42e779','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('3c82efdd-9efd-2503-95a8-19fad7268076','205e1e0b-cd95-3fed-5d8e-851c97647e7e','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('ca1a552a-6315-2b8a-d85d-138b6c717241','4aa2350e-257f-15dd-f543-66ec025f3aec','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('b380ebd3-dc5e-e219-a92b-49d37576488f','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('15fa5eaa-5038-fd6a-3fb7-1a5a7bf76d93','fab9de72-61b4-45f3-17c8-c8eee68708e9','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('c9c9a90a-facd-b2cf-1b77-61e88e481810','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('8f839f63-dd08-6148-a00f-98e3049aaee7','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('f8bbc02a-d7ef-6f82-77c0-941c27915cbf','37b829f3-24bb-21ba-3620-7549075e28dc','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('851f3b11-6908-d601-47c2-3c6af1006e60','dc2e565b-7e63-242f-00cd-240e47448419','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('18e1a7ed-8d1e-622a-e697-0bd776f26471','32119274-977e-034f-a735-e03c616e926b','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('790f1ed2-e817-782e-fec8-9fa9236ff744','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('eeca0393-9923-08d7-141a-ccc7e709bbd6','7cd8d181-d10b-b031-9240-a21cd056ffeb','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('9e40dd26-2072-d302-1bf6-42ddbb4fca61','5effaba2-f93c-3637-121b-7f58ae205249','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('5b0a24e0-9709-3474-247b-89a28648afb0','d90f79a8-c0ae-8267-ec24-72bd3c01c297','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('cc464a98-0cb0-6b91-07df-9d676d756b14','59205ff8-fc38-e46f-568c-04bd038c2084','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('86f99a4f-7a85-1829-4f47-12c069005a08','db666e5d-83b5-7b3c-622b-158bba571ab5','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('dd0ac05a-9718-2f63-6094-431c14424707','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('4d675c55-64de-cf15-9dd1-e818bbb11991','4a3f976e-ea62-1e61-8bce-bac215b29ba8','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('065d0589-0303-4ae2-0af8-77cc9c6cfd11','a7f47d34-d61f-60f3-5f4a-b265473cc408','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('b6cdb232-6aef-1b8e-95fd-32588cfe6db7','f25078c6-3dad-48f9-7178-c11c6f1192db','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('d92c8924-dc4a-9298-48c9-a72c10c2516d','7d135216-a78f-412b-9867-ac863bbd3ea6','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('f8f930a8-8ed1-b426-fdd2-ab409c68c5d7','ed3046eb-621d-cda8-7474-836b6902e59a','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('504a0b4c-d03d-df3d-9ef9-5ffaa46bb4df','84171aff-45de-93cd-d5f1-83c61fac0e76','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('b74b7ab8-4780-82a1-9fce-f840b1b214c3','bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('2caf2858-fc43-49f6-549e-d166bc3b4772','d3e52e71-c8a0-72be-6650-c5616803dc4a','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('06a8474f-bfa5-a79e-65ca-7dadf022e63c','f20375a1-3689-9bb6-b0f3-3d48a936ea67','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('9be3f0f0-0564-c2c7-8fed-97cb0a22d83f','58330a8b-ac0e-71b5-d02b-39b492fd304d','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('23556201-3d0a-25ae-8c3b-66a3c9a027c5','054670d1-1eb0-e656-d868-81f109b034bf','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('1bd8e162-efdb-15a6-a683-570efeb1cad5','bcae6441-42bf-a873-cdbc-267de3858607','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('a6e49044-b84d-b6ab-c0ac-23d177e7a36d','304a88f9-dad8-d604-f26b-654f79f86412','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('cbea9c2d-a473-f674-0e7b-41bbf4a7efee','cbd06c5a-dbde-306d-8081-89e1ee42e779','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('7efd3d21-a631-73e1-243e-edaa675b5f2c','205e1e0b-cd95-3fed-5d8e-851c97647e7e','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('a0a052d6-0732-e8e9-4d82-6325f63a286f','4aa2350e-257f-15dd-f543-66ec025f3aec','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('2f1abe40-22b2-fedc-5bf3-69d168c97c79','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('cefefec2-6c6d-ca76-8216-88dc7faf74fb','fab9de72-61b4-45f3-17c8-c8eee68708e9','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('3f68f9c5-8473-875a-e44f-be800fb4bd9b','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('d42d07a5-b4ae-045c-dd9c-b85c13619b9c','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('9a6b849b-adad-6ead-c48b-525a604b6af4','37b829f3-24bb-21ba-3620-7549075e28dc','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('ba7a8186-4f9b-f807-ae6a-9dc3a5fd9949','dc2e565b-7e63-242f-00cd-240e47448419','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('0334892e-a5a2-4b2d-3802-5fd808ec8966','32119274-977e-034f-a735-e03c616e926b','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('4fe05f0d-12a2-51c8-fd7c-732071ae744c','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('b83e7ce9-5aa7-3ad7-d343-67d562d3106e','7cd8d181-d10b-b031-9240-a21cd056ffeb','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('5f6893cf-b686-77b9-bd65-dffa1b62f063','5effaba2-f93c-3637-121b-7f58ae205249','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('ab973a7d-5611-8b2f-4436-2a29da5acb68','d90f79a8-c0ae-8267-ec24-72bd3c01c297','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('53653a32-f13d-2930-31a6-41db565c3fe1','59205ff8-fc38-e46f-568c-04bd038c2084','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('87140567-657c-8e8e-11a0-6f8cc242375f','db666e5d-83b5-7b3c-622b-158bba571ab5','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('a0027a74-dd8f-5312-6d4e-44f18df59e7b','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL),
('ee7b2733-02d6-f853-c65c-5d6050fad304','4a3f976e-ea62-1e61-8bce-bac215b29ba8','deadline','Новое задание','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03','2026-12-14 08:00+03'),
('016213b9-d9ac-07a8-b996-2100a6d6bc27','a7f47d34-d61f-60f3-5f4a-b265473cc408','schedule','Расписание опубликовано','Подробности в личном кабинете',NULL,NULL,'2026-12-13 08:00+03',NULL);
INSERT INTO notification_preferences (id,user_id,category,channel,enabled,lead_minutes) VALUES
('c0130b9c-302f-efb1-4b22-5f2ecff59eda','304a88f9-dad8-d604-f26b-654f79f86412','schedule','test',true,15),
('9b37b6a6-33b4-df5b-b3cc-e0835efce70d','cbd06c5a-dbde-306d-8081-89e1ee42e779','schedule','test',true,15),
('b8d0e04e-c7cc-6193-6071-372ddbc3c188','205e1e0b-cd95-3fed-5d8e-851c97647e7e','schedule','test',true,15),
('94c86114-eb0c-4dd4-dcf2-cc8e26e18657','4aa2350e-257f-15dd-f543-66ec025f3aec','schedule','test',true,15),
('d1d6c137-08a5-ff5a-6c5c-c573eccf2fad','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','schedule','test',true,15),
('b84824bd-5f57-a0c8-394d-ffbde0ec2863','fab9de72-61b4-45f3-17c8-c8eee68708e9','schedule','test',true,15),
('dfca386a-2cab-e8e9-1d3d-1d036b66a659','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','schedule','test',true,15),
('7539343c-8f6a-e460-f954-d915714dfa1f','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','schedule','test',true,15),
('7ad66ecd-2058-63f4-4a03-8f86f992e360','37b829f3-24bb-21ba-3620-7549075e28dc','schedule','test',true,15),
('c3fad9af-d136-8ab0-70b8-c03c31119a8f','dc2e565b-7e63-242f-00cd-240e47448419','schedule','test',true,15),
('1ddf98f9-0835-38b2-e484-b5fcfbe72e4c','32119274-977e-034f-a735-e03c616e926b','schedule','test',true,15),
('ad3256bb-9a9b-46dc-b812-aac5a0bcab26','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','schedule','test',true,15),
('98500eb6-99fe-8ae2-7cc2-b588626b7b00','7cd8d181-d10b-b031-9240-a21cd056ffeb','schedule','test',true,15),
('53981434-1a51-ca9b-50a8-d09cd6184f22','5effaba2-f93c-3637-121b-7f58ae205249','schedule','test',true,15),
('06c7a660-dcc8-74c8-69f6-18857a6e33df','d90f79a8-c0ae-8267-ec24-72bd3c01c297','schedule','test',true,15),
('bdd2bb9f-f313-5488-e1a5-0e8216a986ac','59205ff8-fc38-e46f-568c-04bd038c2084','schedule','test',true,15),
('994d8eee-6799-e889-3662-0be9f1d39116','db666e5d-83b5-7b3c-622b-158bba571ab5','schedule','test',true,15),
('17f7ee76-eec2-9587-cd50-0d89df96e77c','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','schedule','test',true,15),
('ec4bdd67-0d14-8702-6741-e6f986d8d7f5','4a3f976e-ea62-1e61-8bce-bac215b29ba8','schedule','test',true,15),
('2e6f2444-6d8e-d494-b7b0-5b7c48a6df29','a7f47d34-d61f-60f3-5f4a-b265473cc408','schedule','test',true,15),
('f4eb8cf2-0b61-3bc7-1b47-56040494baef','f25078c6-3dad-48f9-7178-c11c6f1192db','schedule','test',true,15),
('d2aa9bbe-d4eb-3a16-bb93-0cab6304161c','7d135216-a78f-412b-9867-ac863bbd3ea6','schedule','test',true,15),
('a844e91c-8734-0556-acff-1b0dd7fa73d6','ed3046eb-621d-cda8-7474-836b6902e59a','schedule','test',true,15),
('79201f0a-91e3-9860-3214-f7588e7197b4','84171aff-45de-93cd-d5f1-83c61fac0e76','schedule','test',true,15),
('9dd144f2-da6b-ce33-782b-048fd0f6586a','bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','schedule','test',true,15),
('52b06f01-3fe3-4fac-68ab-bf357ab06335','d3e52e71-c8a0-72be-6650-c5616803dc4a','schedule','test',true,15),
('3188578d-b381-dff4-e837-30b00e397148','f20375a1-3689-9bb6-b0f3-3d48a936ea67','schedule','test',true,15),
('3d4d040d-67da-1269-112f-7d1d9e30312f','58330a8b-ac0e-71b5-d02b-39b492fd304d','schedule','test',true,15),
('258633d1-71fa-5f4e-33e0-456f4c13da71','054670d1-1eb0-e656-d868-81f109b034bf','schedule','test',true,15),
('5f009471-eafd-00f2-33ef-702479f926ef','bcae6441-42bf-a873-cdbc-267de3858607','schedule','test',true,15);
INSERT INTO notification_endpoints (id,user_id,channel,endpoint,verified_at,disabled_at) VALUES
('89976ac7-bcf8-de0e-1478-38fc230ef7a2','304a88f9-dad8-d604-f26b-654f79f86412','test','mock://student/0','2026-12-07 08:00+03',NULL),
('74c7e19f-0a7d-884f-afa3-9c4a112da386','cbd06c5a-dbde-306d-8081-89e1ee42e779','test','mock://student/1','2026-12-07 08:00+03',NULL),
('6b91a431-e886-6285-3838-c86d6abb25c3','205e1e0b-cd95-3fed-5d8e-851c97647e7e','test','mock://student/2','2026-12-07 08:00+03',NULL),
('ef8f41a3-4aad-9a4e-4bae-d0f69562bb9b','4aa2350e-257f-15dd-f543-66ec025f3aec','test','mock://student/3','2026-12-07 08:00+03',NULL),
('c1951c07-1f91-5250-b62f-26f643552c38','724d5a9a-a1ad-751c-02f7-21de1d7ba5d1','test','mock://student/4','2026-12-07 08:00+03',NULL),
('6ca99be2-c256-4893-fce8-da2f5c394fb9','fab9de72-61b4-45f3-17c8-c8eee68708e9','test','mock://student/5','2026-12-07 08:00+03',NULL),
('b837fd1c-697c-4b72-605d-bb6480fd25c5','e8fb0727-4945-1020-5f7e-21ae5ba7aa1e','test','mock://student/6','2026-12-07 08:00+03',NULL),
('2e698648-0b8b-1e66-427c-b17f5128e390','7f0bc34c-5d9d-e9f5-0c51-ae31f66293e6','test','mock://student/7','2026-12-07 08:00+03',NULL),
('e29b2a15-2db3-5281-e0f3-98a4511e7656','37b829f3-24bb-21ba-3620-7549075e28dc','test','mock://student/8','2026-12-07 08:00+03',NULL),
('7d2aca80-7cc0-bee5-3f3e-c24676ba0dcb','dc2e565b-7e63-242f-00cd-240e47448419','test','mock://student/9','2026-12-07 08:00+03',NULL),
('7a01fbf4-964d-11d8-e539-1b22c332b151','32119274-977e-034f-a735-e03c616e926b','test','mock://student/10','2026-12-07 08:00+03',NULL),
('33b7e2c8-a4c7-03a0-a7d7-3b54b24762d2','9b8b0d96-4c0a-4e6d-b866-0958bef29c4f','test','mock://student/11','2026-12-07 08:00+03',NULL),
('c6fb6ce3-f9f9-faee-29a4-d64f2cfa279e','7cd8d181-d10b-b031-9240-a21cd056ffeb','test','mock://student/12','2026-12-07 08:00+03',NULL),
('81362f78-5cdd-6a99-c8aa-9be5c010c80b','5effaba2-f93c-3637-121b-7f58ae205249','test','mock://student/13','2026-12-07 08:00+03',NULL),
('975cc693-2474-8eef-65ed-e7ed8da6726b','d90f79a8-c0ae-8267-ec24-72bd3c01c297','test','mock://student/14','2026-12-07 08:00+03',NULL),
('0b479ac1-ced8-e8f8-916a-3429467010a9','59205ff8-fc38-e46f-568c-04bd038c2084','test','mock://student/15','2026-12-07 08:00+03',NULL),
('8f243879-685b-c7e2-2fb4-8e76ab188f5e','db666e5d-83b5-7b3c-622b-158bba571ab5','test','mock://student/16','2026-12-07 08:00+03',NULL),
('597f6e68-c732-0026-ce2e-0e18af7e02a2','62fcfdbe-4fa9-fa69-7821-3c2dae20ed66','test','mock://student/17','2026-12-07 08:00+03',NULL),
('de5544d1-538f-bc74-7133-0a119affc46b','4a3f976e-ea62-1e61-8bce-bac215b29ba8','test','mock://student/18','2026-12-07 08:00+03',NULL),
('39c0497b-621e-634c-7aa8-6574962a909d','a7f47d34-d61f-60f3-5f4a-b265473cc408','test','mock://student/19','2026-12-07 08:00+03',NULL),
('b63777cc-4bec-4644-af97-58f43b9de215','f25078c6-3dad-48f9-7178-c11c6f1192db','test','mock://student/20','2026-12-07 08:00+03',NULL),
('caece4f1-8e54-8d1e-56c7-7dd1e225f604','7d135216-a78f-412b-9867-ac863bbd3ea6','test','mock://student/21','2026-12-07 08:00+03',NULL),
('6393434d-d351-008f-cec9-d40abf93956f','ed3046eb-621d-cda8-7474-836b6902e59a','test','mock://student/22','2026-12-07 08:00+03',NULL),
('62c838db-d8ba-eb06-976a-ece602885b9b','84171aff-45de-93cd-d5f1-83c61fac0e76','test','mock://student/23','2026-12-07 08:00+03',NULL),
('bde4ac1f-aaba-263c-af0f-5f03f998112b','bfb0ac07-6448-fb4a-8a8e-4dfcc5a802fa','test','mock://student/24','2026-12-07 08:00+03',NULL),
('6e31a992-98f1-eaf7-8de6-8f929258dc83','d3e52e71-c8a0-72be-6650-c5616803dc4a','test','mock://student/25','2026-12-07 08:00+03',NULL),
('9f146bbd-8122-accc-821a-3cfe4c698e72','f20375a1-3689-9bb6-b0f3-3d48a936ea67','test','mock://student/26','2026-12-07 08:00+03',NULL),
('5d2bbc25-84a1-c44b-9808-203d2f65bf8d','58330a8b-ac0e-71b5-d02b-39b492fd304d','test','mock://student/27','2026-12-07 08:00+03',NULL),
('2e67f7ec-9e09-c34b-115e-da5e240249db','054670d1-1eb0-e656-d868-81f109b034bf','test','mock://student/28','2026-12-07 08:00+03',NULL),
('670c596a-82f0-14fb-cfce-24cf55cd5b32','bcae6441-42bf-a873-cdbc-267de3858607','test','mock://student/29','2026-12-07 08:00+03',NULL);
INSERT INTO notification_outbox (id,notification_id,endpoint_id,deduplication_key,scheduled_at,state,attempts,next_attempt_at,sent_at,last_error) VALUES
('02701927-1e7b-8c3d-77dd-86ef8705c5ec','c610c7c9-bf32-fb4b-661c-0f83c40ed098','89976ac7-bcf8-de0e-1478-38fc230ef7a2','c610c7c9-bf32-fb4b-661c-0f83c40ed098','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('73a5b69b-cabc-3d68-f11d-6d5eb80f02fe','7ac0de53-9528-bd2a-cf01-b4af57ee1498','74c7e19f-0a7d-884f-afa3-9c4a112da386','7ac0de53-9528-bd2a-cf01-b4af57ee1498','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('d44aa6e7-7c6e-fd0d-8f0c-12e3bb980ef0','3c82efdd-9efd-2503-95a8-19fad7268076','6b91a431-e886-6285-3838-c86d6abb25c3','3c82efdd-9efd-2503-95a8-19fad7268076','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('07a59218-c425-741b-f9c7-5bb34988562a','ca1a552a-6315-2b8a-d85d-138b6c717241','ef8f41a3-4aad-9a4e-4bae-d0f69562bb9b','ca1a552a-6315-2b8a-d85d-138b6c717241','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('4f58bb96-7c2c-220d-c843-15e33795cd86','b380ebd3-dc5e-e219-a92b-49d37576488f','c1951c07-1f91-5250-b62f-26f643552c38','b380ebd3-dc5e-e219-a92b-49d37576488f','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('0cc40c3b-de40-fab0-7854-d59f2b4481ed','15fa5eaa-5038-fd6a-3fb7-1a5a7bf76d93','6ca99be2-c256-4893-fce8-da2f5c394fb9','15fa5eaa-5038-fd6a-3fb7-1a5a7bf76d93','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('34c51f48-6ced-de9f-7b17-f8640109a7c5','c9c9a90a-facd-b2cf-1b77-61e88e481810','b837fd1c-697c-4b72-605d-bb6480fd25c5','c9c9a90a-facd-b2cf-1b77-61e88e481810','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('b540a9e7-23dc-adc3-a6a7-5aa806966f26','8f839f63-dd08-6148-a00f-98e3049aaee7','2e698648-0b8b-1e66-427c-b17f5128e390','8f839f63-dd08-6148-a00f-98e3049aaee7','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('efc3b0dc-c70c-0567-95f2-8f8bf7dc8b31','f8bbc02a-d7ef-6f82-77c0-941c27915cbf','e29b2a15-2db3-5281-e0f3-98a4511e7656','f8bbc02a-d7ef-6f82-77c0-941c27915cbf','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('41afb0e7-bf1a-df4d-49be-ef4e21693a09','851f3b11-6908-d601-47c2-3c6af1006e60','7d2aca80-7cc0-bee5-3f3e-c24676ba0dcb','851f3b11-6908-d601-47c2-3c6af1006e60','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('60b99ec1-d7dc-942b-25b8-cfb653861799','18e1a7ed-8d1e-622a-e697-0bd776f26471','7a01fbf4-964d-11d8-e539-1b22c332b151','18e1a7ed-8d1e-622a-e697-0bd776f26471','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('6c83cae2-813b-e396-7199-0a9098f3aaa9','790f1ed2-e817-782e-fec8-9fa9236ff744','33b7e2c8-a4c7-03a0-a7d7-3b54b24762d2','790f1ed2-e817-782e-fec8-9fa9236ff744','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('cd4b47d4-d07e-ec25-cdf5-4cff7ea99eee','eeca0393-9923-08d7-141a-ccc7e709bbd6','c6fb6ce3-f9f9-faee-29a4-d64f2cfa279e','eeca0393-9923-08d7-141a-ccc7e709bbd6','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('d734f720-d2f6-d647-727d-d8d8989c3040','9e40dd26-2072-d302-1bf6-42ddbb4fca61','81362f78-5cdd-6a99-c8aa-9be5c010c80b','9e40dd26-2072-d302-1bf6-42ddbb4fca61','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('168b7ca0-f741-8d9c-c7d5-75087e428a77','5b0a24e0-9709-3474-247b-89a28648afb0','975cc693-2474-8eef-65ed-e7ed8da6726b','5b0a24e0-9709-3474-247b-89a28648afb0','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('f3fc5cfe-241d-9569-ab76-5bbda403e2e5','cc464a98-0cb0-6b91-07df-9d676d756b14','0b479ac1-ced8-e8f8-916a-3429467010a9','cc464a98-0cb0-6b91-07df-9d676d756b14','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('3d1660ce-da7d-81a0-7ad9-c200bdbf6abd','86f99a4f-7a85-1829-4f47-12c069005a08','8f243879-685b-c7e2-2fb4-8e76ab188f5e','86f99a4f-7a85-1829-4f47-12c069005a08','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('be9acad2-fc66-30ff-6e00-e6a6da77e610','dd0ac05a-9718-2f63-6094-431c14424707','597f6e68-c732-0026-ce2e-0e18af7e02a2','dd0ac05a-9718-2f63-6094-431c14424707','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('4b15752a-3732-0a27-7c21-428f26e50ec6','4d675c55-64de-cf15-9dd1-e818bbb11991','de5544d1-538f-bc74-7133-0a119affc46b','4d675c55-64de-cf15-9dd1-e818bbb11991','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('53461cd1-a74e-77e1-dfce-3d874b5b4f32','065d0589-0303-4ae2-0af8-77cc9c6cfd11','39c0497b-621e-634c-7aa8-6574962a909d','065d0589-0303-4ae2-0af8-77cc9c6cfd11','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('a01d07a0-034a-a50b-c132-a67666bfde29','b6cdb232-6aef-1b8e-95fd-32588cfe6db7','b63777cc-4bec-4644-af97-58f43b9de215','b6cdb232-6aef-1b8e-95fd-32588cfe6db7','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('caaa4721-a6fd-3e6e-5add-1fe7ee99fc97','d92c8924-dc4a-9298-48c9-a72c10c2516d','caece4f1-8e54-8d1e-56c7-7dd1e225f604','d92c8924-dc4a-9298-48c9-a72c10c2516d','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('feaf1fdf-5cc8-c5e9-357e-a8f2dc1f9ea0','f8f930a8-8ed1-b426-fdd2-ab409c68c5d7','6393434d-d351-008f-cec9-d40abf93956f','f8f930a8-8ed1-b426-fdd2-ab409c68c5d7','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('274379d9-6c58-952a-8fc0-c8eb62c62d4a','504a0b4c-d03d-df3d-9ef9-5ffaa46bb4df','62c838db-d8ba-eb06-976a-ece602885b9b','504a0b4c-d03d-df3d-9ef9-5ffaa46bb4df','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('44b99393-ad62-7888-399c-b0a40d722410','b74b7ab8-4780-82a1-9fce-f840b1b214c3','bde4ac1f-aaba-263c-af0f-5f03f998112b','b74b7ab8-4780-82a1-9fce-f840b1b214c3','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('b9d9d50d-7ef5-4c4f-ffda-9a05e8c98602','2caf2858-fc43-49f6-549e-d166bc3b4772','6e31a992-98f1-eaf7-8de6-8f929258dc83','2caf2858-fc43-49f6-549e-d166bc3b4772','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('7d4edf94-9388-f844-3479-a2753ad63b83','06a8474f-bfa5-a79e-65ca-7dadf022e63c','9f146bbd-8122-accc-821a-3cfe4c698e72','06a8474f-bfa5-a79e-65ca-7dadf022e63c','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('c6cda67b-0531-78d0-bfe7-d50c044cc74d','9be3f0f0-0564-c2c7-8fed-97cb0a22d83f','5d2bbc25-84a1-c44b-9808-203d2f65bf8d','9be3f0f0-0564-c2c7-8fed-97cb0a22d83f','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('007f3d91-836f-4280-3a74-1a0b5632e2a4','23556201-3d0a-25ae-8c3b-66a3c9a027c5','2e67f7ec-9e09-c34b-115e-da5e240249db','23556201-3d0a-25ae-8c3b-66a3c9a027c5','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('4f4fb338-b1b5-6aca-ee5e-b2c1c90b1e18','1bd8e162-efdb-15a6-a683-570efeb1cad5','670c596a-82f0-14fb-cfce-24cf55cd5b32','1bd8e162-efdb-15a6-a683-570efeb1cad5','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('4c065697-2826-0a13-84ce-b06e7dbbddf0','a6e49044-b84d-b6ab-c0ac-23d177e7a36d','89976ac7-bcf8-de0e-1478-38fc230ef7a2','a6e49044-b84d-b6ab-c0ac-23d177e7a36d','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('10569208-04d9-1192-1412-e1adabe096bf','cbea9c2d-a473-f674-0e7b-41bbf4a7efee','74c7e19f-0a7d-884f-afa3-9c4a112da386','cbea9c2d-a473-f674-0e7b-41bbf4a7efee','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('aad45407-6de9-0314-8aec-8c7a8b0705d5','7efd3d21-a631-73e1-243e-edaa675b5f2c','6b91a431-e886-6285-3838-c86d6abb25c3','7efd3d21-a631-73e1-243e-edaa675b5f2c','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('1c92b197-f040-8ab8-f7e9-0a21db637efb','a0a052d6-0732-e8e9-4d82-6325f63a286f','ef8f41a3-4aad-9a4e-4bae-d0f69562bb9b','a0a052d6-0732-e8e9-4d82-6325f63a286f','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('a2d33dfd-7a65-b78a-8161-3d499a6300df','2f1abe40-22b2-fedc-5bf3-69d168c97c79','c1951c07-1f91-5250-b62f-26f643552c38','2f1abe40-22b2-fedc-5bf3-69d168c97c79','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('7fac496d-44db-d6e5-583e-2b24e33ffb9d','cefefec2-6c6d-ca76-8216-88dc7faf74fb','6ca99be2-c256-4893-fce8-da2f5c394fb9','cefefec2-6c6d-ca76-8216-88dc7faf74fb','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('3e39ac30-f23a-9303-4cd8-552ce003d90f','3f68f9c5-8473-875a-e44f-be800fb4bd9b','b837fd1c-697c-4b72-605d-bb6480fd25c5','3f68f9c5-8473-875a-e44f-be800fb4bd9b','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('01dd186d-d128-c3cf-04bb-36a10216bd2e','d42d07a5-b4ae-045c-dd9c-b85c13619b9c','2e698648-0b8b-1e66-427c-b17f5128e390','d42d07a5-b4ae-045c-dd9c-b85c13619b9c','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('a706ecbb-5e5b-c93f-9125-e3fddc5cde85','9a6b849b-adad-6ead-c48b-525a604b6af4','e29b2a15-2db3-5281-e0f3-98a4511e7656','9a6b849b-adad-6ead-c48b-525a604b6af4','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('f4556af3-c992-9a34-4709-bbcdfae7edd8','ba7a8186-4f9b-f807-ae6a-9dc3a5fd9949','7d2aca80-7cc0-bee5-3f3e-c24676ba0dcb','ba7a8186-4f9b-f807-ae6a-9dc3a5fd9949','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('98ca6d5b-aeb9-4ae6-7ec4-ac3523f8a438','0334892e-a5a2-4b2d-3802-5fd808ec8966','7a01fbf4-964d-11d8-e539-1b22c332b151','0334892e-a5a2-4b2d-3802-5fd808ec8966','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('505a399e-c822-8284-1a89-4cab333ed25a','4fe05f0d-12a2-51c8-fd7c-732071ae744c','33b7e2c8-a4c7-03a0-a7d7-3b54b24762d2','4fe05f0d-12a2-51c8-fd7c-732071ae744c','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('853e14e9-7a05-598b-a2b4-165c18744179','b83e7ce9-5aa7-3ad7-d343-67d562d3106e','c6fb6ce3-f9f9-faee-29a4-d64f2cfa279e','b83e7ce9-5aa7-3ad7-d343-67d562d3106e','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('a09ddd50-d462-ac42-576a-ce5e05ee6d29','5f6893cf-b686-77b9-bd65-dffa1b62f063','81362f78-5cdd-6a99-c8aa-9be5c010c80b','5f6893cf-b686-77b9-bd65-dffa1b62f063','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('15172b73-d334-aac1-417f-2f3fee312241','ab973a7d-5611-8b2f-4436-2a29da5acb68','975cc693-2474-8eef-65ed-e7ed8da6726b','ab973a7d-5611-8b2f-4436-2a29da5acb68','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('89bc7d00-2592-5969-2b53-b3eeb90ee764','53653a32-f13d-2930-31a6-41db565c3fe1','0b479ac1-ced8-e8f8-916a-3429467010a9','53653a32-f13d-2930-31a6-41db565c3fe1','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('50dd2e3b-504f-dd67-5b07-6f43bfc1cb1c','87140567-657c-8e8e-11a0-6f8cc242375f','8f243879-685b-c7e2-2fb4-8e76ab188f5e','87140567-657c-8e8e-11a0-6f8cc242375f','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('b6ee0aab-ee28-9dff-1d76-60e0c42e72db','a0027a74-dd8f-5312-6d4e-44f18df59e7b','597f6e68-c732-0026-ce2e-0e18af7e02a2','a0027a74-dd8f-5312-6d4e-44f18df59e7b','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('8d3fdf7f-bcbe-3a8b-d89f-5f3ff8c6a42b','ee7b2733-02d6-f853-c65c-5d6050fad304','de5544d1-538f-bc74-7133-0a119affc46b','ee7b2733-02d6-f853-c65c-5d6050fad304','2026-12-14 08:00+03','test',0,NULL,NULL,NULL),
('49920f58-0cc9-c557-e3bc-65680da1b359','016213b9-d9ac-07a8-b996-2100a6d6bc27','39c0497b-621e-634c-7aa8-6574962a909d','016213b9-d9ac-07a8-b996-2100a6d6bc27','2026-12-14 08:00+03','test',0,NULL,NULL,NULL);
ALTER TABLE lesson_versions ENABLE TRIGGER draft_only;
ALTER TABLE event_bookings ENABLE TRIGGER reserve;
UPDATE schedule_versions SET snapshot=directory_snapshot() WHERE status IN ('published','archived');
SELECT verify_fixture('demo');
COMMIT;
