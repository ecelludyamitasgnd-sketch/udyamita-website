# Udyamita Website: Project Plan

Website for Udyamita, The Entrepreneurship Cell, SGND Khalsa College.
It has a public site, a member dashboard and a core admin panel, replacing the Excel Master Tracker.

This file is the source of truth for the project.

---

## 1. Goals

1. A public website (About, Events, EnVision magazine, ArthSaathi, Udyamita Times, Join Us).
2. A login-protected dashboard so the team can use the Master Tracker online.
3. Strict role-based access. Budget and team data are visible to Core only.
4. Zero running cost at the start (Render static site + Supabase free tier).
5. A custom domain can be attached later with no code change.

## 2. Tech stack

| Layer | Choice | Notes |
|---|---|---|
| Frontend | Plain HTML, CSS, JavaScript (ES modules). No build step | Static files only |
| Hosting | Render Static Site | Auto-deploy from the `main` branch |
| Backend | Supabase (Postgres, Auth, Storage) | Free tier |
| Supabase client | `@supabase/supabase-js` v2, loaded from jsDelivr with a pinned version | |
| Code | GitHub | Branch plus PR workflow |

Decision: no server of our own. Render free web services sleep, and static sites do not.
All data access goes browser -> Supabase directly, protected by RLS.

## 3. Roles and permissions

| Role | Who | Access |
|---|---|---|
| `public` | Anyone, not logged in | Public pages and events marked public |
| `pending` | Signed up, not yet approved | Sees only an "Approval pending" screen |
| `member` | Approved society members | Own tasks (update status), content calendar (read), media (download), team directory (name and role only) |
| `head` | Department heads | Member access plus edit tasks/content of their own department and assign tasks to their department's members |
| `core` | Core team | Full edit on everything, Budget, approve users, change roles |

If heads are not wanted, remove `head`. Nothing else changes.

## 4. Pages and routes

Public:
- `/` Home (hero, stats, upcoming events, magazine, ArthSaathi, Udyamita Times, join form)
- `/about`
- `/events` and `/events/:id`
- `/magazine` (EnVision Vol 1 Issue 1, PDF or flipbook link)
- `/arthsaathi`
- `/times` (Udyamita Times newspaper posts)
- `/join` (contact / join form)
- `/login`, `/signup`, `/pending`

Member (`/dashboard`):
- My Tasks, Content Calendar (read only), Media Library, Team Directory

Core (`/admin`, plus Head views limited by department):
- Overview, Tasks, Events, Content Calendar, Media, Budget (core only), Team Management (approve, roles, remove)

## 5. Folder structure

```
/
├── index.html
├── about.html
├── events.html
├── magazine.html
├── arthsaathi.html
├── times.html
├── join.html
├── login.html
├── signup.html
├── pending.html
├── dashboard/
│   ├── index.html
│   ├── tasks.html
│   ├── calendar.html
│   ├── media.html
│   └── team.html
├── admin/
│   ├── index.html
│   ├── tasks.html
│   ├── events.html
│   ├── calendar.html
│   ├── media.html
│   ├── budget.html
│   └── team.html
├── assets/
│   ├── css/    (tokens.css, base.css, components.css)
│   ├── js/     (supabaseClient.js, auth.js, guard.js, ui.js, pages/*.js)
│   └── img/
├── supabase/
│   ├── schema.sql
│   ├── policies.sql
│   └── seed.sql        (dummy data only)
├── PLAN.md
├── README.md
└── .gitignore
```

## 6. Design system

- Colors (CSS variables in `tokens.css`): navy `#0F1B3D`, gold `#F5A623`, off-white `#FAF8F3`. All colors come from variables so a rebrand is one file.
- Fonts: Poppins (headings), Inter (body) via Google Fonts, with fallback stacks.
- Mobile first. Light and dark mode via `prefers-color-scheme`.
- Dashboard: sidebar on desktop, bottom bar on phone. Tables become cards on small screens.
- Status badges: Pending (yellow), In Progress (blue), Done (green).
- States: skeleton loaders, clear error messages, empty states.
- Accessibility: semantic HTML, alt text, visible focus, contrast AA.

## 7. Database schema

All tables have `id uuid primary key default gen_random_uuid()` and `created_at timestamptz default now()`.

