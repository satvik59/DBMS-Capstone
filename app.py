import os
from functools import wraps
from datetime import date
from dotenv import load_dotenv
from flask import Flask, render_template, request, redirect, url_for, session, flash, abort
from flask_sqlalchemy import SQLAlchemy
from sqlalchemy import text
from werkzeug.security import generate_password_hash, check_password_hash

load_dotenv()
app=Flask(__name__)
app.config["SECRET_KEY"]=os.getenv("FLASK_SECRET_KEY","change-this-secret")
app.config["SQLALCHEMY_DATABASE_URI"]=os.getenv("DATABASE_URL","postgresql+psycopg://payroll_user:change_me@localhost:5432/payroll_db")
app.config["SQLALCHEMY_TRACK_MODIFICATIONS"]=False
db=SQLAlchemy(app)

def q(sql,params=None):
    return db.session.execute(text(sql),params or {})
def user():
    if "uid" not in session: return None
    return q("""SELECT u.user_id,u.email,u.role,u.employee_id,
                COALESCE(e.full_name,'Administrator') full_name
                FROM app_users u LEFT JOIN employees e USING(employee_id)
                WHERE u.user_id=:id AND u.is_active""",{"id":session["uid"]}).mappings().first()
def login_required(fn):
    @wraps(fn)
    def wrap(*a,**kw):
        if not user(): return redirect(url_for("login"))
        return fn(*a,**kw)
    return wrap
def roles(*allowed):
    def deco(fn):
        @wraps(fn)
        @login_required
        def wrap(*a,**kw):
            if user()["role"] not in allowed: abort(403)
            return fn(*a,**kw)
        return wrap
    return deco
@app.context_processor
def inject(): return {"logged_in_user":user()}
@app.route("/")
def index(): return redirect(url_for("dashboard") if user() else url_for("login"))
@app.route("/login",methods=["GET","POST"])
def login():
    if request.method=="POST":
        row=q("SELECT * FROM app_users WHERE lower(email)=lower(:e) AND is_active",{"e":request.form["email"]}).mappings().first()
        if row and check_password_hash(row["password_hash"],request.form["password"]):
            session.clear(); session["uid"]=row["user_id"]; return redirect(url_for("dashboard"))
        flash("Invalid email or password.","error")
    return render_template("login.html")
@app.route("/logout")
def logout(): session.clear(); return redirect(url_for("login"))
@app.route("/dashboard")
@login_required
def dashboard():
    u=user()
    if u["role"] in ("ADMIN","HR"):
        stats={"employees":q("SELECT count(*) FROM employees WHERE is_active").scalar(),
               "present":q("SELECT count(*) FROM attendance WHERE attendance_date=CURRENT_DATE AND status='PRESENT'").scalar(),
               "late":q("SELECT count(*) FROM attendance WHERE attendance_date=CURRENT_DATE AND is_late").scalar(),
               "payroll":q("SELECT count(*) FROM payroll").scalar()}
        return render_template("hr_dashboard.html",stats=stats)
    attendance=q("""SELECT attendance_date,status,is_late,check_in,check_out FROM attendance
                    WHERE employee_id=:eid ORDER BY attendance_date DESC LIMIT 15""",{"eid":u["employee_id"]}).mappings().all()
    slips=q("""SELECT pay_month,gross_pay,tax_deduction,unpaid_leave_deduction,net_pay FROM payroll
               WHERE employee_id=:eid ORDER BY pay_month DESC LIMIT 6""",{"eid":u["employee_id"]}).mappings().all()
    return render_template("employee_dashboard.html",attendance=attendance,slips=slips)
@app.route("/employees")
@roles("ADMIN","HR")
def employees():
    rows=q("""SELECT employee_code,full_name,email,department_name,hire_date
              FROM employees JOIN departments USING(department_id) WHERE is_active ORDER BY employee_code""").mappings().all()
    return render_template("employees.html",rows=rows)
@app.route("/reports")
@roles("ADMIN","HR")
def reports():
    month=request.args.get("month",date.today().replace(day=1).isoformat())
    rows=q("""SELECT e.employee_code,e.full_name,
       COUNT(*) FILTER(WHERE a.status='PRESENT') present,
       COUNT(*) FILTER(WHERE a.status='ABSENT') absent,
       COUNT(*) FILTER(WHERE a.is_late) late
       FROM employees e LEFT JOIN attendance a ON a.employee_id=e.employee_id
       AND a.attendance_date>=CAST(:m AS date)
       AND a.attendance_date<(CAST(:m AS date)+INTERVAL '1 month')
       WHERE e.is_active GROUP BY e.employee_id ORDER BY e.employee_code""",{"m":month}).mappings().all()
    return render_template("reports.html",rows=rows,month=month)
@app.route("/payroll",methods=["GET","POST"])
@roles("ADMIN","HR")
def payroll():
    if request.method=="POST":
        month=date.fromisoformat(request.form["month"]).replace(day=1)
        try:
            ids=q("SELECT employee_id FROM employees WHERE is_active ORDER BY employee_id").scalars().all()
            for eid in ids: q("SELECT generate_payroll(:e,:m,:u)",{"e":eid,"m":month,"u":session["uid"]})
            db.session.commit(); flash(f"Payroll generated for {len(ids)} employees.","success")
        except Exception as ex:
            db.session.rollback(); flash(f"Payroll batch rolled back: {ex}","error")
        return redirect(url_for("payroll"))
    rows=q("""SELECT employee_code,full_name,pay_month,gross_pay,unpaid_leave_deduction,tax_deduction,net_pay
              FROM payroll JOIN employees USING(employee_id) ORDER BY pay_month DESC,employee_code LIMIT 100""").mappings().all()
    return render_template("payroll.html",rows=rows)
@app.errorhandler(403)
def denied(_): return render_template("message.html",title="Access denied",message="Your role cannot access this page."),403
@app.cli.command("bootstrap-demo-users")
def bootstrap():
    accounts=[("hr@demo.local","HRDemo@123","HR",None),
              ("admin@demo.local","AdminDemo@123","ADMIN",None),
              ("employee@demo.local","EmployeeDemo@123","EMPLOYEE",1)]
    for email,pwd,role,eid in accounts:
        q("""INSERT INTO app_users(employee_id,email,password_hash,role)
             VALUES(:eid,:email,:hash,:role)
             ON CONFLICT(email) DO UPDATE SET employee_id=EXCLUDED.employee_id,
             password_hash=EXCLUDED.password_hash,role=EXCLUDED.role""",
          {"eid":eid,"email":email,"hash":generate_password_hash(pwd),"role":role})
    db.session.commit()
    print("Demo users created; change passwords before deployment.")
if __name__=="__main__": app.run(debug=True)
