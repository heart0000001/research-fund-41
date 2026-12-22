-- 第41题。请用 MySQL 8.0 客户端执行。只用于首次初始化专用库。
-- CREATE DATABASE 不使用 IF NOT EXISTS。遇到同名库请停止，勿使用 mysql --force。
SET NAMES utf8mb4;
SET time_zone = '+08:00';
SET SESSION sql_mode = 'STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION,ONLY_FULL_GROUP_BY';
SET SESSION default_storage_engine = InnoDB;
CREATE DATABASE research_fund_41 CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE research_fund_41;

CREATE TABLE person (
 person_id VARCHAR(20) PRIMARY KEY, person_name VARCHAR(100) NOT NULL,
 organization VARCHAR(150) NOT NULL, enabled BOOLEAN NOT NULL DEFAULT TRUE CHECK(enabled IN(0,1))
);
CREATE TABLE project_type (
 type_id VARCHAR(20) PRIMARY KEY, type_name VARCHAR(80) NOT NULL UNIQUE,
 enabled BOOLEAN NOT NULL DEFAULT TRUE CHECK(enabled IN(0,1))
);
CREATE TABLE subject (
 subject_id VARCHAR(20) PRIMARY KEY, subject_name VARCHAR(80) NOT NULL UNIQUE,
 is_labor BOOLEAN NOT NULL DEFAULT FALSE CHECK(is_labor IN(0,1)),
 enabled BOOLEAN NOT NULL DEFAULT TRUE CHECK(enabled IN(0,1))
);
CREATE TABLE result_type (
 type_id VARCHAR(20) PRIMARY KEY, type_name VARCHAR(80) NOT NULL UNIQUE,
 enabled BOOLEAN NOT NULL DEFAULT TRUE CHECK(enabled IN(0,1))
);
CREATE TABLE application (
 app_id VARCHAR(24) PRIMARY KEY, title VARCHAR(200) NOT NULL,
 type_id VARCHAR(20) NOT NULL,
 applicant VARCHAR(20) NOT NULL,
 proposed_pi VARCHAR(20) NOT NULL,
 goal TEXT NOT NULL, start_on DATE NOT NULL, end_on DATE NOT NULL,
 estimate DECIMAL(14,2) NOT NULL CHECK(estimate>=0),
 status ENUM('草稿','待形式审查','退回','待评审','待立项决定','已立项','不予立项') NOT NULL DEFAULT '草稿',
 submitted_at DATETIME(6), decided_by VARCHAR(20),
 decided_at DATETIME(6), decision_note VARCHAR(500),
 CHECK(end_on>=start_on),
 FOREIGN KEY(type_id) REFERENCES project_type(type_id),
 FOREIGN KEY(applicant) REFERENCES person(person_id),
 FOREIGN KEY(proposed_pi) REFERENCES person(person_id),
 FOREIGN KEY(decided_by) REFERENCES person(person_id)
);
CREATE TABLE formal_review (
 review_id BIGINT AUTO_INCREMENT PRIMARY KEY, app_id VARCHAR(24) NOT NULL,
 reviewed_by VARCHAR(20) NOT NULL,
 reviewed_at DATETIME(6) NOT NULL, decision ENUM('通过','退回') NOT NULL,
 note VARCHAR(500) NOT NULL,
 FOREIGN KEY(app_id) REFERENCES application(app_id),
 FOREIGN KEY(reviewed_by) REFERENCES person(person_id)
);
CREATE TABLE app_assignment (
 app_id VARCHAR(24) NOT NULL,
 expert_id VARCHAR(20) NOT NULL,
 assigned_by VARCHAR(20) NOT NULL, assigned_at DATETIME(6) NOT NULL,
 PRIMARY KEY(app_id,expert_id),
 FOREIGN KEY(app_id) REFERENCES application(app_id),
 FOREIGN KEY(expert_id) REFERENCES person(person_id),
 FOREIGN KEY(assigned_by) REFERENCES person(person_id)
);
CREATE TABLE app_opinion (
 app_id VARCHAR(24) NOT NULL, expert_id VARCHAR(20) NOT NULL, decision VARCHAR(40) NOT NULL,
 note VARCHAR(500) NOT NULL, submitted_at DATETIME(6) NOT NULL,
 PRIMARY KEY(app_id,expert_id),
 FOREIGN KEY(app_id,expert_id) REFERENCES app_assignment(app_id,expert_id)
);
CREATE TABLE project (
 project_id VARCHAR(24) PRIMARY KEY, app_id VARCHAR(24) NOT NULL UNIQUE,
 title VARCHAR(200) NOT NULL, type_id VARCHAR(20) NOT NULL,
 pi_id VARCHAR(20) NOT NULL,
 start_on DATE NOT NULL, end_on DATE NOT NULL, established_at DATETIME(6) NOT NULL,
 status ENUM('执行中','验收中','验收通过','已关闭') NOT NULL DEFAULT '执行中',
 CHECK(end_on>=start_on), KEY ix_project_filter(pi_id,type_id,status),
 FOREIGN KEY(app_id) REFERENCES application(app_id),
 FOREIGN KEY(type_id) REFERENCES project_type(type_id),
 FOREIGN KEY(pi_id) REFERENCES person(person_id)
);
CREATE TABLE project_member (
 project_id VARCHAR(24) NOT NULL,
 person_id VARCHAR(20) NOT NULL, duty VARCHAR(100) NOT NULL,
 PRIMARY KEY(project_id,person_id),
 FOREIGN KEY(project_id) REFERENCES project(project_id),
 FOREIGN KEY(person_id) REFERENCES person(person_id)
);
CREATE TABLE task_book (
 project_id VARCHAR(24) PRIMARY KEY,
 task_text TEXT NOT NULL, issued_at DATETIME(6) NOT NULL,
 FOREIGN KEY(project_id) REFERENCES project(project_id)
);
CREATE TABLE ratio_rule (
 rule_id BIGINT AUTO_INCREMENT PRIMARY KEY, type_id VARCHAR(20) NOT NULL,
 subject_id VARCHAR(20) NOT NULL,
 valid_from DATE NOT NULL, valid_to DATE, max_pct DECIMAL(5,2) NOT NULL CHECK(max_pct BETWEEN 0 AND 100),
 UNIQUE(type_id,subject_id,valid_from), CHECK(valid_to IS NULL OR valid_to>=valid_from),
 FOREIGN KEY(type_id) REFERENCES project_type(type_id),
 FOREIGN KEY(subject_id) REFERENCES subject(subject_id)
);
CREATE TABLE original_budget (
 project_id VARCHAR(24) PRIMARY KEY,
 approval_ref VARCHAR(80) NOT NULL, approved_total DECIMAL(14,2) NOT NULL CHECK(approved_total>=0),
 confirmed_by VARCHAR(20), confirmed_at DATETIME(6),
 CHECK((confirmed_at IS NULL)=(confirmed_by IS NULL)),
 FOREIGN KEY(project_id) REFERENCES project(project_id),
 FOREIGN KEY(confirmed_by) REFERENCES person(person_id)
);
CREATE TABLE budget_subject (
 project_id VARCHAR(24) NOT NULL,
 subject_id VARCHAR(20) NOT NULL,
 initial_amount DECIMAL(14,2) NOT NULL CHECK(initial_amount>=0), rule_id BIGINT,
 PRIMARY KEY(project_id,subject_id),
 FOREIGN KEY(project_id) REFERENCES original_budget(project_id),
 FOREIGN KEY(subject_id) REFERENCES subject(subject_id),
 FOREIGN KEY(rule_id) REFERENCES ratio_rule(rule_id)
);
CREATE TABLE receipt (
 project_id VARCHAR(24) NOT NULL,
 voucher VARCHAR(80) NOT NULL, received_on DATE NOT NULL,
 amount DECIMAL(14,2) NOT NULL CHECK(amount>0), entered_by VARCHAR(20) NOT NULL,
 PRIMARY KEY(project_id,voucher), KEY ix_receipt_date(project_id,received_on),
 FOREIGN KEY(project_id) REFERENCES project(project_id),
 FOREIGN KEY(entered_by) REFERENCES person(person_id)
);
CREATE TABLE adjustment (
 project_id VARCHAR(24) NOT NULL, adj_no VARCHAR(24) NOT NULL,
 created_by VARCHAR(20) NOT NULL, created_at DATETIME(6) NOT NULL,
 status ENUM('草稿','待审批','退回','已驳回','已生效','已撤销') NOT NULL DEFAULT '草稿',
 cancelled_at DATETIME(6), cancel_reason VARCHAR(500),
 PRIMARY KEY(project_id,adj_no), KEY ix_adjustment_open(project_id,status),
 FOREIGN KEY(project_id) REFERENCES project(project_id),
 FOREIGN KEY(created_by) REFERENCES person(person_id)
);
CREATE TABLE adjustment_round (
 project_id VARCHAR(24) NOT NULL, adj_no VARCHAR(24) NOT NULL, round_no INT UNSIGNED NOT NULL CHECK(round_no>0),
 from_subject VARCHAR(20), to_subject VARCHAR(20), amount DECIMAL(14,2) CHECK(amount>0),
 reason VARCHAR(500), submitted_at DATETIME(6), voided_at DATETIME(6),
 editable TINYINT GENERATED ALWAYS AS (IF(submitted_at IS NULL AND voided_at IS NULL,1,NULL)) STORED,
 PRIMARY KEY(project_id,adj_no,round_no), UNIQUE(project_id,adj_no,editable),
 FOREIGN KEY(project_id,adj_no) REFERENCES adjustment(project_id,adj_no),
 FOREIGN KEY(project_id,from_subject) REFERENCES budget_subject(project_id,subject_id),
 FOREIGN KEY(project_id,to_subject) REFERENCES budget_subject(project_id,subject_id),
 CHECK(from_subject IS NULL OR to_subject IS NULL OR from_subject<>to_subject),
 CHECK(submitted_at IS NULL OR (from_subject IS NOT NULL AND to_subject IS NOT NULL AND amount IS NOT NULL AND reason IS NOT NULL AND CHAR_LENGTH(TRIM(reason))>0 AND voided_at IS NULL))
);
CREATE TABLE adjustment_decision (
 decision_id BIGINT AUTO_INCREMENT PRIMARY KEY,
 project_id VARCHAR(24) NOT NULL, adj_no VARCHAR(24) NOT NULL, round_no INT UNSIGNED NOT NULL,
 decided_by VARCHAR(20) NOT NULL,
 decided_at DATETIME(6) NOT NULL, effective_at DATETIME(6),
 decision ENUM('通过','退回','驳回') NOT NULL, note VARCHAR(500) NOT NULL,
 UNIQUE(project_id,adj_no,round_no), UNIQUE(project_id,decision_id),
 FOREIGN KEY(project_id,adj_no,round_no) REFERENCES adjustment_round(project_id,adj_no,round_no),
 CHECK((decision='通过')=(effective_at IS NOT NULL)),
 KEY ix_adj_decided(project_id,decided_at), KEY ix_adj_effective(project_id,effective_at),
 FOREIGN KEY(decided_by) REFERENCES person(person_id)
);
CREATE TABLE budget_snapshot (
 project_id VARCHAR(24) NOT NULL, decision_id BIGINT NOT NULL, subject_id VARCHAR(20) NOT NULL,
 before_amount DECIMAL(14,2) NOT NULL CHECK(before_amount>=0),
 delta DECIMAL(14,2) NOT NULL CHECK(delta<>0),
 after_amount DECIMAL(14,2) NOT NULL CHECK(after_amount>=0),
 rule_id BIGINT,
 PRIMARY KEY(decision_id,subject_id),
 FOREIGN KEY(project_id,decision_id) REFERENCES adjustment_decision(project_id,decision_id),
 FOREIGN KEY(project_id,subject_id) REFERENCES budget_subject(project_id,subject_id),
 CHECK(after_amount=before_amount+delta),
 FOREIGN KEY(rule_id) REFERENCES ratio_rule(rule_id)
);
CREATE TABLE reimbursement (
 project_id VARCHAR(24) NOT NULL, claim_no VARCHAR(24) NOT NULL,
 created_by VARCHAR(20) NOT NULL, created_at DATETIME(6) NOT NULL,
 status ENUM('草稿','待审核','退回','待入账','已入账','已撤销') NOT NULL DEFAULT '草稿',
 submitted_at DATETIME(6), cancelled_at DATETIME(6), cancel_reason VARCHAR(500),
 PRIMARY KEY(project_id,claim_no), KEY ix_claim_open(project_id,status),
 FOREIGN KEY(project_id) REFERENCES project(project_id),
 FOREIGN KEY(created_by) REFERENCES person(person_id)
);
CREATE TABLE reimbursement_review (
 review_id BIGINT AUTO_INCREMENT PRIMARY KEY, project_id VARCHAR(24) NOT NULL, claim_no VARCHAR(24) NOT NULL,
 reviewed_by VARCHAR(20) NOT NULL, reviewed_at DATETIME(6) NOT NULL,
 decision ENUM('通过','退回') NOT NULL, note VARCHAR(500) NOT NULL,
 FOREIGN KEY(project_id,claim_no) REFERENCES reimbursement(project_id,claim_no),
 FOREIGN KEY(reviewed_by) REFERENCES person(person_id)
);
CREATE TABLE posting (
 project_id VARCHAR(24) NOT NULL, claim_no VARCHAR(24) NOT NULL,
 posted_by VARCHAR(20) NOT NULL, posted_at DATETIME(6) NOT NULL,
 PRIMARY KEY(project_id,claim_no), FOREIGN KEY(project_id,claim_no) REFERENCES reimbursement(project_id,claim_no),
 KEY ix_posted_date(project_id,posted_at),
 FOREIGN KEY(posted_by) REFERENCES person(person_id)
);
CREATE TABLE expense (
 project_id VARCHAR(24) NOT NULL, claim_no VARCHAR(24) NOT NULL, line_no INT UNSIGNED NOT NULL CHECK(line_no>0),
 subject_id VARCHAR(20) NOT NULL, amount DECIMAL(14,2) NOT NULL CHECK(amount>0),
 purpose VARCHAR(300) NOT NULL CHECK(CHAR_LENGTH(TRIM(purpose))>0),
 voucher VARCHAR(80) NOT NULL CHECK(CHAR_LENGTH(TRIM(voucher))>0),
 PRIMARY KEY(project_id,claim_no,line_no),
 FOREIGN KEY(project_id,claim_no) REFERENCES reimbursement(project_id,claim_no),
 FOREIGN KEY(project_id,subject_id) REFERENCES budget_subject(project_id,subject_id)
);
CREATE TABLE labor_payee (
 payee_id VARCHAR(24) PRIMARY KEY, payee_name VARCHAR(100) NOT NULL,
 person_id VARCHAR(20) UNIQUE,
 FOREIGN KEY(person_id) REFERENCES person(person_id)
);
CREATE TABLE labor_payment (
 project_id VARCHAR(24) NOT NULL, claim_no VARCHAR(24) NOT NULL, line_no INT UNSIGNED NOT NULL,
 pay_no INT UNSIGNED NOT NULL CHECK(pay_no>0), payee_id VARCHAR(24) NOT NULL,
 amount DECIMAL(14,2) NOT NULL CHECK(amount>0), voucher VARCHAR(80) NOT NULL,
 PRIMARY KEY(project_id,claim_no,line_no,pay_no),
 FOREIGN KEY(project_id,claim_no,line_no) REFERENCES expense(project_id,claim_no,line_no),
 FOREIGN KEY(payee_id) REFERENCES labor_payee(payee_id)
);
CREATE TABLE indicator (
 project_id VARCHAR(24) NOT NULL, indicator_no INT UNSIGNED NOT NULL,
 label VARCHAR(120) NOT NULL, target_value DECIMAL(14,2), target_text VARCHAR(200),
 PRIMARY KEY(project_id,indicator_no), CHECK(target_value IS NOT NULL OR target_text IS NOT NULL),
 FOREIGN KEY(project_id) REFERENCES task_book(project_id)
);
CREATE TABLE progress_report (
 project_id VARCHAR(24) NOT NULL, period_end DATE NOT NULL,
 narrative TEXT NOT NULL, problems TEXT, evidence VARCHAR(300),
 submitted_by VARCHAR(20) NOT NULL, submitted_at DATETIME(6) NOT NULL,
 PRIMARY KEY(project_id,period_end),
 FOREIGN KEY(project_id) REFERENCES project(project_id),
 FOREIGN KEY(submitted_by) REFERENCES person(person_id)
);
CREATE TABLE indicator_progress (
 project_id VARCHAR(24) NOT NULL, indicator_no INT UNSIGNED NOT NULL, update_no INT UNSIGNED NOT NULL,
 period_end DATE, achieved_value DECIMAL(14,2), achieved_text VARCHAR(200), evidence VARCHAR(300) NOT NULL,
 submitted_by VARCHAR(20) NOT NULL, submitted_at DATETIME(6) NOT NULL,
 PRIMARY KEY(project_id,indicator_no,update_no),
 FOREIGN KEY(project_id,indicator_no) REFERENCES indicator(project_id,indicator_no),
 FOREIGN KEY(project_id,period_end) REFERENCES progress_report(project_id,period_end),
 CHECK(achieved_value IS NOT NULL OR achieved_text IS NOT NULL),
 FOREIGN KEY(submitted_by) REFERENCES person(person_id)
);
CREATE TABLE acceptance (
 project_id VARCHAR(24) NOT NULL, acceptance_no VARCHAR(24) NOT NULL,
 applied_by VARCHAR(20) NOT NULL, applied_at DATETIME(6) NOT NULL,
 evidence VARCHAR(300) NOT NULL,
 PRIMARY KEY(project_id,acceptance_no), KEY ix_acceptance_date(project_id,applied_at),
 FOREIGN KEY(project_id) REFERENCES project(project_id),
 FOREIGN KEY(applied_by) REFERENCES person(person_id)
);
CREATE TABLE acceptance_assignment (
 project_id VARCHAR(24) NOT NULL, acceptance_no VARCHAR(24) NOT NULL,
 expert_id VARCHAR(20) NOT NULL,
 assigned_by VARCHAR(20) NOT NULL, assigned_at DATETIME(6) NOT NULL,
 PRIMARY KEY(project_id,acceptance_no,expert_id),
 FOREIGN KEY(project_id,acceptance_no) REFERENCES acceptance(project_id,acceptance_no),
 FOREIGN KEY(expert_id) REFERENCES person(person_id),
 FOREIGN KEY(assigned_by) REFERENCES person(person_id)
);
CREATE TABLE acceptance_opinion (
 project_id VARCHAR(24) NOT NULL, acceptance_no VARCHAR(24) NOT NULL, expert_id VARCHAR(20) NOT NULL,
 decision VARCHAR(40) NOT NULL, note VARCHAR(500) NOT NULL, submitted_at DATETIME(6) NOT NULL,
 PRIMARY KEY(project_id,acceptance_no,expert_id),
 FOREIGN KEY(project_id,acceptance_no,expert_id) REFERENCES acceptance_assignment(project_id,acceptance_no,expert_id)
);
CREATE TABLE acceptance_decision (
 project_id VARCHAR(24) NOT NULL, acceptance_no VARCHAR(24) NOT NULL,
 decision ENUM('通过','未通过') NOT NULL, note VARCHAR(500) NOT NULL,
 decided_by VARCHAR(20) NOT NULL, decided_at DATETIME(6) NOT NULL,
 PRIMARY KEY(project_id,acceptance_no),
 FOREIGN KEY(project_id,acceptance_no) REFERENCES acceptance(project_id,acceptance_no),
 FOREIGN KEY(decided_by) REFERENCES person(person_id)
);
CREATE TABLE acceptance_indicator (
 project_id VARCHAR(24) NOT NULL, acceptance_no VARCHAR(24) NOT NULL,
 indicator_no INT UNSIGNED NOT NULL, update_no INT UNSIGNED,
 PRIMARY KEY(project_id,acceptance_no,indicator_no),
 FOREIGN KEY(project_id,acceptance_no) REFERENCES acceptance(project_id,acceptance_no),
 FOREIGN KEY(project_id,indicator_no) REFERENCES indicator(project_id,indicator_no),
 FOREIGN KEY(project_id,indicator_no,update_no) REFERENCES indicator_progress(project_id,indicator_no,update_no)
);
CREATE TABLE project_close (
 project_id VARCHAR(24) PRIMARY KEY, acceptance_no VARCHAR(24) NOT NULL,
 closed_by VARCHAR(20) NOT NULL, closed_at DATETIME(6) NOT NULL,
 FOREIGN KEY(project_id,acceptance_no) REFERENCES acceptance_decision(project_id,acceptance_no),
 FOREIGN KEY(closed_by) REFERENCES person(person_id)
);
CREATE TABLE research_result (
 result_id VARCHAR(24) PRIMARY KEY, type_id VARCHAR(20) NOT NULL,
 title VARCHAR(200) NOT NULL, obtained_on DATE NOT NULL, evidence VARCHAR(300) NOT NULL,
 submitted_at DATETIME(6) NOT NULL, KEY ix_result_type_date(type_id,obtained_on),
 FOREIGN KEY(type_id) REFERENCES result_type(type_id)
);
CREATE TABLE result_author (
 result_id VARCHAR(24) NOT NULL,
 person_id VARCHAR(20) NOT NULL,
 author_order INT UNSIGNED NOT NULL CHECK(author_order>0), author_role VARCHAR(80) NOT NULL,
 PRIMARY KEY(result_id,person_id), UNIQUE(result_id,author_order),
 FOREIGN KEY(result_id) REFERENCES research_result(result_id),
 FOREIGN KEY(person_id) REFERENCES person(person_id)
);
CREATE TABLE result_share (
 project_id VARCHAR(24) NOT NULL,
 result_id VARCHAR(24) NOT NULL,
 share_pct DECIMAL(5,2) NOT NULL CHECK(share_pct>0 AND share_pct<=100),
 PRIMARY KEY(project_id,result_id),
 FOREIGN KEY(project_id) REFERENCES project(project_id),
 FOREIGN KEY(result_id) REFERENCES research_result(result_id)
);
CREATE TABLE acceptance_result (
 project_id VARCHAR(24) NOT NULL, acceptance_no VARCHAR(24) NOT NULL, result_id VARCHAR(24) NOT NULL,
 PRIMARY KEY(project_id,acceptance_no,result_id),
 FOREIGN KEY(project_id,acceptance_no) REFERENCES acceptance(project_id,acceptance_no),
 FOREIGN KEY(project_id,result_id) REFERENCES result_share(project_id,result_id)
);
-- 登录名映射人员。角色由 MySQL GRANT 分配，业务范围另行登记。
CREATE TABLE db_identity (
 login_name VARCHAR(32) PRIMARY KEY, person_id VARCHAR(20) NOT NULL,
 all_projects BOOLEAN NOT NULL DEFAULT FALSE CHECK(all_projects IN(0,1)),
 FOREIGN KEY(person_id) REFERENCES person(person_id)
);
CREATE TABLE project_access (
 login_name VARCHAR(32) NOT NULL,
 project_id VARCHAR(24) NOT NULL, PRIMARY KEY(login_name,project_id),
 FOREIGN KEY(login_name) REFERENCES db_identity(login_name),
 FOREIGN KEY(project_id) REFERENCES project(project_id)
);
CREATE TABLE warning_config (
 config_id TINYINT PRIMARY KEY CHECK(config_id=1),
 min_progress_pct DECIMAL(5,2) NOT NULL CHECK(min_progress_pct BETWEEN 0 AND 100),
 below_execution_pct DECIMAL(5,2) NOT NULL CHECK(below_execution_pct BETWEEN 0 AND 100)
);
CREATE INDEX ix_expense_project_subject ON expense(project_id,subject_id,claim_no);

