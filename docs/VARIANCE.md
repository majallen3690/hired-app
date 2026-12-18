# How much the resume score moves on the same input

The council review of the app said the readiness number cannot be trusted if it moves when nothing changes: the
resume match had been seen at 79, 67 and 59 on the same resume and job. This is what was measured, what was changed,
and what is still true.

## How it was measured

`lib/dev/variance_probe.dart` runs inside the app on the emulator (`--dart-define=VARIANCE_PROBE=true`) and scores
the same input again and again through the app's real code. Input: the demo persona's second resume
(`assets/demo/resumes.json`, `v2`) and the Razorpay job (`assets/demo/jds/razorpay.txt`). Raw runs and summaries
are in [variance/](variance/). Statistics come from `lib/dev/spread.dart` (sample standard deviation), which has
its own tests.

Run it again:

```
flutter run --dart-define=VARIANCE_PROBE=true --dart-define=VARIANCE_LABEL=name
# optional: --dart-define=VARIANCE_RUNS=10 --dart-define=VARIANCE_ONLY=match,legacy,naive1,naive0,interview,intro
#           --dart-define=VARIANCE_MODEL=gemini-3.5-flash-lite
adb pull /sdcard/Android/data/com.hired.hired/files/variance_name.json docs/variance/
```

## Why it moved

Temperature was already 0. The match asked the model, in one call, to write the job's requirement list and grade the
resume against it. The list came back with 10 to 14 items, 6 to 11 of them "required", a different list each run.
The keyword score is a share of that list, so its total changed every time. The semantic score was a free decimal
per item and the rubric three free numbers from 0 to 100, which drifted too.

## What changed

1. **The job's requirement list is read once, from the job description alone, and kept on the phone**
   (`JdRequirementCache`, keyed by the job text with spacing and case ignored). Every resume and every rerun is
   graded against the same list. The list cannot shrink: a requirement the model skips is a malformed answer and is
   asked again.
2. **Fixed levels instead of free numbers:** relevance is none, partial or strong (0, 0.5, 1); the rubric is 1 to 5
   with a written anchor for 1, 3 and 5.
3. **Collapse guard:** if most of the matches the model claims lose their evidence to the verbatim check (it wrote
   the lines in its own words), the answer is treated as malformed and asked again, instead of scoring the resume as
   matching nothing. One probe run before the guard scored 32 between runs of 48 to 56 for exactly this reason.
4. **Same pair, same result:** a resume and job already scored return the saved result
   (`MatchResultCache`, newest 20). Any edit to the resume or the job is scored afresh.

Both caches are in the user's data folder, so "Delete my data" removes them.

## Results

Same resume and job, scored repeatedly. "Range" is highest minus lowest.

| Pipeline | Model | Runs | Scores | Range | Std. dev. | Median |
|---|---|---|---|---|---|---|
| Old (one call) | flash | 10 | 58 77 56 61 58 58 56 53 57 60 | 24 | 6.6 | 58 |
| Old (one call) | flash-lite | 8 | 61 68 77 63 69 61 69 73 | 16 | 5.7 | 68.5 |
| New, before the collapse guard | flash-lite | 8 | 48 51 48 **32** 48 56 56 55 | 24 (8 without the 32) | 7.8 | 49.5 |
| New, with the guard | flash-lite | 8 | 52 55 62 61 62 56 62 59 | 10 | 3.9 | 60 |
| New, through the app | any | any | identical (saved result) | 0 | 0 | |

The daily free quota for `gemini-3.5-flash` ran out after the old-pipeline runs, so the new pipeline was measured on
`gemini-3.5-flash-lite`, with the old pipeline run again on the same model the same day for a fair comparison. The
new pipeline has not yet been measured on `flash`.

## What is still true

