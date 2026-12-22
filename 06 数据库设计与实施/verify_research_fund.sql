
-- 由已映射身份的安装管理员执行。保留 P001 正式账面，临时样例使用 RFV- 前缀。
-- 请勿与另一轮验收并行。两会话测试及审稿 01、02 的多角色联调见运行说明。
SET NAMES utf8mb4;
SET time_zone='+08:00';
USE research_fund_41;
SET @day = (SELECT DATE(posted_at) FROM posting WHERE project_id='P001' AND claim_no='CL001');
SET @app_day=(SELECT DATE(MIN(decided_at)) FROM adjustment_decision WHERE project_id='P001' AND adj_no='ADJ001');
SET @app_end=(SELECT DATE(MAX(decided_at)) FROM adjustment_decision WHERE project_id='P001' AND adj_no='ADJ001');

DROP PROCEDURE IF EXISTS rfv_try;
DROP PROCEDURE IF EXISTS rfv_remove;
DROP PROCEDURE IF EXISTS rfv_fixture;
DROP PROCEDURE IF EXISTS rfv_d_reset;
DROP PROCEDURE IF EXISTS rfv_d_setup;
DROP PROCEDURE IF EXISTS rfv_require;
DROP PROCEDURE IF EXISTS rfv_scenarios;
DELIMITER $$
CREATE PROCEDURE rfv_try(IN stmt_text TEXT,OUT err INT,OUT msg TEXT)
BEGIN
 DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
  GET DIAGNOSTICS CONDITION 1 err=MYSQL_ERRNO,msg=MESSAGE_TEXT;
 SET err=0,msg=NULL,@rfv_sql=stmt_text;
 PREPARE rfv_stmt FROM @rfv_sql;
 IF err=0 THEN EXECUTE rfv_stmt; DEALLOCATE PREPARE rfv_stmt; END IF;
END$$
CREATE PROCEDURE rfv_require(IN assertion BOOLEAN,IN why VARCHAR(128))
BEGIN
 IF assertion IS NULL OR assertion=FALSE THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT=why; END IF;
END$$
CREATE PROCEDURE rfv_remove(IN p VARCHAR(24))
BEGIN
 -- 清理范围固定为本脚本的测试编号。先恢复执行中和草稿，使完整性触发器仍然生效。
 IF p NOT IN('RFV-EXACT','RFV-OVER','RFV-CROSS','RFV-RATIO','RFV-CLOSED','RFV-LAB','RFV-DPOST','RFV-DNEW','RFV-DACCEPT','RFV-EMPTY','RFV-OUTSIDE') THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='拒绝清理非验收编号';
 END IF;
 UPDATE project SET status='执行中' WHERE project_id=p;
 DELETE FROM project_close WHERE project_id=p;
 DELETE FROM acceptance_opinion WHERE project_id=p;
 DELETE FROM acceptance_assignment WHERE project_id=p;
 DELETE FROM acceptance_decision WHERE project_id=p;
 DELETE FROM acceptance_indicator WHERE project_id=p;
 DELETE FROM acceptance_result WHERE project_id=p;
 DELETE FROM acceptance WHERE project_id=p;
 DELETE FROM result_share WHERE project_id=p;
 DELETE FROM indicator WHERE project_id=p;
 DELETE FROM task_book WHERE project_id=p;
 DELETE FROM labor_payment WHERE project_id=p;
 DELETE FROM posting WHERE project_id=p;
 DELETE FROM reimbursement_review WHERE project_id=p;
 UPDATE reimbursement SET status='草稿' WHERE project_id=p;
 DELETE FROM expense WHERE project_id=p;
 DELETE FROM reimbursement WHERE project_id=p;
 DELETE FROM adjustment_round WHERE project_id=p AND NOT (p='RFV-RATIO' AND adj_no='RECHECK');
 DELETE FROM adjustment WHERE project_id=p AND NOT (p='RFV-RATIO' AND adj_no='RECHECK');
 -- 原始预算行的删除保护适用于所有执行人。因此验收夹具建独立标记并保留预制预算，
 -- 重复验收只复位其单据和状态。首次创建后，逐表 COUNT 采用装载后口径。
