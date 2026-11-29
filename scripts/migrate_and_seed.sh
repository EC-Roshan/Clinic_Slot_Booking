#!/bin/bash
set -e
su - postgres -c "psql -d apollo_clinic -f '/mnt/c/Users/ROSHAN  MADDESHIYA/OneDrive/Desktop/Apollo_Clinic_Development_Handoff/supabase/migrations/20261129000000_apollo_clinic_schema.sql'"
su - postgres -c "psql -d apollo_clinic -f '/mnt/c/Users/ROSHAN  MADDESHIYA/OneDrive/Desktop/Apollo_Clinic_Development_Handoff/supabase/seed.sql'"
echo "Schema migration and seed data applied successfully"
