CREATE TABLE departments (
 department_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 department_name VARCHAR(100) NOT NULL UNIQUE
);
CREATE TABLE employees (
 employee_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 department_id BIGINT NOT NULL REFERENCES departments,
 employee_code VARCHAR(20) NOT NULL UNIQUE,
 full_name VARCHAR(120) NOT NULL,
 email VARCHAR(160) NOT NULL UNIQUE,
 hire_date DATE NOT NULL,
 shift_start TIME NOT NULL DEFAULT '09:30',
 is_active BOOLEAN NOT NULL DEFAULT TRUE
);
CREATE TABLE app_users (
 user_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 employee_id BIGINT UNIQUE REFERENCES employees ON DELETE CASCADE,
 email VARCHAR(160) NOT NULL UNIQUE,
 password_hash TEXT NOT NULL,
 role VARCHAR(12) NOT NULL CHECK(role IN ('ADMIN','HR','EMPLOYEE')),
 is_active BOOLEAN NOT NULL DEFAULT TRUE,
 CHECK ((role='EMPLOYEE' AND employee_id IS NOT NULL) OR role IN ('ADMIN','HR'))
);
CREATE TABLE attendance (
 attendance_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 employee_id BIGINT NOT NULL REFERENCES employees ON DELETE CASCADE,
 attendance_date DATE NOT NULL,
 check_in TIMESTAMPTZ,
 check_out TIMESTAMPTZ,
 status VARCHAR(12) NOT NULL CHECK(status IN ('PRESENT','ABSENT','HALF_DAY','HOLIDAY')),
 is_late BOOLEAN NOT NULL DEFAULT FALSE,
 remarks VARCHAR(250),
 UNIQUE(employee_id,attendance_date),
 CHECK(check_out IS NULL OR check_in IS NULL OR check_out>check_in)
);
CREATE TABLE leave_requests (
 leave_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 employee_id BIGINT NOT NULL REFERENCES employees ON DELETE CASCADE,
 start_date DATE NOT NULL,
 end_date DATE NOT NULL,
 leave_type VARCHAR(20) NOT NULL CHECK(leave_type IN ('PAID','SICK','UNPAID')),
 reason VARCHAR(500),
 approval_status VARCHAR(12) NOT NULL DEFAULT 'PENDING'
   CHECK(approval_status IN ('PENDING','APPROVED','REJECTED')),
 approved_by BIGINT REFERENCES app_users(user_id),
 CHECK(end_date>=start_date)
);
CREATE TABLE salary_structures (
 salary_structure_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 employee_id BIGINT NOT NULL REFERENCES employees ON DELETE CASCADE,
 effective_from DATE NOT NULL,
 basic_monthly NUMERIC(12,2) NOT NULL CHECK(basic_monthly>=0),
 hra_monthly NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK(hra_monthly>=0),
 allowance_monthly NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK(allowance_monthly>=0),
 UNIQUE(employee_id,effective_from)
);
CREATE TABLE payroll (
 payroll_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 employee_id BIGINT NOT NULL REFERENCES employees,
 pay_month DATE NOT NULL,
 gross_pay NUMERIC(12,2) NOT NULL CHECK(gross_pay>=0),
 unpaid_leave_deduction NUMERIC(12,2) NOT NULL DEFAULT 0,
 tax_deduction NUMERIC(12,2) NOT NULL DEFAULT 0,
 net_pay NUMERIC(12,2) NOT NULL CHECK(net_pay>=0),
 generated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 generated_by BIGINT REFERENCES app_users,
 UNIQUE(employee_id,pay_month)
);
CREATE TABLE payroll_audit (
 audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 payroll_id BIGINT NOT NULL,
 employee_id BIGINT NOT NULL,
 pay_month DATE NOT NULL,
 operation VARCHAR(10) NOT NULL,
 old_net_pay NUMERIC(12,2),
 new_net_pay NUMERIC(12,2),
 changed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 changed_by TEXT NOT NULL DEFAULT CURRENT_USER
);
CREATE INDEX idx_attendance_date_employee ON attendance(attendance_date,employee_id);
CREATE INDEX idx_attendance_employee_date ON attendance(employee_id,attendance_date);
CREATE INDEX idx_leave_employee_dates ON leave_requests(employee_id,start_date,end_date);
CREATE INDEX idx_payroll_month_employee ON payroll(pay_month,employee_id);
CREATE INDEX idx_salary_employee_effective ON salary_structures(employee_id,effective_from DESC);