END$$
CREATE PROCEDURE rfv_fixture(IN p VARCHAR(24),IN with_base BOOLEAN)
BEGIN
 CALL rfv_remove(p);
 IF NOT EXISTS(SELECT 1 FROM project WHERE project_id=p) THEN
  INSERT INTO application(app_id,title,type_id,applicant,proposed_pi,goal,start_on,end_on,estimate,status)
  VALUES(p,CONCAT('验收夹具 ',p),'CAMPUS','U001','U001','验收','2026-01-01','2027-01-01',100000,'已立项');
  INSERT INTO project(project_id,app_id,title,type_id,pi_id,start_on,end_on,established_at)
  VALUES(p,p,CONCAT('验收夹具 ',p),'CAMPUS','U001','2026-01-01','2027-01-01','2026-01-02');
  INSERT INTO original_budget(project_id,approval_ref,approved_total) VALUES(p,p,100000);
  INSERT INTO budget_subject(project_id,subject_id,initial_amount) VALUES(p,'EQUIP',40000),(p,'MAT',40000),(p,'LAB',20000);
  UPDATE original_budget SET confirmed_by='F001',confirmed_at='2026-01-02 10:05:00' WHERE project_id=p;
 END IF;
 IF with_base THEN
  INSERT INTO reimbursement(project_id,claim_no,created_by,created_at) VALUES(p,'BASE','U001',rf_now());
  INSERT INTO expense VALUES(p,'BASE',1,'MAT',12000,'与 P001 一致的材料基准','RFV-BASE');
  UPDATE reimbursement SET status='待入账' WHERE project_id=p AND claim_no='BASE';
  INSERT INTO posting VALUES(p,'BASE','F001',rf_now());
  UPDATE reimbursement SET status='已入账' WHERE project_id=p AND claim_no='BASE';
 END IF;
END$$
CREATE PROCEDURE rfv_d_reset()
BEGIN
 CALL rfv_remove('RFV-DPOST');
 CALL rfv_remove('RFV-DNEW');
 CALL rfv_remove('RFV-DACCEPT');
 DELETE FROM result_author WHERE result_id IN('RFV-DRESULT1','RFV-DRESULT2');
 DELETE FROM research_result WHERE result_id IN('RFV-DRESULT1','RFV-DRESULT2');
END$$
CREATE PROCEDURE rfv_d_setup()
BEGIN
 CALL rfv_d_reset();
 CALL rfv_fixture('RFV-DPOST',TRUE);
 CALL rfv_fixture('RFV-DNEW',TRUE);
 CALL rfv_fixture('RFV-DACCEPT',TRUE);
 CALL create_claim('RFV-DPOST','D1');
 CALL create_claim('RFV-DPOST','D2');
 CALL save_expense('RFV-DPOST','D1',1,'MAT',20000,'并发入账','D1');
 CALL save_expense('RFV-DPOST','D2',1,'MAT',20000,'并发入账','D2');
 CALL submit_claim('RFV-DPOST','D1');
 CALL submit_claim('RFV-DPOST','D2');
 CALL review_claim('RFV-DPOST','D1','通过','并发验收');
 CALL review_claim('RFV-DPOST','D2','通过','并发验收');
 INSERT INTO task_book VALUES('RFV-DNEW','并发验收','2026-01-02'),('RFV-DACCEPT','并发验收','2026-01-02');
 INSERT INTO indicator VALUES('RFV-DNEW',1,'验证项',1,NULL),('RFV-DACCEPT',1,'验证项',1,NULL);
 CALL submit_result('RFV-DNEW','RFV-DRESULT1','PAPER','并发验收成果','2026-09-01','D-NEW',
  JSON_ARRAY(JSON_OBJECT('person','U001','position',1,'role','作者')),
  JSON_ARRAY(JSON_OBJECT('project','RFV-DNEW','pct',100)));
 CALL submit_result('RFV-DACCEPT','RFV-DRESULT2','PAPER','并发验收成果','2026-09-01','D-ACCEPT',
  JSON_ARRAY(JSON_OBJECT('person','U001','position',1,'role','作者')),
  JSON_ARRAY(JSON_OBJECT('project','RFV-DACCEPT','pct',100)));
