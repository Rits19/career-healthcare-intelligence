#!/usr/bin/env bash
# Rebuilds jobs.db from scratch and runs the analysis queries.
set -e
python3 scripts/generate_seed.py
rm -f jobs.db
sqlite3 jobs.db < sql/01_schema.sql
sqlite3 jobs.db < sql/02_seed.sql
sqlite3 jobs.db < sql/03_queries.sql
