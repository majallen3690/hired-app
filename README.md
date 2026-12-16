# Hired

**An AI placement-prep coach for college students.** Hired scores how ready you are for a campus placement, shows the
evidence behind every score, and tells you the one thing to do next.

Built with Flutter for a college Mobile App Development project. It runs entirely on free tiers: Gemini through
Firebase AI Logic on the Spark plan, with no paid keys and no backend of its own.

## What it does

Readiness is one number from 0 to 100, made of four parts that are each measured, never guessed:

| Part | Weight | How it is measured |
|---|---|---|
| Resume | 30% | Resume against a job description: keyword, semantic and rubric scores, with the exact resume line behind each match |
| Interview | 35% | A live voice mock interview with an AI interviewer that knows your resume; every rating carries a verbatim quote |
| Communication | 20% | Pace, filler words and long pauses measured in code from your recorded voice (from interviews and the self-intro) |
| Presence | 15% | Optional camera check: live framing guide, then a written breakdown of posture, eye line and framing |

Home only shows the parts you have actually measured ("readiness 2 of 4"), so an empty score never looks like a low one.

Features:

- **Resume match.** Upload a PDF, paste a job description, get a match score, matched and missing skills, section notes
  and bullet rewrites with `[placeholder]` metrics instead of invented numbers.
- **LinkedIn profile (optional).** Add the PDF LinkedIn makes with Save to PDF, or paste the text. It is read into the same
  shape as a resume and merged in: only things the resume lacks are added, and the resume's own wording is never replaced.
  The interviewer and the match then see both.
- **Review what we read.** The parsed resume is shown as editable fields (name, skills, roles, projects, bullets, education,
  certifications). Fix a misread line and matches, the interviewer and the PDF export all use your edit.
- **Compare jobs.** Paste up to three job descriptions and your resume is matched to each, ranked best fit first with the
  three component scores, the top missing skills and the gap to the best. Tap one for the full breakdown.
- **Resume PDF export.** Tap "Use in my resume" on a rewrite to put it into your saved resume, then export a plain one-column,
  ATS-friendly PDF and share it. Any `[X%]` blanks still left are flagged so you fill in real numbers first.
- **Company Mode.** Enter a company on the interview setup and get a short brief (what they do, how they interview, recent news).
  It tries Google Search grounding and shows the sources; if the free tier refuses search it falls back to the model's own
  knowledge, labelled "No sources found" with no news line. The interviewer then asks company-specific questions.
- **Live mock interview.** Gemini Live voice interviewer, picks questions from your resume, adapts to your answers.
  Falls back to a quiet question-by-question mode if Live cannot connect. Report, then **Coach Replay**: a scrubbable
  recording with filler and pause markers and a synced transcript.
- **Self-intro coach.** Record a 60-second intro; it is transcribed with fillers kept, rated on clarity, structure and
  confidence, checked for who, what and why, and compared with your last try.
- **Presence check.** On-device face guide (ML Kit), then an AI breakdown. Needs consent and can be skipped.
- **Application tracker.** Six stages with list and drag-and-drop board. Paste a job description and it fills company,
  role and skills, but only values that appear in the pasted text. Follow-up nudges and interview reminders.
- **Progress and scorecard.** Readiness timeline replayed from real results, streak, badges that unlock only from real
  results, and a shareable scorecard image.
- **Accounts and profile.** First-run slides, email sign-in (or guest), and a profile that pre-fills your mock interviews.
- **Progress report.** A radar of the four areas, per-area change, the area worth fixing first, and a 14-day activity chart.
- **Demo mode.** A hidden toggle (tap the version number in Settings 7 times) that loads a sample student with three
  weeks of history, kept separate from your own data. See [docs/DEMO.md](docs/DEMO.md).

## Honesty rules

- Every score shows its evidence. A quote the AI returns that is not in your transcript or resume is dropped and the
  rating is capped.
- Nothing is faked: if the AI is unavailable, the app says so instead of showing a made-up result.
- Numbers like pace, fillers and pauses are computed in Dart from the audio, not asked of the model.
- Your history stays on your phone. Only what you send for scoring goes to Gemini. "Delete my data" is in Settings.
- On the free (Spark) tier, Google's Gemini API terms let Google use what is sent to improve its products, and people
  may review it. The app says so on the privacy slide and before the first photo. A paid tier would need paid Gemini
  quota to change that. The free tier also may not be offered to users in the EEA, Switzerland or the UK.
- The same resume and job give the same requirement list every time: the list is read from the job once and kept
  on the phone, and the resume is graded against it with fixed levels. See [docs/VARIANCE.md](docs/VARIANCE.md).

## Tech

- Flutter 3.47, Dart, Riverpod 3, go_router
- Firebase AI Logic (Gemini 3.5 Flash and Flash-Lite, Gemini Live) on the free Spark plan
- `record`, `just_audio`, `flutter_pcm_sound` for audio; `camera` and Google ML Kit for the presence guide
- `flutter_local_notifications` for reminders
- Local JSON storage on the device; no server

## Run it

```bash
flutter pub get
flutter run
```

Needs a Firebase project with AI Logic enabled (already wired to `hired-aeb6c`; see `lib/firebase_options.dart`).

```bash
flutter analyze
flutter test
```

## Platforms

- **Android:** developed and tested on an emulator. `flutter build apk --release` makes an installable APK.
- **iOS:** set up (bundle id `com.hired.hired`) and built on Codemagic's cloud Macs, then installed with Sideloadly.
  Not yet tested on a device. See [docs/IOS.md](docs/IOS.md).

## Docs

- [docs/STATUS.md](docs/STATUS.md): what is built and how each part was verified
- [docs/DECISIONS.md](docs/DECISIONS.md): why choices were made (free tier, no backend, and so on)
- [docs/DEMO.md](docs/DEMO.md): how demo mode is produced from the real pipelines
- [docs/IOS.md](docs/IOS.md): running on an iPhone without a Mac
- [docs/VARIANCE.md](docs/VARIANCE.md): how much the resume score moves on the same input, and what was done about it
- [docs/COMPARISON.md](docs/COMPARISON.md): Hired against free tools, with a measured head-to-head against plain Gemini
- [docs/USER_TEST.md](docs/USER_TEST.md): a two-week test with ten real students, before any talk of charging
- [docs/plan/roadmap.md](docs/plan/roadmap.md): the build plan

## Project layout

```
lib/
  core/       theme, widgets, storage, audio, AI client, routing
  features/   resume, interview, intro, presence, tracker, progress, home, settings, demo
assets/demo/  scripted recordings, resumes, job descriptions for demo mode
tool/demo/    scripts that generate the demo audio
test/         unit and widget tests
```
