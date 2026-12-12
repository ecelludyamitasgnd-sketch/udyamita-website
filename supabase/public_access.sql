-- Run once in the Supabase SQL Editor for an existing installation, after schema.sql.
-- These grants do not bypass RLS: only published events are public, and only
-- core users can read join requests under the policies in schema.sql.
grant select on public.events to anon,authenticated;
grant insert (name,email,message) on public.join_requests to anon,authenticated;
