# Software requirements

Apollo Clinic
Baseline v1 • Requirement identifiers connect implementation to the release tests.

| ID | Observable rule |
|---|---|
| R1 Booking | Accept only a future published slot. Admit one occupying appointment per slot. On conflict return current alternatives and preserve patient input. |
| R2 Retry and move | Replaying the same operation returns its original outcome. A move requires explicit confirmation. Commit release and acquisition together. Cancellation of a booked visit frees its future slot. |
| R3 Queue | Reception sees appointments for the clinic-local day and checks arrivals in. Order waiting patients by appointment time, then check-in time and ID. Late arrivals enter on check-in. Reception may reorder with a recorded reason. Allow one consultation in progress. |
| R4 Timing | A known delay updates the estimate and its timestamp. An indefinite pause hides obsolete estimates. A finish window extending past the patient's optional deadline triggers a keep-or-move choice. Deadlines never affect queue rank. |
| R5 Notes | The assigned clinician saves a versioned note. AI produces editable bullets with exact supporting excerpts. Require clinician approval before releasing patient-facing instructions. A note edit invalidates the old draft. |
| R6 Access | Patients access their own visit. Reception can manage the schedule. Clinical records require the assigned clinician. Enforce authorization on reads, writes, subscriptions and assistant tools. |
| R7 Recovery | Show the last update during disconnection. On reconnect fetch authoritative state. Preserve saved notes on AI failure and offer retry. |
| R8 Assistant | Resolve visit and clinic from authenticated context. Read real availability, explain uncertainty, and require confirmation against a specific slot before committing a change. |
| W1 Later waitlist | FIFO among eligible opt-ins matching the time window. Hold for five minutes using server time. Acceptance atomically swaps slots. Expiry keeps the original visit and advances the offer. |

## Appointment lifecycle
```mermaid
stateDiagram-v2
    [*] --> Booked
    Booked --> Booked: Confirm move
    Booked --> Cancelled
    Booked --> CheckedIn
    Booked --> NoShow: Reception confirms after slot
    CheckedIn --> InConsultation
    InConsultation --> Completed
```
Completed, Cancelled and NoShow are terminal. Reject invalid transitions and stale updates. A clinic pause affects timing independently of appointment state.

## Permissions
| Action | Patient | Reception | Clinician |
|---|---|---|---|
| Book or change a future booked visit | Own | Assisted, clinic scope | — |
| View live queue | Own status only | Clinic | Assigned queue |
| Check in, reorder, mark no-show, pause | — | Yes | Pause assigned queue |
| Start and complete consultation | — | — | Assigned visit |
| Read or edit notes, approve summary | — | — | Assigned visit |
| Read released instructions | Own | — | Assigned visit |

## Automation boundaries
| Trigger | Automatic action | Confirmation or recovery |
|---|---|---|
| Queue change | Recompute affected windows, publish minimal visit updates | Staff supplies pause or resume time. Unknown restart displays timing pending. |
| Patient asks for alternatives | Fetch open slots and explain options | Confirm exact slot. Recheck inside transaction. |
| Note saved | Enqueue version-specific draft | Clinician reviews. Retry transient failures and expose failed jobs. |
| Cancellation in W1 | Create next eligible offer | Patient accepts. Expiry worker retries safely. |
