#!/bin/bash
set -e
service postgresql start || true
su - postgres -c "psql -c \"ALTER USER postgres WITH PASSWORD 'postgres';\""
su - postgres -c "psql -tc \"SELECT 1 FROM pg_database WHERE datname = 'apollo_clinic'\" | grep -q 1 || psql -c \"CREATE DATABASE apollo_clinic;\""
echo "PostgreSQL setup complete"