- **Each fresh grading still moves by up to about 10 points.** What moves now is two or three borderline
  requirements flipping between matched and not, almost always compound ones the model wrote as one item ("Git and
  CI/CD pipelines", "data structures, algorithms and object-oriented design"), which a resume half meets. The
  target from the review (within 3 points) is not met per call. Majority voting over three gradings would tighten
  it but would triple the Gemini calls, and the daily free quota is already the tighter limit.
- **So a change of a few points after editing the resume can be noise.** A rerun of the same resume shows the same
  number (saved result), but a small edit is a fresh grading.
- **Two phones can read the same job differently.** The list is fixed per phone after the first read, but a fresh
  install read the Razorpay job as 15 items once and 12 another time. Sharing one list per job across users would
  need a server, which the app deliberately does not have.
- **The new scores sit lower than the old ones** for the same resume (median about 50 to 60 against 58 to 68): more
  requirements and an anchored rubric. Neither is "correct"; there is no ground truth. The demo's stored resume
  scores were regenerated on `flash` with the new pipeline: 39, 48, 65 (old pipeline: 49, 63, 79).
- **The collapse guard has not been seen to fire live**; no collapse happened in the eight guarded runs. It is
  covered by unit tests.
- **Interview and intro scores were not re-measured.** They already use 1 to 5 levels per answer with quotes; the
  probe has `interview` and `intro` checks ready for a day with `flash` quota.

## Two bugs the first `flash` run found

Regenerating the demo on `flash` (it had only been measured on `flash-lite`) gave 39, 36 and 44, with zero matched
skills on the strongest resume. Two causes:

1. **The requirement list was whole duty sentences.** `flash` returned twelve lines such as "Design and build RESTful
   microservices in Java and Spring Boot", none marked required. No resume states a whole duty, so almost nothing
   matched. The prompt now asks for 1 to 4 word skill names, splits lines that name several skills, and treats items
   under a requirements heading as required. A list where most items run past six words is rejected and retried
   (`sentenceLike`, tested).
2. **Required items could never be graded.** The grading prompt marks them "Java (required)" and the model copied the
   marker back, so the grade did not match "Java" and the call failed twice. This never showed before because the old
   lists had no required items. The matcher now ignores the marker (tested).

After both fixes the list was 15 short skills (13 required) and the demo scored 39, 48, 65 with 4, 5 and 8 matched.
### `flash` run of the new pipeline (2026-12-18, 6 runs each, temperature 0)

| Check | Scores | Spread |
|---|---|---|
| Resume match (v2 vs Razorpay JD) | 54, 54, 61, 54, 59, 53 | 8 points |
| Interview (demo session 2) | 74, 74, 75, 68, 73, 71 | 7 points |
| Intro (speaking content) | 40, 47, 47, 53, 53, 40 | 13 points |

Resume match: the requirement list was identical every run (12 items, 9 required) and the rubric never moved (67).
All of the spread came from two borderline skills, Git and Object-oriented design, being counted as matched in some
runs and not others. Interview stayed within 7 points. Intro content is the least stable check and the place to tighten
next (for example, a fixed criteria list like the resume requirements).

### `gemini-3.8-flash`

The main model was switched to `gemini-3.8-flash` the same day: `gemini-3.5-flash` no longer appears on Google's model
list, and 3.8 is stable and free on Spark. Its first live calls on 2026-12-18 all failed with 503 "Deadline expired"
(a passing outage). On 2026-12-19 it answered:

| Check | Scores |
|---|---|
| Resume match | 58, 58, 57 (same 8 of 16 skills matched every run) |
| Interview | 73, 66 (third run stopped by the quota) |
| Intro | not reached |

Resume matching is much steadier on 3.8 than on 3.5 (1 point against 8). The interview still moves by several points
on fresh calls; in the app a repeat look is answered from the stored answer, so the user sees one number.
`gemini-3.8-flash` has its own free limit of 20 requests a day per project (the error names it), the same as 3.5.
Note: in the probe, interview and intro calls may still fall back to `flash-lite`; a run that falls back should be
discarded.

## The free quota

About a dozen `gemini-3.5-flash` match calls (plus retries) used up the project's daily free quota on the day of
measurement. The quota is per project, not per user, so on the free tier a handful of students using the app on the
same day can run it out for everyone. The error on 2026-12-18 named the limit: 20 `generate_content` requests per
day on the free tier for `flash`. A resume match is two requests (requirements once per job, then grading) and a
retry is another, so one project gets roughly 8 to 10 matches a day on `flash`.

**Fallback.** When `flash` answers with a quota or busy error, every call that uses it retries once on `flash-lite`,
which has its own quota. A resume match graded that way is labelled on the result screen and on compare cards
("Scored by the backup AI"), because the two models score differently: on 2026-12-18 the strongest demo resume
scored 65 on `flash` and 68 on `flash-lite` through the fallback. The demo forge and the variance probe turn the
fallback off, so a measurement never mixes models. This matters more for a launch than the variance does.
