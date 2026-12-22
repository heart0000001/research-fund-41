package rf;

import javax.swing.*;
import java.awt.*;
import java.util.List;
import java.util.*;
import java.util.function.Consumer;

final class Modules {
    record Field(String label, String kind, String initial) {}
    record Action(String title, String procedure, Field[] fields) {}
    static Field f(String label, String kind, String initial) { return new Field(label,kind,initial); }
    static Field t(String label) { return f(label,"text",""); }
    static Field project() { return f("项目编号","project",""); }
    static Field ownerProject() { return f("项目编号","ownerProject",""); }
    static Field date(String label) { return f(label,"date",Ui.TODAY); }
    static Field amount() { return f("金额（元）","money",""); }
    static Field number() { return t("单号"); }
    static Field choice(String label, String choices) { return f(label,"choice",choices); }
    static Field json(String label, String sample) { return f(label,"json",sample); }
    static final Field PI = f("负责人","person","");
    static final Field TYPE = f("项目类型","type","");
    static final Field SUBJECT = f("预算科目","subject","");
    static final Field RESULT = f("成果类型","resultType","");
    static final Field[] CLAIM = {project(),number()};
    static final Field[] PERIOD = {f("项目编号（空为全部）","optional",""),f("科目或成果类型（空为全部）","optional",""),
            f("起始日（可空）","optionalDate",""),f("终止日（可空）","optionalDate","")};
    static final Field[] REPORT = {f("项目编号（空为全部）","optional",""),date("截止日")};
    static final String MEMBERS = "[{\"person\":\"U001\",\"duty\":\"负责人\"}]";
    static final String INDICATORS = "[{\"label\":\"完成原型\",\"value\":1}]";