END$$
CREATE PROCEDURE rfv_scenarios()
BEGIN
 -- C1、C2 不共享扣减后的状态。C2 装入待入账旧单，专测确认入账时的二次检查。
 CALL rfv_fixture('RFV-EXACT',TRUE);
 CALL rfv_fixture('RFV-OVER',TRUE);
 CALL create_claim('RFV-EXACT','NEW');
 CALL save_expense('RFV-EXACT','NEW',1,'MAT',14000,'边界一','RFV-1');
 CALL save_expense('RFV-EXACT','NEW',2,'MAT',14000,'边界二','RFV-2');
 CALL submit_claim('RFV-EXACT','NEW');
 CALL review_claim('RFV-EXACT','NEW','通过','验收');
 CALL rfv_try("CALL post_claim('RFV-EXACT','NEW')",@err,@msg);
 INSERT INTO rfv_results VALUES('C1 恰好报销 28000','0.00 / 入账 1',
 CONCAT((SELECT available FROM v_subject_current WHERE project_id='RFV-EXACT' AND subject_id='MAT'),' / 入账 ',
 (SELECT COUNT(*) FROM posting WHERE project_id='RFV-EXACT' AND claim_no='NEW')), "CALL post_claim('RFV-EXACT','NEW')",0,@err,@msg);
 CALL create_claim('RFV-OVER','NEW');
 CALL save_expense('RFV-OVER','NEW',1,'MAT',14000,'超额一','RFV-1');
 CALL save_expense('RFV-OVER','NEW',2,'MAT',14000.01,'超额二','RFV-2');
 CALL save_expense('RFV-OVER','NEW',3,'EQUIP',100,'另一个科目','RFV-3');
 UPDATE reimbursement SET status='待入账' WHERE project_id='RFV-OVER' AND claim_no='NEW';
 CALL rfv_try("CALL post_claim('RFV-OVER','NEW')",@err,@msg);
 INSERT INTO rfv_results VALUES('C2 超 0.01 整单回滚','28000.00 / 入账 0 / 设备 40000.00',
 CONCAT((SELECT available FROM v_subject_current WHERE project_id='RFV-OVER' AND subject_id='MAT'),' / 入账 ',
 (SELECT COUNT(*) FROM posting WHERE project_id='RFV-OVER' AND claim_no='NEW'),' / 设备 ',
 (SELECT available FROM v_subject_current WHERE project_id='RFV-OVER' AND subject_id='EQUIP')), "CALL post_claim('RFV-OVER','NEW')",1644,@err,@msg);
 CALL rfv_try("CALL post_claim('P001','CL001')",@err,@msg);
 INSERT INTO rfv_results VALUES('C3 同单重复入账','28000.00 / 原入账 1',
 CONCAT((SELECT available FROM v_subject_current WHERE project_id='P001' AND subject_id='MAT'),' / 原入账 ',
 (SELECT COUNT(*) FROM posting WHERE project_id='P001' AND claim_no='CL001')), "CALL post_claim('P001','CL001')",1644,@err,@msg);
 CALL create_claim('RFV-OVER','RFV-CROSS');
 CALL rfv_try("INSERT INTO expense VALUES('RFV-OVER','RFV-CROSS',1,'TEST',200,'跨项目','RFV-X')",@err,@msg);
 INSERT INTO rfv_results VALUES('C4 跨项目挂科目','新增 0 / 材料 28000.00',
 CONCAT('新增 ',(SELECT COUNT(*) FROM expense WHERE project_id='RFV-OVER' AND claim_no='RFV-CROSS'),' / 材料 ',
 (SELECT available FROM v_subject_current WHERE project_id='RFV-OVER' AND subject_id='MAT')), "INSERT expense(RFV-OVER,RFV-CROSS,TEST)",1452,@err,@msg);

 CALL rfv_fixture('RFV-RATIO',FALSE);
 CALL save_adjustment('RFV-RATIO','DRAFT','EQUIP','MAT',8000,'首次草稿');
 CALL get_adjustment_draft('RFV-RATIO','DRAFT');
 CALL save_adjustment('RFV-RATIO','DRAFT','EQUIP','MAT',7000,'重开后保存');
 INSERT INTO rfv_results SELECT 'A0 草稿重开保存','轮数 1 / 金额 7000.00 / 未提交',
 CONCAT('轮数 ',COUNT(*),' / 金额 ',MAX(amount),' / ',IF(MAX(submitted_at) IS NULL,'未提交','已提交')),
 "CALL get_adjustment_draft('RFV-RATIO','DRAFT')",0,0,NULL
 FROM adjustment_round WHERE project_id='RFV-RATIO' AND adj_no='DRAFT';
 CALL rfv_try("UPDATE adjustment_round SET amount=1 WHERE project_id='P001' AND adj_no='ADJ001' AND round_no=1",@err,@msg);
 INSERT INTO rfv_results VALUES('A3 提交轮次冻结','仍为 8000.00',
 CONCAT('仍为 ',(SELECT amount FROM adjustment_round WHERE project_id='P001' AND adj_no='ADJ001' AND round_no=1)),
 'UPDATE adjustment_round(P001,ADJ001,1)',1644,@err,@msg);

 -- 校验调剂提交和审批均拒绝超过 45% 的转入比例。
 CALL save_adjustment('RFV-RATIO','TARGET','EQUIP','MAT',6000,'比例超限');
 CALL rfv_try("CALL submit_adjustment('RFV-RATIO','TARGET')",@err,@msg);
 INSERT INTO rfv_results VALUES('C5a 提交时比例超限','决定 0 / 快照 0 / 材料 40000.00',
 CONCAT('决定 ',(SELECT COUNT(*) FROM adjustment_decision WHERE project_id='RFV-RATIO'),' / 快照 ',
 (SELECT COUNT(*) FROM budget_snapshot WHERE project_id='RFV-RATIO'),' / 材料 ',
 (SELECT effective_amount FROM v_subject_current WHERE project_id='RFV-RATIO' AND subject_id='MAT')),
 "CALL submit_adjustment('RFV-RATIO','TARGET')",1644,@err,@msg);
 -- 另一份夹具具有独立项目类型，先按较宽的规则正式提交并冻结。
 -- 以部署管理员权限模拟新政策切换，然后复核审批。这条冻结历史供下次重复测试。
 IF NOT EXISTS(SELECT 1 FROM adjustment WHERE project_id='RFV-RATIO' AND adj_no='RECHECK') THEN
  UPDATE project SET type_id='JOINT' WHERE project_id='RFV-RATIO';
  CALL save_adjustment('RFV-RATIO','RECHECK','EQUIP','MAT',6000,'复核政策变动');
  CALL submit_adjustment('RFV-RATIO','RECHECK');
  UPDATE project SET type_id='CAMPUS' WHERE project_id='RFV-RATIO';
 END IF;
 CALL rfv_try("CALL decide_adjustment('RFV-RATIO','RECHECK','通过','验收')",@err,@msg);
 INSERT INTO rfv_results VALUES('C5b 审批时比例超限','决定 0 / 快照 0 / 材料 40000.00',
 CONCAT('决定 ',(SELECT COUNT(*) FROM adjustment_decision WHERE project_id='RFV-RATIO'),' / 快照 ',
 (SELECT COUNT(*) FROM budget_snapshot WHERE project_id='RFV-RATIO'),' / 材料 ',
 (SELECT effective_amount FROM v_subject_current WHERE project_id='RFV-RATIO' AND subject_id='MAT')),
 "CALL decide_adjustment('RFV-RATIO','RECHECK','通过','验收')",1644,@err,@msg);

 CALL rfv_fixture('RFV-CLOSED',TRUE);
 CALL create_claim('RFV-CLOSED','OLD-DRAFT');
 CALL create_claim('RFV-CLOSED','OLD');
 UPDATE reimbursement SET status='待入账' WHERE project_id='RFV-CLOSED' AND claim_no='OLD';
 -- 以管理员构造遗留旧单，验证关闭防线。正常关项走 close_project。
 UPDATE project SET status='已关闭' WHERE project_id='RFV-CLOSED';
 CALL rfv_try("INSERT INTO reimbursement(project_id,claim_no,created_by,created_at) VALUES('RFV-CLOSED','ILLEGAL','U001',rf_now())",@err,@msg);
 INSERT INTO rfv_results VALUES('C6 已关闭直接新建支出单','新增单据 0',
 CONCAT('新增单据 ',(SELECT COUNT(*) FROM reimbursement WHERE project_id='RFV-CLOSED' AND claim_no='ILLEGAL')),
 'INSERT reimbursement(RFV-CLOSED,ILLEGAL)',1644,@err,@msg);
 CALL rfv_try("INSERT INTO expense VALUES('RFV-CLOSED','OLD-DRAFT',1,'MAT',1,'非法追加','RFV-X')",@err,@msg);
 INSERT INTO rfv_results VALUES('C7 已关闭直接追加支出明细','新增明细 0',
 CONCAT('新增明细 ',(SELECT COUNT(*) FROM expense WHERE project_id='RFV-CLOSED' AND claim_no='OLD-DRAFT')),
 'INSERT expense(RFV-CLOSED,OLD-DRAFT)',1644,@err,@msg);
 CALL rfv_try("INSERT INTO posting VALUES('RFV-CLOSED','OLD','F001',rf_now())",@err,@msg);
 INSERT INTO rfv_results VALUES('C8 已关闭直接写旧单入账','新增入账 0 / 执行额 12000.00',
 CONCAT('新增入账 ',(SELECT COUNT(*) FROM posting WHERE project_id='RFV-CLOSED' AND claim_no='OLD'),' / 执行额 ',
 (SELECT SUM(spent) FROM v_subject_current WHERE project_id='RFV-CLOSED')),
 'INSERT posting(RFV-CLOSED,OLD)',1644,@err,@msg);
 CALL rfv_try("UPDATE reimbursement SET status='已入账' WHERE project_id='RFV-CLOSED' AND claim_no='OLD'",@err,@msg);
 INSERT INTO rfv_results VALUES('C9 已关闭直接修改旧单为已入账','待入账 / 新增入账 0',
 CONCAT((SELECT status FROM reimbursement WHERE project_id='RFV-CLOSED' AND claim_no='OLD'),' / 新增入账 ',
 (SELECT COUNT(*) FROM posting WHERE project_id='RFV-CLOSED' AND claim_no='OLD')),
 'UPDATE reimbursement(RFV-CLOSED,OLD)',1644,@err,@msg);

 CALL rfv_fixture('RFV-LAB',FALSE);
 CALL create_claim('RFV-LAB','NEW');
 CALL save_expense('RFV-LAB','NEW',1,'LAB',1000,'劳务费','RFV-L1');
 CALL submit_claim('RFV-LAB','NEW');
 CALL review_claim('RFV-LAB','NEW','通过','验收');
 CALL save_labor_payment('RFV-LAB','NEW',1,1,'LP01',500,'LP-V1');
 CALL save_labor_payment('RFV-LAB','NEW',1,2,'LP02',499.99,'LP-V2');
 CALL rfv_try("CALL post_claim('RFV-LAB','NEW')",@err,@msg);
 INSERT INTO rfv_results VALUES('C10 劳务分配不足','入账 0 / 发放 999.99',
 CONCAT('入账 ',(SELECT COUNT(*) FROM posting WHERE project_id='RFV-LAB'),' / 发放 ',
 (SELECT SUM(amount) FROM labor_payment WHERE project_id='RFV-LAB')), "CALL post_claim('RFV-LAB','NEW')",1644,@err,@msg);
 CALL save_labor_payment('RFV-LAB','NEW',1,2,'LP02',500,'LP-V2');
 CALL rfv_try("CALL post_claim('RFV-LAB','NEW')",@err,@msg);
 INSERT INTO rfv_results VALUES('C11 劳务发放齐全','入账 1 / 发放 1000.00 / 执行 1000.00',
 CONCAT('入账 ',(SELECT COUNT(*) FROM posting WHERE project_id='RFV-LAB'),' / 发放 ',
 (SELECT SUM(amount) FROM labor_payment WHERE project_id='RFV-LAB'),' / 执行 ',
 (SELECT spent FROM v_subject_current WHERE project_id='RFV-LAB' AND subject_id='LAB')),
 "CALL post_claim('RFV-LAB','NEW')",0,@err,@msg);

 CALL rfv_try("CALL submit_result('P001','RFV-BAD','PAPER','测试','2026-09-01','测试',JSON_ARRAY(JSON_OBJECT('person','U001','position',1,'role','作者')),JSON_ARRAY(JSON_OBJECT('project','P001','pct',99)))",@err,@msg);
 INSERT INTO rfv_results VALUES('E3 归属合计 99%','成果 0 / 署名 0 / 归属 0',
 CONCAT('成果 ',(SELECT COUNT(*) FROM research_result WHERE result_id='RFV-BAD'),' / 署名 ',
 (SELECT COUNT(*) FROM result_author WHERE result_id='RFV-BAD'),' / 归属 ',
 (SELECT COUNT(*) FROM result_share WHERE result_id='RFV-BAD')), "CALL submit_result(... RFV-BAD ...)",1644,@err,@msg);
 -- 审稿 03。两个独立项目分别验证 0 项成果和其他项目专属成果。
 CALL rfv_fixture('RFV-EMPTY',FALSE);
 CALL rfv_fixture('RFV-OUTSIDE',FALSE);
 INSERT INTO task_book VALUES('RFV-EMPTY','空成果验收','2026-01-02'),('RFV-OUTSIDE','跨项目成果验收','2026-01-02');
 INSERT INTO indicator VALUES('RFV-EMPTY',1,'完成试验验证',1,NULL),('RFV-OUTSIDE',1,'完成试验验证',1,NULL);
 CALL rfv_try("CALL submit_acceptance('RFV-EMPTY','AC','材料',JSON_ARRAY(JSON_OBJECT('indicator',1)),JSON_ARRAY())",@err,@msg);
 INSERT INTO rfv_results VALUES('审稿 03a 空成果清单','验收中 / 申请 1 / 成果 0',
 CONCAT((SELECT status FROM project WHERE project_id='RFV-EMPTY'),' / 申请 ',
 (SELECT COUNT(*) FROM acceptance WHERE project_id='RFV-EMPTY'),' / 成果 ',
 (SELECT COUNT(*) FROM acceptance_result WHERE project_id='RFV-EMPTY')),
 "CALL submit_acceptance('RFV-EMPTY','AC',材料,指标,JSON_ARRAY())",0,@err,@msg);
 CALL rfv_try("CALL submit_acceptance('RFV-OUTSIDE','AC','材料',JSON_ARRAY(JSON_OBJECT('indicator',1)),JSON_ARRAY('RES001'))",@err,@msg);
 INSERT INTO rfv_results VALUES('审稿 03b 其他项目专属成果','执行中 / 申请 0 / 指标条目 0 / 成果 0',
 CONCAT((SELECT status FROM project WHERE project_id='RFV-OUTSIDE'),' / 申请 ',
 (SELECT COUNT(*) FROM acceptance WHERE project_id='RFV-OUTSIDE'),' / 指标条目 ',
 (SELECT COUNT(*) FROM acceptance_indicator WHERE project_id='RFV-OUTSIDE'),' / 成果 ',
 (SELECT COUNT(*) FROM acceptance_result WHERE project_id='RFV-OUTSIDE')),
 "CALL submit_acceptance('RFV-OUTSIDE','AC',材料,指标,JSON_ARRAY('RES001'))",1452,@err,@msg);
 CALL rfv_remove('RFV-EMPTY');
 CALL rfv_remove('RFV-OUTSIDE');

 -- 审稿 04。任务书与至少一条指标的基数应覆盖全部 B 编号项目。
 INSERT INTO rfv_results
 SELECT '审稿 04 批量任务指标','B 项目 320 / 有任务书 320 / 任务书无指标 0',
 CONCAT('B 项目 ',COUNT(*),' / 有任务书 ',COUNT(t.project_id),' / 任务书无指标 ',
 SUM(t.project_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM indicator i WHERE i.project_id=t.project_id))),
 'project LEFT JOIN task_book，按 B 项目统计，NOT EXISTS indicator',0,0,NULL
 FROM project b LEFT JOIN task_book t USING(project_id) WHERE b.project_id REGEXP '^B[0-9]{4}$';

 CALL rfv_remove('RFV-EXACT');
 CALL rfv_remove('RFV-OVER');
 CALL rfv_remove('RFV-RATIO');
 CALL rfv_remove('RFV-CLOSED');
 CALL rfv_remove('RFV-LAB');
