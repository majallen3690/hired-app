# Two-week test with real students

The app has only run on an emulator and on authored demo data. Before anyone talks about charging for it, it needs
to answer three questions with real people on real phones:

1. Does it work on a real phone: voice, camera, notifications?
2. Do students come back to it without being asked?
3. Is it better than pasting the same resume into a free chatbot?

Nothing here costs money. It needs 10 students, one Android APK and about two weeks.

## Who

- 10 final- or pre-final-year students who are applying for placements now (not friends doing a favour).
- At least 3 who are not computer science, so the interviewer is tested on other roles.
- Android phones only for the first round (the iPhone build has never been run).

## Before you hand it out

- [ ] Build a fresh release APK: `flutter build apk --release`
- [ ] Install it on one real phone yourself and do every step in "Day 1" below once. Fix anything that breaks.
- [ ] Tell each student, in writing, what is sent where (this is also in the app's privacy slide):
  - their history stays on their phone;
  - what they send for scoring (resume, answers, recordings, a photo) goes to Google's Gemini on the free tier,
    where Google may use it to improve its products and people may review it;
  - so they should leave out anything they would not share, and can skip the camera check.
- [ ] Check the free quota will last: 10 students doing a mock interview on the same day can run it out. Spread
      the first sessions over two or three days.

## Day 1 (together, 30 minutes, you watching and not helping)

Write down every place they hesitate, ask you something, or tap the wrong thing.

1. Install, onboarding, sign in (email or guest).
2. Upload their own resume PDF and paste a real job description they are applying to.
3. Run the match. Then run it again without changing anything. Note both numbers.
4. One mock interview with their voice, with earphones.
5. One 60-second self-intro.
6. Presence check (optional, their choice).
7. Add two real applications to the tracker.

Also on day 1, have them paste the same resume and job into ChatGPT or Gemini with: "How well does my resume match
this job? Score it out of 100 and tell me what to fix." Ask which answer they found more useful, and why.

## Days 2 to 14 (on their own)

Do not remind them to open it. The point is to see whether they do.

## What to record

| Question | How | Good sign |
|---|---|---|
| Works on a real phone | Day 1 notes: did voice, camera, notifications all work? | No step fails |
| Same input, same score | Day 1 step 3: both match numbers | Within 3 points |
| Comes back unprompted | Ask on day 14 how many days they opened it (or check Progress, which counts real activity) | 5 or more of 10 opened it on 3+ days |
| Better than a chatbot | Day 1 side-by-side | Most pick Hired, with a reason |
| Would they miss it | Day 14: "How would you feel if you could no longer use Hired?" Very / somewhat / not disappointed | 4 or more say "very" |
| Would they pay | Day 14: "Would you pay ₹49 a month for it? What would make you?" | Treat as weak evidence; what they do counts more than what they say |
| Outcome | Day 14: did a resume change or practice lead to a shortlist or interview? | Any concrete story |

## Day 14 interview (10 minutes each)

- Which part did you actually use? Which did you never open?
- Was there a score you did not believe? Which one, and why?
- What would make you open it every day during placement season?
- What did it get wrong about you?

## Decide

- **Fewer than 3 come back on their own:** the problem is the product, not the price. Find out which part they did
  use and cut toward it.
- **Most come back and 4+ would be very disappointed without it:** worth building a paid tier. That needs Blaze
  billing with per-user limits (so one user cannot run out everyone's quota), a privacy policy, and paid Gemini quota
  (which also stops Google using their data to improve its products).
- **Scores that students did not believe:** log which ones. That matters more than any new feature.