```sql
create type app_role as enum ('pending','member','head','core');
create type task_status as enum ('pending','in_progress','done');

create table profiles (
  id uuid primary key references auth.users on delete cascade,
  full_name text not null,
  email text not null,
  role app_role not null default 'pending',
  department text,
  created_at timestamptz default now()
);

create table events (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  event_date timestamptz not null,
  venue text,
  poster_url text,
  is_public boolean not null default false,
  created_by uuid references profiles(id),
  created_at timestamptz default now()
);

create table tasks (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  assigned_to uuid references profiles(id),
  department text,
  deadline date,
  status task_status not null default 'pending',
  created_by uuid references profiles(id),
  created_at timestamptz default now()
);

create table content_calendar (
  id uuid primary key default gen_random_uuid(),
  post_date date not null,
  platform text not null,
  topic text not null,
  owner uuid references profiles(id),
  department text,
  status task_status not null default 'pending',
  created_at timestamptz default now()
);

create table media (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  folder text,
  file_path text,       -- Supabase Storage path, or
  external_url text,    -- Google Drive link for big files
  uploaded_by uuid references profiles(id),
  created_at timestamptz default now()
);

create table budget (
  id uuid primary key default gen_random_uuid(),
  item text not null,
  category text,
  amount numeric(12,2) not null check (amount >= 0),
  kind text not null check (kind in ('income','expense')),
  entry_date date not null,
  created_at timestamptz default now()
);

create table join_requests (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  email text not null,
  message text,
  created_at timestamptz default now()
);
```

Helper functions (security definer, `set search_path = public`):
- `current_role()` returns the caller's role
- `current_department()` returns the caller's department

A trigger on `auth.users` inserts a `profiles` row with role `pending` on signup.

## 8. Row Level Security (non-negotiable)

RLS is enabled on every table. No table is ever left without policies.

| Table | Rules |
|---|---|
| `profiles` | User reads own row. member/head/core read name, role, department of others (directory). Only core can update `role` and `department`. Users cannot change their own role. |
| `events` | Anyone (anon) reads where `is_public = true`. member+ read all. head/core write. |
| `tasks` | member reads and updates `status` on own tasks only. head reads and writes tasks of their department. core all. |
| `content_calendar` | member+ read. head writes own department. core all. |
| `media` | member+ read. head/core write. |
| `budget` | core only, for select, insert, update and delete. |
| `join_requests` | anon can insert only (with length limits). core reads. |

Privilege escalation is the biggest risk: a user must never be able to update their own `role`.
Use a column-level check or a trigger that blocks `role` changes unless the caller is core.

## 9. Auth flow

1. Signup (email + password, optional Google).
2. Row created in `profiles` with role `pending`.
3. `pending` users are redirected to `/pending`.
4. Core approves in `/admin/team` and sets the role and department.
5. A route guard (`guard.js`) checks role on every protected page, but the real protection is RLS. The guard is only for UX.

## 10. Security rules

- Only the Supabase `anon` key and project URL are allowed in frontend code.
- The `service_role` key must NEVER appear in the repo, frontend, or commits.
- No real budget, member or phone data in the repo. `seed.sql` has dummy data only.
- Never use `innerHTML` with user-provided data. Use `textContent` or sanitize.
- Validate inputs on the client and with DB constraints (length, check, not null).
- Storage buckets: `posters` public read, `media` private (signed URLs).
- Join form: basic spam protection (honeypot field, length limits).
- Add security headers via `render.yaml` (X-Content-Type-Options, Referrer-Policy, a CSP).

## 11. Hosting and environment

Render Static Site:
- Build command: none (empty)
- Publish directory: `.`
- Auto-deploy: on push to `main`

Supabase config lives in `assets/js/supabaseClient.js` (URL and anon key only, which are safe to be public).
Supabase Auth settings: Site URL set to the Render URL, and later the custom domain. Add both to the redirect allow list.

Free tier notes:
- Supabase pauses projects after about a week of inactivity. Plan a keep-alive (a scheduled GitHub Action pinging a public endpoint) if the team does not use it daily.
- Storage is limited. Large reels go to Google Drive via `external_url`.

Custom domain (later): add in Render, Settings, Custom Domains; set the DNS records Render shows; update Supabase Auth URLs. No code change.

## 12. Git workflow

- `main` is protected: deploys to production. No direct pushes.
- Work on branches: `feat/...`, `fix/...`, `chore/...`.
- Every change goes through a PR. Merge only after review comments are resolved.
- Small PRs: one feature per PR.
- Commit style: `feat: add events page`, `fix: block role self-update`.

