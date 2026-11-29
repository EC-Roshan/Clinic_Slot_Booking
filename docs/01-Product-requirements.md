# Apollo Clinic outpatient booking and live queue
Product requirements • BuildScale challenge • Planning baseline v1

## Product decision
Give patients a reliable booking and enough information to decide when to arrive. Give reception a single view of bookings and arrivals. Give the clinician a way to review a concise, evidence-linked draft of a visit note.

## One clinic day
Roshan has a college presentation and needs to leave the clinic by 11:30. He and Aman choose 10:30 on separate phones. Aman wins the slot. Roshan keeps his entered details and books 10:45. When Dr Meera runs late, Neha updates the queue once. Roshan sees an estimated finish of 11:25–11:40 and asks for an afternoon appointment. He keeps his morning booking until his move succeeds. Neha checks him in when he arrives. Dr Meera saves her note, reviews the draft beside its source, then completes the visit.

## Scope and priorities
| Release | Included outcome |
|---|---|
| Core challenge | Phone-accessible Flutter Web booking, conflict handling, staff queue and clinician-reviewed AI summaries |
| Signature v1 experience | Leave-by deadline, live delay updates, private visit screen, confirmed rescheduling and a scheduling assistant |
| Subsequent milestone | Opt-in cancellation waitlist, expiring offers and readiness reminders sourced from approved instructions |
| Later discovery | Temporary step-away policy, SMS delivery, multiple clinicians and integration with hospital records |

## Success measures for the demo
Two competing bookings yield one confirmed appointment. A failed move preserves the original booking. A queue pause appears on a connected second device within five seconds under demo network conditions. Every approved summary bullet is traceable to the saved note version. A patient completes booking on a 360-pixel-wide phone without horizontal scrolling.

## Working assumptions and validation
One outpatient clinic, one clinician, 15-minute slots, clinic time Asia/Kolkata, synthetic records and in-app updates. Roshan is the project owner. Before a clinic pilot, interview reception about late arrivals, ask a clinician to review the estimate rules, and observe a patient completing the booking flow. Record changes and reasons in the relevant requirement. These are proposed policies pending clinic review.