END$$
DELIMITER ;

CREATE TEMPORARY TABLE rfv_results (
 scenario VARCHAR(100),expected VARCHAR(200),actual VARCHAR(200),entry VARCHAR(200),
 expected_errno INT,actual_errno INT,detail TEXT
);
CALL rfv_scenarios();
SELECT scenario,expected,actual,entry,expected_errno,actual_errno,detail,
 IF(expected=actual AND expected_errno=actual_errno,'通过','失败') AS verdict FROM rfv_results;
SET @fail=(SELECT COUNT(*) FROM rfv_results WHERE expected<>actual OR expected_errno<>actual_errno OR actual IS NULL);
CALL rfv_require(@fail=0,'边界测试有异常，请检查验收表');
DROP TEMPORARY TABLE rfv_results;
CALL q_adjustments('P001','MAT',@app_day,@app_end);
CALL q_adjustments('P001','MAT',@app_end+INTERVAL 1 DAY,@app_end+INTERVAL 2 DAY);
CALL report_budget('P001',@day);
CALL report_budget('P001',@day-INTERVAL 1 DAY);
CALL report_project_budget('P001',@day);
CALL q_expenses('P001','MAT',@day,@day);
CALL q_expenses('P001','MAT',@day-INTERVAL 1 DAY,@day-INTERVAL 1 DAY);
CALL report_monthly('P001','MAT',@day,@day);
CALL q_project('U001','CAMPUS','执行中');
CALL q_project('U001','CAMPUS','已关闭');
CALL q_results('P001','PAPER','2026-08-01','2026-08-01');
CALL q_results('P001','PATENT','2026-08-01','2026-08-01');
CALL report_results('P001','PAPER','2026-08-01','2026-08-01');
CALL report_performance('P001',@day);
SELECT result_id,author_order,person_name,author_role FROM v_result_authors WHERE result_id='RES002' ORDER BY author_order;
SELECT result_id,project_id,share_pct,pi_name,result_equivalent FROM v_result_attribution WHERE result_id IN('RES001','RES002') ORDER BY result_id,project_id;
SELECT result_id,SUM(result_equivalent) AS equivalent FROM v_result_attribution
 WHERE result_id IN('RES001','RES002') GROUP BY result_id ORDER BY result_id;
