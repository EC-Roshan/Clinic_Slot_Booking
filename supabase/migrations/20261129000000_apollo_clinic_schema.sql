-- Apollo Clinic PostgreSQL Schema Migration
-- Milestone 1: Patient Booking, Slots, and Concurrency Invariants

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- Enum for visit status
DO $$ BEGIN
    CREATE TYPE visit_status AS ENUM ('booked', 'checked_in', 'in_consultation', 'completed', 'cancelled', 'no_show');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

-- 1. Clinics table
CREATE TABLE IF NOT EXISTS clinics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    location TEXT NOT NULL,
    timezone TEXT NOT NULL DEFAULT 'Asia/Kolkata',
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc', now())
);

-- 2. Staff table
CREATE TABLE IF NOT EXISTS staff (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE CASCADE,
    full_name TEXT NOT NULL,
    email TEXT UNIQUE NOT NULL,
    role TEXT NOT NULL CHECK (role IN ('clinician', 'receptionist')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc', now())
);

-- 3. Patients table
CREATE TABLE IF NOT EXISTS patients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    full_name TEXT NOT NULL,
    email TEXT UNIQUE NOT NULL,
    phone TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc', now())
);

-- 4. Slots table
CREATE TABLE IF NOT EXISTS slots (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE CASCADE,
    clinician_id UUID NOT NULL REFERENCES staff(id) ON DELETE CASCADE,
    starts_at TIMESTAMPTZ NOT NULL,
    ends_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc', now()),
    CONSTRAINT uq_slots_clinician_start UNIQUE (clinician_id, starts_at),
    CONSTRAINT chk_slot_duration CHECK (ends_at > starts_at)
);

-- 5. Visits table
CREATE TABLE IF NOT EXISTS visits (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    slot_id UUID NOT NULL REFERENCES slots(id) ON DELETE RESTRICT,
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
    status visit_status NOT NULL DEFAULT 'booked',
    leave_by TIMESTAMPTZ,
    checked_in_at TIMESTAMPTZ,
    revision INT NOT NULL DEFAULT 1,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc', now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc', now())
);

-- Core Invariant: One active booking per slot
-- Booked, CheckedIn, InConsultation, and Completed appointments occupy the slot.
-- Cancelled visits free their slot, permitting new bookings.
CREATE UNIQUE INDEX IF NOT EXISTS idx_visits_one_active_per_slot
ON visits (slot_id)
WHERE status IN ('booked', 'checked_in', 'in_consultation', 'completed');

-- Index for patient query
CREATE INDEX IF NOT EXISTS idx_visits_patient_status ON visits (patient_id, status);

-- 6. Idempotency store
CREATE TABLE IF NOT EXISTS idempotency_records (
    key TEXT PRIMARY KEY,
    actor_id UUID NOT NULL,
    payload_hash TEXT NOT NULL,
    response JSONB NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc', now())
);

-- 7. Visit audit events
CREATE TABLE IF NOT EXISTS visit_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    visit_id UUID NOT NULL REFERENCES visits(id) ON DELETE CASCADE,
    actor_id UUID,
    event_type TEXT NOT NULL,
    payload JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc', now())
);

