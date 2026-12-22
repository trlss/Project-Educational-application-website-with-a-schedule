BEGIN;
SET LOCAL search_path=campus,pg_catalog;
ALTER TABLE api_files ADD COLUMN IF NOT EXISTS file_name text NOT NULL DEFAULT '';
ALTER TABLE assignment_submissions
    ADD COLUMN IF NOT EXISTS attachment_id uuid REFERENCES api_files(id);
CREATE INDEX IF NOT EXISTS api_submission_attachment ON assignment_submissions(attachment_id)
    WHERE attachment_id IS NOT NULL;
COMMIT;
