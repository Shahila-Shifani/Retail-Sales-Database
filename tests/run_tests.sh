#!/usr/bin/env bash
# Runs the constraint tests and the data quality fault-injection test.
# Usage: ./tests/run_tests.sh [mysql options, e.g. -uroot -p]
# The fault-injection test works on a scratch database (retail_dq_scratch)
# that is created and dropped by this script; retail_data_warehouse is not changed.
set -u
cd "$(dirname "$0")/.."
MYSQL="mysql $*"

echo "=== 1. Constraint tests (every statement below should report an error) ==="
$MYSQL --force --table < tests/constraint_tests.sql 2>&1 | grep -v "^mysql: \[Warning\]"

echo
echo "=== 2. Data quality fault injection on scratch database ==="
$MYSQL -e "DROP DATABASE IF EXISTS retail_dq_scratch; CREATE DATABASE retail_dq_scratch;"
sed 's/retail_data_warehouse/retail_dq_scratch/g' sql/02_create_tables.sql | $MYSQL
sed 's/retail_data_warehouse/retail_dq_scratch/g' sql/03_insert_sample_data.sql | $MYSQL
$MYSQL < tests/inject_faults.sql
echo "--- DQ00 summary against the faulty copy ---"
sed 's/retail_data_warehouse/retail_dq_scratch/g' sql/05_data_quality_checks.sql \
  | awk '/^-- DQ01\./{exit} {print}' | $MYSQL --table
$MYSQL -e "DROP DATABASE retail_dq_scratch;"
