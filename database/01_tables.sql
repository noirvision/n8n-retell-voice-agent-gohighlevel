-- n8n-retell-voice-agent-gohighlevel / 01_tables
-- Phone calls handled by a Retell voice agent: tools called during the call write
-- tool_events / appointments / callbacks; the call itself is stored after it ends.
-- Rows are linked by the value of call_id. There are no foreign keys to calls:
-- the calls row does not exist yet while the tools are running.

create table public.calls (
  call_id              text primary key,
  call_type            text,
  caller_number        text,                       -- empty when Retell gives no number
  started_at           timestamptz,
  ended_at             timestamptz,
  disconnection_reason text,
  transcript           text,
  recording_url        text,
  -- written by call_analyzed only
  summary              text,
  sentiment            text,
  call_successful      boolean,                    -- the model's own opinion, for reference
  topic                text,                       -- Selector field, used only when no tool was called
  email_heard          text,                       -- never copied to the CRM
  analysis             jsonb,                      -- all custom analysis fields
  cost_cents           numeric(10,4),
  analyzed_at          timestamptz,
  -- written by post-call processing
  ghl_contact_id       text,
  outcome              text check (outcome in ('booked', 'rescheduled', 'callback_requested', 'out_of_area',
                                               'question_only', 'not_relevant', 'incomplete', 'undetermined')),
  outcome_source       text check (outcome_source in ('facts', 'model', 'none')),
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now()
);

create table public.tool_events (
  id          bigint generated always as identity primary key,
  call_id     text not null,
  tool        text not null check (tool in ('check_availability', 'book_appointment', 'find_appointment',
                                            'reschedule_appointment', 'request_callback')),
  args        jsonb not null default '{}',
  result      jsonb,
  status      text not null check (status in ('success', 'refused', 'error', 'unknown')),
  reason      text,                                -- why refused: out_of_area, slot_taken, no_slots, not_found ...
  duration_ms int check (duration_ms >= 0),
  created_at  timestamptz not null default now(),
  check (status <> 'refused' or reason is not null)
);
create index tool_events_call_id_idx on public.tool_events (call_id);

create table public.appointments (
  id                     bigint generated always as identity primary key,
  call_id                text not null,             -- the call that created the appointment
  requested_starts_at    timestamptz not null,      -- never changes: duplicate protection
  starts_at              timestamptz not null,      -- current time, changes on reschedule
  ghl_contact_id         text,
  ghl_event_id           text unique,
  name_heard             text,
  contact_is_new         boolean,
  street_address         text,
  zip                    text,
  roof_issue             text,
  status                 text not null default 'creating'
                         check (status in ('creating', 'booked', 'rescheduled', 'failed', 'unknown')),
  rescheduled_by_call_id text,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  unique (call_id, requested_starts_at),
  check (status not in ('booked', 'rescheduled') or ghl_event_id is not null)
);

create table public.callbacks (
  id             bigint generated always as identity primary key,
  call_id        text not null unique,             -- one request per call
  ghl_contact_id text,
  caller_number  text,
  name_heard     text,
  contact_is_new boolean,
  reason         text not null,
  urgency        text not null check (urgency in ('urgent', 'normal')),
  slack_ts       text,                             -- message to reply to after the call
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);

create table public.emails (
  id           bigint generated always as identity primary key,
  call_id      text not null,
  ghl_event_id text not null,
  kind         text not null check (kind in ('confirmation', 'reschedule')),
  starts_at    timestamptz not null,               -- time written in the letter
  to_address   text not null,                      -- address stored in the CRM contact
  subject      text,                               -- the letter as it was sent: a repeat sends the same text
  body         text,
  status       text not null default 'pending'
               check (status in ('pending', 'sending', 'sent', 'error', 'stale')),
  resend_id    text,
  error        text,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (call_id, ghl_event_id)
);

-- Accepted Retell events. The body is not stored: it carries access_token and public_log_url.
create table public.webhook_events (
  id          bigint generated always as identity primary key,
  call_id     text not null,
  event_type  text not null check (event_type in ('call_ended', 'call_analyzed')),
  received_at timestamptz not null default now(),
  unique (call_id, event_type)
);

create table public.service_zips (
  zip  text primary key check (zip ~ '^[0-9]{5}$'),
  city text not null
);

-- Journal, insert only.
create table public.events (
  id         bigint generated always as identity primary key,
  call_id    text,
  type       text not null,
  data       jsonb not null default '{}',
  created_at timestamptz not null default now()
);
create index events_call_id_idx on public.events (call_id);

create table public.test_expectations (
  scenario              text primary key,
  caller                text not null,
  caller_number         text not null check (caller_number ~ '^\+1970555[0-9]{4}$'),
  zip                   text,
  scenario_text         text not null,
  expected_outcome      text not null check (expected_outcome in ('booked', 'rescheduled', 'callback_requested',
                          'out_of_area', 'question_only', 'not_relevant', 'incomplete', 'undetermined')),
  expected_slot         text,
  expected_email        boolean not null,
  expected_slack        text not null check (expected_slack in ('summary', 'callback_and_thread', 'none')),
  expected_slack_note   text
);

create or replace function public.touch_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end $$;

create trigger calls_touch        before update on public.calls        for each row execute function public.touch_updated_at();
create trigger appointments_touch before update on public.appointments for each row execute function public.touch_updated_at();
create trigger callbacks_touch    before update on public.callbacks    for each row execute function public.touch_updated_at();
create trigger emails_touch       before update on public.emails       for each row execute function public.touch_updated_at();

alter table public.calls             enable row level security;
alter table public.tool_events       enable row level security;
alter table public.appointments      enable row level security;
alter table public.callbacks         enable row level security;
alter table public.emails            enable row level security;
alter table public.webhook_events    enable row level security;
alter table public.service_zips      enable row level security;
alter table public.events            enable row level security;
alter table public.test_expectations enable row level security;
