# Technical design for Flutter development

Apollo Clinic
Use Flutter Web and Dart for the client, Supabase Auth for identity, PostgreSQL for authoritative state, and a server-side function and durable worker for AI and asynchronous updates. Proposed patient login is email OTP. Use pre-provisioned demo accounts and synthetic notes during evaluation.

## Components
```mermaid
flowchart TD
 F[Flutter patient and staff views] --> A[Supabase Auth]
 F --> S[Authorized API]
 S --> D[(PostgreSQL)]
 D --> J[Job worker]
 J --> M[Summary model]
 J --> D
 D --> U[Scoped realtime updates]
 U --> F
```

## Data model
```mermaid
erDiagram
 CLINIC ||--o{ SLOT : publishes
 CLINIC ||--o{ STAFF : authorizes
 SLOT ||--o{ VISIT : records
 PATIENT ||--o{ VISIT : books
 VISIT ||--o{ NOTE_VERSION : contains
 NOTE_VERSION ||--o{ SUMMARY : supports
 VISIT ||--o{ EVENT : produces
 EVENT ||--o{ JOB : schedules
```
Slot has clinician_id, starts_at and ends_at. Enforce unique clinician and start time for the fixed grid. Visit stores slot_id, patient_id, status, leave_by, checked_in_at and revision. Use a partial unique index on visit(slot_id) for booked, checked_in, in_consultation and completed records. Forbid past slots. Store UTC timestamps and display clinic-local time. Keep staff membership and role server-managed. Model a pause with start, optional expected restart and actual resume. Store summary source offsets, note version, approval actor and timestamp.

## Booking race
```mermaid
sequenceDiagram
 participant R as Roshan
 participant A as Aman
 participant S as Booking API
 participant D as Database
 R->>S: Confirm slot
 A->>S: Confirm same slot
 S->>D: Transaction for Roshan
 S->>D: Transaction for Aman
 D-->>S: One commit and one conflict
 S-->>R: Confirmed if winner
 S-->>A: Alternatives if Roshan won
```
Acquire slot locks in stable ID order for moves. Validate ownership, revision, status and target availability inside the transaction. Update the existing visit and write the event in the same commit. Roll back fully on failure. Deduplicate writes by actor, operation and idempotency key with a payload hash and stored response. Reject key reuse with different payloads. For W1, make every booking path lock the same slot row and check active holds before mutation.

## Proposed API contract
| Method and path | Input | Success and failure |
|---|---|---|
| GET /slots | date, clinician | Available future slots with IDs and times |
| POST /visits | slot_id, optional leave_by, idempotency key | 201 visit and revision, 409 conflict with alternatives |
| GET /visits/{id} | caller identity | Authorized projection with estimate and update time |
| POST /visits/{id}/move or /cancel | revision, key, target slot for move | Updated visit, 409 on stale revision or collision |
| GET /queue | clinician, clinic date | Authorized ordered list |
| POST /queue/pause or /resume | clinician, expected restart if known | Queue revision and affected count |
| POST /visits/{id}/transition | action, revision, reason for override | Updated state or 409 |
| POST /visits/{id}/notes | text, expected note version | Saved version and pending draft job |
| POST /summaries/{id}/approve | reviewed bullets, source version, instructions | Signed review metadata or stale-version conflict |
| POST /assistant | visit ID, user message | Scoped explanation or proposed action for confirmation |

Reject malformed input with 400, unauthenticated calls with 401 and unauthorized requests with 403 or an opaque 404. Restrict database row access and realtime channels to matching roles. Keep provider keys server-side. Redact note bodies, tracking tokens and assistant messages from operational logs.

## Timing and AI
For the demo, use a configurable 15-minute visit duration and a five-minute uncertainty margin. Project service sequentially from now or known restart, accounting for remaining active consultation time and eligible visits ahead. For booked arrivals assume scheduled arrival. Clamp estimated starts to now and scheduled time for future bookings. Add visit duration to the start range for estimated finish. Recalculate on arrival, completion, reorder, pause or resume. If the upper finish estimate exceeds leave_by, display a warning. Validate these heuristics with clinic staff before real use.

Claim jobs with a lease, retry transient failures with backoff, and deduplicate by event and job type. At draft completion compare note version again, reject invented source excerpts and present failures for review. Treat notes as data. Run summarization without scheduling tools. The scheduling assistant may read owned availability and propose changes. A user-confirmed API request performs the write. Never send clinical notes to scheduling tools.