    static void install(Main app, JMenuBar bar) {
        Service s=app.service;
        if(s.has("catalog")) {
            JMenu m=menu(bar,"基础数据");
            add(m,"目录总览",()->read(app,"目录总览","list_catalog",new Field[0],"人员","项目类型","预算科目","成果类型","比例规则"));
            add(m,"人员维护",()->form(app,"人员维护","save_person",t("人员编号"),t("姓名"),t("单位"),choice("启用","1|0")));
            add(m,"项目类型维护",()->form(app,"项目类型维护","save_project_type",t("类型编号"),t("类型名称"),choice("启用","1|0")));
            add(m,"预算科目维护",()->form(app,"预算科目维护","save_subject",t("科目编号"),t("科目名称"),choice("劳务标志","0|1"),choice("启用","1|0")));
            add(m,"成果类型维护",()->form(app,"成果类型维护","save_result_type",t("类型编号"),t("类型名称"),choice("启用","1|0")));
            add(m,"比例规则",()->form(app,"比例规则","save_ratio_rule",TYPE,SUBJECT,date("生效日"),f("终止日（可空）","optionalDate",""),f("上限百分比","money","")));
            add(m,"终止比例规则",()->form(app,"终止比例规则","end_ratio_rule",f("规则版本号","int",""),date("最后有效日")));
        }
        if(s.has("owner")){
            JMenu m=menu(bar,"负责人业务");
            add(m,"申报草稿与退回",()->applicationQueue(app));
            add(m,"新建申报",()->applicationForm(app,null));
            add(m,"报销草稿与退回",()->Claims.open(app,false));
            add(m,"调剂草稿与退回",()->adjustments(app));
            add(m,"新建调剂",()->form(app,"新建调剂","save_adjustment",ownerProject(),number(),SUBJECT,f("转入科目","subject",""),amount(),t("调剂原因")));
            add(m,"进展报告",()->form(app,"进展报告","save_progress",ownerProject(),date("报告期"),t("进展说明"),f("存在问题","optional",""),t("材料引用")));
            add(m,"指标完成填报",()->form(app,"指标完成填报","add_indicator_progress",ownerProject(),f("指标序号","int","1"),f("关联报告（独立填报可空）","reportPeriod",""),
                    f("完成值（可空）","optionalMoney",""),f("定性完成（可空）","optional",""),t("证据")));
            add(m,"提交验收",()->form(app,"提交验收","submit_acceptance",ownerProject(),number(),t("验收材料"),
                    json("全部指标数组","[{\"indicator\":1}]"),json("成果编号数组（允许空）","[]")));
        }
        if(s.has("admin")){
            JMenu m=menu(bar,"科研管理");
            add(m,"申报管理待办",()->queue(app,"申报管理待办","v_admin_application_tasks",(row)->{
                String n=row.get("app_id");
                readNow(app,"申报材料与意见","get_admin_application",new Object[]{n},"申报","形式审查","指派与评审");
                chooser(app,"办理申报",List.of(
                    new Action("形式审查","review_application_form",new Field[]{f("申报编号","readonly",n),choice("决定","通过|退回"),t("意见")}),
                    new Action("指派专家","assign_application",new Field[]{f("申报编号","readonly",n),f("专家","person","")}),
                    new Action("立项决定","decide_application",new Field[]{f("申报编号","readonly",n),t("新项目编号"),choice("批准","1|0"),t("决定理由"),
                            t("任务书内容"),json("项目成员",MEMBERS),json("考核指标",INDICATORS)})));
            }));
            add(m,"调剂审批待办",()->queue(app,"调剂审批待办","v_admin_adjustment_tasks",row->{
                readNow(app,"调剂详情","get_admin_adjustment",new Object[]{row.get("project_id"),row.get("adj_no")},"当前额度与申请");
                form(app,"调剂审批","decide_adjustment",f("项目编号","text",row.get("project_id")),f("单号","text",row.get("adj_no")),
                        choice("决定","通过|退回|驳回"),t("审批意见"));
            }));
            add(m,"验收管理待办",()->queue(app,"验收管理待办","v_admin_acceptance_tasks",row->{
                String p=row.get("project_id"),n=row.get("acceptance_no");
                readNow(app,"验收材料与评议","get_project_acceptance",new Object[]{p,n},"申请","指标","成果","专家评议");
                chooser(app,"验收办理",List.of(
                    new Action("指派验收专家","assign_acceptance",new Field[]{f("项目编号","text",p),f("单号","text",n),f("专家","person","")}),
                    new Action("验收结论","decide_acceptance",new Field[]{f("项目编号","text",p),f("单号","text",n),choice("结论","通过|未通过"),t("理由")}),
                    new Action("正式关闭","close_project",new Field[]{f("项目编号","text",p),f("单号","text",n)})));
            }));
            add(m,"预警阈值",()->form(app,"预警阈值","set_warning_thresholds",f("最小时间进度（%）","money","50"),f("执行率低于（%）","money","30")));
        }
        if(s.has("finance")){
            JMenu m=menu(bar,"财务业务");
            add(m,"报销审核与入账",()->Claims.open(app,true));
            add(m,"原始预算",()->form(app,"原始预算","save_original_budget",project(),t("批复凭据"),f("批准总额（元）","money","")));
            add(m,"预算科目明细",()->form(app,"预算科目明细","save_budget_subject",project(),SUBJECT,amount()));
            add(m,"原始预算核定",()->form(app,"原始预算核定","confirm_original_budget",project()));
            add(m,"预算草稿与到账查看",()->read(app,"预算草稿与到账查看","get_finance_budget",new Field[]{project()},"批复与核定","科目明细","到账"));
            add(m,"到账登记",()->form(app,"到账登记","add_receipt",project(),t("到账凭据"),date("到账日期"),amount()));
            add(m,"重复入账校验",()->form(app,"重复入账校验","post_claim",CLAIM));
        }
        if(s.has("expert")){
            JMenu m=menu(bar,"专家待办");
            add(m,"申报评审待办",()->queue(app,"申报评审待办","v_expert_application_tasks",row->form(app,"提交申报评审","submit_application_opinion",
                    f("申报编号","text",row.get("app_id")),t("评审结论"),t("评审意见"))));
            add(m,"验收评议待办",()->queue(app,"验收评议待办","v_expert_acceptance_tasks",row->{
                readNow(app,"专家验收材料","get_expert_acceptance",new Object[]{row.get("project_id"),row.get("acceptance_no")},"申请","指标","成果");
                form(app,"提交验收评议","submit_acceptance_opinion",f("项目编号","text",row.get("project_id")),
                        f("单号","text",row.get("acceptance_no")),t("评议结论"),t("评议意见"));
            }));
        }
        if(s.has("owner")||s.has("admin")){
            JMenu m=menu(bar,"项目材料");
            add(m,"任务书",()->read(app,"任务书","get_task_book",new Field[]{project()},"任务书","成员","指标"));
            add(m,"进展与完成情况",()->read(app,"进展与完成情况","get_project_progress",new Field[]{project()},"进展报告","指标历次填报"));
            add(m,"验收历史",()->read(app,"验收历史","get_project_acceptances",new Field[]{project()},"申请及结论"));
            add(m,"验收详情",()->read(app,"验收详情","get_project_acceptance",CLAIM,"申请","指标","成果","评议"));
            add(m,"成果登记",()->form(app,"成果登记","submit_result",project(),t("成果编号"),RESULT,t("题名"),date("取得日"),t("证明引用"),
                    json("作者位次","[{\"person\":\"U001\",\"position\":1,\"role\":\"第一作者\"}]"),
                    json("项目归属份额","[{\"project\":\"P001\",\"pct\":100}]")));
        }
        if(s.has("reader")){
            JMenu m=menu(bar,"查询与统计");
            add(m,"项目组合查询",()->read(app,"项目组合查询","q_project",new Field[]{f("负责人（空为全部）","optional",""),
                    f("项目类型（空为全部）","optional",""),f("状态（空为全部）","optional","")},"项目档案"));
            add(m,"调剂组合查询与快照",()->read(app,"调剂组合查询与快照","q_adjustments",PERIOD,"审批历史与生效快照"));
            add(m,"支出组合查询",()->read(app,"支出组合查询","q_expenses",PERIOD,"已入账明细"));
            add(m,"成果组合查询",()->read(app,"成果组合查询","q_results",PERIOD,"成果与归属份额"));
            add(m,"项目预算执行报表",()->read(app,"项目预算执行报表","report_project_budget",REPORT,"项目预算与预警"));
            add(m,"科目预算差额报表",()->read(app,"科目预算差额报表","report_budget",REPORT,"项目科目预算"));
            add(m,"月度支出报表",()->read(app,"月度支出报表","report_monthly",PERIOD,"月份汇总"));
            add(m,"成果归属报表",()->read(app,"成果归属报表","report_results",PERIOD,"项目与成果类型汇总"));
            add(m,"预算绩效与执行预警",()->read(app,"预算绩效与执行预警","report_performance",REPORT,"预算与预警原因","指标完成情况"));
            add(m,"成果作者次序",()->read(app,"成果作者次序","get_result_authors",new Field[]{t("成果编号")},"署名次序"));
        }
    }