## 13. Review checklist

Reviewers must flag, in order of priority:
1. Any secret or `service_role` key in code (blocker).
2. Missing or weak RLS policy, or a table without RLS (blocker).
3. Any path that lets a user change their own role (blocker).
4. Budget or team data reachable by non-core roles (blocker).
5. XSS risks (`innerHTML`, unsanitized user input).
6. Missing error and loading states, missing alt text, mobile layout issues.
7. Hardcoded colors or fonts instead of CSS variables.
8. Code duplication and unclear naming.

## 14. Build phases

| Phase | Scope | Done when |
|---|---|---|
| 1 | Public website, design system, all public pages, Render deploy | Live on `*.onrender.com`, mobile and desktop OK |
| 2 | Supabase project, schema, RLS, signup/login, pending flow, role guard | A new user stays pending until core approves |
| 3 | Dashboard: tasks, events, content calendar. Import Excel data via CSV | Team can use tasks and calendar online |
| 4 | Media library, budget (core only), team management | Budget is invisible to non-core, confirmed by testing with each role |
| 5 | Custom domain, keep-alive, final QA, onboarding the team | Team onboarded, domain live |


## 15. Testing checklist (every phase)

- Test every page as: anonymous, pending, member, head, core.
- Try to read `budget` as member via the browser console (must fail).
- Try to update own `role` (must fail).
- Check phone width 360px, tablet, desktop.
- Check that logout clears the session.
- Check empty states and error states (turn off network).

## 16. Data migration from Master Tracker

1. Export each Excel tab to CSV (Events, Tasks, Content Calendar, Team, Budget).
2. Clean column names to match the schema.
3. Import via Supabase Table Editor, or `\copy`.
4. Verify counts match the Excel sheet.
5. Do not commit these CSV files to GitHub.

## 17. Open decisions

- Keep the `head` role or not.
- Final logo and brand colors (defaults used until supplied).
- Magazine format: PDF link or flipbook.
- Google login: yes or no.

---

## 18. Content Studio (separate panel for public content)

Public website content is managed from its own panel at `/studio`, separate from `/admin`.

- `/admin` = operations: tasks, budget, team, roles (core only).
- `/studio` = publishing: everything that appears on the public site.

### 18.1 Roles

New role `editor` is added to `app_role`. Editors can publish public content but cannot see Budget, Team Management or tasks of other people.

| Role | Studio access |
|---|---|
| `core` | Everything, including publishing and deleting |
| `editor` | Create and edit all content, submit for review, publish (or only submit, see open decision) |
| `head` | No Studio access unless decided otherwise |
| `member`, `pending`, `public` | None |

### 18.2 Modules

| Module | What it manages | Public page |
|---|---|---|
| Events | title, date, venue, poster, registration link, gallery, past or upcoming | `/events` |
| Magazine | issues (cover, volume, issue no., PDF or flipbook link, description) | `/magazine` |
| Udyamita Times | newspaper posts (images, caption, date, series) | `/times` |
| Newsletter | archive of issues (title, body, date, link) and subscriber list | `/newsletter` |
| News and Announcements | short updates, shown on Home | `/`, `/news` |
| Pages | About, ArthSaathi, Join Us text blocks | `/about`, `/arthsaathi` |
| Gallery | photos by event or album | `/gallery` |
| Site Settings | home stats, tagline, social links, contact email | everywhere |

### 18.3 Publishing workflow

Every content item has a `status`: `draft`, `in_review`, `published`, `archived`.
- Public site shows only `published` items whose `publish_at` is in the past (or null).
- Scheduled publishing: set `publish_at` in the future.
- Preview: Studio can open any draft in a preview page (logged-in only).
- Each item has a unique `slug`, a cover image, and an `updated_by` and `updated_at`.

### 18.4 Editor rules

- Body text is written as Markdown with a live preview (no raw HTML).
- Render with a pinned `marked` and sanitize with a pinned `DOMPurify` before inserting into the page.
- Never insert user content with `innerHTML` without sanitizing.
- Images upload to the `public-media` Supabase bucket (public read, editor/core write). Max size and type check (jpg, png, webp) on upload.
- PDFs and videos that are large are stored on Google Drive and saved as `external_url`.
- Newsletter sending is out of scope for the free tier: archive and subscriber list live here, and sending can be done via Substack or exported emails.

