-- n8n-retell-voice-agent-gohighlevel / 02_functions
-- Service area, call storage and call outcome live in SQL, not in the model.

-- '80525', ' 80525 ' and '80525-1234' are accepted; anything else is outside.
create or replace function public.in_service_area(p_zip text) returns boolean
language sql stable set search_path = '' as $$
  select exists (
    select 1 from public.service_zips z
    where z.zip = substring(trim(coalesce(p_zip, '')) from '^([0-9]{5})(?:-[0-9]{4})?$'))
$$;

-- Stores one Retell event. Events may arrive in any order or at the same time.
-- Both events write the base columns; only call_analyzed writes the analysis columns.
-- Columns are listed by hand, so access_token and public_log_url never reach the table.
create or replace function public.save_call(p_event text, p_call jsonb) returns public.calls
language plpgsql set search_path = '' as $$
declare
  a      jsonb := coalesce(p_call->'call_analysis', '{}'::jsonb);
  custom jsonb := coalesce(p_call#>'{call_analysis,custom_analysis_data}', '{}'::jsonb);
  num    text  := coalesce(nullif(p_call->>'from_number', ''),
                           p_call#>>'{retell_llm_dynamic_variables,user_number}');
  r      public.calls;
begin
  if p_event is null or p_event not in ('call_ended', 'call_analyzed') then
    raise exception 'save_call: unexpected event %', p_event;
  end if;
  if coalesce(p_call->>'call_id', '') = '' then
    raise exception 'save_call: call_id is missing';
  end if;
  if num !~ '^\+[0-9]{8,15}$' then num := null; end if;   -- unset variable arrives as {{user_number}}

  insert into public.calls as c (call_id, call_type, caller_number, started_at, ended_at,
                                 disconnection_reason, transcript, recording_url)
  values (p_call->>'call_id', p_call->>'call_type', num,
          to_timestamp((p_call->>'start_timestamp')::numeric / 1000),
          to_timestamp((p_call->>'end_timestamp')::numeric / 1000),
          p_call->>'disconnection_reason', p_call->>'transcript', p_call->>'recording_url')
  on conflict (call_id) do update set
    call_type            = coalesce(excluded.call_type, c.call_type),
    caller_number        = coalesce(excluded.caller_number, c.caller_number),
    started_at           = coalesce(excluded.started_at, c.started_at),
    ended_at             = coalesce(excluded.ended_at, c.ended_at),
    disconnection_reason = coalesce(excluded.disconnection_reason, c.disconnection_reason),
    transcript           = coalesce(excluded.transcript, c.transcript),
    recording_url        = coalesce(excluded.recording_url, c.recording_url)
  returning * into r;

  if p_event = 'call_analyzed' then
    update public.calls c set
      summary         = a->>'call_summary',
      sentiment       = a->>'user_sentiment',
      call_successful = (a->>'call_successful')::boolean,
      topic           = nullif(custom->>'topic', ''),
      email_heard     = nullif(trim(custom->>'email_heard'), ''),
      analysis        = custom,
      cost_cents      = (p_call#>>'{call_cost,combined_cost}')::numeric,
      analyzed_at     = now()
    where c.call_id = r.call_id
    returning * into r;
  end if;
  return r;
end $$;

-- Outcome of a call.
-- Step 1, facts: a successful action in tool_events decides, the model's words do not matter.
--   Several actions in one call: booked > rescheduled > callback_requested > out_of_area.
-- Step 2, no action: any tool was called -> incomplete; no tools at all -> the topic field;
--   no usable topic -> undetermined.
create or replace function public.set_call_outcome(p_call_id text) returns public.calls
language plpgsql set search_path = '' as $$
declare
  v_topic   text;
  v_outcome text;
  v_source  text := 'facts';
  r         public.calls;
begin
  select c.topic into v_topic from public.calls c where c.call_id = p_call_id;
  if not found then
    raise exception 'set_call_outcome: no call %', p_call_id;
  end if;

  select case
           when bool_or(t.tool = 'book_appointment'       and t.status = 'success') then 'booked'
           when bool_or(t.tool = 'reschedule_appointment' and t.status = 'success') then 'rescheduled'
           when bool_or(t.tool = 'request_callback'       and t.status = 'success') then 'callback_requested'
           when bool_or(t.tool = 'book_appointment'       and t.status = 'refused'
                                                          and t.reason = 'out_of_area') then 'out_of_area'
           when count(*) > 0 then 'incomplete'
         end
  into v_outcome
  from public.tool_events t where t.call_id = p_call_id;

  if v_outcome is null then
    if v_topic in ('question_only', 'not_relevant', 'incomplete') then
      v_outcome := v_topic;  v_source := 'model';
    else
      v_outcome := 'undetermined';  v_source := 'none';
    end if;
  end if;

  update public.calls c set outcome = v_outcome, outcome_source = v_source
  where c.call_id = p_call_id
  returning * into r;
  return r;
end $$;
