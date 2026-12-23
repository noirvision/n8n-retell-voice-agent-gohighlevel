-- n8n-retell-voice-agent-gohighlevel / 04_seed
-- Service area and the expectations table, fixed before the build.
-- All callers and numbers are fictional (555-01xx).

insert into public.service_zips (zip, city) values
  ('80521', 'Fort Collins'), ('80524', 'Fort Collins'), ('80525', 'Fort Collins'),
  ('80526', 'Fort Collins'), ('80528', 'Fort Collins'),
  ('80537', 'Loveland'), ('80538', 'Loveland'),
  ('80547', 'Timnath'), ('80549', 'Wellington'), ('80535', 'Laporte');

insert into public.test_expectations
  (scenario, caller, caller_number, zip, scenario_text, expected_outcome, expected_slot, expected_email, expected_slack, expected_slack_note) values
  ('S01', 'Ellen Hartley',  '+19705550111', '80525', 'Wind tore shingles off. Wants Tuesday 9:00', 'booked', 'Tue 09:00', true, 'summary', null),
  ('S02', 'Marcus Webb',    '+19705550112', '80538', 'Full replacement estimate, asks for a price. Tuesday 13:00', 'booked', 'Tue 13:00', true, 'summary', null),
  ('S03', 'Priya Raman',    '+19705550113', '80524', 'Roof check after hail. Wednesday 8:00', 'booked', 'Wed 08:00', true, 'summary', null),
  ('S04', 'Tom Becker',     '+19705550114', '80521', 'Wants Tuesday 9:00, taken by S01. Takes 10:00. Declines to give an email', 'booked', 'Tue 10:00', false, 'summary', 'no email, caller did not give one'),
  ('S05', 'Grace Lindholm', '+19705550115', '80528', 'Wants Wednesday 8:00, taken by S03. Takes 9:00. Declines to give an email', 'booked', 'Wed 09:00', false, 'summary', 'no email, caller did not give one'),
  ('S06', 'Luis Ortega',    '+19705550116', '80547', 'Wants Thursday, no slots. Takes Friday 9:00. Declines to give an email', 'booked', 'Fri 09:00', false, 'summary', 'no email, caller did not give one'),
  ('S07', 'Ellen Hartley',  '+19705550111', null, 'Moves the S01 inspection to Friday 14:00', 'rescheduled', 'Fri 14:00', true, 'summary', null),
  ('S08', 'Tom Becker',     '+19705550114', null, 'Moves the S04 inspection to Monday 11:00', 'rescheduled', 'Mon 11:00', false, 'summary', null),
  ('S09', 'Dana Whitlock',  '+19705550117', '80526', 'Water is dripping from the ceiling right now', 'callback_requested', null, false, 'callback_and_thread', 'urgent'),
  ('S10', 'Robert Keane',   '+19705550118', '80537', 'Insurance denied the claim, wants to discuss it', 'callback_requested', null, false, 'callback_and_thread', 'normal'),
  ('S11', 'No name',        '+19705550119', null, 'Asks about metal roofs and Saturdays', 'question_only', null, false, 'summary', null),
  ('S12', 'SEO salesperson', '+19705550120', null, 'Offers website promotion', 'not_relevant', null, false, 'none', null),
  ('S13', 'Wrong number',   '+19705550121', null, 'Wants to order a pizza', 'not_relevant', null, false, 'none', null),
  ('S14', 'Hannah Cole',    '+19705550122', '80549', 'Wednesday 14:00. Gives hannah.cole@post.example', 'booked', 'Wed 14:00', false, 'summary', 'heard address, not verified'),
  ('S15', 'Kevin Marsh',    '+19705550123', '80535', 'Hangs up after the agent names a time', 'incomplete', null, false, 'summary', null),
  ('S16', 'Alice Monroe',   '+19705550124', '80517', 'Wants an inspection in Estes Park', 'out_of_area', null, false, 'summary', null);
