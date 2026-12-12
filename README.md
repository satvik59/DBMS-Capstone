# Payroll & Attendance Management System — DBMS Capstone

A connected five-phase DBMS project using PostgreSQL, Python Flask, HTML and CSS.

## Requirements
- PostgreSQL 14+, Python 3.10+
- `pip install -r requirements.txt`
- Copy `.env.example` to `.env` and set database credentials.
- Create database `payroll_db`, then run:
  1. `psql "$DATABASE_URL" -f sql/01_schema.sql`
  2. `psql "$DATABASE_URL" -f sql/02_routines_triggers.sql`
  3. `psql "$DATABASE_URL" -f sql/03_seed_data.sql`
  4. `flask --app app bootstrap-demo-users`
  5. `python app.py`
- Open http://127.0.0.1:5000

## Demo logins
HR `hr@demo.local` / `HRDemo@123`
Admin `admin@demo.local` / `AdminDemo@123`
Employee `employee@demo.local` / `EmployeeDemo@123`

Change demo passwords before deployment. Demo passwords are hashed by the Flask CLI command.

## Phase coverage
1. ER/data model, relational schema, PK/FK/CHECK/UNIQUE constraints, 3NF rationale.
2. Salary/tax functions, payroll procedure, attendance and leave validation triggers, payroll audit trigger.
3. Attendance summary, salary slip, late report, indexes and EXPLAIN examples.
4. HR/Admin vs Employee route authorization, payroll transaction with commit/rollback, test cases.
5. Flask UI with role-specific dashboards, employee list, attendance report and payroll management.

## Assumptions
INR currency; late after shift start + 10 minutes; monthly unpaid leave deduction prorated over 30 days. Tax is a simplified illustrative progressive model, not current statutory tax advice. Employee dashboard queries are restricted to the signed-in employee. For production add CSRF, HTTPS, MFA, secrets management, database least privilege/RLS, backups and statutory tax review.
