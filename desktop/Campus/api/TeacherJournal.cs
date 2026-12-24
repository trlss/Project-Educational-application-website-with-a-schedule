using Campus;

internal sealed partial class CollegeStore
{
    internal sealed record JournalStudent(Guid StudentId, string Name, string? Grade,
        string GradeComment, string? Attendance, string AttendanceComment);

    void RequireTeacher()
    {
        if (!Teacher) throw Denied();
    }

    List<JournalStudent> LessonStudents(Guid lessonId)
    {
        return Rows<JournalStudent>("""
            select distinct u.id "studentId",u.display_name name,
                case g.value when 'зачёт' then 'Зачёт' when 'незачёт' then 'Незачёт' else g.value end grade,
                coalesce(g.comment,'') "gradeComment",
                case a.status when 'present' then 'Пришёл' when 'late' then 'Опоздал'
                    when 'absent' then 'Не пришёл' when 'excused' then 'Уважительная' end attendance,
                coalesce(a.note,'') "attendanceComment"
            from live l join enrollments e on e.group_id=l.group_id
                and e.valid_from<=l.day and (e.valid_to is null or e.valid_to>l.day)
                and (l.subgroup_id is null or l.subgroup_id=e.subgroup_id)
            join users u on u.id=e.student_id
            left join lesson_records r on r.lesson_id=l.lesson_id
            left join attendance a on a.lesson_record_id=r.id and a.student_id=u.id
            left join lateral (
                select value,comment from grades
                where lesson_record_id=r.id and student_id=u.id
                    and assessment_id is null and assignment_id is null
                order by graded_at desc,id limit 1
            ) g on true
            where l.lesson_id=$1 and l.teacher_id=$2 and l.status<>'cancelled'
            order by name,u.id
            """, lessonId, User.Id);
    }

    public List<JournalStudent> TeacherJournal(Guid lessonId)
    {
        RequireTeacher();
        if (Scalar("""
            select 1 from live where lesson_id=$1 and teacher_id=$2 and status<>'cancelled'
            """, lessonId, User.Id) is null) throw Missing();
        return LessonStudents(lessonId);
    }

    public void SetTeacherMark(Guid lessonId, Guid studentId, string? value, string? comment, bool attendance)
    {
        RequireTeacher();
        var note = comment?.Trim() ?? "";
        if (note.Length > 2000) throw Invalid();
        var status = attendance ? value switch
        {
            "Пришёл" => "present",
            "Опоздал" => "late",
            "Не пришёл" => "absent",
            "Уважительная" => "excused",
            "—" => "",
            _ => throw Invalid()
        } : value is "2" or "3" or "4" or "5" or "Зачёт" or "Незачёт" or "—"
            ? value.ToLowerInvariant() : throw Invalid();

        if (Scalar("""
            select 1 from live where lesson_id=$1 and teacher_id=$2 and status<>'cancelled'
            """, lessonId, User.Id) is null) throw Missing();
        if (Scalar("select 1 from live where lesson_id=$1 and begins<=now()", lessonId) is null)
            throw Conflict();
        if (!LessonStudents(lessonId).Any(s => s.StudentId == studentId)) throw Missing();

        var record = Scalar("select id from lesson_records where lesson_id=$1", lessonId);
        if (record is null && value == "—") return;
        record ??= Scalar("""
            insert into lesson_records(lesson_id,version_id,actual_teacher_id,actual_subject_id,
                actual_hours,topic,conducted_at,recorded_by_id)
            select lesson_id,version_id,teacher_id,subject_id,academic_hours,subject,finishes,$1
            from live where lesson_id=$2 returning id
            """, User.Id, lessonId) ?? throw Conflict();

        if (attendance)
        {
            if (value == "—")
                Execute("delete from attendance where lesson_record_id=$1 and student_id=$2", record, studentId);
            else
                Execute("""
                    insert into attendance(lesson_record_id,student_id,status,note,marked_by_id)
                    values($1,$2,$3,$4,$5)
                    on conflict(lesson_record_id,student_id) do update
                    set status=excluded.status,note=excluded.note,marked_by_id=excluded.marked_by_id
                    where (attendance.status,attendance.note) is distinct from (excluded.status,excluded.note)
                    """, record, studentId, status, note, User.Id);
        }
        else SetLessonGrade(record, studentId, status, note);
    }

    void SetLessonGrade(object record, object studentId, string status, string note)
    {
        var ids = Rows<System.Text.Json.JsonElement>("""
            select id from grades where lesson_record_id=$1 and student_id=$2
                and assessment_id is null and assignment_id is null
            limit 2
            """, record, studentId);
        if (ids.Count > 1) throw Conflict();
        if (ids.Count == 1)
        {
            var id = ids[0].GetProperty("id").GetGuid();
            if (status == "—") Execute("delete from grades where id=$1", id);
            else Execute("""
                update grades set value=$1,comment=$2,graded_by_id=$3,graded_at=now()
                where id=$4 and (value,coalesce(comment,'')) is distinct from ($1,$2)
                """, status, note, User.Id, id);
        }
        else if (status != "—")
            Execute("""
                insert into grades(lesson_record_id,student_id,value,category,comment,graded_by_id,graded_at)
                values($1,$2,$3,'practice',$4,$5,now())
                """, record, studentId, status, note, User.Id);
    }

    public Assignment CreateTeacherAssignment(string? group, string? subject, string? title, string? details,
        DateTimeOffset dueAt, int maxPoints, bool notifyGroup, Guid? attachmentKey, string? attachmentName)
    {
        RequireTeacher();
        group = group?.Trim() ?? "";
        subject = subject?.Trim() ?? "";
        title = title?.Trim() ?? "";
        details = details?.Trim() ?? "";
        attachmentName = attachmentName?.Trim() ?? "";
        if (group.Length is < 1 or > 120 || subject.Length is < 1 or > 200 || title.Length is < 1 or > 200 ||
            details.Length is < 1 or > 50000 || attachmentName.Length > 255 ||
            (attachmentKey is null) != (attachmentName.Length == 0)) throw Invalid();
        if (Scalar("""
            select 1 from live where teacher_id=$1 and group_code=$2 and subject=$3 and status<>'cancelled' limit 1
            """, User.Id, group, subject) is null) throw Denied();
        var id = Guid.NewGuid();
        var assignment = new Assignment(group, User.Name, title, dueAt.ToOffset(TimeSpan.FromHours(3)).DateTime,
            details, subject, maxPoints, id.ToString(), attachmentName, attachmentKey?.ToString("N") ?? "", notifyGroup);
        SaveAssignment(assignment, id);
        return assignment;
    }
}
