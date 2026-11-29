# UX flows and screen wireframes
The panels below show content order and interactions. Use a single column for patients, even on desktop. Give staff a wider workspace when room permits.

## Patient booking
| Book at Apollo Clinic |
|---|
| General outpatient clinic · Dr Meera |
| Choose date · Mon 30 Nov |
| Morning slots · [10:30] [10:45] [11:00] |
| Selected · 10:45 AM IST |
| I need to leave by · [11:30 AM] (optional) |
| [Confirm appointment] |

Authenticate before confirming. On collision keep date and deadline, focus the message “10:30 was just booked,” then present alternatives. On success open My Visit with the confirmed time.

## My Visit during a delay
| My Visit |
|---|
| Booked · 10:45 AM · Apollo Clinic |
| Estimated consultation · 11:10–11:25 |
| Estimated finish · 11:25–11:40 |
| You may miss your 11:30 departure. Updated 10:12. |
| [Keep my visit]   [Find another time] |
| [Ask about my appointment] |

Find another time opens a sheet showing current and proposed bookings. The final action names the target time. If it was taken, restore the confirmed booking view. An open-ended pause shows “Timing pending. Reception will update this screen.” Offline views show the last sync and disable commits until online.

## Reception workspace
| Today's queue | Selected visit |
|---|---|
| Dr Meera · [Pause queue] | Roshan · booked 10:45 |
| Waiting · Aman · arrived 10:14 | Arrival · pending |
| Booked · Roshan · 10:45 | [Check in Roshan] |
| Completed visits (collapsed) | [Change queue order] · reason required |

On a phone open visit details in a sheet. Pause opens a dialog with an optional expected restart and the number of affected visits. Label scheduled time and actual arrival separately. Empty day shows the selected date and next refresh status.

## Clinician workspace
| Visit note | Draft summary |
|---|---|
| Saved note · version 2 | Patient reports improvement. [View source] |
| Follow-up in two weeks. | Follow-up in two weeks. [View source] |
| [Save changes] | [Edit draft] [Approve instructions] |
| [Complete visit] | Draft status · awaiting review |

Select a source to highlight the exact sentence. On phones stack note and draft. A failed generation shows “Note saved. Retry summary.” Completing a visit and approving instructions are independent actions.

## Interaction acceptance
Give every action a text label, keyboard focus and accessible name. Pair status colors with words. Announce conflicts and confirmations once to screen readers. Use at least 48 logical pixels for primary touch targets. Check text enlargement, focus restoration after dialogs, and scrolling on narrow screens.
