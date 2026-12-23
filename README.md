# Voice receptionist for a roofing company: Retell + n8n + GoHighLevel

A caller talks to an AI receptionist. During the call the agent checks the real calendar, books or moves a roof inspection, or passes an urgent request to the office. After the call n8n stores the result, updates the CRM, sends the confirmation letter and tells the owner in Slack.

Retell runs the voice. Everything the agent can *do* is an n8n workflow. GoHighLevel holds the calendar, contacts and deals, Supabase holds the call log, Resend sends the letters.

The company, Kestrel Ridge Roofing, and all callers are fictional: phone numbers are 555-01xx, email addresses end in `.example`.

## Final run

16 scripted calls to the live agent. The expected result of every call was fixed before the build.

| | |
|---|---|
| Outcome as expected | **16 of 16** (two calls needed a repeat, see below) |
| In the calendar | 7 visits, 2 of them moved by a second call |
| In the CRM | 9 contacts, 9 deals, 11 notes |
| Confirmation letters | 4 of 4 sent (one after a fix, see below) |
| Tool response time in n8n | 34 tool calls, median 0.4 s, slowest 1.2 s |
| Cost at Retell | $1.43 for the 16 calls |

What went wrong on the way:

- **The agent skipped a question.** In the insurance call it passed the callback request without asking for a name. The prompt was corrected and the call repeated.
- **One letter was refused.** The duplicate-protection key was built from a table row number, and the numbers started again after the table was cleared. The error alert reached Slack, the key now comes from the call id, and the letter went out through the resend workflow.
- **The test caller got lost three times** in one scenario, because it did not understand the agent's wording. Those attempts booked nothing and were removed.

Calls S01–S09 and S11–S13 ran before the prompt correction, S10 and S14–S16 after it; only the callback section changed. Full table: [`results/final-run-results.md`](results/final-run-results.md).

These were real web calls in Retell with recorded phrases played instead of a microphone. A call from a phone line is not part of this run.

## What it handles

| The caller | What happens |
|---|---|
| Wants a visit | free times come from the calendar, the agent reads the details back, the visit is booked after a "yes" |
| Asks for a taken time or a closed day | the nearest free times are offered |
| Wants to move a visit | the visit is found by the caller's number and moved after a "yes" |
| Has water coming in | safety advice, an urgent Slack message during the call |
| Has an insurance dispute or wants a person | callback request in Slack during the call |
| Lives outside the service area | a polite refusal, the covered towns are named |
| Asks a question | an answer from the facts in the prompt |
| Sells something or has the wrong number | the call ends, the owner is not disturbed |
| Hangs up halfway | Slack summary with the number |

Every call gets one of seven outcomes: `booked`, `rescheduled`, `callback_requested`, `out_of_area`, `question_only`, `not_relevant`, `incomplete`. If neither the facts nor the model give an answer, the outcome is `undetermined`, and the owner still gets the summary.

## How it works

```
caller ── Retell agent ──(tool call, signed)──▶ n8n "call tools" ──▶ GoHighLevel, Supabase, Slack
                 └──(call_ended, call_analyzed)─▶ n8n "after the call" ──▶ Supabase, Resend, Slack, GoHighLevel
                                                  n8n "error alert"  ◀── any failed run
```

1. **Call tools** ([`1-call-tools.json`](workflows/1-call-tools.json)). One webhook for five tools: `check_availability`, `book_appointment`, `find_appointment`, `reschedule_appointment`, `request_callback`. Every request and answer is logged with its duration.
2. **After the call** ([`2-after-the-call.json`](workflows/2-after-the-call.json)). Stores the call, decides the outcome, sends the letter, writes the Slack summary and updates the CRM last.
3. **Error alert** ([`3-error-alert.json`](workflows/3-error-alert.json)). Says in Slack which workflow failed, at which step, and what to do next.
4. **Resend confirmation** ([`4-resend-confirmation.json`](workflows/4-resend-confirmation.json)). Run by hand. Sends failed letters again; if the visit has been moved or cancelled meanwhile, the letter is marked stale and is not sent.

The agent's prompt, tool descriptions and settings are in [`agent/`](agent).

### Why the bookings can be trusted

- **The agent cannot book on its own word.** The first `book_appointment` call books nothing: it returns a sentence to read to the caller. Only the same call repeated at least 4 seconds later goes through. Moving a visit works the same way.
- **"Booked" means the calendar returned an event id.** If the calendar times out, the result is recorded as unknown, the agent does not confirm the visit, and the calendar is checked again after the call.
- **The outcome comes from what the tools did**, not from the model's opinion. The model's topic is used only when no tool was called ([`02_functions.sql`](database/02_functions.sql)).
- **Email addresses heard on the phone are not trusted.** A letter goes only to the address already stored in the CRM. A dictated address is shown to the owner as not verified.
- **Broken promises are caught.** If the agent says that someone will call back but no request was saved, the Slack summary starts with "Call this person back".
- **Requests are verified.** Both webhooks check Retell's HMAC signature and reject messages older than 5 minutes.
- **Retry is safe.** Letters are claimed in the database before sending and carry an idempotency key; CRM updates come last. GoHighLevel, database and Resend failures were caused on purpose: each produced an alert, and Retry finished the work without duplicates.

