-- Run in Supabase SQL Editor. Read before running. RLS is enabled on every table.
create type app_role as enum ('pending','member','head','core','editor');
create type task_status as enum ('pending','in_progress','done');
create type content_status as enum ('draft','in_review','published','archived');

create table profiles(id uuid primary key references auth.users on delete cascade,full_name text,email text,
  role app_role not null default 'pending',department text,created_at timestamptz default now());
create table events(id uuid primary key default gen_random_uuid(),title text not null,description text,event_date timestamptz not null,
  venue text,poster_url text,status content_status not null default 'draft',created_by uuid references profiles(id),created_at timestamptz default now());
create table tasks(id uuid primary key default gen_random_uuid(),title text not null,assigned_to uuid references profiles(id),
  department text,deadline date,status task_status not null default 'pending',created_by uuid references profiles(id),created_at timestamptz default now());
create table content_calendar(id uuid primary key default gen_random_uuid(),post_date date not null,platform text not null,topic text not null,
  status task_status not null default 'pending',created_at timestamptz default now());
create table budget(id uuid primary key default gen_random_uuid(),item text not null,category text,amount numeric(12,2) not null check(amount>=0),
  kind text not null check(kind in('income','expense')),entry_date date not null,created_at timestamptz default now());
create table join_requests(id uuid primary key default gen_random_uuid(),name text not null check(length(name)<=100),
  email text not null check(length(email)<=254),message text check(length(message)<=1000),created_at timestamptz default now());

create function public.my_role() returns app_role language sql stable security definer set search_path=public as $$select role from profiles where id=auth.uid()$$;
create function public.my_dept() returns text language sql stable security definer set search_path=public as $$select department from profiles where id=auth.uid()$$;
create function public.handle_new_user() returns trigger language plpgsql security definer set search_path=public as $$
begin insert into profiles(id,email,full_name) values(new.id,new.email,coalesce(new.raw_user_meta_data->>'full_name',''));return new;end$$;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();
create function public.set_task_status(t uuid,s task_status) returns void language sql security definer set search_path=public as
$$update tasks set status=s where id=t and (assigned_to=auth.uid() or my_role()='core')$$;
revoke execute on function public.set_task_status(uuid,task_status) from public,anon;
grant execute on function public.set_task_status(uuid,task_status) to authenticated;
-- Team directory: name, role, department only (no emails).
create view public.directory as select id,full_name,role,department from profiles where public.my_role() in('member','head','core','editor');
revoke all on public.directory from anon;grant select on public.directory to authenticated;

alter table profiles enable row level security;alter table events enable row level security;alter table tasks enable row level security;
alter table content_calendar enable row level security;alter table budget enable row level security;alter table join_requests enable row level security;

-- Table privileges complement the RLS policies below; RLS still filters the rows.
grant select on public.events to anon,authenticated;
grant insert (name,email,message) on public.join_requests to anon,authenticated;

-- profiles: nobody can edit their own role. Only core updates.
create policy p_sel on profiles for select to authenticated using(id=auth.uid() or my_role()='core');
create policy p_upd on profiles for update to authenticated using(my_role()='core') with check(my_role()='core');
-- events: public sees published only.
create policy e_pub on events for select to anon,authenticated using(status='published');
create policy e_all on events for select to authenticated using(my_role() in('core','editor'));
create policy e_ins on events for insert to authenticated with check(my_role() in('core','editor'));
create policy e_upd on events for update to authenticated using(my_role() in('core','editor')) with check(my_role() in('core','editor'));
create policy e_del on events for delete to authenticated using(my_role()='core');
-- tasks
create policy t_sel on tasks for select to authenticated using(assigned_to=auth.uid() or my_role()='core' or(my_role()='head' and department=my_dept()));
create policy t_ins on tasks for insert to authenticated with check(my_role()='core' or(my_role()='head' and department=my_dept()));
create policy t_upd on tasks for update to authenticated using(my_role()='core' or(my_role()='head' and department=my_dept())) with check(my_role()='core' or(my_role()='head' and department=my_dept()));
create policy t_del on tasks for delete to authenticated using(my_role()='core');
-- content calendar: members read, core/head write
create policy c_sel on content_calendar for select to authenticated using(my_role() in('member','head','core','editor'));
create policy c_w on content_calendar for all to authenticated using(my_role() in('core','head')) with check(my_role() in('core','head'));
-- budget: core only
create policy b_core on budget for all to authenticated using(my_role()='core') with check(my_role()='core');
-- join form: anyone can submit, only core reads
create policy j_ins on join_requests for insert to anon,authenticated with check(true);
create policy j_sel on join_requests for select to authenticated using(my_role()='core');
-- After your first signup, make yourself core (SQL editor): update profiles set role='core' where email='YOUR_EMAIL';