SELECT app_id,title,decided_by,decision_note FROM application WHERE app_id='APP003';


-- A/B/E 的精确值断言。报表查询及业务入口输出位于断言之前。
SET @a_ok=(SELECT COUNT(*)=2 AND SUM(round_no=1 AND amount=8000 AND decision='退回' AND snapshot_count=0
 AND note='补充材料采购依据')=1 AND SUM(round_no=2 AND amount=10000 AND decision='通过' AND snapshot_count=2 AND to_after=40000)=1
 FROM v_adjustment_history WHERE project_id='P001' AND adj_no='ADJ001');
CALL rfv_require(@a_ok,'A 调剂历史或快照不符');
SET @b_ok=(SELECT effective_amount=40000 AND spent=12000 AND available=28000
 FROM v_subject_current WHERE project_id='P001' AND subject_id='MAT');
CALL rfv_require(@b_ok,'B 材料有效预算、执行额或余额不符');
SET @tot_ok=(SELECT SUM(effective_amount)=100000 AND SUM(spent)=12000 AND SUM(available)=88000
 FROM v_subject_current WHERE project_id='P001');
CALL rfv_require(@tot_ok,'B 项目预算、执行额或余额不符');
SET @e_ok=(SELECT COUNT(*)=2 AND SUM(share_pct)=100 FROM v_result_attribution WHERE result_id='RES002');
CALL rfv_require(@e_ok,'E 多项目归属折算不符');

