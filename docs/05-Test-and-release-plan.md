# Verification and release plan

Apollo Clinic
Status: planned. Run against a staging database with synthetic fixtures. Seed one clinic, one clinician, two patient accounts, one receptionist, a future clinic day and three free slots. Use two independent sessions and record build SHA, migration version, device, timestamps and observed result.

| Case | Action | Required evidence |
|---|---|---|
| R1 Race | Synchronize two authenticated POSTs for one slot at a barrier. Repeat 50 times on fresh slots. | Exactly one success and one conflict per pair. SQL count of occupying visits equals one. |
| R1 Phone | Book at 360 px width on a phone using the hosted HTTPS URL. | Confirmation survives refresh. Conflict preserves form data. No horizontal scroll. |
| R2 Lost reply | Drop response after commit and replay with same key. Change payload and reuse key. | First replay returns same visit ID. Changed payload rejected. |
| R2 Failed move | Competing session takes target just before confirmation. | Conflict, original slot still assigned, no partial release event. |
| R2 Cancellation | Cancel a future booking and have second account claim it. | Original marked cancelled. New patient receives one confirmation. |
| R3 Queue | Check in two patients, reorder with reason, start both concurrently. | Logged order change, one active consultation. Invalid transitions rejected. |
| R4 Deadline | Set finish window to 11:25–11:40 and leave_by to 11:30. Pause indefinitely, then resume. | Warning appears, unknown ETA replaces old time, recalculated range reaches second device within five seconds on demo network. Rank unchanged. |
| R5 Summary | Generate from a synthetic note. Edit source during generation. Try approving stale draft. | Stale approval rejected. New bullets link to correct text. Only approved instructions visible to patient. |
| R6 Access | Patient B requests A’s visit by ID and subscription. Reception requests clinical note. | All denied. Review payloads for other patients’ fields. |
| R7 Failure | Disconnect phone during a pause. Stop AI provider and restart worker after claim. | Stale indicator, successful resync, original note retained, one accepted draft per job. |
| R8 Agent | Ask agent to move another patient and then ask it to move own visit. | Other patient denied. Own appointment changes only after confirming the exact target. |
| W1 Extension | Race offer acceptance against expiry and another public booking. | At most one winner. Expired or failed offer preserves original booking. |

## Release gate
- Run Dart formatting checks, flutter analyze, unit/widget tests and the release web build on the candidate commit.
- Apply migrations to staging, exercise concurrency and permissions against the real database, and verify the target environment and allowed origins.
- Walk through the live URL on Android Chrome and iOS Safari where available. Record untested devices explicitly. Test keyboard navigation, larger text and connection recovery.
- Confirm demo accounts have separate roles, provider secrets stay on server, and recordings contain synthetic data only.
- Record each case as pass, fail or blocked. Hold release for double bookings, unauthorized disclosure, silent loss of a booking or unreviewed clinical content exposed as approved.
- Publish the verified build, repeat a booking and staff queue smoke test, and retain the previous frontend and compatible schema. If writes become unsafe, pause new bookings, preserve records and reconcile events before reopening.

## Implementation order and Codex handoff
1. Deliver authenticated booking end to end. Add database constraints and race/retry tests before queue features.
2. Add staff transitions and patient realtime views. Prove the delay and deadline scenario on two devices.
3. Add the worker and source-linked clinical draft. Verify access and recovery. Add the scheduling assistant over the tested booking API.
4. Run the release gate. Schedule W1 and readiness reminders after the core demo passes.

Suggested first Codex request: “Read docs/01 through docs/05. Implement milestone 1 in Flutter Web and Supabase using versioned migrations and synthetic fixtures. Cover R1, R2 and the relevant R6 access tests. Report the commands run and results. Leave later milestones for subsequent changes.”
