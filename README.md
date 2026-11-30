# Apollo Clinic — Outpatient Scheduling & Consultation System

A modern, mobile-first outpatient clinic frontend built with Flutter Web, Dart, and local atomic persistence. Designed for seamless appointment booking, live arrival & wait-time tracking, queue management, and doctor care instruction delivery.

---

## 🚀 Live Preview & Test Accounts

The app is fully configured for offline and local testing without Docker, WSL, or an external backend. Passwords are securely hashed (FNV-1a polynomial salted hash) before persistence in local storage (`SharedPreferences`).

### Preconfigured Test Credentials

| Role | Email Address | Password | Name / Description |
| :--- | :--- | :--- | :--- |
| **Reception Desk** | `reception@apolloclinic.com` | `Reception#2026` | Sunita (Front Desk Queue Coordinator) |
| **Doctor Portal** | `doctor.meera@apolloclinic.com` | `Doctor#2026` | Dr Meera (General Physician) |
| **Patient Profile 1** | `roshan@example.com` | `Roshan#2026` | Roshan Maddeshiya (Active Patient) |
| **Patient Profile 2** | `aman@example.com` | `Aman#2026` | Aman Kumar (Synthetic Patient) |

> [!TIP]
> You can also register a brand new patient account directly via **"Create patient account"** on the Patient Sign In screen.

---

## 🏛️ Application Architecture & Routes

The application features dedicated role-based routes with URL preservation and authentication guards:

- `/`: **Public Landing Page**
  - Responsive hero layout with editorial typography: *"Plan your clinic visit around your day."*
  - Custom offline 3D-style isometric clinic illustration featuring layered architecture, glass windows, recessed entrance, a 3D isometric tree, and grounded shadows.
  - Three-step care journey overview: *1. Choose a slot*, *2. Track your visit*, *3. Review instructions*.
  - Direct entry points for Patient Sign In and Staff Sign In (Reception Desk & Doctor Portal).
- `/login/patient`: Patient login with show/hide password and link to account registration.
- `/register/patient`: Full patient registration (Name, Email, Password, Confirm Password, validation against duplicates and mismatches).
- `/login/reception`: Dedicated Reception Desk portal login.
- `/login/doctor`: Dedicated Doctor Consultation portal login.
- `/patient/dashboard`: Personal patient dashboard displaying upcoming appointments, arrival guidance, and past doctor care instructions.
- `/patient/book`: 7-day slot selector (09:30 AM – 02:30 PM), morning/afternoon grouping, departure deadline (`"I need to leave by..."`), and atomic booking confirmation.
- `/patient/visits`: Standalone **My Visit** tracker with live consultation window, delay alerts, conflict resolution, and atomic rescheduling.
- `/reception`: Reception desk queue management for today's scheduled, waiting, in-consultation, and completed patients, with delay broadcasting (`+10m`, `+15m`, `+30m`) and queue pause/resume controls.
- `/doctor`: Clinician consultation desk with checked-in queue, active patient consultation, draft notes, care instruction approval, and visit completion.

---

## 🧪 Testing & Verification

Run tests and analysis locally with Flutter:

```bash
# Verify code health and linting (0 issues)
flutter analyze

# Run unit, widget, and concurrency test suite (10/10 passed, 1 hosted test skipped)
flutter test
```

### Verified Test Suite
1. **Public Landing Page**: Tests hero typography, booking CTA, header, and 3-step explanation.
2. **Route Protection & Redirection**: Tests that unauthenticated users attempting to access protected pages are safely redirected to the login flow.
3. **Patient End-to-End Booking**: Tests slot selection with checkmarks, departure deadline setting, specific confirmation actions (`Confirm 10:45 AM`), and transition into the My Visit tracker.
4. **Patient Account Registration**: Tests inline validation, duplicate prevention, and patient account creation.
5. **Staff Role Switching & Workspace Isolation**: Tests Reception Desk access, queue actions, and sign out back to the landing page.
6. **Doctor Consultation & Release of Instructions**: Tests starting a consultation, saving clinical notes, and releasing care instructions to the patient's visit tracker.
7. **Concurrency & Race Condition Verification**: Confirms that when two patients concurrently request the same slot, exactly one succeeds and the other receives a conflict with immediate alternatives.
