INSERT INTO departments(department_name) VALUES('Engineering'),('Human Resources'),('Finance')
ON CONFLICT DO NOTHING;
INSERT INTO employees(department_id,employee_code,full_name,email,hire_date)
SELECT d.department_id,x.code,x.name,x.email,x.hire
FROM (VALUES
('EMP001','Aarav Sharma','aarav@demo.local','2024-01-15'::date,'Engineering'),
('EMP002','Diya Patel','diya@demo.local','2024-02-01'::date,'Engineering'),
('EMP003','Kabir Verma','kabir@demo.local','2024-03-12'::date,'Engineering'),
('EMP004','Ananya Singh','ananya@demo.local','2024-04-05'::date,'Engineering'),
('EMP005','Ishaan Gupta','ishaan@demo.local','2024-05-20'::date,'Engineering'),
('EMP006','Meera Nair','meera@demo.local','2024-06-10'::date,'Human Resources'),
('EMP007','Reyansh Shah','reyansh@demo.local','2024-07-01'::date,'Human Resources'),
('EMP008','Saanvi Rao','saanvi@demo.local','2024-08-14'::date,'Finance'),
('EMP009','Vivaan Joshi','vivaan@demo.local','2024-09-02'::date,'Finance'),
('EMP010','Aadhya Kumar','aadhya@demo.local','2024-10-18'::date,'Finance'),
('EMP011','Arjun Das','arjun@demo.local','2024-11-03'::date,'Engineering'),
('EMP012','Myra Kapoor','myra@demo.local','2024-12-11'::date,'Engineering')
) x(code,name,email,hire,dept) JOIN departments d ON d.department_name=x.dept
ON CONFLICT DO NOTHING;
INSERT INTO salary_structures(employee_id,effective_from,basic_monthly,hra_monthly,allowance_monthly)
SELECT employee_id,'2025-01-01',30000+(employee_id%5)*5000,12000+(employee_id%3)*1500,5000+(employee_id%4)*1000
FROM employees ON CONFLICT DO NOTHING;
INSERT INTO attendance(employee_id,attendance_date,check_in,check_out,status,remarks)
SELECT e.employee_id,d::date,
 (d::date+TIME '09:20'+((e.employee_id%5)*INTERVAL '5 minutes')) AT TIME ZONE 'Asia/Kolkata',
 (d::date+TIME '18:00') AT TIME ZONE 'Asia/Kolkata',
 'PRESENT','Seeded demo attendance'
FROM employees e CROSS JOIN generate_series(DATE '2026-09-01',DATE '2026-11-30',INTERVAL '1 day') d
WHERE EXTRACT(ISODOW FROM d)<6
ON CONFLICT(employee_id,attendance_date) DO NOTHING;