    static JMenu menu(JMenuBar bar,String name){ var m=new JMenu(name);bar.add(m);return m; }
    interface Work { void run() throws Exception; }
    static void add(JMenu menu,String name,Work work){
        var item=new JMenuItem(name);item.setName(name);
        item.addActionListener(e->{try{work.run();}catch(Exception ex){Ui.error(menu,ex);}});menu.add(item);
    }

    static void chooser(Main app,String title,List<Action> actions){
        var p=Ui.panel(); var buttons=Ui.bar();
        for(var a:actions) buttons.add(Ui.button(a.title(),()->form(app,a.title(),a.procedure(),a.fields())));
        p.add(buttons);var d=Ui.window(app.body,title,p,700,160);d.setVisible(true);
    }

    static void form(Main app,String title,String proc,Field...fields){
        editor(app,title,proc,fields,false,new String[0]);
    }
    static void read(Main app,String title,String proc,Field[]fields,String...names){
        editor(app,title,proc,fields,true,names);
    }
    static void readNow(Main app,String title,String proc,Object[]args,String...names){
        try{Ui.showResults(app.body,title,Ui.waitFor(app.body,()->app.service.call(proc,args)),names);}
        catch(Exception e){Ui.error(app.body,e);}
    }

    static void editor(Main app,String title,String proc,Field[]fields,boolean query,String[]names) {
        try {
            var p=Ui.panel();
            var inputs=new JPanel(new GridBagLayout()); inputs.setOpaque(false);
            var widgets=new ArrayList<JComponent>();
            for(int i=0;i<fields.length;i++){
                Field field=fields[i];
                JComponent widget=widget(app,field);widgets.add(widget);
                var c=new GridBagConstraints(); c.gridx=0;c.gridy=i;c.anchor=GridBagConstraints.WEST;c.insets=new Insets(4,5,4,10);
                inputs.add(Ui.label(field.label()),c);
                c.gridx=1;c.weightx=1;c.fill=GridBagConstraints.HORIZONTAL;
                inputs.add(widget,c);
            }
            if(proc.equals("add_indicator_progress")){
                @SuppressWarnings("unchecked")
                var projects=(JComboBox<Service.Option>)widgets.get(0);
                @SuppressWarnings("unchecked")
                var periods=(JComboBox<Service.Option>)widgets.get(2);
                Runnable loadPeriods=()->{
                    try{
                        String project=Ui.id(projects);
                        var reports=Ui.waitFor(p,()->app.service.call("get_project_progress",project).getFirst());
                        periods.removeAllItems();
                        periods.addItem(new Service.Option("","独立填报（不关联报告）"));
                        for(var row:reports.rows()){
                            String day=row.get(reports.columns().indexOf("period_end")).toString();
                            periods.addItem(new Service.Option(day,day));
                        }
                        periods.setSelectedIndex(0);
                    }catch(Exception ex){Ui.error(p,ex);}
                };
                projects.addActionListener(e->loadPeriods.run());
                loadPeriods.run();
            }
            if(proc.equals("decide_application")){
                var decision=(JComboBox<?>)widgets.get(2);
                Runnable updateBranch=()->{
                    boolean approved=((Service.Option)decision.getSelectedItem()).id().equals("1");
                    for(int index:new int[]{1,4,5,6})widgets.get(index).setEnabled(approved);
                };
                decision.addActionListener(e->updateBranch.run());
                updateBranch.run();
            }
            p.add(inputs,BorderLayout.NORTH);
            var results=new JPanel(new BorderLayout());p.add(results);
            var footer=Ui.bar();
            var status=Ui.label(" ");
            footer.add(Ui.button(query?"查询":"保存 / 办理",()->{
                try{
                    Object[] args=arguments(proc,fields,widgets);
                    var data=Ui.waitFor(p,()->app.service.call(proc,args));
                    if(proc.equals("save_application"))((JTextField)widgets.getFirst()).setEditable(false);
                    results.removeAll();results.add(Ui.results(data,names));results.revalidate();results.repaint();
                    boolean blocked=!data.isEmpty()&&data.getFirst().columns().contains("doc_no");
                    status.setText(blocked?"存在未结单据，请按清单办结后重新提交":"操作已完成");
                }catch(Exception e){status.setText("请修正输入后重试");Ui.error(p,e);}
            }));
            if(proc.equals("save_application"))footer.add(Ui.button("提交申报",()->{
                try{
                    Object[] args=arguments(proc,fields,widgets);
                    Ui.waitFor(p,()->{
                        app.service.submitApplication(args);
                        return null;
                    });
                    ((JTextField)widgets.getFirst()).setEditable(false);
                    status.setText("已提交，请在申报列表刷新");
                }catch(Exception e){Ui.error(p,e);}
            }));
            footer.add(status);p.add(footer,BorderLayout.SOUTH);
            var d=Ui.window(app.body,title,p,950,query?580:Math.min(750,300+fields.length*38));d.setVisible(true);
        } catch(Exception e){Ui.error(app.body,e);}
    }