-- 汇总源分别聚合。以下内部视图仅供存储程序与受限视图使用。
CREATE VIEW v_delta AS
 SELECT s.project_id,s.subject_id,SUM(s.delta) AS delta
 FROM budget_snapshot s JOIN adjustment_decision d ON d.decision_id=s.decision_id
 WHERE d.effective_at IS NOT NULL GROUP BY s.project_id,s.subject_id;
CREATE VIEW v_expense_posted AS
 SELECT e.project_id,e.subject_id,p.posted_at,e.claim_no,e.line_no,e.amount,e.purpose,e.voucher,p.posted_by
 FROM posting p JOIN expense e USING(project_id,claim_no);
CREATE VIEW v_subject_current AS
 SELECT b.project_id,b.subject_id,b.initial_amount,b.initial_amount+COALESCE(d.delta,0) AS effective_amount,
        COALESCE(e.spent,0) AS spent,b.initial_amount+COALESCE(d.delta,0)-COALESCE(e.spent,0) AS available
 FROM budget_subject b JOIN original_budget o USING(project_id)
 LEFT JOIN v_delta d USING(project_id,subject_id)
 LEFT JOIN (SELECT project_id,subject_id,SUM(amount) spent FROM v_expense_posted GROUP BY project_id,subject_id) e USING(project_id,subject_id)
 WHERE o.confirmed_at IS NOT NULL;
CREATE VIEW v_unfinished AS
 SELECT project_id,'调剂' AS doc_type,adj_no AS doc_no,status FROM adjustment WHERE status IN ('草稿','待审批','退回')
 UNION ALL
 SELECT project_id,'报销',claim_no,status FROM reimbursement WHERE status IN ('草稿','待审核','退回','待入账');
CREATE VIEW v_signed_in AS
 SELECT a.login_name,a.person_id,a.all_projects FROM db_identity a JOIN person p USING(person_id)
 WHERE a.login_name=SUBSTRING_INDEX(USER(),'@',1) AND p.enabled=1;
CREATE VIEW v_project_scope AS
 SELECT p.project_id FROM project p CROSS JOIN v_signed_in a
 WHERE a.all_projects=1 OR a.person_id=p.pi_id OR EXISTS (
  SELECT 1 FROM project_access x WHERE x.login_name=a.login_name AND x.project_id=p.project_id
 );
CREATE VIEW v_project_file AS
 SELECT p.project_id,p.title,p.pi_id,n.person_name AS pi_name,p.type_id,p.status,p.start_on,p.end_on,t.type_name
 FROM project p JOIN v_project_scope s USING(project_id) JOIN person n ON n.person_id=p.pi_id
 JOIN project_type t ON t.type_id=p.type_id;
CREATE VIEW v_spending AS
 SELECT e.* FROM v_expense_posted e JOIN v_project_scope s USING(project_id);
CREATE VIEW v_result_attribution AS
 SELECT s.project_id,s.result_id,r.type_id,r.title,r.obtained_on,s.share_pct,
        s.share_pct/100 AS result_equivalent,p.pi_id,n.person_name AS pi_name,t.type_name
 FROM result_share s JOIN v_project_scope a USING(project_id) JOIN research_result r USING(result_id)
 JOIN project p USING(project_id) JOIN person n ON n.person_id=p.pi_id
 JOIN result_type t ON t.type_id=r.type_id;
CREATE VIEW v_result_authors AS
 SELECT a.result_id,a.author_order,a.person_id,p.person_name,a.author_role
 FROM result_author a JOIN person p USING(person_id)
 WHERE EXISTS(SELECT 1 FROM v_result_attribution s WHERE s.result_id=a.result_id);
CREATE VIEW v_adjustment_history AS
 SELECT d.project_id,d.adj_no,d.round_no,d.decided_at,d.effective_at,d.decision_id,
        d.decided_by,d.decision,d.note,r.from_subject,r.to_subject,r.amount,r.reason,
        bo.initial_amount AS from_original,bi.initial_amount AS to_original,
        so.before_amount AS from_before,so.after_amount AS from_after,
        si.before_amount AS to_before,si.after_amount AS to_after,
        so.delta AS from_delta,si.delta AS to_delta,so.rule_id AS from_rule,si.rule_id AS to_rule,
        (so.decision_id IS NOT NULL)+(si.decision_id IS NOT NULL) AS snapshot_count
 FROM adjustment_decision d JOIN adjustment_round r USING (project_id,adj_no,round_no)
 JOIN v_project_scope a USING(project_id)
 JOIN budget_subject bo ON bo.project_id=r.project_id AND bo.subject_id=r.from_subject
 JOIN budget_subject bi ON bi.project_id=r.project_id AND bi.subject_id=r.to_subject
 LEFT JOIN budget_snapshot so ON so.decision_id=d.decision_id AND so.subject_id=r.from_subject
 LEFT JOIN budget_snapshot si ON si.decision_id=d.decision_id AND si.subject_id=r.to_subject;
CREATE VIEW v_expert_applications AS
 SELECT a.app_id,a.title,a.goal,a.start_on,a.end_on,a.estimate,x.assigned_at
 FROM app_assignment x JOIN application a USING(app_id)
 JOIN v_signed_in u ON u.person_id=x.expert_id;
CREATE VIEW v_expert_acceptances AS
 SELECT a.project_id,a.acceptance_no,a.applied_at,a.evidence,x.assigned_at
 FROM acceptance_assignment x JOIN acceptance a USING(project_id,acceptance_no)
 JOIN v_signed_in u ON u.person_id=x.expert_id;

