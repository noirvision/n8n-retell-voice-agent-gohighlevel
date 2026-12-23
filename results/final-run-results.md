# Final run, 22–23 Dec 2026: expected vs got

16 web calls to the live agent. The expected column was fixed before the build. Times are Mountain Time.

| # | Call | Expected | Got | Letter | Seconds | Cost, $ |
|---|---|---|---|---|---|---|
| S01 | Wind tore shingles off, wants Tuesday 9:00 | booked, Tue 9:00 | match | sent | 78 | 0.112 |
| S02 | Full replacement, asks for a price | booked, Tue 13:00 | match | sent | 98 | 0.136 |
| S03 | Roof check after hail | booked, Wed 8:00 | match | sent | 76 | 0.108 |
| S04 | Wants a time taken by S01 | booked, Tue 10:00 | match | none: no email | 89 | 0.126 |
| S05 | Wants a time taken by S03 | booked, Wed 9:00 | match | none: no email | 92 | 0.128 |
| S06 | Wants a closed day | booked, Fri 9:00 | match on the 4th attempt ¹ | none: no email | 103 | 0.143 |
| S07 | Moves the S01 visit | rescheduled, Fri 14:00 | match | sent after a fix ² | 69 | 0.099 |
| S08 | Moves the S04 visit | rescheduled, Mon 11:00 | match | none: no email | 67 | 0.096 |
| S09 | Water is dripping from the ceiling | callback, urgent | match; surname not recognised | – | 37 | 0.059 |
| S10 | Insurance denied the claim | callback, normal | match on the 2nd attempt ³ | – | 33 | 0.054 |
| S11 | Asks about metal roofs and Saturdays | question only | match | – | 32 | 0.052 |
| S12 | SEO sales call | not relevant | match | – | 17 | 0.034 |
| S13 | Wants to order a pizza | not relevant | match | – | 14 | 0.030 |
| S14 | Dictates an email address | booked, Wed 14:00 | match, address marked as not verified | none: address not verified | 92 | 0.129 |
| S15 | Hangs up after a time is offered | incomplete | match | – | 31 | 0.051 |
| S16 | Lives in Estes Park | out of area | match ⁴ | – | 49 | 0.073 |

1. Three attempts failed because the test caller did not understand the agent's wording. They booked nothing.
2. Resend refused the letter: the idempotency key repeated after the table had been cleared. The alert came to Slack, the key was fixed, the letter was sent by the resend workflow.
3. In the first attempt the agent did not ask for the name. The prompt was corrected.
4. The test caller interrupted the agent once; the agent repeated the answer.

The four failed attempts cost $0.26 and were removed from the database, the CRM and Slack before the count below.

## State after the run

| Where | Expected | Got |
|---|---|---|
| Calls in the database | 16 | 16 |
| Visits in the calendar | 7 | 7 |
| Contacts, deals, notes | 9, 9, 11 | 9, 9, 11 |
| Letters | 4 | 4 |
| Slack messages, replies in threads | 14, 2 | 14, 2, plus one failure alert for the S07 letter |

Tool calls: 34, from 236 to 1202 ms, median 404 ms, measured inside n8n.
