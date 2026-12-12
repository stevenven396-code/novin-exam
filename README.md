# NOVIN EXAM

PWA examination portal for Novin Language Institute. Built with React, TypeScript, Vite and Supabase.

## Publish on GitHub Pages

1. Open **Settings → Pages** and set **Build and deployment → Source** to **GitHub Actions**.
2. Optionally add these repository Actions secrets for a fully connected app:
   - `VITE_SUPABASE_URL` — the Project URL from Supabase → Project Settings → API.
   - `VITE_SUPABASE_ANON_KEY` — the publishable/anon key from the same page.
3. Push to `main` or manually run **Actions → Build and deploy NOVIN EXAM → Run workflow**.

The workflow builds and deploys the frontend even when Supabase credentials have not yet been added. In that case, the live page displays the first-time configuration screen; authentication and exam workflows remain unavailable until Supabase is configured.

The published URL is `https://stevenven396-code.github.io/novin-exam/`.

## Supabase setup

1. Create a Supabase project.
2. Run `supabase/migrations/001_initial.sql` in the Supabase SQL Editor.
3. Create the teacher Auth account and matching teacher profile:

```sql
insert into public.profiles (id, role, display_name)
values ('TEACHER_AUTH_USER_UUID', 'teacher', 'Novin Administrator');
```

4. Deploy the student-creation Edge Function from `supabase/functions/create-student/index.ts` using the Supabase CLI.
5. Add the Supabase Project URL and publishable/anon key as GitHub Actions repository secrets named `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`.
6. Add the deployed site's URL to Supabase Auth's allowed site URL configuration as appropriate.

Keep the Supabase service-role key inside Supabase only. Never put it in GitHub or frontend environment variables.

## Local development

```bash
npm install
cp .env.example .env
# Set VITE_SUPABASE_URL and VITE_SUPABASE_ANON_KEY in .env
npm run dev
```

## Security note

This is a browser-based PWA, not a native lockdown browser. It cannot guarantee prevention of screenshots, operating-system app switching, external AI use, or use of another device. Do not use for high-stakes exams until the Supabase policies, server functions, recovery behavior and complete student/teacher workflows have been independently tested.


## Teacher ID login

Teacher accounts sign in with a unique teacher ID and their existing Supabase Auth password/PIN. The ID is only an identifier; the PIN is verified by Supabase Auth.

For an existing teacher profile, assign an ID in the Supabase SQL Editor:

```sql
update public.profiles
set teacher_code = 'NV-TEACHER-01'
where id = 'TEACHER_AUTH_USER_UUID' and role = 'teacher';
```

Deploy the `teacher-login` Edge Function as well as `create-student`. The function resolves the teacher ID server-side and never exposes the teacher email to the browser.