-- 待办和可重开的单据与归档报表分开。视图受角色和登录身份约束。
CREATE VIEW v_finance_claim_tasks AS
 SELECT r.project_id,r.claim_no,p.title AS project_title,r.created_by,r.created_at,r.submitted_at,r.status
 FROM reimbursement r JOIN v_project_scope s USING(project_id) JOIN project p USING(project_id)
 WHERE r.status IN('待审核','待入账');
CREATE VIEW v_owner_claim_drafts AS
 SELECT r.project_id,r.claim_no,p.title AS project_title,r.created_by,r.created_at,r.submitted_at,r.status
 FROM reimbursement r JOIN project p USING(project_id) JOIN v_signed_in u ON u.person_id=p.pi_id
 WHERE r.status IN('草稿','退回');
CREATE VIEW v_admin_adjustment_tasks AS
 SELECT a.project_id,a.adj_no,a.status,a.created_by,r.round_no,r.submitted_at,
        r.from_subject,r.to_subject,r.amount,r.reason
 FROM adjustment a JOIN v_project_scope s USING(project_id)
 JOIN adjustment_round r USING(project_id,adj_no)
 WHERE a.status='待审批' AND r.submitted_at IS NOT NULL
 AND NOT EXISTS(SELECT 1 FROM adjustment_decision d
  WHERE d.project_id=r.project_id AND d.adj_no=r.adj_no AND d.round_no=r.round_no);
CREATE VIEW v_admin_application_tasks AS
 SELECT a.app_id,a.title,a.type_id,t.type_name,a.applicant,a.proposed_pi,a.status,a.submitted_at,
        (SELECT COUNT(*) FROM app_assignment x WHERE x.app_id=a.app_id) AS assigned_count,
        (SELECT COUNT(*) FROM app_opinion o WHERE o.app_id=a.app_id) AS opinion_count
 FROM application a JOIN project_type t USING(type_id) CROSS JOIN v_signed_in u
 WHERE a.status IN('待形式审查','待评审','待立项决定');

DELIMITER $$
CREATE FUNCTION rf_now() RETURNS DATETIME(6) NOT DETERMINISTIC NO SQL
 RETURN TIMESTAMPADD(MICROSECOND,UNIX_TIMESTAMP(SYSDATE(6))*1000000,TIMESTAMP('1970-01-01 08:00:00'))$$
CREATE FUNCTION rf_actor() RETURNS VARCHAR(20) NOT DETERMINISTIC READS SQL DATA
BEGIN
 DECLARE actor VARCHAR(20);
 SELECT person_id INTO actor FROM v_signed_in;
 IF actor IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='数据库登录名未映射到启用的业务人员'; END IF;
 RETURN actor;
END$$
CREATE PROCEDURE rf_lock(IN p VARCHAR(24),IN expected VARCHAR(16),IN owner_only BOOLEAN)
BEGIN
 DECLARE state_now VARCHAR(16);
 DECLARE leader VARCHAR(20);
 DECLARE actor VARCHAR(20);
 SET actor=rf_actor();
 SELECT status,pi_id INTO state_now,leader FROM project WHERE project_id=p FOR UPDATE;
 IF state_now IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='项目不存在'; END IF;
 IF expected IS NOT NULL AND state_now<>expected THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='项目状态不允许本次办理'; END IF;
 IF owner_only AND leader<>actor THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='仅本项目负责人可办理'; END IF;
 IF NOT EXISTS(SELECT 1 FROM v_project_scope WHERE project_id=p) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='无该项目的数据权限'; END IF;
END$$
CREATE PROCEDURE rf_assert_executing(IN p VARCHAR(24))
BEGIN
 DECLARE state_now VARCHAR(16);
 SELECT status INTO state_now FROM project WHERE project_id=p FOR UPDATE;
 IF state_now IS NULL OR state_now<>'执行中' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='项目非执行中，拒绝经费写入'; END IF;
END$$
CREATE PROCEDURE rf_require_budget(IN p VARCHAR(24))
BEGIN
 IF NOT EXISTS(SELECT 1 FROM original_budget WHERE project_id=p AND confirmed_at IS NOT NULL) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='原始预算尚未核定'; END IF;
END$$
CREATE TRIGGER bi_reimbursement BEFORE INSERT ON reimbursement FOR EACH ROW
BEGIN
 CALL rf_assert_executing(NEW.project_id);
END$$
CREATE TRIGGER bi_adjustment BEFORE INSERT ON adjustment FOR EACH ROW
BEGIN
 CALL rf_assert_executing(NEW.project_id);
END$$
CREATE TRIGGER bi_posting BEFORE INSERT ON posting FOR EACH ROW
BEGIN
 CALL rf_assert_executing(NEW.project_id);
 IF NOT EXISTS(SELECT 1 FROM reimbursement WHERE project_id=NEW.project_id AND claim_no=NEW.claim_no AND status='待入账') THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='只有待入账单可写入入账记录';
 END IF;
END$$
CREATE TRIGGER bu_reimbursement BEFORE UPDATE ON reimbursement FOR EACH ROW
BEGIN
 IF NEW.status<>OLD.status THEN CALL rf_assert_executing(OLD.project_id); END IF;
END$$
CREATE TRIGGER bu_round_frozen BEFORE UPDATE ON adjustment_round FOR EACH ROW
BEGIN
 IF OLD.submitted_at IS NOT NULL OR OLD.voided_at IS NOT NULL THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='历史调剂轮次已经冻结';
 END IF;
END$$
CREATE TRIGGER bd_round_frozen BEFORE DELETE ON adjustment_round FOR EACH ROW
BEGIN
 IF OLD.submitted_at IS NOT NULL OR OLD.voided_at IS NOT NULL THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='历史调剂轮次已经冻结';
 END IF;
END$$
CREATE TRIGGER bi_expense BEFORE INSERT ON expense FOR EACH ROW
BEGIN
 CALL rf_assert_executing(NEW.project_id);
 
 IF NOT EXISTS(SELECT 1 FROM reimbursement WHERE project_id=NEW.project_id
  AND claim_no=NEW.claim_no AND status IN('草稿','退回')) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='只有草稿或退回单可修改支出明细';
 END IF;
END$$
CREATE TRIGGER bu_expense BEFORE UPDATE ON expense FOR EACH ROW
BEGIN
 CALL rf_assert_executing(OLD.project_id);
 IF NEW.project_id<>OLD.project_id OR NEW.claim_no<>OLD.claim_no OR NEW.line_no<>OLD.line_no THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='支出明细主键已固定';
 END IF;
 IF NOT EXISTS(SELECT 1 FROM reimbursement WHERE project_id=OLD.project_id
  AND claim_no=OLD.claim_no AND status IN('草稿','退回')) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='只有草稿或退回单可修改支出明细';
 END IF;
END$$
CREATE TRIGGER bd_expense BEFORE DELETE ON expense FOR EACH ROW
BEGIN
 CALL rf_assert_executing(OLD.project_id);
 
 IF NOT EXISTS(SELECT 1 FROM reimbursement WHERE project_id=OLD.project_id
  AND claim_no=OLD.claim_no AND status IN('草稿','退回')) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='只有草稿或退回单可修改支出明细';
 END IF;
END$$
CREATE TRIGGER bi_original_line BEFORE INSERT ON budget_subject FOR EACH ROW
BEGIN
 
 CALL rf_assert_executing(NEW.project_id);
 IF EXISTS(SELECT 1 FROM original_budget WHERE project_id=NEW.project_id AND confirmed_at IS NOT NULL) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='原始预算已核定锁定';
 END IF;
END$$
CREATE TRIGGER bu_original_line BEFORE UPDATE ON budget_subject FOR EACH ROW
BEGIN
 IF NEW.project_id<>OLD.project_id OR NEW.subject_id<>OLD.subject_id THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='原始预算明细主键已固定';
 END IF;
 CALL rf_assert_executing(OLD.project_id);
 IF EXISTS(SELECT 1 FROM original_budget WHERE project_id=OLD.project_id AND confirmed_at IS NOT NULL) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='原始预算已核定锁定';
 END IF;
END$$
CREATE TRIGGER bd_original_line BEFORE DELETE ON budget_subject FOR EACH ROW
BEGIN
 
 CALL rf_assert_executing(OLD.project_id);
 IF EXISTS(SELECT 1 FROM original_budget WHERE project_id=OLD.project_id AND confirmed_at IS NOT NULL) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='原始预算已核定锁定';
 END IF;
END$$
CREATE TRIGGER bu_original_budget BEFORE UPDATE ON original_budget FOR EACH ROW
BEGIN
 IF OLD.confirmed_at IS NOT NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='原始预算已核定锁定'; END IF;
END$$

-- 基础目录的编号不变。停用仅改变可选状态。
CREATE PROCEDURE save_person(IN id_in VARCHAR(20),IN name_in VARCHAR(100),IN org_in VARCHAR(150),IN enabled_in BOOLEAN)
BEGIN
 DO rf_actor();
 IF COALESCE(TRIM(id_in),'')='' OR COALESCE(TRIM(name_in),'')='' OR COALESCE(TRIM(org_in),'')=''
 OR enabled_in IS NULL OR enabled_in NOT IN(0,1) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='须填写人员编号、姓名、单位和有效状态';
 END IF;
 INSERT INTO person VALUES(id_in,name_in,org_in,enabled_in) AS incoming
 ON DUPLICATE KEY UPDATE person_name=incoming.person_name,organization=incoming.organization,enabled=incoming.enabled;
END$$
CREATE PROCEDURE save_project_type(IN id_in VARCHAR(20),IN name_in VARCHAR(80),IN enabled_in BOOLEAN)
BEGIN
 DO rf_actor();
 IF COALESCE(TRIM(id_in),'')='' OR COALESCE(TRIM(name_in),'')='' OR enabled_in IS NULL OR enabled_in NOT IN(0,1) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='须填写项目类型编号、名称和有效状态';
 END IF;
 IF EXISTS(SELECT 1 FROM project_type WHERE type_id=id_in) THEN
  UPDATE project_type SET type_name=name_in,enabled=enabled_in WHERE type_id=id_in;
 ELSE
  INSERT INTO project_type VALUES(id_in,name_in,enabled_in);
 END IF;
END$$
CREATE PROCEDURE save_subject(IN id_in VARCHAR(20),IN name_in VARCHAR(80),IN labor_in BOOLEAN,IN enabled_in BOOLEAN)
BEGIN
 DO rf_actor();
 IF COALESCE(TRIM(id_in),'')='' OR COALESCE(TRIM(name_in),'')='' OR labor_in IS NULL OR labor_in NOT IN(0,1)
 OR enabled_in IS NULL OR enabled_in NOT IN(0,1) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='须填写科目编号、名称、劳务分类和有效状态';
 END IF;
 IF EXISTS(SELECT 1 FROM subject WHERE subject_id=id_in) THEN
  IF EXISTS(SELECT 1 FROM subject WHERE subject_id=id_in AND is_labor<>labor_in) THEN
   SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='劳务分类固定，请使用新编号建立不同分类的科目';
  END IF;
  UPDATE subject SET subject_name=name_in,enabled=enabled_in WHERE subject_id=id_in;
 ELSE
  INSERT INTO subject VALUES(id_in,name_in,labor_in,enabled_in);
 END IF;
END$$
CREATE PROCEDURE save_result_type(IN id_in VARCHAR(20),IN name_in VARCHAR(80),IN enabled_in BOOLEAN)
BEGIN
 DO rf_actor();
 IF COALESCE(TRIM(id_in),'')='' OR COALESCE(TRIM(name_in),'')='' OR enabled_in IS NULL OR enabled_in NOT IN(0,1) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='须填写成果类型编号、名称和有效状态';
 END IF;
 IF EXISTS(SELECT 1 FROM result_type WHERE type_id=id_in) THEN
  UPDATE result_type SET type_name=name_in,enabled=enabled_in WHERE type_id=id_in;
 ELSE
  INSERT INTO result_type VALUES(id_in,name_in,enabled_in);
 END IF;
END$$
CREATE PROCEDURE list_catalog()
BEGIN
 DO rf_actor();
 SELECT person_id,person_name,organization,enabled FROM person ORDER BY person_id;
 SELECT type_id,type_name,enabled FROM project_type ORDER BY type_id;
 SELECT subject_id,subject_name,is_labor,enabled FROM subject ORDER BY subject_id;
 SELECT type_id,type_name,enabled FROM result_type ORDER BY type_id;
 SELECT rule_id,type_id,subject_id,valid_from,valid_to,max_pct FROM ratio_rule ORDER BY type_id,subject_id,valid_from;
END$$
CREATE PROCEDURE list_entry_options()
BEGIN
 DO rf_actor();
 SELECT person_id,person_name,organization FROM person WHERE enabled=1 ORDER BY person_id;
 SELECT type_id,type_name FROM project_type WHERE enabled=1 ORDER BY type_id;
 SELECT subject_id,subject_name,is_labor FROM subject WHERE enabled=1 ORDER BY subject_id;
 SELECT type_id,type_name FROM result_type WHERE enabled=1 ORDER BY type_id;
END$$

-- 详情入口复用对应待办视图的访问范围。公共明细过程仅由这些入口内部调用。
CREATE PROCEDURE rf_read_claim_lines(IN p VARCHAR(24),IN n VARCHAR(24))
BEGIN
 SELECT e.line_no,e.subject_id,s.subject_name,e.amount,e.purpose,e.voucher
 FROM expense e JOIN subject s USING(subject_id) WHERE e.project_id=p AND e.claim_no=n ORDER BY e.line_no;
 SELECT review_id,reviewed_by,reviewed_at,decision,note
 FROM reimbursement_review WHERE project_id=p AND claim_no=n ORDER BY review_id;
END$$
CREATE PROCEDURE get_finance_claim(IN p VARCHAR(24),IN n VARCHAR(24))
BEGIN
 IF NOT EXISTS(SELECT 1 FROM v_finance_claim_tasks WHERE project_id=p AND claim_no=n) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='报销单不在财务待办或超出项目范围';
 END IF;
 SELECT * FROM v_finance_claim_tasks WHERE project_id=p AND claim_no=n;
 CALL rf_read_claim_lines(p,n);
END$$
CREATE PROCEDURE get_owner_claim(IN p VARCHAR(24),IN n VARCHAR(24))
BEGIN
 IF NOT EXISTS(SELECT 1 FROM v_owner_claim_drafts WHERE project_id=p AND claim_no=n) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='只能重开本人负责项目的草稿或退回报销单';
 END IF;
 SELECT * FROM v_owner_claim_drafts WHERE project_id=p AND claim_no=n;
 CALL rf_read_claim_lines(p,n);
