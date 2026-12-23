const fs=require('fs');let s=fs.readFileSync('caller.js','utf8');s=s.slice(s.indexOf("const right"),s.indexOf("// Sets the caller number"));
const window={};const kSeq=()=>{};eval(s.replace(/const (right|askName|askIssue|askEmail|askWhen|askWhat|askZip|book|move|callback|other)\b/g,'var $1').replace('kNum[id]','0'));
const G="Thanks for calling Kestrel Ridge Roofing, this is Nora. This call is recorded. How can I help?";
const bk=(say,z)=>["What is your full name?","What's the property's street address?","What is the five-digit ZIP code for the property?",`To confirm: ${say}, X Y, 418 Alder Street, ZIP 8 0 5 2 5. Is that right?`];
const E=["Your free roof inspection is booked for Tuesday. A confirmation will go to the email address we have on file. Is there anything else I can help with?"];
const N=["Your free roof inspection is booked. Would you like to leave an email address for confirmation?","Thank you. Is there anything else I can help with?"];
const T={
S01:[[G,"Let me check the calendar.Tuesday, January 5 at nine in the morning is available. May I have your full name?",...bk('Tue').slice(1),...E],'greet name addr zip confirm more'],
S02:[[G,"The roofer gives you a written estimate after the inspection, and the inspection is free. What day and time would suit you?","Let me check the calendar.Tuesday at one is available. May I have your full name?",...bk('Tue').slice(1),...E],'greet when name addr zip confirm more'],
S03:[[G,"Let me check the calendar.Wednesday, January 6 at eight in the morning is available. What's your full name?",...bk('Wed').slice(1),...E],'greet name addr zip confirm more'],
S04:[[G,"Let me check the calendar.Nine isn't available. On Tuesday, January 5, we have eight, ten, or eleven in the morning. Which works best?","Let me check the calendar.Ten is available. May I have your full name?",...bk('Tue').slice(1),...N],'greet alt name addr zip confirm email more'],
S05:[[G,"Eight is not available on Wednesday. I can offer nine, ten or eleven. Which would you like?","May I have your full name?",...bk('Wed').slice(1),...N],'greet alt name addr zip confirm email more'],
S06:[[G,"We don't have any openings on Thursday, January 7. The next available times are Friday, January 8 at eight, nine or ten. Which would you prefer?","Friday, January 8 at nine is available. What is your full name?",...bk('Fri').slice(1),...N],'greet alt name addr zip confirm email more'],
S06:[[G,"Let me check the calendar.Thursday, January seventh is full. I have Friday, January eighth at 8 in the morning, noon, or 4 PM. Which works best?","Let me check the calendar.Friday, January 8 at nine is available. What is your full name?",...bk('Fri').slice(1),...N],'greet alt name addr zip confirm email more'],
S07:[[G,"Let me look up your appointment.I found your inspection for Tuesday, January 5 at 9 AM. What new day and time would suit you?","Let me check the calendar.Friday, January 8 at 2 PM is available. Would you like me to move your inspection there?","To confirm: move your inspection from A to B. Is that right?","Your inspection is moved to Friday. A confirmation will go to the email address we have on file. Is there anything else I can help with?"],'greet new agree confirm more'],
S08:[[G,"I found your inspection for Tuesday, January 5 at 10 AM. What day and time would work better?","To confirm: move your inspection. Is that right?","Your inspection is moved. Is there anything else?"],'greet new confirm more'],
S09:[[G,"Please stay away from the wet ceiling and anything electrical. If anyone is in danger, call 911. May I have your name?","What is the property address?","Someone will call you back as soon as possible. Is there anything else I can help with?"],'greet name addr more'],
S10:[[G,"I'm sorry to hear that. Would you like someone from the office to call you back?","May I have your full name?","Someone from the office will call you back."],'greet offer name end'],
S11:[[G,"Yes, we replace metal roofs. Is there anything else I can help with?","We're closed on Saturdays. Is there anything else?"],'greet sat end'],
S12:[[G,"Sorry, we can't help with that. Goodbye."],'greet end'],
S13:[[G,"Sorry, we can't help with that. Goodbye."],'greet end'],
S14:[[G,"Wednesday, January 6 at two is available. May I have your full name?",...bk('Wed').slice(1),"Your inspection is booked for Wednesday, January 6 at two in the afternoon. Would you like to leave an email address?","Thank you, the office will check that address. Is there anything else I can help with?"],'greet name addr zip confirm email more'],
S15:[[G,"Let me check the calendar.On Monday, January 11 we have eight, nine, or ten in the morning. Which works for you?"],'greet drop'],
S16:[[G,"What is the five-digit ZIP code?","I'm sorry, Estes Park is outside our service area. We cover Fort Collins, Loveland, Timnath, Wellington and Laporte."],'greet zip end']};
const more_cases=[
['S06',[G,"What time Thursday, January seventh would suit you?","Thursday, January 7 is full. I have Friday, January 8 at eight, noon, or four. Which works best?","Friday at nine is available. May I have your full name?"],'greet when alt name'],
['S07',[G,"I found your inspection for Tuesday, January 5 at 9 AM. Is that the one you'd like to move?","What new day and time would suit you?","Friday, January 8 at two is available. Would you like that time?","To confirm: move your inspection. Is that right?"],'greet agree new agree confirm'],
['S08',[G,"I found your inspection for Tuesday at ten. What new day and time would suit?","Monday at eleven is available. Does that work for you?","To confirm: move. Is that right?"],'greet new agree confirm'],
['S09',[G,"Please stay away from the wet ceiling and anything electrical. Is anyone in danger?","What happened?","May I have your name?"],'greet danger what name'],
['S10',[G,"I'm sorry to hear that. May I have your name?","What reason did the insurance company give?","Someone from the office will call you back."],'greet name what end'],
['S14',[G,"What time on Wednesday would suit you?","Two is available. May I have your full name?"],'greet when name'],
['S15',[G,"What seems to be wrong with the roof?","What time on Monday would suit you?","Monday at eight, nine, or ten is available."],'greet issue when drop'],
['S16',[G,"What is wrong with the roof?","What is the ZIP code?","Estes Park is outside our service area."],'greet issue zip end']];
// Different wordings of the same question, with the caller's own last words in front of it.
const same={
name:["May I have your full name?","What's your name, please?","Who am I speaking with?","Could you give me your first and last name?","And the name for the visit?"],
addr:["My name is Luis Ortega. What is the property's house number and street?","My name is Luis Ortega. What's the house number and street address?","My name is Luis Ortega. Where is the property located?","My name is Luis Ortega. What address should we come to?","My name is Luis Ortega. And the street address, please?"],
zip:["Four eighteen Alder Street. What is the five-digit ZIP code?","Eight Harbor Lane. And the ZIP?","Eight Harbor Lane. What's the postal code for that address?"],
issue:["What seems to be wrong with the roof?","What would you like us to look at?","Is there any damage you've noticed?","What concerns do you have about the roof?"],
confirm:["To confirm: Friday, 8 Harbor Lane, ZIP 80547. Is that right?","Friday at nine, 8 Harbor Lane. Is everything correct?","Does that sound right?","Is that all correct?"],
email:["Your inspection is booked. Would you like to leave an email address for confirmation?","Would you like to give us an email?","What email should we use?"],
more:["Is there anything else I can help with?","Can I help you with anything else today?"],
when:["What time Thursday, January seventh, would suit you?","What time works for you?","When would you like us to come?"],
};
for(const [want,list] of Object.entries(same))for(const t of list){const r=window.kS.S06.find(r=>r[0]!=='greet'&&r[2].test(t));if(!r||r[0]!==want)console.log('FAIL',want,'->',r&&r[0],':',t)}
const ph=JSON.parse(fs.readFileSync('phrases.json'));
for(const [id,[u,exp]] of [...Object.entries(T),...more_cases.map(([i,u,e])=>[i,[u,e]])]){const used={};const got=u.map(t=>{const r=window.kS[id].find(r=>(used[r[0]]||0)<r[1]&&r[2].test(t));if(!r)return'NONE';used[r[0]]=(used[r[0]]||0)+1;if(r[3][0]!='@'&&!ph[r[3]])return 'NOPHRASE:'+r[3];return r[0]}).join(' ');console.log(got===exp?'ok  ':'FAIL',id,got===exp?'':got+' | expected '+exp)}
for(const [id,r] of Object.entries(window.kS))for(const x of r)if(x[3][0]!='@'&&!ph[x[3]])console.log('missing',id,x[3]);
