CREATE OR REPLACE FUNCTION annual_tax(p_income NUMERIC)
RETURNS NUMERIC LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE t NUMERIC:=0;
BEGIN
 IF p_income<=300000 THEN RETURN 0; END IF;
 t:=t+GREATEST(LEAST(p_income,600000)-300000,0)*0.05;
 t:=t+GREATEST(LEAST(p_income,900000)-600000,0)*0.10;
 t:=t+GREATEST(LEAST(p_income,1200000)-900000,0)*0.15;
 t:=t+GREATEST(p_income-1200000,0)*0.20;
 RETURN ROUND(t,2);
END; $$;

CREATE OR REPLACE FUNCTION calculate_gross(p_emp BIGINT,p_month DATE)
RETURNS NUMERIC LANGUAGE plpgsql STABLE AS $$
DECLARE s salary_structures%ROWTYPE;
BEGIN
 SELECT * INTO s FROM salary_structures
 WHERE employee_id=p_emp AND effective_from<=p_month
 ORDER BY effective_from DESC LIMIT 1;
 IF NOT FOUND THEN RAISE EXCEPTION 'No salary structure for employee %',p_emp; END IF;
 RETURN ROUND(s.basic_monthly+s.hra_monthly+s.allowance_monthly,2);
END; $$;

CREATE OR REPLACE FUNCTION calculate_monthly_tax(p_gross NUMERIC)
RETURNS NUMERIC LANGUAGE sql IMMUTABLE AS $$
 SELECT ROUND(annual_tax(p_gross*12)/12,2);
$$;

CREATE OR REPLACE FUNCTION validate_attendance()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE shift_time TIME;
BEGIN
 SELECT shift_start INTO shift_time FROM employees WHERE employee_id=NEW.employee_id;
 NEW.is_late:=CASE WHEN NEW.check_in IS NULL THEN FALSE
                   ELSE NEW.check_in::time > shift_time+INTERVAL '10 minutes' END;
 IF NEW.check_out IS NOT NULL AND NEW.check_in IS NOT NULL AND NEW.check_out<=NEW.check_in
 THEN RAISE EXCEPTION 'Check-out must be later than check-in'; END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER trg_attendance_validate BEFORE INSERT OR UPDATE ON attendance
FOR EACH ROW EXECUTE FUNCTION validate_attendance();

CREATE OR REPLACE FUNCTION prevent_overlapping_approved_leave()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.approval_status='APPROVED' AND EXISTS(
  SELECT 1 FROM leave_requests l WHERE l.employee_id=NEW.employee_id
   AND l.approval_status='APPROVED' AND l.leave_id<>COALESCE(NEW.leave_id,-1)
   AND daterange(l.start_date,l.end_date,'[]') &&
       daterange(NEW.start_date,NEW.end_date,'[]'))
 THEN RAISE EXCEPTION 'Approved leave dates overlap'; END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER trg_leave_no_overlap BEFORE INSERT OR UPDATE ON leave_requests
FOR EACH ROW EXECUTE FUNCTION prevent_overlapping_approved_leave();

CREATE OR REPLACE FUNCTION log_payroll_change()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
 IF TG_OP='INSERT' THEN
  INSERT INTO payroll_audit(payroll_id,employee_id,pay_month,operation,new_net_pay)
  VALUES(NEW.payroll_id,NEW.employee_id,NEW.pay_month,'INSERT',NEW.net_pay); RETURN NEW;
 ELSIF TG_OP='UPDATE' THEN
  INSERT INTO payroll_audit(payroll_id,employee_id,pay_month,operation,old_net_pay,new_net_pay)
  VALUES(NEW.payroll_id,NEW.employee_id,NEW.pay_month,'UPDATE',OLD.net_pay,NEW.net_pay); RETURN NEW;
 ELSE
  INSERT INTO payroll_audit(payroll_id,employee_id,pay_month,operation,old_net_pay)
  VALUES(OLD.payroll_id,OLD.employee_id,OLD.pay_month,'DELETE',OLD.net_pay); RETURN OLD;
 END IF;
END; $$;
CREATE TRIGGER trg_payroll_audit AFTER INSERT OR UPDATE OR DELETE ON payroll
FOR EACH ROW EXECUTE FUNCTION log_payroll_change();

CREATE OR REPLACE FUNCTION generate_payroll(p_emp BIGINT,p_month DATE,p_user BIGINT)
RETURNS BIGINT LANGUAGE plpgsql AS $$
DECLARE g NUMERIC; days_unpaid NUMERIC; deduction NUMERIC; tax NUMERIC; net NUMERIC; new_id BIGINT;
BEGIN
 g:=calculate_gross(p_emp,date_trunc('month',p_month)::date);
 SELECT COALESCE(SUM(LEAST(end_date,(date_trunc('month',p_month)+INTERVAL '1 month-1 day')::date)
                  -GREATEST(start_date,date_trunc('month',p_month)::date)+1),0)
 INTO days_unpaid FROM leave_requests
 WHERE employee_id=p_emp AND approval_status='APPROVED' AND leave_type='UNPAID'
 AND start_date<=(date_trunc('month',p_month)+INTERVAL '1 month-1 day')::date
 AND end_date>=date_trunc('month',p_month)::date;
 deduction:=ROUND(LEAST(g,g/30.0*days_unpaid),2);
 tax:=calculate_monthly_tax(GREATEST(g-deduction,0));
 net:=GREATEST(ROUND(g-deduction-tax,2),0);
 INSERT INTO payroll(employee_id,pay_month,gross_pay,unpaid_leave_deduction,tax_deduction,net_pay,generated_by)
 VALUES(p_emp,date_trunc('month',p_month)::date,g,deduction,tax,net,p_user)
 RETURNING payroll_id INTO new_id;
 RETURN new_id;
END; $$;
