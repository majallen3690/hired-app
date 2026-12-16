# Hired compared with free tools

Researched December 2026. Prices and free limits change often, and most of what is published about these tools is
written by the tools themselves or their competitors, so treat every figure below as "reported", not verified. The
head-to-head numbers in the last section are measured, not reported.

## The free alternatives a student already has

| Tool | What it does free | Limits reported | What it does not do |
|---|---|---|---|
| ChatGPT / Gemini chat | Resume review, a score if asked, mock questions by text or voice | Daily message caps on the free plans | No saved history of scores, no measured delivery, no check that its quotes are real, a different score each time (see below) |
| Google Interview Warmup | Practice questions by voice or text, transcript, talking points | Did not grade answers; field-specific tracks; a competitor's blog says it has been discontinued (not confirmed by Google) | No resume, no score, no tracker |
| Yoodli | Speech coaching: filler words, pace, pauses | Reviewers report about 5 free sessions in total; paid about $8 to $20 a month | Not placement-specific, no resume match |
| Jobscan | Resume-to-job keyword match | Usually reported as 5 free scans a month; paid about $50 a month | No interview or speaking practice |
| Final Round AI | AI mock interviews, interview copilot | A free India plan with basic models is reported; paid $25 to $90 a month | Paid tiers needed for the full practice set |
| Cloudvyn | AI voice and video mock interviews, ATS checker, Hindi and English, aimed at Indian freshers | Self-described "free forever" plan; a paid plan around ₹50 a month is reported | Claims are from its own site |
| CareerClutch, PlaceReadyAI, Shashiworks and many small apps | Some mix of ATS score, missing keywords, mock interview with AI feedback | Mostly free with in-app purchases | Little published detail; no independent accuracy checks |

## Where Hired is different

- **One readiness number built from four measured parts**, with home showing only what has been measured.
- **Evidence is checked in code.** A quote the model returns that is not in the resume or transcript is dropped and
  the rating capped. None of the tools above say they do this.
- **Delivery is measured, not asked.** Pace, fillers and pauses come from the recording in Dart.
- **Stable resume score.** The job's requirement list is read once and kept; see [VARIANCE.md](VARIANCE.md).
- **Prep and applications in one place:** the tracker, reminders and "practise for this company" link the two.
- **Local-first and free:** history stays on the phone, no account needed.

## Where Hired is behind

- **No real users yet.** Every tool above has some; Hired has none, so nobody knows if the score helps.
- **Never run on a real phone** (voice, camera, notifications), and not in any app store.
- **Shared free quota.** Many users at once can run out the free Gemini quota; paid tools do not have this problem.
- **Data terms.** On the free tier Google may use what is sent to improve its products; the app says so, but a
  paid tool on paid quota can promise more.
- **English only.** Cloudvyn already offers Hindi practice.
- **No human or peer feedback**, which some students trust more than any AI.

## Head-to-head: the same resume and job, scored again and again

Measured on the Pixel 7 emulator with the demo persona's second resume (written to be thin) and the Razorpay job
description. "Plain Gemini" is the same model sent the resume and job with one line: "How well does my resume match
this job? Give a score from 0 to 100", which is roughly what a student gets by pasting both into a chatbot. All rows
on `gemini-3.5-flash-lite` on the same day, 8 runs each. Raw runs are in [variance/](variance/); method and
details in [VARIANCE.md](VARIANCE.md).

| | Scores | Range | Median | What comes with the number |
|---|---|---|---|---|
| Plain Gemini, temperature 1 | 85 75 75 85 85 85 85 75 | 10 | 85 | A paragraph of reasons |
| Plain Gemini, temperature 0 | 85 85 82 75 75 82 85 78 | 10 | 82 | A paragraph of reasons |
| Hired, old pipeline | 61 68 77 63 69 61 69 73 | 16 | 68.5 | Matched and missing skills, evidence lines, rubric, fixes |
| Hired, new pipeline (one grading) | 52 55 62 61 62 56 62 59 | 10 | 60 | Same, against a fixed list of the job's requirements |
| Hired in the app (same resume, same job) | the saved result | 0 | | Same |

What this shows, and what it does not:

- **The plain chatbot moves as much per call as Hired's new pipeline** (10 points), and only in steps of 5 to 10.
  Hired's advantage on stability comes from the fixed requirement list and the saved result, not from the model.
- **The plain chatbot is far more generous**: 75 to 85 for a resume written to be thin, against about 60. Nobody has
  checked which number predicts a shortlist; generous is not the same as wrong, but it is less useful for deciding
  what to fix.
- **The plain chatbot cannot show its working**: no list of what the job needs, no line from the resume behind each
  match, nothing to check. That, not the number, is the real difference.
- **It does not show Hired is more accurate.** There is no ground truth here, and one resume and one job is a tiny
  sample. The student test in [USER_TEST.md](USER_TEST.md) asks students to compare the two directly.

## What this means for "is it worth paying for"

Nothing in the table above is a reason to pay yet: the free tools are good enough for most students, and Hired's
differences only matter if students trust and act on its numbers. That is what [USER_TEST.md](USER_TEST.md) is for.

Sources:
[Final Round AI on Interview Warmup](https://www.finalroundai.com/blog/google-interview-warmup-discontinued-alternatives),
[Grow with Google: Interview Warmup](https://grow.google/interview-warmup),
[Cloudvyn](https://cloudvyn.com/),
[Cloudvyn: free AI mock interview platforms for Indian freshers](https://www.cloudvyn.com/blog/free-ai-mock-interview-platforms-india-freshers-2026),
[PlaceReadyAI on Product Hunt](https://www.producthunt.com/p/placereadyai),
[CareerClutch on Google Play](https://play.google.com/store/apps/details?id=com.prepai),
[Shashiworks interview tool](https://www.shashiworks.com/interview.html),
[Is Yoodli worth it in 2026?](https://academy.techpresso.co/reviews/is-yoodli-worth-it),
[Yoodli FAQ](https://e.yoodli.ai/faq),
[Final Round AI pricing](https://www.finalroundai.com/blog/final-round-ai-pricing),
[Is Final Round AI free?](https://www.lilachbullock.com/is-final-round-ai-free/),
[Jobscan pricing 2026](https://pitchmeai.com/blog/jobscan-pricing-plans),
[Teal: Jobscan review](https://tealhq.com/post/jobscan-review),
[Gemini API terms](https://ai.google.dev/gemini-api/terms_preview),
[Firebase AI Logic data governance](https://firebase.google.com/docs/ai-logic/data-governance).
