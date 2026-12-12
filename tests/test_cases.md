# Manual Test Cases
1. Valid HR login opens HR dashboard.
2. Invalid password is rejected.
3. Employee login shows only that employee's attendance and payslips.
4. Employee direct request to `/employees` returns HTTP 403.
5. Duplicate attendance employee/date is rejected by UNIQUE constraint.
6. Late check-in beyond shift start + 10 minutes sets is_late via trigger.
7. Check-out earlier than check-in is rejected.
8. Overlapping approved leave for one employee is rejected.
9. Payroll insert creates payroll_audit row via AFTER trigger.
10. Duplicate payroll employee/month fails; web transaction rolls back all rows in that batch.
11. Attendance report returns present, absent and late totals.
12. Compare EXPLAIN (ANALYZE, BUFFERS) before and after date index.

Transaction demonstration:
```sql
BEGIN;
SELECT generate_payroll(1, DATE '2026-12-01', 1);
ROLLBACK;
```
