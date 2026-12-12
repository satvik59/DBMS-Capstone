-- Monthly attendance summary
SELECT e.employee_code,e.full_name,
 COUNT(*) FILTER(WHERE a.status='PRESENT') present_days,
 COUNT(*) FILTER(WHERE a.status='ABSENT') absent_days,
 COUNT(*) FILTER(WHERE a.is_late) late_marks
FROM employees e LEFT JOIN attendance a ON a.employee_id=e.employee_id
 AND a.attendance_date>=DATE '2026-11-01' AND a.attendance_date<DATE '2026-12-01'
GROUP BY e.employee_id ORDER BY e.employee_code;

-- Employee salary slips for selected month
SELECT e.employee_code,e.full_name,p.pay_month,p.gross_pay,p.unpaid_leave_deduction,
 p.tax_deduction,p.net_pay FROM payroll p JOIN employees e USING(employee_id)
WHERE p.pay_month=DATE '2026-11-01' ORDER BY e.employee_code;

-- Late marks report
SELECT e.employee_code,e.full_name,a.attendance_date,a.check_in,e.shift_start
FROM attendance a JOIN employees e USING(employee_id)
WHERE a.is_late AND a.attendance_date>=DATE '2026-11-01'
 AND a.attendance_date<DATE '2026-12-01'
ORDER BY a.attendance_date,e.employee_code;

-- Run this before and after adding idx_attendance_date_employee; compare plan and buffers.
EXPLAIN (ANALYZE,BUFFERS)
SELECT employee_id,COUNT(*) FROM attendance
WHERE attendance_date BETWEEN DATE '2026-11-01' AND DATE '2026-11-30'
GROUP BY employee_id;