### 18.5 Schema additions

```sql
alter type app_role add value if not exists 'editor';
create type content_status as enum ('draft','in_review','published','archived');

-- events: add columns
alter table events
  add column slug text unique,
  add column status content_status not null default 'draft',
  add column publish_at timestamptz,
  add column registration_url text,
  add column updated_by uuid references profiles(id),
  add column updated_at timestamptz default now();
-- is_public is replaced by status = 'published'

create table magazines (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  slug text unique not null,
  volume int, issue_no int,
  description text,
  cover_url text,
  pdf_url text,
  status content_status not null default 'draft',
  publish_at timestamptz,
  updated_by uuid references profiles(id),
  updated_at timestamptz default now(),
  created_at timestamptz default now()
);

create table times_posts (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  slug text unique not null,
  series text,
  caption text,
  image_urls text[] not null default '{}',
  status content_status not null default 'draft',
  publish_at timestamptz,
  updated_by uuid references profiles(id),
  updated_at timestamptz default now(),
  created_at timestamptz default now()
);

create table newsletters (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  slug text unique not null,
  body_md text,
  external_url text,
  status content_status not null default 'draft',
  publish_at timestamptz,
  updated_by uuid references profiles(id),
  updated_at timestamptz default now(),
  created_at timestamptz default now()
);

create table newsletter_subscribers (
  id uuid primary key default gen_random_uuid(),
  email text unique not null check (length(email) <= 254),
  created_at timestamptz default now()
);

create table announcements (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body_md text,
  link_url text,
  status content_status not null default 'draft',
  publish_at timestamptz,
  updated_by uuid references profiles(id),
  created_at timestamptz default now()
);

create table pages (
  key text primary key,           -- 'about', 'arthsaathi', ...
  title text not null,
  body_md text,
  status content_status not null default 'draft',
  updated_by uuid references profiles(id),
  updated_at timestamptz default now()
);

create table gallery_items (
  id uuid primary key default gen_random_uuid(),
  album text,
  image_url text not null,
  caption text,
  event_id uuid references events(id),
  status content_status not null default 'draft',
  created_at timestamptz default now()
);

create table site_settings (
  key text primary key,           -- 'home_stats', 'tagline', 'instagram_url', ...
  value jsonb not null,
  updated_by uuid references profiles(id),
  updated_at timestamptz default now()
);
```

### 18.6 RLS for Studio tables

Applies to events, magazines, times_posts, newsletters, announcements, pages, gallery_items:
- `anon` and logged-in users: SELECT only where `status = 'published'` and (`publish_at is null` or `publish_at <= now()`).
- `editor` and `core`: SELECT all, INSERT, UPDATE.
- DELETE: `core` only (editors archive instead).
- If editors may not publish directly: a policy or trigger blocks `editor` from setting `status = 'published'`.

Other tables:
- `site_settings`: anon SELECT, `editor` and `core` write.
- `newsletter_subscribers`: anon INSERT only (with the email check), `core` SELECT and DELETE, never readable by editors or the public.
- `public-media` storage bucket: public read, `editor` and `core` write.

### 18.7 Studio routes and files

```
/studio/index.html          (overview: drafts, in review, scheduled)
/studio/events.html
/studio/magazine.html
/studio/times.html
/studio/newsletter.html
/studio/news.html
/studio/pages.html
/studio/gallery.html
/studio/settings.html
/studio/preview.html        (draft preview)
assets/js/studio/*.js       (list, form, markdown editor, uploader)
```

Studio pages load the role guard allowing only `editor` and `core`.

### 18.8 Build phase

Studio is built as Phase 3b, right after Phase 2 (auth and roles), because the public pages should read from these tables.
Phase 1 public pages are built with sample content in the same shape, so switching to the database later is only a data-loading change.

### 18.9 Review checklist for Studio

- Any path where non-published content can be read by anon (blocker).
- Any path where an editor can read subscribers, budget or team data (blocker).
- Unsanitized Markdown or HTML rendering (blocker).
- Upload code without type and size checks.
- Missing slug uniqueness handling and error states in forms.

### 18.10 Open decisions (Studio)

- Can `editor` publish directly, or only submit for review so core approves.
- Do heads get Studio access for their own department's events.
- Newsletter: archive only, or also collect subscribers on the site.