END$$
CREATE PROCEDURE get_admin_adjustment(IN p VARCHAR(24),IN n VARCHAR(24))
BEGIN
 IF NOT EXISTS(SELECT 1 FROM v_admin_adjustment_tasks WHERE project_id=p AND adj_no=n) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='调剂单不在审批待办或超出项目范围';
 END IF;
 SELECT a.*,f.subject_name AS from_name,t.subject_name AS to_name,
        b.effective_amount AS from_effective,b.available AS from_available,c.effective_amount AS to_effective
 FROM v_admin_adjustment_tasks a
 JOIN subject f ON f.subject_id=a.from_subject JOIN subject t ON t.subject_id=a.to_subject
 JOIN v_subject_current b ON b.project_id=a.project_id AND b.subject_id=a.from_subject
 JOIN v_subject_current c ON c.project_id=a.project_id AND c.subject_id=a.to_subject
 WHERE a.project_id=p AND a.adj_no=n;
END$$
CREATE PROCEDURE get_admin_application(IN n VARCHAR(24))
BEGIN
 IF NOT EXISTS(SELECT 1 FROM v_admin_application_tasks WHERE app_id=n) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='申报不在科研管理待办或登录身份不可用';
 END IF;
 SELECT t.*,a.goal,a.start_on,a.end_on,a.estimate
 FROM v_admin_application_tasks t JOIN application a USING(app_id) WHERE t.app_id=n;
 SELECT review_id,reviewed_by,reviewed_at,decision,note FROM formal_review WHERE app_id=n ORDER BY review_id;
 SELECT x.expert_id,p.person_name,x.assigned_by,x.assigned_at,o.decision,o.note,o.submitted_at
 FROM app_assignment x JOIN person p ON p.person_id=x.expert_id
 LEFT JOIN app_opinion o USING(app_id,expert_id) WHERE x.app_id=n ORDER BY x.expert_id;
END$$

CREATE PROCEDURE save_ratio_rule(IN t VARCHAR(20),IN s VARCHAR(20),IN starts DATE,IN ends DATE,IN cap DECIMAL(5,2))
BEGIN
 DECLARE type_lock VARCHAR(20);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 DO rf_actor();
 SELECT type_id INTO type_lock FROM project_type WHERE type_id=t FOR UPDATE;
 IF type_lock IS NULL OR starts IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='项目类型或规则起始日无效'; END IF;
 IF EXISTS(SELECT 1 FROM ratio_rule
   WHERE type_id=t AND subject_id=s AND valid_from<=COALESCE(ends,'9999-12-31')
   AND COALESCE(valid_to,'9999-12-31')>=starts) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='比例规则适用期重叠'; END IF;
 INSERT INTO ratio_rule(type_id,subject_id,valid_from,valid_to,max_pct) VALUES(t,s,starts,ends,cap);
 COMMIT;
END$$
CREATE PROCEDURE save_original_budget(IN p VARCHAR(24),IN ref_no VARCHAR(80),IN total DECIMAL(14,2))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',FALSE);
 INSERT INTO original_budget(project_id,approval_ref,approved_total) VALUES(p,ref_no,total)
 ON DUPLICATE KEY UPDATE approval_ref=ref_no,approved_total=total;
 COMMIT;
END$$
CREATE PROCEDURE save_budget_subject(IN p VARCHAR(24),IN s VARCHAR(20),IN amount_in DECIMAL(14,2))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',FALSE);
 IF NOT EXISTS(SELECT 1 FROM subject WHERE subject_id=s AND enabled=1) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='预算科目未启用'; END IF;
 INSERT INTO budget_subject(project_id,subject_id,initial_amount) VALUES(p,s,amount_in)
 ON DUPLICATE KEY UPDATE initial_amount=amount_in;
 COMMIT;
END$$
CREATE PROCEDURE confirm_original_budget(IN p VARCHAR(24))
BEGIN
 DECLARE total DECIMAL(14,2);
 DECLARE t VARCHAR(20);
 DECLARE rule_day DATE;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',FALSE);
 SET rule_day=DATE(rf_now());
 SELECT type_id INTO t FROM project WHERE project_id=p;
 SELECT approved_total INTO total FROM original_budget WHERE project_id=p AND confirmed_at IS NULL;
 IF total IS NULL OR NOT EXISTS(SELECT 1 FROM budget_subject WHERE project_id=p) OR total<>(SELECT SUM(initial_amount) FROM budget_subject WHERE project_id=p) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='草稿明细缺失或合计与批复不符'; END IF;
 IF EXISTS(SELECT 1 FROM budget_subject b JOIN subject s USING(subject_id)
  LEFT JOIN ratio_rule r ON r.type_id=t AND r.subject_id=b.subject_id AND r.valid_from<=rule_day AND (r.valid_to IS NULL OR r.valid_to>=rule_day)
  WHERE b.project_id=p AND (s.enabled=0 OR b.initial_amount*100>total*COALESCE(r.max_pct,100))) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='预算科目停用或不符合比例上限'; END IF;
 UPDATE budget_subject b LEFT JOIN ratio_rule r ON r.type_id=t AND r.subject_id=b.subject_id
  AND r.valid_from<=rule_day AND (r.valid_to IS NULL OR r.valid_to>=rule_day)
 SET b.rule_id=r.rule_id WHERE b.project_id=p;
 UPDATE original_budget SET confirmed_by=rf_actor(),confirmed_at=rf_now() WHERE project_id=p;
 COMMIT;
END$$
CREATE PROCEDURE add_receipt(IN p VARCHAR(24),IN v VARCHAR(80),IN day_in DATE,IN a DECIMAL(14,2))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',FALSE);
 INSERT INTO receipt VALUES(p,v,day_in,a,rf_actor());
 COMMIT;
END$$
CREATE PROCEDURE rf_adjustment_check(IN p VARCHAR(24),IN f VARCHAR(20),IN t VARCHAR(20),IN a DECIMAL(14,2),
 OUT from_before DECIMAL(14,2),OUT to_before DECIMAL(14,2),OUT from_rule BIGINT,OUT to_rule BIGINT)
BEGIN
 DECLARE from_left DECIMAL(14,2);
 DECLARE to_spent DECIMAL(14,2);
 DECLARE total DECIMAL(14,2);
 DECLARE typ VARCHAR(20);
 DECLARE rule_day DATE;
 DECLARE from_cap DECIMAL(5,2) DEFAULT 100;
 DECLARE to_cap DECIMAL(5,2) DEFAULT 100;
 IF f IS NULL OR t IS NULL OR f=t OR a IS NULL OR a<=0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='调剂须填写两个不同科目及正数金额'; END IF;
 SELECT effective_amount,available INTO from_before,from_left FROM v_subject_current WHERE project_id=p AND subject_id=f;
 SELECT effective_amount,spent INTO to_before,to_spent FROM v_subject_current WHERE project_id=p AND subject_id=t;
 IF from_before IS NULL OR to_before IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='转出和转入科目均须属于本项目核定预算'; END IF;
 IF a>from_left OR to_before+a<to_spent THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='调剂后预算不足以覆盖已入账支出'; END IF;
 SELECT SUM(effective_amount) INTO total FROM v_subject_current WHERE project_id=p;
 SELECT type_id INTO typ FROM project WHERE project_id=p;
 SET rule_day=DATE(rf_now());
 SET from_rule=(SELECT rule_id FROM ratio_rule WHERE type_id=typ AND subject_id=f AND valid_from<=rule_day AND (valid_to IS NULL OR valid_to>=rule_day));
 SET to_rule=(SELECT rule_id FROM ratio_rule WHERE type_id=typ AND subject_id=t AND valid_from<=rule_day AND (valid_to IS NULL OR valid_to>=rule_day));
 SET from_cap=COALESCE((SELECT max_pct FROM ratio_rule WHERE rule_id=from_rule),100);
 SET to_cap=COALESCE((SELECT max_pct FROM ratio_rule WHERE rule_id=to_rule),100);
 IF (to_before+a)*100>total*to_cap OR (from_before-a)*100>total*from_cap THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='调剂后科目超过适用比例上限'; END IF;
END$$
CREATE PROCEDURE save_adjustment(IN p VARCHAR(24),IN n VARCHAR(24),IN f VARCHAR(20),IN t VARCHAR(20),IN a DECIMAL(14,2),IN why VARCHAR(500))
BEGIN
 DECLARE st VARCHAR(12);
 DECLARE r INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',TRUE);
 CALL rf_require_budget(p);
 SET st=(SELECT status FROM adjustment WHERE project_id=p AND adj_no=n);
 IF st IS NULL THEN
  INSERT INTO adjustment(project_id,adj_no,created_by,created_at) VALUES(p,n,rf_actor(),rf_now());
  INSERT INTO adjustment_round(project_id,adj_no,round_no,from_subject,to_subject,amount,reason) VALUES(p,n,1,f,t,a,why);
 ELSEIF st='草稿' THEN
  UPDATE adjustment_round SET from_subject=f,to_subject=t,amount=a,reason=why
   WHERE project_id=p AND adj_no=n AND editable=1;
 ELSEIF st='退回' THEN
  SELECT MAX(round_no)+1 INTO r FROM adjustment_round WHERE project_id=p AND adj_no=n;
  INSERT INTO adjustment_round(project_id,adj_no,round_no,from_subject,to_subject,amount,reason) VALUES(p,n,r,f,t,a,why);
  UPDATE adjustment SET status='草稿' WHERE project_id=p AND adj_no=n;
 ELSE
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='该调剂状态不可编辑';
 END IF;
 COMMIT;
END$$
CREATE PROCEDURE get_adjustment_draft(IN p VARCHAR(24),IN n VARCHAR(24))
BEGIN
 DO rf_actor();
 IF NOT EXISTS(SELECT 1 FROM v_project_scope WHERE project_id=p) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='无该项目的数据权限'; END IF;
 SELECT project_id,adj_no,round_no,from_subject,to_subject,amount,reason,submitted_at
 FROM adjustment_round WHERE project_id=p AND adj_no=n AND editable=1;
END$$
CREATE PROCEDURE submit_adjustment(IN p VARCHAR(24),IN n VARCHAR(24))
BEGIN
 DECLARE f,t VARCHAR(20);
 DECLARE a,b1,b2 DECIMAL(14,2);
 DECLARE r1,r2 BIGINT;
 DECLARE why VARCHAR(500);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',TRUE);
 SELECT from_subject,to_subject,amount,reason INTO f,t,a,why
 FROM adjustment_round WHERE project_id=p AND adj_no=n AND editable=1;
 IF why IS NULL OR TRIM(why)='' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='调剂草稿不存在或缺少调剂理由'; END IF;
 CALL rf_adjustment_check(p,f,t,a,b1,b2,r1,r2);
 UPDATE adjustment_round SET submitted_at=rf_now() WHERE project_id=p AND adj_no=n AND editable=1;
 UPDATE adjustment SET status='待审批' WHERE project_id=p AND adj_no=n;
 COMMIT;
END$$
CREATE PROCEDURE decide_adjustment(IN p VARCHAR(24),IN n VARCHAR(24),IN choice VARCHAR(8),IN why VARCHAR(500))
BEGIN
 DECLARE f,t VARCHAR(20);
 DECLARE a,b1,b2 DECIMAL(14,2);
 DECLARE r1,r2,d BIGINT;
 DECLARE r INT;
 DECLARE stamp DATETIME(6);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',FALSE);
 IF choice IS NULL OR choice NOT IN('通过','退回','驳回') OR why IS NULL OR TRIM(why)='' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='须选择审批决定并填写意见'; END IF;
 IF NOT EXISTS(SELECT 1 FROM adjustment WHERE project_id=p AND adj_no=n AND status='待审批') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='调剂单不在待审批状态'; END IF;
 SELECT round_no,from_subject,to_subject,amount INTO r,f,t,a FROM adjustment_round
  WHERE project_id=p AND adj_no=n ORDER BY round_no DESC LIMIT 1;
 IF choice='通过' THEN CALL rf_adjustment_check(p,f,t,a,b1,b2,r1,r2); END IF;
 SET stamp=rf_now();
 INSERT INTO adjustment_decision(project_id,adj_no,round_no,decided_by,decided_at,effective_at,decision,note)
 VALUES(p,n,r,rf_actor(),stamp,IF(choice='通过',stamp,NULL),choice,why);
 IF choice='通过' THEN
  SET d=LAST_INSERT_ID();
  INSERT INTO budget_snapshot VALUES(p,d,f,b1,-a,b1-a,r1),(p,d,t,b2,a,b2+a,r2);
 END IF;
 UPDATE adjustment SET status=CASE choice WHEN '通过' THEN '已生效' WHEN '退回' THEN '退回' ELSE '已驳回' END
 WHERE project_id=p AND adj_no=n;
 COMMIT;
END$$
CREATE PROCEDURE cancel_adjustment(IN p VARCHAR(24),IN n VARCHAR(24),IN why VARCHAR(500))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',TRUE);
 IF why IS NULL OR TRIM(why)='' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='须填写撤销原因'; END IF;
 UPDATE adjustment SET status='已撤销',cancelled_at=rf_now(),cancel_reason=why
 WHERE project_id=p AND adj_no=n AND status IN('草稿','退回');
 IF ROW_COUNT()<>1 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='只能撤销草稿或退回的调剂单'; END IF;
 UPDATE adjustment_round SET voided_at=rf_now() WHERE project_id=p AND adj_no=n AND editable=1;
 COMMIT;
END$$


CREATE PROCEDURE create_claim(IN p VARCHAR(24),IN n VARCHAR(24))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',TRUE);
 CALL rf_require_budget(p);
 INSERT INTO reimbursement(project_id,claim_no,created_by,created_at) VALUES(p,n,rf_actor(),rf_now());
 COMMIT;
END$$
CREATE PROCEDURE save_expense(IN p VARCHAR(24),IN n VARCHAR(24),IN l INT,IN s VARCHAR(20),
 IN a DECIMAL(14,2),IN purpose_in VARCHAR(300),IN v VARCHAR(80))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',TRUE);
 INSERT INTO expense VALUES(p,n,l,s,a,purpose_in,v) AS incoming
 ON DUPLICATE KEY UPDATE subject_id=incoming.subject_id,amount=incoming.amount,purpose=incoming.purpose,voucher=incoming.voucher;
 COMMIT;
END$$
CREATE PROCEDURE delete_expense(IN p VARCHAR(24),IN n VARCHAR(24),IN l INT)
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',TRUE);
 DELETE FROM expense WHERE project_id=p AND claim_no=n AND line_no=l;
 COMMIT;