-- D 并发命令按两连接执行，详细步骤见运行说明。以下是两轮的复核查询。
-- CALL rfv_d_setup();
-- CALL post_claim('RFV-DPOST','D1');              -- 会话 A
-- CALL post_claim('RFV-DPOST','D2');              -- 会话 B
-- SELECT r.claim_no,r.status,b.posted_at FROM reimbursement r LEFT JOIN posting b USING(project_id,claim_no)
-- WHERE project_id='RFV-DPOST' AND claim_no IN('D1','D2') ORDER BY claim_no;
-- SELECT available FROM v_subject_current WHERE project_id='RFV-DPOST' AND subject_id='MAT';
-- CALL create_claim('RFV-DNEW','RACE');          -- 会话 A
-- CALL submit_acceptance('RFV-DNEW','AC','材料',JSON_ARRAY(JSON_OBJECT('indicator',1)),JSON_ARRAY('RFV-DRESULT1')); -- 会话 B
-- CALL submit_acceptance('RFV-DACCEPT','AC','材料',JSON_ARRAY(JSON_OBJECT('indicator',1)),JSON_ARRAY('RFV-DRESULT2')); -- 会话 A
-- CALL create_claim('RFV-DACCEPT','RACE');        -- 会话 B
-- SELECT project_id,status FROM project WHERE project_id IN('RFV-DNEW','RFV-DACCEPT');
-- CALL rfv_d_reset();