    static Object[] arguments(String procedure,Field[] fields,List<JComponent> widgets){
        var args=new Object[fields.length];
        boolean rejected=procedure.equals("decide_application")
                && "0".equals(parse(fields[2],widgets.get(2)));
        for(int i=0;i<args.length;i++){
            if(rejected && (i==1 || i>=4))args[i]=null;
            else args[i]=parse(fields[i],widgets.get(i));
        }
        if(procedure.equals("decide_application") && !rejected){
            String indicators=args[6].toString().strip();
            if(indicators.matches("\\[\\s*\\]"))throw new IllegalArgumentException("批准立项须至少填写一项考核指标");
        }
        return args;
    }

    static JComponent widget(Main app,Field f)throws Exception {
        List<Service.Option> options=switch(f.kind()){
            case "person" -> Ui.waitFor(app.body,()->app.service.options(0));
            case "type" -> Ui.waitFor(app.body,()->app.service.options(1));
            case "subject" -> Ui.waitFor(app.body,()->app.service.options(2));
            case "resultType" -> Ui.waitFor(app.body,()->app.service.options(3));
            case "project" -> Ui.waitFor(app.body,()->app.service.projects(false,false));
            case "ownerProject" -> Ui.waitFor(app.body,()->app.service.projects(true,true));
            case "reportPeriod" -> List.of(new Service.Option("","独立填报（不关联报告）"));
            case "choice" -> Arrays.stream(f.initial().split("\\|")).map(v->new Service.Option(v,v)).toList();
            default -> null;
        };
        if(options!=null){
            var box=Ui.combo(f.label(),options);
            if(!f.initial().isBlank()&&!f.kind().equals("choice"))Ui.pick(box,f.initial());
            return box;
        }
        var text=Ui.text(f.label(),f.initial(),48);
        text.setEditable(!f.kind().equals("readonly"));
        return text;
    }
    static Object parse(Field f,JComponent component){
        if(component instanceof JComboBox<?> combo) {
            Object option=combo.getSelectedItem();
            String value=option instanceof Service.Option item?item.id():null;
            if(f.kind().equals("reportPeriod"))return value==null||value.isBlank()?null:Ui.date(value);
            return Ui.required(value,f.label());
        }
        String text=((JTextField)component).getText().strip();
        return switch(f.kind()){
            case "optional" -> Ui.optional(text);
            case "optionalDate" -> text.isEmpty()?null:Ui.date(text);
            case "date" -> Ui.date(text);
            case "money" -> Service.money(text);
            case "optionalMoney" -> text.isEmpty()?null:Service.money(text);
            case "int" -> Integer.valueOf(text);
            default -> Ui.required(text,f.label());
        };
    }

