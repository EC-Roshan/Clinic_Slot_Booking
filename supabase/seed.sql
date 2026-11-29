-- Synthetic Fixtures for Apollo Clinic Demo & Concurrency Testing
-- Date: Mon 30 Nov 2026 (Asia/Kolkata timezone)

-- 1. Insert Apollo Clinic
INSERT INTO clinics (id, name, location, timezone)
VALUES (
    'a0000000-0000-0000-0000-000000000001',
    'Apollo Clinic',
    'Indiranagar, Bengaluru',
    'Asia/Kolkata'
)
ON CONFLICT (id) DO NOTHING;

-- 2. Insert Clinician (Dr Meera) and Receptionist (Neha)
INSERT INTO staff (id, clinic_id, full_name, email, role)
VALUES 
    (
        'b0000000-0000-0000-0000-000000000001',
        'a0000000-0000-0000-0000-000000000001',
        'Dr Meera',
        'meera@apolloclinic.com',
        'clinician'
    ),
    (
        'b0000000-0000-0000-0000-000000000002',
        'a0000000-0000-0000-0000-000000000001',
        'Neha',
        'neha@apolloclinic.com',
        'receptionist'
    )
ON CONFLICT (id) DO NOTHING;

-- 3. Insert Synthetic Patients: Roshan and Aman
INSERT INTO patients (id, full_name, email, phone)
VALUES
    (
        'c0000000-0000-0000-0000-000000000001',
        'Roshan Maddeshiya',
        'roshan@example.com',
        '+919876543210'
    ),
    (
        'c0000000-0000-0000-0000-000000000002',
        'Aman Kumar',
        'aman@example.com',
        '+919876543211'
    )
ON CONFLICT (id) DO NOTHING;

-- 4. Insert Morning Slots on Mon 30 Nov 2026 (Asia/Kolkata is UTC+5:30)
-- 10:30 AM IST = 05:00 UTC
-- 10:45 AM IST = 05:15 UTC
-- 11:00 AM IST = 05:30 UTC
-- 11:15 AM IST = 05:45 UTC
-- 11:30 AM IST = 06:00 UTC
INSERT INTO slots (id, clinic_id, clinician_id, starts_at, ends_at)
VALUES
    (
        'd0000000-0000-0000-0000-000000000001',
        'a0000000-0000-0000-0000-000000000001',
        'b0000000-0000-0000-0000-000000000001',
        '2026-11-30 05:00:00+00',
        '2026-11-30 05:15:00+00'
    ),
    (
        'd0000000-0000-0000-0000-000000000002',
        'a0000000-0000-0000-0000-000000000001',
        'b0000000-0000-0000-0000-000000000001',
        '2026-11-30 05:15:00+00',
        '2026-11-30 05:30:00+00'
    ),
    (
        'd0000000-0000-0000-0000-000000000003',
        'a0000000-0000-0000-0000-000000000001',
        'b0000000-0000-0000-0000-000000000001',
        '2026-11-30 05:30:00+00',
        '2026-11-30 05:45:00+00'
    ),
    (
        'd0000000-0000-0000-0000-000000000004',
        'a0000000-0000-0000-0000-000000000001',
        'b0000000-0000-0000-0000-000000000001',
        '2026-11-30 05:45:00+00',
        '2026-11-30 06:00:00+00'
    ),
    (
        'd0000000-0000-0000-0000-000000000005',
        'a0000000-0000-0000-0000-000000000001',
        'b0000000-0000-0000-0000-000000000001',
        '2026-11-30 06:00:00+00',
        '2026-11-30 06:15:00+00'
    )
ON CONFLICT (id) DO NOTHING;
