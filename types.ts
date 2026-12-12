export type Level = 'A1'|'A2'|'B1'|'B2';
export type SectionType = 'reading'|'writing'|'read_aloud'|'vocabulary'|'grammar'|'listening';
export type Profile = { id:string; role:'teacher'|'student'; display_name:string; student_code:string|null; level:Level|null };
export type Exam = { id:string; title:string; level:Level; instructions:string; status:'draft'|'published'|'archived'; created_at:string; published_at?:string|null };
export type Section = { id:string; exam_id:string; section_type:SectionType; title:string; position:number; duration_seconds:number; content:{prompt?:string; blocks?:string[]}; file_path?:string|null; enabled:boolean };