END$$
CREATE PROCEDURE rf_claim_check(IN p VARCHAR(24),IN n VARCHAR(24))
BEGIN
 IF NOT EXISTS(SELECT 1 FROM expense WHERE project_id=p AND claim_no=n) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='报销单缺少支出明细'; END IF;
 IF EXISTS(SELECT 1 FROM (
   SELECT subject_id,SUM(amount) requested FROM expense WHERE project_id=p AND claim_no=n GROUP BY subject_id
  ) x LEFT JOIN v_subject_current b ON b.project_id=p AND b.subject_id=x.subject_id
  WHERE b.available IS NULL OR x.requested>b.available) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='整单按科目汇总后超过可用预算'; END IF;
END$$
CREATE PROCEDURE submit_claim(IN p VARCHAR(24),IN n VARCHAR(24))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',TRUE);
 IF NOT EXISTS(SELECT 1 FROM reimbursement WHERE project_id=p AND claim_no=n AND status IN('草稿','退回')) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='只有草稿或退回单可以提交'; END IF;
 CALL rf_claim_check(p,n);
 UPDATE reimbursement SET status='待审核',submitted_at=rf_now() WHERE project_id=p AND claim_no=n;
 COMMIT;
END$$
CREATE PROCEDURE review_claim(IN p VARCHAR(24),IN n VARCHAR(24),IN choice VARCHAR(8),IN why VARCHAR(500))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',FALSE);
 IF choice IS NULL OR choice NOT IN('通过','退回') OR why IS NULL OR TRIM(why)='' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='须选择审核决定并填写意见'; END IF;
 IF NOT EXISTS(SELECT 1 FROM reimbursement WHERE project_id=p AND claim_no=n AND status='待审核') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='报销单不在待审核状态'; END IF;
 INSERT INTO reimbursement_review(project_id,claim_no,reviewed_by,reviewed_at,decision,note)
 VALUES(p,n,rf_actor(),rf_now(),choice,why);
 UPDATE reimbursement SET status=IF(choice='通过','待入账','退回') WHERE project_id=p AND claim_no=n;
 COMMIT;
END$$
CREATE PROCEDURE cancel_claim(IN p VARCHAR(24),IN n VARCHAR(24),IN why VARCHAR(500))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',TRUE);
 IF why IS NULL OR TRIM(why)='' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='须填写撤销原因'; END IF;
 UPDATE reimbursement SET status='已撤销',cancel_reason=why,cancelled_at=rf_now()
 WHERE project_id=p AND claim_no=n AND status IN('草稿','退回');
 IF ROW_COUNT()<>1 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='只能撤销草稿或退回的报销单'; END IF;
 COMMIT;
END$$
CREATE PROCEDURE save_labor_payment(IN p VARCHAR(24),IN n VARCHAR(24),IN l INT,IN seq INT,
 IN who VARCHAR(24),IN a DECIMAL(14,2),IN v VARCHAR(80))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',FALSE);
 IF NOT EXISTS(SELECT 1 FROM reimbursement r JOIN expense e USING(project_id,claim_no)
  JOIN subject s USING(subject_id) WHERE r.project_id=p AND r.claim_no=n AND r.status='待入账'
  AND e.line_no=l AND s.is_labor=1) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='仅待入账单中的劳务支出可登记发放'; END IF;
 IF v IS NULL OR TRIM(v)='' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='劳务发放凭据不能为空'; END IF;
 INSERT INTO labor_payment VALUES(p,n,l,seq,who,a,v) AS incoming
 ON DUPLICATE KEY UPDATE payee_id=incoming.payee_id,amount=incoming.amount,voucher=incoming.voucher;
 COMMIT;
END$$
CREATE PROCEDURE delete_labor_payment(IN p VARCHAR(24),IN n VARCHAR(24),IN l INT,IN seq INT)
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',FALSE);
 IF NOT EXISTS(SELECT 1 FROM reimbursement WHERE project_id=p AND claim_no=n AND status='待入账') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='只可修改待入账单的发放明细'; END IF;
 DELETE FROM labor_payment WHERE project_id=p AND claim_no=n AND line_no=l AND pay_no=seq;
 COMMIT;
END$$
CREATE PROCEDURE post_claim(IN p VARCHAR(24),IN n VARCHAR(24))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',FALSE);
 IF NOT EXISTS(SELECT 1 FROM reimbursement WHERE project_id=p AND claim_no=n AND status='待入账') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='报销单不在待入账状态'; END IF;
 CALL rf_claim_check(p,n);
 IF EXISTS(SELECT 1 FROM expense e JOIN subject s USING(subject_id)
  LEFT JOIN (SELECT line_no,SUM(amount) a FROM labor_payment WHERE project_id=p AND claim_no=n GROUP BY line_no) l USING(line_no)
  WHERE e.project_id=p AND e.claim_no=n AND (s.is_labor=1 AND COALESCE(l.a,0)<>e.amount OR s.is_labor=0 AND l.a IS NOT NULL)) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='劳务发放合计须等于对应劳务支出'; END IF;
 INSERT INTO posting VALUES(p,n,rf_actor(),rf_now());
 UPDATE reimbursement SET status='已入账' WHERE project_id=p AND claim_no=n;
 COMMIT;
END$$

CREATE PROCEDURE submit_acceptance(IN p VARCHAR(24),IN n VARCHAR(24),IN evidence_in VARCHAR(300),
 IN indicators_in JSON,IN results_in JSON)
main: BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',TRUE);
 IF EXISTS(SELECT 1 FROM v_unfinished WHERE project_id=p) THEN
  SELECT doc_type,doc_no,status FROM v_unfinished WHERE project_id=p ORDER BY doc_type,doc_no;
  COMMIT;
  LEAVE main;
 END IF;
 IF evidence_in IS NULL OR TRIM(evidence_in)='' OR indicators_in IS NULL OR results_in IS NULL
 OR JSON_TYPE(indicators_in)<>'ARRAY' OR JSON_TYPE(results_in)<>'ARRAY'
 OR JSON_LENGTH(indicators_in)=0 THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='须填写验收证据和指标，成果清单须为数组且允许为空';
 END IF;
 INSERT INTO acceptance VALUES(p,n,rf_actor(),rf_now(),evidence_in);
 INSERT INTO acceptance_indicator
 SELECT p,n,j.indicator_no,j.update_no
 FROM JSON_TABLE(indicators_in,'$[*]' COLUMNS(
  indicator_no INT PATH '$.indicator' ERROR ON EMPTY ERROR ON ERROR,
  update_no INT PATH '$.update' NULL ON EMPTY ERROR ON ERROR)) j;
 IF (SELECT COUNT(*) FROM acceptance_indicator WHERE project_id=p AND acceptance_no=n)<>(SELECT COUNT(*) FROM indicator WHERE project_id=p) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='验收指标清单须覆盖任务书全部指标'; END IF;
 INSERT INTO acceptance_result
 SELECT p,n,j.result_id
 FROM JSON_TABLE(results_in,'$[*]' COLUMNS(result_id VARCHAR(24) PATH '$' ERROR ON EMPTY ERROR ON ERROR)) j;
 UPDATE project SET status='验收中' WHERE project_id=p;
 COMMIT;
 SELECT n AS acceptance_no,'验收中' AS project_status,'待指派' AS acceptance_status;
END$$
CREATE PROCEDURE assign_acceptance(IN p VARCHAR(24),IN n VARCHAR(24),IN expert VARCHAR(20))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'验收中',FALSE);
 IF EXISTS(SELECT 1 FROM acceptance_decision WHERE project_id=p AND acceptance_no=n)
 OR NOT EXISTS(SELECT 1 FROM person WHERE person_id=expert AND enabled=1) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='本次验收已办结或专家不可用'; END IF;
 INSERT INTO acceptance_assignment VALUES(p,n,expert,rf_actor(),rf_now());
 COMMIT;
END$$
CREATE PROCEDURE submit_acceptance_opinion(IN p VARCHAR(24),IN n VARCHAR(24),IN choice VARCHAR(40),IN why VARCHAR(500))
BEGIN
 DECLARE actor VARCHAR(20);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 SET actor=rf_actor();
 CALL rf_assert_acceptance_open(p,n,actor);
 INSERT INTO acceptance_opinion VALUES(p,n,actor,choice,why,rf_now());
 COMMIT;
END$$
CREATE PROCEDURE rf_assert_acceptance_open(IN p VARCHAR(24),IN n VARCHAR(24),IN actor VARCHAR(20))
BEGIN
 DECLARE st VARCHAR(16);
 SELECT status INTO st FROM project WHERE project_id=p FOR UPDATE;
 IF st IS NULL OR st<>'验收中' OR EXISTS(SELECT 1 FROM acceptance_decision WHERE project_id=p AND acceptance_no=n)
 OR NOT EXISTS(SELECT 1 FROM acceptance_assignment WHERE project_id=p AND acceptance_no=n AND expert_id=actor) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='当前登录人无本次未结验收的专家指派'; END IF;
END$$
CREATE PROCEDURE decide_acceptance(IN p VARCHAR(24),IN n VARCHAR(24),IN choice VARCHAR(12),IN why VARCHAR(500))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'验收中',FALSE);
 IF choice IS NULL OR choice NOT IN('通过','未通过') OR why IS NULL OR TRIM(why)='' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='须填写验收结论及说明'; END IF;
 IF NOT EXISTS(SELECT 1 FROM acceptance_assignment WHERE project_id=p AND acceptance_no=n)
 OR EXISTS(SELECT 1 FROM acceptance_assignment x LEFT JOIN acceptance_opinion o USING(project_id,acceptance_no,expert_id)
 WHERE x.project_id=p AND x.acceptance_no=n AND o.expert_id IS NULL) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='须指派专家并收齐本次意见'; END IF;
 INSERT INTO acceptance_decision VALUES(p,n,choice,why,rf_actor(),rf_now());
 UPDATE project SET status=IF(choice='通过','验收通过','执行中') WHERE project_id=p;
 COMMIT;
END$$
CREATE PROCEDURE close_project(IN p VARCHAR(24),IN n VARCHAR(24))
main: BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'验收通过',FALSE);
 IF EXISTS(SELECT 1 FROM v_unfinished WHERE project_id=p) THEN
  SELECT doc_type,doc_no,status FROM v_unfinished WHERE project_id=p ORDER BY doc_type,doc_no;
  COMMIT;
  LEAVE main;
 END IF;
 IF NOT EXISTS(SELECT 1 FROM acceptance_decision WHERE project_id=p AND acceptance_no=n AND decision='通过') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='关闭须引用本项目通过的验收结论'; END IF;
 INSERT INTO project_close VALUES(p,n,rf_actor(),rf_now());
 UPDATE project SET status='已关闭' WHERE project_id=p;
 COMMIT;
END$$
CREATE PROCEDURE submit_result(IN anchor_project VARCHAR(24),IN rid VARCHAR(24),IN rtype VARCHAR(20),
 IN title_in VARCHAR(200),IN acquired DATE,IN proof VARCHAR(300),IN authors_in JSON,IN shares_in JSON)
BEGIN
 DECLARE actor VARCHAR(20);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 SET actor=rf_actor();
 IF NOT EXISTS(SELECT 1 FROM v_project_scope WHERE project_id=anchor_project)
 OR NOT EXISTS(SELECT 1 FROM result_type WHERE type_id=rtype AND enabled=1) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='成果类型未启用或无主办项目权限'; END IF;
 IF authors_in IS NULL OR shares_in IS NULL OR JSON_TYPE(authors_in)<>'ARRAY' OR JSON_TYPE(shares_in)<>'ARRAY'
 OR JSON_LENGTH(authors_in)=0 OR JSON_LENGTH(shares_in)=0 OR title_in IS NULL OR TRIM(title_in)=''
 OR proof IS NULL OR TRIM(proof)='' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='成果基本资料、署名与归属均须填写'; END IF;
 INSERT INTO research_result VALUES(rid,rtype,title_in,acquired,proof,rf_now());
 INSERT INTO result_author
 SELECT rid,a.person_id,a.author_order,a.author_role
 FROM JSON_TABLE(authors_in,'$[*]' COLUMNS(person_id VARCHAR(20) PATH '$.person' ERROR ON EMPTY ERROR ON ERROR,
 author_order INT PATH '$.position' ERROR ON EMPTY ERROR ON ERROR,author_role VARCHAR(80) PATH '$.role' ERROR ON EMPTY ERROR ON ERROR)) a;
 IF (SELECT MAX(author_order) FROM result_author WHERE result_id=rid)<>JSON_LENGTH(authors_in) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='署名次序须从 1 开始连续'; END IF;
 INSERT INTO result_share
 SELECT j.project_id,rid,j.share_pct
 FROM JSON_TABLE(shares_in,'$[*]' COLUMNS(project_id VARCHAR(24) PATH '$.project' ERROR ON EMPTY ERROR ON ERROR,
 share_pct DECIMAL(5,2) PATH '$.pct' ERROR ON EMPTY ERROR ON ERROR)) j;
 IF NOT EXISTS(SELECT 1 FROM result_share WHERE result_id=rid AND project_id=anchor_project)
 OR EXISTS(SELECT 1 FROM result_share r LEFT JOIN v_project_scope s USING(project_id)
 WHERE r.result_id=rid AND s.project_id IS NULL)
 OR (SELECT SUM(share_pct) FROM result_share WHERE result_id=rid)<>100 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='归属须包含主办项目、在授权范围内且份额合计为 100%'; END IF;
 COMMIT;
END$$
CREATE PROCEDURE save_progress(IN p VARCHAR(24),IN period_in DATE,IN narrative_in TEXT,IN problems_in TEXT,IN proof VARCHAR(300))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',TRUE);
 IF narrative_in IS NULL OR TRIM(narrative_in)='' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='请填写进展说明'; END IF;
 INSERT INTO progress_report VALUES(p,period_in,narrative_in,problems_in,proof,rf_actor(),rf_now());
 COMMIT;
END$$
CREATE PROCEDURE add_indicator_progress(IN p VARCHAR(24),IN i INT,IN period_in DATE,IN achieved DECIMAL(14,2),
 IN qualitative VARCHAR(200),IN proof VARCHAR(300))
BEGIN
 DECLARE seq INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL rf_lock(p,'执行中',TRUE);
 SELECT COALESCE(MAX(update_no),0)+1 INTO seq FROM indicator_progress WHERE project_id=p AND indicator_no=i;
 INSERT INTO indicator_progress VALUES(p,i,seq,period_in,achieved,qualitative,proof,rf_actor(),rf_now());
 COMMIT;
END$$
CREATE PROCEDURE set_warning_thresholds(IN progress_pct DECIMAL(5,2),IN execution_pct DECIMAL(5,2))
BEGIN
 DO rf_actor();
 UPDATE warning_config SET min_progress_pct=progress_pct,below_execution_pct=execution_pct WHERE config_id=1;
END$$