### Database

Supabase (Postgres), files in [`database/`](database), applied in order `01` → `04`. Row level security is on. n8n connects as `voice_app` (read, insert, update, no delete; journals insert-only) with a 600 ms statement timeout, because a caller is waiting on the line. `selftest.sql` checks the rules inside a transaction and rolls it back; it is run by hand.

## Test calls

[`test-calls/`](test-calls) is a small test caller. It plays prepared phrases into a Retell web call, waits until the agent has finished speaking and picks the answer by the agent's question. `phrases.json` holds the lines, `generate_phrases.py` turns them into audio with Piper, `rules-check.js` tests the rules without a call.

## Screenshots

| | |
|---|---|
| ![Tools used during the call](screenshots/1-n8n-call-tools.png) | ![After the call, part 1](screenshots/2-n8n-after-the-call-1.png) ![After the call, part 2](screenshots/3-n8n-after-the-call-2.png) |
| ![Pipeline in GoHighLevel](screenshots/4-ghl-pipeline.png) | ![Calendar in GoHighLevel](screenshots/5-ghl-calendar.png) |
| ![Slack summaries](screenshots/6-slack-summaries.png) | ![Slack: moved visits and a failure alert](screenshots/7-slack-alert.png) |
| ![Visits in Supabase](screenshots/8-supabase-appointments.png) | ![Tool log in Supabase](screenshots/9-supabase-tool-events.png) |

## Setup

1. **Supabase.** Create a project, apply `database/01`–`04` in order, set passwords for the two roles by hand (`alter role voice_app with password '...'`).
2. **GoHighLevel.** A calendar with 60-minute slots and a pipeline with the stages *Callback Requested* and *Inspection Booked*. Create a Private Integration token. Public holidays have to be blocked in the calendar.
3. **Slack.** A bot that can post to the owner's channel; invite it there. **Resend.** An API key and a sender address.
4. **n8n.** Import the four workflows (checked on a clean n8n 2.50.18), create the credentials and replace the placeholders:

| Placeholder | What goes there |
|---|---|
| `YOUR_POSTGRES_CREDENTIAL_ID` | Supabase Postgres as `voice_app` |
| `YOUR_GHL_CREDENTIAL_ID` | Header Auth: `Authorization: Bearer <Private Integration token>` |
| `YOUR_RESEND_CREDENTIAL_ID` | Header Auth: `Authorization: Bearer <Resend API key>` |
| `YOUR_RETELL_WEBHOOK_KEY_CREDENTIAL_ID` | Crypto credential with the Retell key that signs webhooks |
| `YOUR_SLACK_CREDENTIAL_ID` | Slack bot |
| `YOUR_GHL_LOCATION_ID`, `YOUR_GHL_CALENDAR_ID`, `YOUR_GHL_PIPELINE_ID` | sub-account, calendar, pipeline |
| `YOUR_GHL_STAGE_CALLBACK_ID`, `YOUR_GHL_STAGE_BOOKED_ID` | the two pipeline stages |
| `YOUR_SLACK_CHANNEL_ID` | the owner's channel |
| `YOUR_TEST_INBOX` | while testing, every letter goes here; leave empty to write to the real client |
| `YOUR_ERROR_ALERT_WORKFLOW_ID` | id of the imported *error alert* (Error Workflow setting) |

5. **Retell.** Create a single-prompt agent from [`agent/prompt.txt`](agent/prompt.txt) and [`agent/agent-config.json`](agent/agent-config.json). Point the five tools at `/webhook/kestrel-tools` and the agent webhook at `/webhook/kestrel-call-events`.

## Moving to Vapi

Not built here, only planned from the Vapi documentation. Two places change:

- **Tool requests.** Vapi sends tool calls in `message.toolCallList` and expects `{"results": [{"toolCallId": "...", "result": "..."}]}`. That affects the first nodes of *call tools* and the nodes that answer the agent.
- **After the call.** One end-of-call report replaces `call_ended` and `call_analyzed`, so *Read event* and `save_call` need a new field mapping, and the signature check has to follow Vapi's authentication.

The booking logic, the database, the CRM, letters and Slack stay as they are.

## Known limitations

- Tested with web calls only; no call from a phone line yet.
- Names are taken as the speech recognition hears them. In the leak call the surname was lost, and the request was saved as "Dana".
- A visit is found only by the number the call comes from.
- n8n keeps the raw Retell requests in its execution history, and both tool calls and call events carry the call's access token. In production, turn off saving of successful executions for *call tools* and *after the call*. Failed executions are still kept, because Retry needs them, so set a short retention time for the history.
- One roofer, one visit per slot. English only.