-- 8. Atomic Booking RPC Function
CREATE OR REPLACE FUNCTION book_appointment(
    p_slot_id UUID,
    p_patient_id UUID,
    p_leave_by TIMESTAMPTZ DEFAULT NULL,
    p_idempotency_key TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
AS $$
DECLARE
    v_existing_visit_id UUID;
    v_new_visit RECORD;
    v_slot RECORD;
    v_alternatives JSONB;
    v_stored_response JSONB;
BEGIN
    -- 1. Check idempotency if key provided
    IF p_idempotency_key IS NOT NULL THEN
        SELECT response INTO v_stored_response
        FROM idempotency_records
        WHERE key = p_idempotency_key;

        IF FOUND THEN
            RETURN v_stored_response;
        END IF;
    END IF;

    -- 2. Lock the target slot row explicitly to coordinate competing transactions
    SELECT * INTO v_slot
    FROM slots
    WHERE id = p_slot_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object(
            'success', false,
            'conflict', false,
            'message', 'Slot does not exist'
        );
    END IF;

    -- 3. Check if slot already has an active visit
    SELECT id INTO v_existing_visit_id
    FROM visits
    WHERE slot_id = p_slot_id
      AND status IN ('booked', 'checked_in', 'in_consultation', 'completed');

    IF FOUND THEN
        -- Slot is taken: Query alternative available future slots
        SELECT jsonb_agg(
            jsonb_build_object(
                'id', s.id,
                'starts_at', s.starts_at,
                'ends_at', s.ends_at
            ) ORDER BY s.starts_at ASC
        ) INTO v_alternatives
        FROM slots s
        WHERE s.clinic_id = v_slot.clinic_id
          AND s.clinician_id = v_slot.clinician_id
          AND s.id != p_slot_id
          AND s.starts_at >= date_trunc('day', v_slot.starts_at)
          AND s.starts_at < date_trunc('day', v_slot.starts_at) + interval '1 day'
          AND NOT EXISTS (
              SELECT 1 FROM visits v
              WHERE v.slot_id = s.id
                AND v.status IN ('booked', 'checked_in', 'in_consultation', 'completed')
          );

        RETURN jsonb_build_object(
            'success', false,
            'conflict', true,
            'message', 'Slot was just booked',
            'alternatives', COALESCE(v_alternatives, '[]'::jsonb)
        );
    END IF;

    -- 4. Insert new visit
    INSERT INTO visits (
        slot_id,
        patient_id,
        status,
        leave_by,
        revision,
        created_at,
        updated_at
    )
    VALUES (
        p_slot_id,
        p_patient_id,
        'booked',
        p_leave_by,
        1,
        timezone('utc', now()),
        timezone('utc', now())
    )
    RETURNING * INTO v_new_visit;

    -- 5. Record event
    INSERT INTO visit_events (visit_id, actor_id, event_type, payload)
    VALUES (
        v_new_visit.id,
        p_patient_id,
        'booked',
        jsonb_build_object(
            'slot_id', p_slot_id,
            'leave_by', p_leave_by
        )
    );

    -- 6. Construct response
    v_stored_response := jsonb_build_object(
        'success', true,
        'conflict', false,
        'visit', jsonb_build_object(
            'id', v_new_visit.id,
            'slot_id', v_new_visit.slot_id,
            'patient_id', v_new_visit.patient_id,
            'status', v_new_visit.status,
            'leave_by', v_new_visit.leave_by,
            'revision', v_new_visit.revision,
            'created_at', v_new_visit.created_at
        )
    );

    -- 7. Save idempotency if requested
    IF p_idempotency_key IS NOT NULL THEN
        INSERT INTO idempotency_records (key, actor_id, payload_hash, response)
        VALUES (
            p_idempotency_key,
            p_patient_id,
            md5(p_slot_id::text || COALESCE(p_leave_by::text, '')),
            v_stored_response
        )
        ON CONFLICT (key) DO NOTHING;
    END IF;

    RETURN v_stored_response;
EXCEPTION
    WHEN unique_violation THEN
        -- Caught if another transaction committed an active visit concurrently
        SELECT jsonb_agg(
            jsonb_build_object(
                'id', s.id,
                'starts_at', s.starts_at,
                'ends_at', s.ends_at
            ) ORDER BY s.starts_at ASC
        ) INTO v_alternatives
        FROM slots s
        WHERE s.clinic_id = v_slot.clinic_id
          AND s.clinician_id = v_slot.clinician_id
          AND s.id != p_slot_id
          AND NOT EXISTS (
              SELECT 1 FROM visits v
              WHERE v.slot_id = s.id
                AND v.status IN ('booked', 'checked_in', 'in_consultation', 'completed')
          );

        RETURN jsonb_build_object(
            'success', false,
            'conflict', true,
            'message', 'Slot was just booked',
            'alternatives', COALESCE(v_alternatives, '[]'::jsonb)
        );
END;
$$;