    static void queue(Main app,String title,String view,Consumer<Map<String,String>> selected){
        var p=Ui.panel();var table=Ui.table(title);var rows=new Db.Table[1];
        Runnable refresh=()->{try{rows[0]=Ui.waitFor(p,()->app.service.view(view));Ui.show(table,rows[0]);}
            catch(Exception e){Ui.error(p,e);}};
        var bar=Ui.bar();bar.add(Ui.label(title));bar.add(Ui.button("刷新",refresh));
        bar.add(Ui.button("打开 / 办理",()->{try{
            int r=Ui.selected(table);var values=new LinkedHashMap<String,String>();
            for(String c:rows[0].columns())values.put(c,rows[0].str(r,c));
            selected.accept(values);refresh.run();
        }catch(Exception e){Ui.error(p,e);}}));
        p.add(bar,BorderLayout.NORTH);p.add(Ui.scroll(table));app.content(p);refresh.run();
    }

    static void applicationQueue(Main app){
        queue(app,"申报草稿与退回","v_owner_applications",row->{
            readNow(app,"申报历史","get_application_draft",new Object[]{row.get("app_id")},"申报","形式审查意见");
            applicationForm(app,row);
        });
    }
    static void applicationForm(Main app,Map<String,String> row){
        String[] columns={"app_id","title","type_id","proposed_pi","goal","start_on","end_on","estimate"};
        var fields=new Field[]{f("申报编号","readonly","APP-"+System.currentTimeMillis()),t("项目名称"),TYPE,PI,t("研究目标"),date("开始日"),date("结束日"),f("估算（元）","money","")};
        if(row!=null)for(int i=0;i<fields.length;i++){
            Field old=fields[i];String kind=List.of("type_id","proposed_pi").contains(columns[i])?"text":old.kind();
            fields[i]=f(old.label(),kind,row.get(columns[i]));
        }
        form(app,"申报编辑","save_application",fields);
    }