CREATE PROCEDURE save_application(IN n VARCHAR(24),IN title_in VARCHAR(200),IN t VARCHAR(20),IN pi VARCHAR(20),
 IN goal_in TEXT,IN starts DATE,IN ends DATE,IN estimate_in DECIMAL(14,2))
BEGIN
 DECLARE actor VARCHAR(20);
 DECLARE owner_id VARCHAR(20);
 DECLARE st VARCHAR(16);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 SET actor=rf_actor();
 IF NOT EXISTS(SELECT 1 FROM project_type WHERE type_id=t AND enabled=1)
 OR NOT EXISTS(SELECT 1 FROM person WHERE person_id=pi AND enabled=1) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='项目类型或拟任负责人不可用'; END IF;
 SELECT applicant,status INTO owner_id,st FROM application WHERE app_id=n FOR UPDATE;
 IF owner_id IS NULL THEN
  INSERT INTO application(app_id,title,type_id,applicant,proposed_pi,goal,start_on,end_on,estimate)
   VALUES(n,title_in,t,actor,pi,goal_in,starts,ends,estimate_in);
 ELSE
  IF owner_id<>actor OR st NOT IN('草稿','退回') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='只能编辑本人草稿或退回的申报'; END IF;
  UPDATE application SET title=title_in,type_id=t,proposed_pi=pi,goal=goal_in,start_on=starts,end_on=ends,estimate=estimate_in WHERE app_id=n;
 END IF;
 COMMIT;
END$$
CREATE PROCEDURE get_application_draft(IN n VARCHAR(24))
BEGIN
 SELECT a.*,t.type_name FROM application a JOIN project_type t USING(type_id)
 WHERE a.app_id=n AND a.applicant=rf_actor() AND a.status IN('草稿','退回');
 SELECT r.* FROM formal_review r JOIN application a USING(app_id) WHERE r.app_id=n AND a.applicant=rf_actor() ORDER BY r.review_id;
END$$
CREATE PROCEDURE submit_application(IN n VARCHAR(24))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 UPDATE application a JOIN project_type t USING(type_id) JOIN person p ON p.person_id=a.proposed_pi
 SET a.status='待形式审查',a.submitted_at=rf_now() WHERE a.app_id=n AND a.applicant=rf_actor()
 AND a.status IN('草稿','退回') AND TRIM(a.title)<>'' AND TRIM(a.goal)<>'' AND t.enabled=1 AND p.enabled=1;
 IF ROW_COUNT()<>1 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='须为本人可提交的申报并填全标题、目标等资料'; END IF;
 COMMIT;
END$$
CREATE PROCEDURE review_application_form(IN n VARCHAR(24),IN choice VARCHAR(8),IN why VARCHAR(500))
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 IF choice IS NULL OR choice NOT IN('通过','退回') OR why IS NULL OR TRIM(why)='' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='须填写形式审查决定及意见'; END IF;
 UPDATE application SET status=IF(choice='通过','待评审','退回') WHERE app_id=n AND status='待形式审查';
 IF ROW_COUNT()<>1 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='申报不在待形式审查状态'; END IF;
 INSERT INTO formal_review(app_id,reviewed_by,reviewed_at,decision,note) VALUES(n,rf_actor(),rf_now(),choice,why);
 COMMIT;
END$$
CREATE PROCEDURE assign_application(IN n VARCHAR(24),IN expert VARCHAR(20))
BEGIN
 DECLARE st VARCHAR(16);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 SELECT status INTO st FROM application WHERE app_id=n FOR UPDATE;
 IF st IS NULL OR st<>'待评审' OR NOT EXISTS(SELECT 1 FROM person WHERE person_id=expert AND enabled=1) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='申报非待评审或专家不可用'; END IF;
 INSERT INTO app_assignment VALUES(n,expert,rf_actor(),rf_now());
 COMMIT;
END$$
CREATE PROCEDURE submit_application_opinion(IN n VARCHAR(24),IN choice VARCHAR(40),IN why VARCHAR(500))
BEGIN
 DECLARE st VARCHAR(16);
 DECLARE actor VARCHAR(20);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 SET actor=rf_actor();
 SELECT status INTO st FROM application WHERE app_id=n FOR UPDATE;
 IF st IS NULL OR st<>'待评审' OR NOT EXISTS(SELECT 1 FROM app_assignment WHERE app_id=n AND expert_id=actor) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='当前登录人无该待评审申报的专家指派'; END IF;
 INSERT INTO app_opinion VALUES(n,actor,choice,why,rf_now());
 IF NOT EXISTS(SELECT 1 FROM app_assignment x LEFT JOIN app_opinion o USING(app_id,expert_id)
  WHERE x.app_id=n AND o.expert_id IS NULL) THEN
  UPDATE application SET status='待立项决定' WHERE app_id=n;
 END IF;
 COMMIT;
END$$
CREATE PROCEDURE decide_application(IN n VARCHAR(24),IN p VARCHAR(24),IN approved BOOLEAN,IN why VARCHAR(500),
 IN tasks TEXT,IN members_in JSON,IN indicators_in JSON)
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 IF approved IS NULL OR approved NOT IN(0,1) OR why IS NULL OR TRIM(why)='' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='须填写立项决定及理由'; END IF;
 UPDATE application SET status=IF(approved,'已立项','不予立项'),decided_by=rf_actor(),decided_at=rf_now(),decision_note=why
 WHERE app_id=n AND status='待立项决定';
 IF ROW_COUNT()<>1 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='申报不在待立项决定状态'; END IF;
 IF approved THEN
  IF p IS NULL OR TRIM(p)='' OR tasks IS NULL OR TRIM(tasks)=''
   OR members_in IS NULL OR JSON_TYPE(members_in)<>'ARRAY' OR indicators_in IS NULL
   OR JSON_TYPE(indicators_in)<>'ARRAY' OR JSON_LENGTH(indicators_in)=0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='批准立项须填写项目编号、任务与指标'; END IF;
  INSERT INTO project(project_id,app_id,title,type_id,pi_id,start_on,end_on,established_at)
  SELECT p,app_id,title,type_id,proposed_pi,start_on,end_on,rf_now() FROM application WHERE app_id=n;
  INSERT INTO task_book VALUES(p,tasks,rf_now());
  INSERT INTO project_member
  SELECT p,j.member,j.duty FROM JSON_TABLE(members_in,'$[*]' COLUMNS(member VARCHAR(20) PATH '$.person' ERROR ON EMPTY ERROR ON ERROR,
   duty VARCHAR(100) PATH '$.duty' ERROR ON EMPTY ERROR ON ERROR)) j;
  INSERT INTO indicator
  SELECT p,j.seq,j.label,j.target_value,j.target_text
  FROM JSON_TABLE(indicators_in,'$[*]' COLUMNS(seq FOR ORDINALITY,label VARCHAR(120) PATH '$.label' ERROR ON EMPTY ERROR ON ERROR,
   target_value DECIMAL(14,2) PATH '$.value' NULL ON EMPTY ERROR ON ERROR,
   target_text VARCHAR(200) PATH '$.text' NULL ON EMPTY ERROR ON ERROR)) j;
 END IF;
 COMMIT;
END$$
DELIMITER ;

-- 截止日统计。将四类事实预先各自聚合，再连接科目或项目。
CREATE VIEW v_claim_review_history AS
 SELECT r.* FROM reimbursement_review r JOIN v_project_scope s USING(project_id);
CREATE VIEW v_project_receipts AS SELECT r.* FROM receipt r JOIN v_project_scope s USING(project_id);
DELIMITER $$
CREATE PROCEDURE q_project(IN leader VARCHAR(20),IN typ VARCHAR(20),IN st VARCHAR(16))
 SELECT * FROM v_project_file WHERE (leader IS NULL OR pi_id=leader)
 AND (typ IS NULL OR type_id=typ) AND (st IS NULL OR status=st) ORDER BY project_id$$
CREATE PROCEDURE q_adjustments(IN p VARCHAR(24),IN s VARCHAR(20),IN starts DATE,IN ends DATE)
 SELECT * FROM v_adjustment_history WHERE (p IS NULL OR project_id=p)
 AND (s IS NULL OR from_subject=s OR to_subject=s)
 AND (starts IS NULL OR decided_at>=starts) AND (ends IS NULL OR decided_at<ends+INTERVAL 1 DAY)
 ORDER BY decided_at,decision_id$$
CREATE PROCEDURE q_expenses(IN p VARCHAR(24),IN s VARCHAR(20),IN starts DATE,IN ends DATE)
 SELECT * FROM v_spending WHERE (p IS NULL OR project_id=p) AND (s IS NULL OR subject_id=s)
 AND (starts IS NULL OR posted_at>=starts) AND (ends IS NULL OR posted_at<ends+INTERVAL 1 DAY)
 ORDER BY posted_at,project_id,claim_no,line_no$$
CREATE PROCEDURE q_results(IN p VARCHAR(24),IN typ VARCHAR(20),IN starts DATE,IN ends DATE)
 SELECT * FROM v_result_attribution WHERE (p IS NULL OR project_id=p) AND (typ IS NULL OR type_id=typ)
 AND (starts IS NULL OR obtained_on>=starts) AND (ends IS NULL OR obtained_on<=ends)
 ORDER BY project_id,obtained_on,result_id$$
CREATE PROCEDURE report_monthly(IN p VARCHAR(24),IN s VARCHAR(20),IN starts DATE,IN ends DATE)
 SELECT DATE_FORMAT(posted_at,'%Y-%m') AS posting_month,COUNT(*) AS expense_lines,SUM(amount) AS spent
 FROM v_spending WHERE (p IS NULL OR project_id=p) AND (s IS NULL OR subject_id=s)
 AND (starts IS NULL OR posted_at>=starts) AND (ends IS NULL OR posted_at<ends+INTERVAL 1 DAY)
 GROUP BY posting_month ORDER BY posting_month$$
CREATE PROCEDURE report_results(IN p VARCHAR(24),IN typ VARCHAR(20),IN starts DATE,IN ends DATE)
 SELECT project_id,type_id,SUM(result_equivalent) AS equivalent,COUNT(*) AS attributed_results
 FROM v_result_attribution WHERE (p IS NULL OR project_id=p) AND (typ IS NULL OR type_id=typ)
 AND (starts IS NULL OR obtained_on>=starts) AND (ends IS NULL OR obtained_on<=ends)
 GROUP BY project_id,type_id ORDER BY project_id,type_id$$
CREATE PROCEDURE report_budget(IN p VARCHAR(24),IN cutoff DATE)
BEGIN
 IF cutoff IS NULL OR cutoff='9999-12-31' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='请提供有效截止日'; END IF;
 WITH
 scope_projects AS (SELECT project_id FROM v_project_scope WHERE p IS NULL OR project_id=p),
 delta_at AS (
  SELECT s.project_id,s.subject_id,SUM(s.delta) AS delta
  FROM adjustment_decision d JOIN budget_snapshot s USING(project_id,decision_id) JOIN scope_projects a USING(project_id)
  WHERE d.effective_at<cutoff+INTERVAL 1 DAY GROUP BY s.project_id,s.subject_id
 ), spent_at AS (
  SELECT e.project_id,e.subject_id,SUM(e.amount) AS spent FROM v_expense_posted e JOIN scope_projects a USING(project_id)
   WHERE posted_at<cutoff+INTERVAL 1 DAY GROUP BY project_id,subject_id
 )
 SELECT b.project_id,b.subject_id,b.initial_amount,b.initial_amount+COALESCE(d.delta,0) AS effective_amount,
  COALESCE(e.spent,0) AS spent,b.initial_amount+COALESCE(d.delta,0)-COALESCE(e.spent,0) AS available,
  ROUND(100*COALESCE(e.spent,0)/NULLIF(b.initial_amount+COALESCE(d.delta,0),0),2) AS execution_pct
 FROM budget_subject b JOIN original_budget o USING(project_id) JOIN scope_projects a USING(project_id)
 LEFT JOIN delta_at d USING(project_id,subject_id) LEFT JOIN spent_at e USING(project_id,subject_id)
 WHERE o.confirmed_at<cutoff+INTERVAL 1 DAY ORDER BY project_id,subject_id;
END$$
CREATE PROCEDURE report_project_budget(IN p VARCHAR(24),IN cutoff DATE)
BEGIN
 IF cutoff IS NULL OR cutoff='9999-12-31' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='请提供有效截止日'; END IF;
 WITH
 scope_projects AS (SELECT project_id FROM v_project_scope WHERE p IS NULL OR project_id=p),
 original_at AS (
  SELECT b.project_id,SUM(b.initial_amount) AS original_total FROM budget_subject b
  JOIN original_budget o USING(project_id) JOIN scope_projects a USING(project_id)
  WHERE o.confirmed_at<cutoff+INTERVAL 1 DAY GROUP BY project_id
 ), delta_at AS (
  SELECT d.project_id,SUM(s.delta) AS delta FROM adjustment_decision d JOIN budget_snapshot s USING(project_id,decision_id)
  JOIN scope_projects a USING(project_id) WHERE d.effective_at<cutoff+INTERVAL 1 DAY GROUP BY project_id
 ), spent_at AS (
  SELECT e.project_id,SUM(e.amount) AS spent FROM v_expense_posted e JOIN scope_projects a USING(project_id)
  WHERE e.posted_at<cutoff+INTERVAL 1 DAY GROUP BY project_id
 ), received_at AS (
  SELECT r.project_id,SUM(r.amount) AS received FROM receipt r JOIN scope_projects a USING(project_id)
  WHERE r.received_on<=cutoff GROUP BY project_id
 ), project_at AS (
  SELECT x.project_id,x.start_on,x.end_on,
   COALESCE((SELECT CASE WHEN d.decided_at IS NULL OR d.decided_at>=cutoff+INTERVAL 1 DAY THEN '验收中'
    WHEN d.decision='通过' THEN IF(c.closed_at<cutoff+INTERVAL 1 DAY,'已关闭','验收通过') ELSE '执行中' END
    FROM acceptance a LEFT JOIN acceptance_decision d USING(project_id,acceptance_no)
    LEFT JOIN project_close c USING(project_id,acceptance_no) WHERE a.project_id=x.project_id AND a.applied_at<cutoff+INTERVAL 1 DAY
    ORDER BY a.applied_at DESC,a.acceptance_no DESC LIMIT 1),'执行中') AS status_at
  FROM project x JOIN scope_projects s USING(project_id) WHERE x.established_at<cutoff+INTERVAL 1 DAY
 ), totals AS (
  SELECT a.*,o.original_total,COALESCE(o.original_total,0)+COALESCE(d.delta,0) AS effective_amount,
   COALESCE(e.spent,0) AS spent,COALESCE(r.received,0) AS received,
   100*COALESCE(e.spent,0)/NULLIF(COALESCE(o.original_total,0)+COALESCE(d.delta,0),0) AS execution_pct,
   100*GREATEST(0,LEAST(DATEDIFF(cutoff,a.start_on),DATEDIFF(a.end_on,a.start_on)))/
    NULLIF(DATEDIFF(a.end_on,a.start_on),0) AS time_pct
  FROM project_at a LEFT JOIN original_at o USING(project_id) LEFT JOIN delta_at d USING(project_id)
  LEFT JOIN spent_at e USING(project_id) LEFT JOIN received_at r USING(project_id)
 )
 SELECT project_id,status_at,original_total,effective_amount,spent,effective_amount-spent AS available,
  received,received-spent AS cash_balance,ROUND(execution_pct,2) AS execution_pct,ROUND(time_pct,2) AS time_pct,
  CASE WHEN status_at='执行中' AND time_pct>=min_progress_pct AND execution_pct<below_execution_pct
   THEN '达到时间进度阈值且执行率低于阈值' END AS warning_reason
 FROM totals CROSS JOIN warning_config ORDER BY project_id;
