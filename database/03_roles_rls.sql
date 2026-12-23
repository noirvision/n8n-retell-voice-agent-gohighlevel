-- n8n-retell-voice-agent-gohighlevel / 03_roles_rls
-- Two database roles for n8n. Passwords are NOT set here (migrations are stored
-- in the database); they are set by hand:  alter role <name> with password '...';
--   voice_app      - workflows: read, insert, update. No delete. Journals: insert only.
--   voice_readonly - reporting: read only.

create role voice_app      login noinherit;
create role voice_readonly login noinherit;

-- A caller is on the line while tools run: a slow query must fail, not hang.
alter role voice_app set statement_timeout = '600ms';
alter role voice_app set lock_timeout      = '400ms';

-- The Data API roles get nothing in this schema.
revoke all on all tables    in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;
revoke all on all functions in schema public from public, anon, authenticated;
alter default privileges for role postgres in schema public revoke all on tables    from anon, authenticated;
alter default privileges for role postgres in schema public revoke all on sequences from anon, authenticated;
alter default privileges for role postgres in schema public revoke all on functions from public, anon, authenticated;

grant usage on schema public to voice_app, voice_readonly;

grant select, insert, update on public.calls, public.appointments, public.callbacks, public.emails to voice_app;
grant select, insert         on public.tool_events, public.webhook_events, public.events           to voice_app;
grant select                 on public.service_zips, public.test_expectations                      to voice_app;
grant usage on all sequences in schema public to voice_app;
grant execute on function public.in_service_area(text), public.save_call(text, jsonb),
                          public.set_call_outcome(text) to voice_app;

grant select on all tables in schema public to voice_readonly;
grant execute on function public.in_service_area(text) to voice_readonly;

do $$
declare t text;
begin
  foreach t in array array['calls', 'appointments', 'callbacks', 'emails'] loop
    execute format('create policy %1$s_app_update on public.%1$s for update to voice_app using (true) with check (true)', t);
  end loop;
  foreach t in array array['calls', 'appointments', 'callbacks', 'emails', 'tool_events', 'webhook_events', 'events'] loop
    execute format('create policy %1$s_app_insert on public.%1$s for insert to voice_app with check (true)', t);
  end loop;
  foreach t in array array['calls', 'appointments', 'callbacks', 'emails', 'tool_events', 'webhook_events', 'events',
                           'service_zips', 'test_expectations'] loop
    execute format('create policy %1$s_app_select on public.%1$s for select to voice_app using (true)', t);
    execute format('create policy %1$s_readonly_select on public.%1$s for select to voice_readonly using (true)', t);
  end loop;
end $$;
