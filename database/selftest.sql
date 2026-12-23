-- n8n-retell-voice-agent-gohighlevel / selftest  (run by hand, not a migration)
-- Runs as voice_app inside one transaction and rolls everything back.
begin;
create temp table t_res (step serial, label text, expected text, got text) on commit drop;
grant all on t_res to voice_app; grant usage on sequence t_res_step_seq to voice_app;
grant voice_app to current_user;
set local role voice_app;

do $$
declare
  c record; ok boolean; n int; r public.calls; t0 timestamptz := '2027-01-05 16:00+00';
  body jsonb := '{"call_type":"web_call","start_timestamp":1797945657000,"end_timestamp":1797945719000,"disconnection_reason":"user_hangup","transcript":"T","access_token":"SECRET","public_log_url":"SECRET","retell_llm_dynamic_variables":{"user_number":"+19705550111"}}';
  ana  jsonb := '{"recording_url":"https://rec.example/1","call_cost":{"combined_cost":9.0},"call_analysis":{"call_summary":"S","user_sentiment":"Neutral","call_successful":true,"custom_analysis_data":{"topic":"question_only","email_heard":"a@b.example"}}}';
begin
  -- ZIP
  for c in select * from (values ('80525', true), (' 80525 ', true), ('80525-1234', true), ('80517', false), ('8052', false),
                                 ('805255', false), ('', false), (null, false)) v(z, e) loop
    insert into t_res(label, expected, got) values ('zip ' || coalesce('"' || c.z || '"', 'null'), c.e::text, public.in_service_area(c.z)::text);
  end loop;

  -- Outcomes: tool, status, reason; topic from the model
  for c in select * from (values
    ('booked, topic says otherwise', '[["book_appointment","success",null]]', 'not_relevant', 'booked/facts'),
    ('rescheduled',                  '[["find_appointment","success",null],["reschedule_appointment","success",null]]', 'question_only', 'rescheduled/facts'),
    ('callback',                     '[["request_callback","success",null]]', 'incomplete', 'callback_requested/facts'),
    ('out of area',                  '[["book_appointment","refused","out_of_area"]]', 'incomplete', 'out_of_area/facts'),
    ('question only',                '[]', 'question_only', 'question_only/model'),
    ('not relevant',                 '[]', 'not_relevant', 'not_relevant/model'),
    ('incomplete, no tools',         '[]', 'incomplete', 'incomplete/model'),
    ('no topic',                     '[]', null, 'undetermined/none'),
    ('unknown topic value',          '[]', 'something', 'undetermined/none'),
    ('slots viewed, not booked',     '[["check_availability","success",null]]', 'question_only', 'incomplete/facts'),
    ('appointment not found',        '[["find_appointment","refused","not_found"]]', 'question_only', 'incomplete/facts'),
    ('slot taken, not booked',       '[["book_appointment","refused","slot_taken"]]', 'question_only', 'incomplete/facts'),
    ('GHL timed out',                '[["book_appointment","unknown",null]]', 'question_only', 'incomplete/facts'),
    ('GHL failed, then callback',    '[["book_appointment","error",null],["request_callback","success",null]]', null, 'callback_requested/facts'),
    ('slot taken, then booked',      '[["book_appointment","refused","slot_taken"],["book_appointment","success",null]]', null, 'booked/facts'),
    ('booked and moved in one call', '[["book_appointment","success",null],["reschedule_appointment","success",null]]', null, 'booked/facts'),
    ('booked and callback',          '[["request_callback","success",null],["book_appointment","success",null]]', null, 'booked/facts')
  ) v(label, tools, topic, e) loop
    perform public.save_call('call_analyzed', body || jsonb_build_object('call_id', 'st-' || c.label,
      'call_analysis', jsonb_build_object('custom_analysis_data', jsonb_build_object('topic', c.topic))));
    insert into public.tool_events (call_id, tool, status, reason)
      select 'st-' || c.label, e->>0, e->>1, e->>2 from jsonb_array_elements(c.tools::jsonb) e;
    r := public.set_call_outcome('st-' || c.label);
    insert into t_res(label, expected, got) values ('outcome: ' || c.label, c.e, r.outcome || '/' || r.outcome_source);
  end loop;

  -- Event order
  perform public.save_call('call_analyzed', body || ana || '{"call_id":"st-late"}');
  perform public.set_call_outcome('st-late');
  r := public.save_call('call_ended', body || '{"call_id":"st-late"}');
  insert into t_res(label, expected, got) values ('late call_ended keeps the analysis', 'S|question_only|a@b.example|9.0000|https://rec.example/1|question_only|true',
    concat_ws('|', r.summary, r.topic, r.email_heard, r.cost_cents, r.recording_url, r.outcome, (r.analyzed_at is not null)::text));

  r := public.save_call('call_analyzed', body || ana || '{"call_id":"st-only"}');
  insert into t_res(label, expected, got) values ('call_analyzed alone gives a full row', 'web_call|+19705550111|62|user_hangup|T|S',
    concat_ws('|', r.call_type, r.caller_number, extract(epoch from r.ended_at - r.started_at)::int, r.disconnection_reason, r.transcript, r.summary));

  r := public.save_call('call_ended', body || '{"call_id":"st-first"}');
  insert into t_res(label, expected, got) values ('call_ended alone: no analysis', 'T|true', concat_ws('|', r.transcript, (r.analyzed_at is null)::text));
  r := public.save_call('call_analyzed', body || ana || '{"call_id":"st-first"}');
  insert into t_res(label, expected, got) values ('then call_analyzed: one row', '1|S',
    (select count(*) from public.calls where call_id = 'st-first') || '|' || r.summary);

  r := public.save_call('call_ended', body || '{"call_id":"st-num","retell_llm_dynamic_variables":{"user_number":"{{user_number}}"}}');
  insert into t_res(label, expected, got) values ('unset number variable is stored empty', 'null', coalesce(r.caller_number, 'null'));
  insert into t_res(label, expected, got) values ('secrets not stored', '0',
    (select count(*)::text from public.calls x where x::text like '%SECRET%'));

  -- Webhook events
  insert into public.webhook_events (call_id, event_type) values ('st-w', 'call_ended'), ('st-w', 'call_analyzed');
  insert into public.webhook_events (call_id, event_type) values ('st-w', 'call_ended') on conflict do nothing;
  get diagnostics n = row_count;
  insert into t_res(label, expected, got) values ('repeated event is dropped', '0', n::text);

  -- Appointments
  insert into public.appointments (call_id, requested_starts_at, starts_at) values ('st-a', t0, t0);
  insert into public.appointments (call_id, requested_starts_at, starts_at) values ('st-a', t0, t0) on conflict do nothing;
  get diagnostics n = row_count;
  insert into t_res(label, expected, got) values ('same call, same time: no second appointment', '0', n::text);
  update public.appointments set starts_at = t0 + interval '1 day', status = 'rescheduled', ghl_event_id = 'st-ev' where call_id = 'st-a';
  insert into public.appointments (call_id, requested_starts_at, starts_at) values ('st-a', t0, t0) on conflict do nothing;
  get diagnostics n = row_count;
  insert into t_res(label, expected, got) values ('repeat after a reschedule: still none', '0', n::text);

  -- Emails
  insert into public.emails (call_id, ghl_event_id, kind, starts_at, to_address) values ('st-e1', 'ev1', 'confirmation', t0, 'a@b.example');
  insert into public.emails (call_id, ghl_event_id, kind, starts_at, to_address) values ('st-e1', 'ev1', 'confirmation', t0, 'a@b.example') on conflict do nothing;
  get diagnostics n = row_count;
  insert into t_res(label, expected, got) values ('email: repeated pair', '0', n::text);
  insert into public.emails (call_id, ghl_event_id, kind, starts_at, to_address) values ('st-e2', 'ev1', 'reschedule', t0, 'a@b.example') on conflict do nothing;
  get diagnostics n = row_count;
  insert into t_res(label, expected, got) values ('email: another call, same appointment', '1', n::text);
  for c in select * from (values ('pending', '1'), ('error', '1'), ('sending', '0'), ('sent', '0'), ('stale', '0')) v(s, e) loop
    update public.emails set status = c.s where call_id = 'st-e1';
    update public.emails set status = 'sending' where call_id = 'st-e1' and status in ('pending', 'error');
    get diagnostics n = row_count;
    insert into t_res(label, expected, got) values ('email: claim from ' || c.s, c.e, n::text);
  end loop;

  -- Rights of voice_app
  for c in select * from (values ('delete from public.calls'), ('update public.events set type = type'), ('update public.tool_events set tool = tool'),
                                 ('insert into public.service_zips values (''99999'', ''X'')'), ('update public.test_expectations set scenario = scenario')) v(q) loop
    begin execute c.q; ok := false; exception when insufficient_privilege then ok := true; end;
    insert into t_res(label, expected, got) values ('denied: ' || c.q, 'true', ok::text);
  end loop;
end $$;

reset role;
select step, label, expected, got, case when expected = got then 'ok' else 'FAIL' end as result from t_res order by step;
rollback;