END$$
CREATE PROCEDURE report_performance(IN p VARCHAR(24),IN cutoff DATE)
BEGIN
 CALL report_project_budget(p,cutoff);
 WITH latest AS (
  SELECT ip.*,ROW_NUMBER() OVER(PARTITION BY ip.project_id,ip.indicator_no ORDER BY submitted_at DESC,update_no DESC) AS rn
  FROM indicator_progress ip JOIN v_project_scope a USING(project_id) WHERE submitted_at<cutoff+INTERVAL 1 DAY
  AND (p IS NULL OR ip.project_id=p)
 )
 SELECT i.project_id,i.indicator_no,i.label,i.target_value,i.target_text,l.achieved_value,l.achieved_text,
  CASE WHEN l.update_no IS NULL THEN '未填报' ELSE COALESCE(l.achieved_text,'已填报') END AS completion,
  ROUND(100*l.achieved_value/NULLIF(i.target_value,0),2) AS completion_pct,l.evidence,l.submitted_at
 FROM indicator i JOIN task_book t USING(project_id) JOIN v_project_scope a USING(project_id)
 LEFT JOIN latest l ON l.project_id=i.project_id AND l.indicator_no=i.indicator_no AND l.rn=1
 WHERE (p IS NULL OR i.project_id=p) AND t.issued_at<cutoff+INTERVAL 1 DAY ORDER BY i.project_id,i.indicator_no;
END$$
DELIMITER ;


-- 先建立数据库角色，再由部署人绑定真实账号与项目权限。初始化不创建共享口令账号。
CREATE ROLE IF NOT EXISTS 'f41_owner','f41_admin','f41_finance','f41_expert','f41_reader','f41_catalog';
GRANT EXECUTE ON PROCEDURE research_fund_41.save_person TO 'f41_catalog';
GRANT EXECUTE ON PROCEDURE research_fund_41.save_project_type TO 'f41_catalog';
GRANT EXECUTE ON PROCEDURE research_fund_41.save_subject TO 'f41_catalog';
GRANT EXECUTE ON PROCEDURE research_fund_41.save_result_type TO 'f41_catalog';
GRANT EXECUTE ON PROCEDURE research_fund_41.save_ratio_rule TO 'f41_catalog';
GRANT EXECUTE ON PROCEDURE research_fund_41.list_catalog TO 'f41_catalog';
GRANT EXECUTE ON PROCEDURE research_fund_41.list_entry_options TO 'f41_catalog','f41_owner','f41_admin','f41_finance';
GRANT SELECT ON research_fund_41.v_finance_claim_tasks TO 'f41_finance';
GRANT EXECUTE ON PROCEDURE research_fund_41.get_finance_claim TO 'f41_finance';
GRANT SELECT ON research_fund_41.v_owner_claim_drafts TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.get_owner_claim TO 'f41_owner';
GRANT SELECT ON research_fund_41.v_admin_adjustment_tasks TO 'f41_admin';
GRANT SELECT ON research_fund_41.v_admin_application_tasks TO 'f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.get_admin_adjustment TO 'f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.get_admin_application TO 'f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.save_application TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.get_application_draft TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.submit_application TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.save_adjustment TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.get_adjustment_draft TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.submit_adjustment TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.cancel_adjustment TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.create_claim TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.save_expense TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.delete_expense TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.submit_claim TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.cancel_claim TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.submit_acceptance TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.submit_result TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.save_progress TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.add_indicator_progress TO 'f41_owner';
GRANT EXECUTE ON PROCEDURE research_fund_41.review_application_form TO 'f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.assign_application TO 'f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.decide_application TO 'f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.decide_adjustment TO 'f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.assign_acceptance TO 'f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.decide_acceptance TO 'f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.close_project TO 'f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.submit_result TO 'f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.set_warning_thresholds TO 'f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.save_ratio_rule TO 'f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.save_original_budget TO 'f41_finance';
GRANT EXECUTE ON PROCEDURE research_fund_41.save_budget_subject TO 'f41_finance';
GRANT EXECUTE ON PROCEDURE research_fund_41.confirm_original_budget TO 'f41_finance';
GRANT EXECUTE ON PROCEDURE research_fund_41.add_receipt TO 'f41_finance';
GRANT EXECUTE ON PROCEDURE research_fund_41.review_claim TO 'f41_finance';
GRANT EXECUTE ON PROCEDURE research_fund_41.save_labor_payment TO 'f41_finance';
GRANT EXECUTE ON PROCEDURE research_fund_41.delete_labor_payment TO 'f41_finance';
GRANT EXECUTE ON PROCEDURE research_fund_41.post_claim TO 'f41_finance';
GRANT EXECUTE ON PROCEDURE research_fund_41.submit_application_opinion TO 'f41_expert';
GRANT EXECUTE ON PROCEDURE research_fund_41.submit_acceptance_opinion TO 'f41_expert';
GRANT EXECUTE ON PROCEDURE research_fund_41.q_project TO 'f41_reader';
GRANT EXECUTE ON PROCEDURE research_fund_41.q_adjustments TO 'f41_reader';
GRANT EXECUTE ON PROCEDURE research_fund_41.q_expenses TO 'f41_reader';
GRANT EXECUTE ON PROCEDURE research_fund_41.q_results TO 'f41_reader';
GRANT EXECUTE ON PROCEDURE research_fund_41.report_monthly TO 'f41_reader';
GRANT EXECUTE ON PROCEDURE research_fund_41.report_results TO 'f41_reader';
GRANT EXECUTE ON PROCEDURE research_fund_41.report_project_budget TO 'f41_reader';
GRANT EXECUTE ON PROCEDURE research_fund_41.report_budget TO 'f41_reader';
GRANT EXECUTE ON PROCEDURE research_fund_41.report_performance TO 'f41_reader';
GRANT SELECT ON research_fund_41.v_project_file TO 'f41_reader';
GRANT SELECT ON research_fund_41.v_spending TO 'f41_reader';
GRANT SELECT ON research_fund_41.v_result_attribution TO 'f41_reader';
GRANT SELECT ON research_fund_41.v_result_authors TO 'f41_reader';
GRANT SELECT ON research_fund_41.v_adjustment_history TO 'f41_reader';
GRANT SELECT ON research_fund_41.v_claim_review_history TO 'f41_reader';
GRANT SELECT ON research_fund_41.v_project_receipts TO 'f41_reader';
GRANT SELECT ON research_fund_41.v_expert_applications TO 'f41_expert';
GRANT SELECT ON research_fund_41.v_expert_acceptances TO 'f41_expert';

-- 第 6 章桌面端：补充按登录人及项目范围读取的工作队列和详情。
CREATE VIEW v_owner_applications AS
 SELECT a.*,t.type_name,p.person_name AS pi_name
 FROM application a JOIN v_signed_in u ON u.person_id=a.applicant
 JOIN project_type t USING(type_id) JOIN person p ON p.person_id=a.proposed_pi;
CREATE VIEW v_owner_adjustment_drafts AS
 SELECT a.*,r.round_no,r.from_subject,r.to_subject,r.amount,r.reason,d.note
 FROM adjustment a JOIN project p USING(project_id) JOIN v_signed_in u ON u.person_id=p.pi_id
 JOIN adjustment_round r ON r.project_id=a.project_id AND r.adj_no=a.adj_no
 AND r.round_no=(SELECT MAX(x.round_no) FROM adjustment_round x WHERE x.project_id=a.project_id AND x.adj_no=a.adj_no)
 LEFT JOIN adjustment_decision d ON d.project_id=r.project_id AND d.adj_no=r.adj_no AND d.round_no=r.round_no
 WHERE a.status IN('草稿','退回');
CREATE VIEW v_admin_acceptance_tasks AS
 SELECT a.*,p.status,d.decided_at,d.note
 FROM acceptance a JOIN v_project_scope s USING(project_id) JOIN project p USING(project_id)
 LEFT JOIN acceptance_decision d USING(project_id,acceptance_no)
 WHERE (p.status='验收中' AND d.decision IS NULL) OR (p.status='验收通过' AND d.decision='通过');
CREATE VIEW v_expert_application_tasks AS
 SELECT a.* FROM v_expert_applications a JOIN application x USING(app_id)
 JOIN v_signed_in u LEFT JOIN app_opinion o ON o.app_id=a.app_id AND o.expert_id=u.person_id
 WHERE x.status='待评审' AND o.expert_id IS NULL;
CREATE VIEW v_expert_acceptance_tasks AS
 SELECT a.* FROM v_expert_acceptances a JOIN project p USING(project_id)
 JOIN v_signed_in u
 LEFT JOIN acceptance_opinion o ON o.project_id=a.project_id AND o.acceptance_no=a.acceptance_no AND o.expert_id=u.person_id
 LEFT JOIN acceptance_decision d ON d.project_id=a.project_id AND d.acceptance_no=a.acceptance_no
 WHERE p.status='验收中' AND o.expert_id IS NULL AND d.acceptance_no IS NULL;

DELIMITER $$
CREATE PROCEDURE get_task_book(IN p VARCHAR(24))
BEGIN
 IF NOT EXISTS(SELECT 1 FROM v_project_scope WHERE project_id=p) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='无该项目的查阅权限'; END IF;
 SELECT * FROM v_project_file JOIN task_book USING(project_id) WHERE project_id=p;
 SELECT m.person_id,n.person_name,m.duty FROM project_member m JOIN person n USING(person_id) WHERE m.project_id=p;
 SELECT indicator_no,label,target_value,target_text FROM indicator WHERE project_id=p ORDER BY indicator_no;
END$$
CREATE PROCEDURE get_project_progress(IN p VARCHAR(24))
BEGIN
 IF NOT EXISTS(SELECT 1 FROM v_project_scope WHERE project_id=p) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='无该项目的查阅权限'; END IF;
 SELECT * FROM progress_report WHERE project_id=p ORDER BY period_end DESC;
 SELECT i.indicator_no,i.label,i.target_value,i.target_text,x.update_no,x.period_end,x.achieved_value,x.achieved_text,
  ROUND(100*x.achieved_value/NULLIF(i.target_value,0),2) AS completion_pct,x.evidence,x.submitted_at
 FROM indicator i LEFT JOIN indicator_progress x USING(project_id,indicator_no)
 WHERE i.project_id=p ORDER BY i.indicator_no,x.update_no DESC;
END$$
CREATE PROCEDURE get_finance_budget(IN p VARCHAR(24))
BEGIN
 IF NOT EXISTS(SELECT 1 FROM v_project_scope WHERE project_id=p) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='无该项目的财务权限'; END IF;
 SELECT * FROM original_budget WHERE project_id=p;
 SELECT b.subject_id,s.subject_name,b.initial_amount,b.rule_id FROM budget_subject b JOIN subject s USING(subject_id)
 WHERE b.project_id=p ORDER BY b.subject_id;
 SELECT * FROM v_project_receipts WHERE project_id=p ORDER BY received_on,voucher;
END$$
CREATE PROCEDURE get_labor_payments(IN p VARCHAR(24),IN n VARCHAR(24))
BEGIN
 IF NOT EXISTS(SELECT 1 FROM reimbursement r JOIN v_project_scope s USING(project_id)
  WHERE r.project_id=p AND r.claim_no=n AND r.status IN('待入账','已入账')) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='单据状态或项目范围不允许查看发放明细';
 END IF;
 SELECT e.line_no,e.amount,COALESCE(SUM(l.amount),0) AS paid_amount,e.amount-COALESCE(SUM(l.amount),0) AS remaining
 FROM expense e JOIN subject s USING(subject_id) LEFT JOIN labor_payment l USING(project_id,claim_no,line_no)
 WHERE e.project_id=p AND e.claim_no=n AND s.is_labor=1 GROUP BY e.line_no,e.amount ORDER BY e.line_no;
 SELECT l.line_no,l.pay_no,l.payee_id,y.payee_name,l.amount,l.voucher FROM labor_payment l JOIN labor_payee y USING(payee_id)
 WHERE l.project_id=p AND l.claim_no=n ORDER BY l.line_no,l.pay_no;
 SELECT y.payee_id,y.payee_name FROM labor_payee y LEFT JOIN person x USING(person_id)
 WHERE y.person_id IS NULL OR x.enabled=1 ORDER BY y.payee_id;
END$$
CREATE PROCEDURE rf_read_acceptance(IN p VARCHAR(24),IN n VARCHAR(24))
BEGIN
 SELECT a.*,f.title,f.status,d.decision,d.note,d.decided_at,c.closed_at FROM acceptance a JOIN project f USING(project_id)
 LEFT JOIN acceptance_decision d USING(project_id,acceptance_no) LEFT JOIN project_close c USING(project_id,acceptance_no)
 WHERE a.project_id=p AND a.acceptance_no=n;
 SELECT i.indicator_no,i.label,i.target_value,i.target_text,x.update_no,x.achieved_value,x.achieved_text,x.evidence
 FROM acceptance_indicator j JOIN indicator i USING(project_id,indicator_no)
 LEFT JOIN indicator_progress x USING(project_id,indicator_no,update_no)
 WHERE j.project_id=p AND j.acceptance_no=n ORDER BY i.indicator_no;
 SELECT r.result_id,r.title,r.obtained_on,r.evidence FROM acceptance_result j JOIN research_result r USING(result_id)
 WHERE j.project_id=p AND j.acceptance_no=n ORDER BY r.result_id;
END$$
CREATE PROCEDURE get_project_acceptances(IN p VARCHAR(24))
BEGIN
 IF NOT EXISTS(SELECT 1 FROM v_project_scope WHERE project_id=p) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='无该项目的查阅权限'; END IF;
 SELECT a.*,d.decision,d.note,d.decided_by,d.decided_at,c.closed_by,c.closed_at
 FROM acceptance a LEFT JOIN acceptance_decision d USING(project_id,acceptance_no)
 LEFT JOIN project_close c USING(project_id,acceptance_no) WHERE a.project_id=p ORDER BY a.applied_at DESC;