-- 逐表 COUNT(*) 含验收夹具；初始化数据口径见运行说明中的实际导入日志。
WITH counts AS (
 SELECT 'person' AS table_name,COUNT(*) AS row_count FROM person
 UNION ALL SELECT 'project_type' AS table_name,COUNT(*) AS row_count FROM project_type
 UNION ALL SELECT 'subject' AS table_name,COUNT(*) AS row_count FROM subject
 UNION ALL SELECT 'result_type' AS table_name,COUNT(*) AS row_count FROM result_type
 UNION ALL SELECT 'application' AS table_name,COUNT(*) AS row_count FROM application
 UNION ALL SELECT 'formal_review' AS table_name,COUNT(*) AS row_count FROM formal_review
 UNION ALL SELECT 'app_assignment' AS table_name,COUNT(*) AS row_count FROM app_assignment
 UNION ALL SELECT 'app_opinion' AS table_name,COUNT(*) AS row_count FROM app_opinion
 UNION ALL SELECT 'project' AS table_name,COUNT(*) AS row_count FROM project
 UNION ALL SELECT 'project_member' AS table_name,COUNT(*) AS row_count FROM project_member
 UNION ALL SELECT 'task_book' AS table_name,COUNT(*) AS row_count FROM task_book
 UNION ALL SELECT 'ratio_rule' AS table_name,COUNT(*) AS row_count FROM ratio_rule
 UNION ALL SELECT 'original_budget' AS table_name,COUNT(*) AS row_count FROM original_budget
 UNION ALL SELECT 'budget_subject' AS table_name,COUNT(*) AS row_count FROM budget_subject
 UNION ALL SELECT 'receipt' AS table_name,COUNT(*) AS row_count FROM receipt
 UNION ALL SELECT 'adjustment' AS table_name,COUNT(*) AS row_count FROM adjustment
 UNION ALL SELECT 'adjustment_round' AS table_name,COUNT(*) AS row_count FROM adjustment_round
 UNION ALL SELECT 'adjustment_decision' AS table_name,COUNT(*) AS row_count FROM adjustment_decision
 UNION ALL SELECT 'budget_snapshot' AS table_name,COUNT(*) AS row_count FROM budget_snapshot
 UNION ALL SELECT 'reimbursement' AS table_name,COUNT(*) AS row_count FROM reimbursement
 UNION ALL SELECT 'reimbursement_review' AS table_name,COUNT(*) AS row_count FROM reimbursement_review
 UNION ALL SELECT 'posting' AS table_name,COUNT(*) AS row_count FROM posting
 UNION ALL SELECT 'expense' AS table_name,COUNT(*) AS row_count FROM expense
 UNION ALL SELECT 'labor_payee' AS table_name,COUNT(*) AS row_count FROM labor_payee
 UNION ALL SELECT 'labor_payment' AS table_name,COUNT(*) AS row_count FROM labor_payment
 UNION ALL SELECT 'indicator' AS table_name,COUNT(*) AS row_count FROM indicator
 UNION ALL SELECT 'progress_report' AS table_name,COUNT(*) AS row_count FROM progress_report
 UNION ALL SELECT 'indicator_progress' AS table_name,COUNT(*) AS row_count FROM indicator_progress
 UNION ALL SELECT 'acceptance' AS table_name,COUNT(*) AS row_count FROM acceptance
 UNION ALL SELECT 'acceptance_assignment' AS table_name,COUNT(*) AS row_count FROM acceptance_assignment
 UNION ALL SELECT 'acceptance_opinion' AS table_name,COUNT(*) AS row_count FROM acceptance_opinion
 UNION ALL SELECT 'acceptance_decision' AS table_name,COUNT(*) AS row_count FROM acceptance_decision
 UNION ALL SELECT 'acceptance_indicator' AS table_name,COUNT(*) AS row_count FROM acceptance_indicator
 UNION ALL SELECT 'project_close' AS table_name,COUNT(*) AS row_count FROM project_close
 UNION ALL SELECT 'research_result' AS table_name,COUNT(*) AS row_count FROM research_result
 UNION ALL SELECT 'result_author' AS table_name,COUNT(*) AS row_count FROM result_author
 UNION ALL SELECT 'result_share' AS table_name,COUNT(*) AS row_count FROM result_share
 UNION ALL SELECT 'acceptance_result' AS table_name,COUNT(*) AS row_count FROM acceptance_result
 UNION ALL SELECT 'db_identity' AS table_name,COUNT(*) AS row_count FROM db_identity
 UNION ALL SELECT 'project_access' AS table_name,COUNT(*) AS row_count FROM project_access
 UNION ALL SELECT 'warning_config' AS table_name,COUNT(*) AS row_count FROM warning_config
)
SELECT table_name,row_count FROM counts UNION ALL SELECT 'TOTAL',SUM(row_count) FROM counts;