    static void adjustments(Main app){
        queue(app,"调剂草稿与退回","v_owner_adjustment_drafts",row->{
            chooser(app,"调剂办理",List.of(
                new Action("保存调剂 / 退回重开","save_adjustment",new Field[]{f("项目编号","text",row.get("project_id")),f("单号","text",row.get("adj_no")),
                        f("转出科目","subject",row.get("from_subject")),f("转入科目","subject",row.get("to_subject")),f("金额（元）","money",row.get("amount")),f("调剂原因","text",row.get("reason"))}),
                new Action("提交调剂","submit_adjustment",new Field[]{f("项目编号","text",row.get("project_id")),f("单号","text",row.get("adj_no"))}),
                new Action("撤销调剂","cancel_adjustment",new Field[]{f("项目编号","text",row.get("project_id")),f("单号","text",row.get("adj_no")),t("撤销原因")})));
        });
    }

    static void labor(JPanel owner,Service svc,String p,String n)throws Exception{
        var data=Ui.waitFor(owner,()->svc.call("get_labor_payments",p,n));
        var panel=Ui.panel();var result=new JPanel(new BorderLayout());result.add(Ui.results(data,"支出与发放合计核对","发放明细","可用发放对象"));panel.add(result);
        var bar=Ui.bar();var line=Ui.text("劳务行号","1",3);var seq=Ui.text("发放序号","1",3);
        var payee=Ui.combo("发放对象",Service.options(data.get(2)));var amount=Ui.text("发放金额","",8);var voucher=Ui.text("发放凭据","",12);
        bar.add(Ui.label("行号"));bar.add(line);bar.add(Ui.label("序号"));bar.add(seq);bar.add(payee);
        bar.add(Ui.label("金额（元）"));bar.add(amount);bar.add(Ui.label("凭据"));bar.add(voucher);
        Runnable refresh=()->{try{var fresh=Ui.waitFor(panel,()->svc.call("get_labor_payments",p,n));result.removeAll();
            result.add(Ui.results(fresh,"支出与发放合计核对","发放明细","发放对象"));result.revalidate();result.repaint();}catch(Exception e){Ui.error(panel,e);}};
        bar.add(Ui.button("保存发放",()->{try{Ui.waitFor(panel,()->svc.call("save_labor_payment",p,n,Integer.valueOf(line.getText()),Integer.valueOf(seq.getText()),
                Ui.id(payee),Service.money(amount.getText()),Ui.required(voucher.getText(),"凭据")));refresh.run();}catch(Exception e){Ui.error(panel,e);}}));
        bar.add(Ui.button("删除发放",()->{try{Ui.waitFor(panel,()->svc.call("delete_labor_payment",p,n,Integer.valueOf(line.getText()),Integer.valueOf(seq.getText())));
            refresh.run();}catch(Exception e){Ui.error(panel,e);}}));
        panel.add(bar,BorderLayout.SOUTH);Ui.window(owner,"劳务发放明细",panel,1050,570).setVisible(true);
    }
    private Modules(){}
}