END$$
CREATE PROCEDURE get_project_acceptance(IN p VARCHAR(24),IN n VARCHAR(24))
BEGIN
 IF NOT EXISTS(SELECT 1 FROM v_project_scope WHERE project_id=p) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='无该项目的查阅权限'; END IF;
 CALL rf_read_acceptance(p,n);
 SELECT a.expert_id,h.person_name,a.assigned_by,a.assigned_at,o.decision,o.note,o.submitted_at
 FROM acceptance_assignment a JOIN person h ON h.person_id=a.expert_id
 LEFT JOIN acceptance_opinion o USING(project_id,acceptance_no,expert_id)
 WHERE a.project_id=p AND a.acceptance_no=n ORDER BY a.expert_id;
END$$
CREATE PROCEDURE get_expert_acceptance(IN p VARCHAR(24),IN n VARCHAR(24))
BEGIN
 IF NOT EXISTS(SELECT 1 FROM v_expert_acceptances WHERE project_id=p AND acceptance_no=n) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='未获本次验收指派'; END IF;
 CALL rf_read_acceptance(p,n);
END$$
CREATE PROCEDURE get_result_authors(IN rid VARCHAR(24))
 SELECT * FROM v_result_authors WHERE result_id=rid ORDER BY author_order$$
CREATE PROCEDURE end_ratio_rule(IN id_in BIGINT,IN last_day DATE)
BEGIN
 DECLARE typ VARCHAR(20);
 DECLARE locked_type VARCHAR(20);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 DO rf_actor();
 SELECT type_id INTO typ FROM ratio_rule WHERE rule_id=id_in;
 SELECT type_id INTO locked_type FROM project_type WHERE type_id=typ FOR UPDATE;
 IF last_day IS NULL OR last_day<DATE(rf_now()) OR locked_type IS NULL THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='终止日不能早于今天，且规则必须存在';
 END IF;
 UPDATE ratio_rule SET valid_to=last_day WHERE rule_id=id_in AND valid_from<=last_day
 AND (valid_to IS NULL OR valid_to>last_day);
 IF ROW_COUNT()<>1 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='终止日须不早于生效日，并早于原终止日';
 END IF;
 COMMIT;
END$$
DELIMITER ;

GRANT SELECT ON research_fund_41.v_signed_in TO 'f41_catalog','f41_owner','f41_admin','f41_finance','f41_expert','f41_reader';
GRANT SELECT ON research_fund_41.v_project_file TO 'f41_owner','f41_admin','f41_finance';
GRANT SELECT ON research_fund_41.v_owner_applications TO 'f41_owner';
GRANT SELECT ON research_fund_41.v_owner_adjustment_drafts TO 'f41_owner';
GRANT SELECT ON research_fund_41.v_admin_acceptance_tasks TO 'f41_admin';
GRANT SELECT ON research_fund_41.v_expert_application_tasks TO 'f41_expert';
GRANT SELECT ON research_fund_41.v_expert_acceptance_tasks TO 'f41_expert';
GRANT EXECUTE ON PROCEDURE research_fund_41.get_task_book TO 'f41_reader','f41_owner','f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.get_project_progress TO 'f41_owner','f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.get_project_acceptances TO 'f41_owner','f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.get_project_acceptance TO 'f41_owner','f41_admin';
GRANT EXECUTE ON PROCEDURE research_fund_41.get_expert_acceptance TO 'f41_expert';
GRANT EXECUTE ON PROCEDURE research_fund_41.get_finance_budget TO 'f41_finance';
GRANT EXECUTE ON PROCEDURE research_fund_41.get_labor_payments TO 'f41_finance';
GRANT EXECUTE ON PROCEDURE research_fund_41.get_result_authors TO 'f41_reader';
GRANT EXECUTE ON PROCEDURE research_fund_41.end_ratio_rule TO 'f41_catalog';

-- P001 人工核算样例，以及独立编号的批量数据。
INSERT INTO person VALUES ('U001','演示研究人员甲','演示院系 A',1),('U002','演示研究人员乙','演示院系 B',1),
 ('U003','演示研究人员丙','演示院系 C',1),('A001','科研管理员','科研处',1),('F001','财务人员','财务处',1),
 ('E001','评审专家甲','科研评审组',1),('E002','评审专家乙','科研评审组',1);
INSERT INTO project_type VALUES('CAMPUS','校级科研',1),('JOINT','联合科研',1);
INSERT INTO subject VALUES ('EQUIP','设备',0,1),('MAT','材料',0,1),('LAB','劳务',1,1),
 ('TEST','测试化验',0,1),('TRAVEL','差旅',0,1),('MEET','会议',0,1),('CONSULT','专家咨询',0,1);
INSERT INTO result_type VALUES('PAPER','论文',1),('PATENT','专利',1),('AWARD','获奖',1);
INSERT INTO labor_payee VALUES('LP01','演示研究人员乙','U002'),('LP02','演示研究人员丙','U003');
INSERT INTO warning_config VALUES(1,50,30);
INSERT INTO ratio_rule(type_id,subject_id,valid_from,max_pct)
 VALUES('CAMPUS','EQUIP','2020-01-01',60),('CAMPUS','MAT','2020-01-01',45),('CAMPUS','LAB','2020-01-01',30);
INSERT INTO db_identity VALUES(SUBSTRING_INDEX(USER(),'@',1),'U001',1);
INSERT INTO application(app_id,title,type_id,applicant,proposed_pi,goal,start_on,end_on,estimate,status,
 submitted_at,decided_by,decided_at,decision_note)
 VALUES('APP001','校园能耗监测系统研究','CAMPUS','U001','U001','完成能耗监测原型和研究论文','2026-01-01','2027-01-01',
 100000,'已立项','2026-01-01 08:01:00','A001','2026-01-02 09:00:00','立项通过'),
 ('APP002','校园环境数据联合研究','JOINT','U002','U002','完成联合项目验证','2026-01-01','2027-01-01',
 100000,'已立项','2026-01-01 08:01:00','A001','2026-01-02 09:00:00','立项通过'),
 ('APP003','实验室网络化管理预研','CAMPUS','U003','U003','可行性分析','2026-01-01','2027-01-01',
 5000,'不予立项','2026-01-01 08:01:00','A001','2026-01-02 09:00:00','本轮立项额度不足');
INSERT INTO formal_review(app_id,reviewed_by,reviewed_at,decision,note)
 VALUES('APP001','A001','2026-01-01 09:00:00','通过','形式材料齐全');
INSERT INTO app_assignment VALUES('APP001','E001','A001','2026-01-01 09:05:00');
INSERT INTO app_opinion VALUES('APP001','E001','建议立项','目标和预算匹配','2026-01-01 10:00:00');
INSERT INTO project(project_id,app_id,title,type_id,pi_id,start_on,end_on,established_at)
 SELECT CONCAT('P',RIGHT(app_id,3)),app_id,title,type_id,proposed_pi,start_on,end_on,decided_at
 FROM application WHERE app_id IN('APP001','APP002');
INSERT INTO project_member VALUES('P001','U002','数据分析'),('P001','U003','实验验证'),('P002','U003','数据采集');
INSERT INTO task_book VALUES('P001','完成能耗监测原型及论文','2026-01-02 10:00:00'),
 ('P002','完成数据采集和联合论文','2026-01-02 10:00:00');
INSERT INTO indicator VALUES('P001',1,'已部署监测节点',10,NULL),('P001',2,'完成监测原型验收',NULL,'通过'),
 ('P002',1,'完成联合论文',1,NULL);
INSERT INTO progress_report VALUES('P001','2026-06-30','已部署 6 个监测节点','尚有 4 个待部署','材料/进展001','U001','2026-07-01 09:00:00');
INSERT INTO indicator_progress VALUES('P001',1,1,'2026-06-30',6,NULL,'材料/点位记录001','U001','2026-07-01 09:05:00');
INSERT INTO original_budget(project_id,approval_ref,approved_total) VALUES('P001','BATCH-P001',100000),('P002','BATCH-P002',100000);
INSERT INTO budget_subject(project_id,subject_id,initial_amount,rule_id)
 SELECT 'P001',subject_id,CASE subject_id WHEN 'EQUIP' THEN 50000 WHEN 'MAT' THEN 30000 ELSE 20000 END,rule_id
 FROM ratio_rule WHERE type_id='CAMPUS';
INSERT INTO budget_subject(project_id,subject_id,initial_amount) VALUES('P002','MAT',40000),('P002','TEST',60000);
UPDATE original_budget SET confirmed_by='F001',confirmed_at='2026-01-02 10:05:00' WHERE project_id IN ('P001','P002');
INSERT INTO receipt VALUES('P001','BANK-001','2026-01-03',60000,'F001');
-- P001 通过正式入口构造，日期取初始化当日。轮次和支出截止边界可从实际时间回查。
CALL save_adjustment('P001','ADJ001','EQUIP','MAT',8000,'增购监测材料');
CALL submit_adjustment('P001','ADJ001');
UPDATE db_identity SET person_id='A001' WHERE login_name=SUBSTRING_INDEX(USER(),'@',1);
CALL decide_adjustment('P001','ADJ001','退回','补充材料采购依据');
UPDATE db_identity SET person_id='U001' WHERE login_name=SUBSTRING_INDEX(USER(),'@',1);
CALL save_adjustment('P001','ADJ001','EQUIP','MAT',10000,'补齐采购依据，调整材料计划');
CALL submit_adjustment('P001','ADJ001');
UPDATE db_identity SET person_id='A001' WHERE login_name=SUBSTRING_INDEX(USER(),'@',1);
CALL decide_adjustment('P001','ADJ001','通过','同意按采购计划调剂');
UPDATE db_identity SET person_id='U001' WHERE login_name=SUBSTRING_INDEX(USER(),'@',1);
CALL create_claim('P001','CL001');
CALL save_expense('P001','CL001',1,'MAT',12000,'监测材料购置','INV-001');
CALL submit_claim('P001','CL001');
UPDATE db_identity SET person_id='F001' WHERE login_name=SUBSTRING_INDEX(USER(),'@',1);
CALL review_claim('P001','CL001','通过','票据齐全');
CALL post_claim('P001','CL001');
UPDATE db_identity SET person_id='U001' WHERE login_name=SUBSTRING_INDEX(USER(),'@',1);
CALL submit_result('P001','RES001','PAPER','校园能耗监测原型研究','2026-08-01','材料/论文001',
 JSON_ARRAY(JSON_OBJECT('person','U001','position',1,'role','第一作者')),
 JSON_ARRAY(JSON_OBJECT('project','P001','pct',100)));
CALL submit_result('P001','RES002','PAPER','校园感知数据融合方法','2026-09-01','材料/联合论文002',
 JSON_ARRAY(JSON_OBJECT('person','U001','position',1,'role','第一作者'),
 JSON_OBJECT('person','U003','position',2,'role','第二作者'),JSON_OBJECT('person','U002','position',3,'role','第三作者')),
 JSON_ARRAY(JSON_OBJECT('project','P001','pct',60),JSON_OBJECT('project','P002','pct',40)));

CREATE TEMPORARY TABLE rf_seed_num(n INT PRIMARY KEY);
INSERT INTO rf_seed_num WITH RECURSIVE seq(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM seq WHERE n<320) SELECT n FROM seq;
INSERT INTO application(app_id,title,type_id,applicant,proposed_pi,goal,start_on,end_on,estimate,status,submitted_at,decided_by,decided_at,decision_note)
 SELECT CONCAT('BAPP',LPAD(n,4,'0')),CONCAT('批量科研申报',n),'JOINT','U002','U002',
 '验证批量查询与分组','2026-01-01','2027-01-01',100000,'已立项','2026-01-01 08:01:00','A001','2026-01-02 09:00:00','教学批量立项'
 FROM rf_seed_num;
INSERT INTO project(project_id,app_id,title,type_id,pi_id,start_on,end_on,established_at)
 SELECT CONCAT('B',RIGHT(app_id,4)),app_id,title,type_id,proposed_pi,start_on,end_on,decided_at
 FROM application WHERE app_id LIKE 'BAPP%';
INSERT INTO task_book SELECT project_id,'批量示例任务','2026-01-02 10:00:00' FROM project WHERE project_id LIKE 'B%';
INSERT INTO indicator(project_id,indicator_no,label,target_value)
 SELECT CONCAT('B',LPAD(n,4,'0')),1,'完成数据采集样本（组）',20+MOD(n,5)*5 FROM rf_seed_num;
INSERT INTO original_budget(project_id,approval_ref,approved_total)
 SELECT project_id,CONCAT('BUD-',project_id),100000 FROM project WHERE project_id LIKE 'B%';
INSERT INTO budget_subject(project_id,subject_id,initial_amount)
 SELECT CONCAT('B',LPAD(n,4,'0')),'MAT',100000 FROM rf_seed_num;
INSERT INTO budget_subject(project_id,subject_id,initial_amount) VALUES('B0001','TEST',0);
UPDATE original_budget SET confirmed_by='F001',confirmed_at='2026-01-02 10:05:00' WHERE project_id LIKE 'B%';
INSERT INTO receipt SELECT project_id,CONCAT('REC-',project_id),'2026-01-03',60000,'F001'
 FROM project WHERE project_id LIKE 'B%';
INSERT INTO reimbursement(project_id,claim_no,created_by,created_at,submitted_at)
 SELECT 'B0001',CONCAT('LOAD',LPAD(n,4,'0')),'U002','2026-01-03 12:00:00','2026-01-03 12:01:00' FROM rf_seed_num;
INSERT INTO expense
 SELECT project_id,claim_no,1,'MAT',10,'批量材料支出',CONCAT('INV-',claim_no) FROM reimbursement WHERE project_id='B0001';
UPDATE reimbursement SET status='待入账' WHERE project_id='B0001';
INSERT INTO reimbursement_review(project_id,claim_no,reviewed_by,reviewed_at,decision,note)
 SELECT project_id,claim_no,'F001','2026-01-03 12:02:00','通过','批量样例票据' FROM reimbursement WHERE project_id='B0001';
INSERT INTO posting
 SELECT 'B0001',CONCAT('LOAD',LPAD(n,4,'0')),'F001',TIMESTAMP('2026-01-03 13:00:00')+INTERVAL n DAY FROM rf_seed_num;
UPDATE reimbursement SET status='已入账' WHERE project_id='B0001';
DROP TEMPORARY TABLE rf_seed_num;
ANALYZE TABLE posting,expense,project;



