# NOVIN EXAM

PWA examination portal for Novin Language Institute. Built with React, TypeScript, Vite and Supabase.

## Publish on GitHub Pages

1. Upload the contents of this project folder to the root of `stevenven396-code/novin-exam` on the `main` branch.
2. In the repository, open **Settings → Secrets and variables → Actions → New repository secret** and add:
   - `VITE_SUPABASE_URL` — the Project URL from Supabase → Project Settings → API.
   - `VITE_SUPABASE_ANON_KEY` — the publishable/anon key from the same page.
3. Open **Settings → Pages** and set **Build and deployment → Source** to **GitHub Actions**.
4. Open the **Actions** tab. The `Build and deploy NOVIN EXAM` workflow should run automatically. When it succeeds, the site will be at `https://stevenven396-code.github.io/novin-exam/`.

The workflow runs `npm install` because this source bundle does not include a package lock file. Future commits to `main` trigger a new deployment.

## Supabase setup is still required

Before the app can authenticate students or teachers:

1. Create a Supabase project.
2. Run `supabase/migrations/001_initial.sql` in the Supabase SQL Editor.
3. Create the teacher Auth account and matching teacher profile as described below.
4. Deploy the `create-student` Edge Function using the Supabase CLI. Keep the service-role key inside Supabase only; never add it to GitHub or frontend variables.
5. Add the deployed site's URL to Supabase Auth's allowed redirect/site URL configuration as appropriate.

Create the teacher profile after creating the teacher user in Supabase Auth:

```sql
insert into public.profiles (id, role, display_name)
values ('TEACHER_AUTH_USER_UUID', 'teacher', 'Novin Administrator');
```

## Local development

```bash
npm install
cp .env.example .env
# Set VITE_SUPABASE_URL and VITE_SUPABASE_ANON_KEY in .env
npm run dev
```

## Security note

This is a browser-based PWA, not a native lockdown browser. It cannot guarantee prevention of screenshots, operating-system app switching, external AI use, or use of another device. Do not use for high-stakes exams until the Supabase policies, server functions, recovery behavior and complete student/teacher workflows have been independently tested.
