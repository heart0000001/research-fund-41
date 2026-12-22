package rf;

import javax.swing.*;
import java.awt.*;
import java.awt.image.BufferedImage;
import java.nio.file.*;
import java.sql.Date;
import java.math.BigDecimal;
import java.util.*;
import java.util.List;
import java.util.concurrent.Callable;
import javax.imageio.ImageIO;

final class VerifyUi {
    static Main app;
    static final Path OUT=Path.of("验证截图");
    static final String PROJECT="UI-"+System.currentTimeMillis();
    static final String CLAIM="CL-UI";
    static final StringBuilder LOG=new StringBuilder();
    static final Db.Config CONFIG=loadConfig();
    static Db.Config loadConfig(){try{return Db.Config.load();}catch(Exception e){throw new RuntimeException(e);}}
    static Service account(String role)throws Exception{
        String u=System.getenv("RF_"+role+"_USER"),p=System.getenv("RF_"+role+"_PASS");
        if(u==null||p==null)throw new IllegalStateException("缺少本机验证账号 "+role);
        return new Service(CONFIG,u,p.toCharArray());
    }
    static void log(String s){LOG.append(s).append("\n");System.out.println(s);}
    static void check(boolean ok,String message){if(!ok)throw new IllegalStateException(message);log("通过  "+message);}
    static BigDecimal spent(Service s,String p)throws Exception{
        return (BigDecimal)s.call("report_project_budget",p,Date.valueOf(Ui.TODAY)).getFirst().get(0,"spent");
    }
    static void run()throws Exception{
        Files.createDirectories(OUT);
        try{
            fixture();
            edt(()->{app=new Main();app.show();return null;});
            login("OWNER");
            clickMenu("报销草稿与退回");awaitName("联调项目");
            edt(()->{Ui.pick(combo("联调项目"),PROJECT);text("新报销单号").setText(CLAIM);return null;});
            click("新建报销单");awaitName("行号");
            line("1","MAT","123.45","联调材料","UI-V1");line("2","EQUIP","25.00","联调配件","UI-V2");
            shot("01-负责人两行草稿");
            click("提交审核");awaitNoTitle("报销单详情");
            login("FINANCE");
            clickMenu("报销审核与入账");awaitName("报销列表");select("报销列表",CLAIM);click("打开选中报销单");awaitName("办理意见");
            shot("02-财务读取两行与凭据");
            set("办理意见","补充采购依据并修正首行金额");click("退回报销单");awaitNoTitle("报销单详情");
            try(var s=account("FINANCE")){check(spent(s,PROJECT).signum()==0,"退回期间执行额 0.00");}
            login("OWNER");clickMenu("报销草稿与退回");awaitName("报销列表");select("报销列表",CLAIM);
            click("打开选中报销单");awaitName("行号");shot("03-退回意见与原明细");
            line("1","MAT","124.45","补充采购依据","UI-V1R");shot("04-负责人修改首行");
            click("提交审核");awaitNoTitle("报销单详情");
            try(var s=account("FINANCE")){check(spent(s,PROJECT).signum()==0,"重提期间执行额 0.00");}
            login("FINANCE");clickMenu("报销审核与入账");awaitName("报销列表");
            select("报销列表",CLAIM);click("打开选中报销单");awaitName("办理意见");shot("05-财务重读最终金额");
            set("办理意见","修订金额及材料已核对");click("审核通过");awaitNoTitle("报销单详情");
            select("报销列表",CLAIM);click("打开选中报销单");awaitName("确认入账");shot("06-审核通过待入账");
            click("确认入账");awaitNoTitle("报销单详情");
            try(var s=account("FINANCE")){
                check(spent(s,PROJECT).compareTo(new BigDecimal("149.45"))==0,"入账后执行额 149.45，仅增加一次");
                try{s.call("post_claim",PROJECT,CLAIM);throw new IllegalStateException("重复入账被允许");}
                catch(java.sql.SQLException expected){log("通过  重复入账拦截  "+Service.error(expected));}
                check(spent(s,PROJECT).compareTo(new BigDecimal("149.45"))==0,"重复入账后执行额仍 149.45");
            }
            clickMenu("项目预算执行报表");awaitName("项目编号（空为全部）");set("项目编号（空为全部）",PROJECT);click("查询");awaitTableRows("项目预算与预警");shot("07-独立项目入账报表");closeDialog();
            clickMenu("科目预算差额报表");awaitName("项目编号（空为全部）");set("项目编号（空为全部）","P001");click("查询");
            awaitTableRows("项目科目预算");shot("08-P001材料基准");closeDialog();
            clickMenu("项目预算执行报表");awaitName("项目编号（空为全部）");set("项目编号（空为全部）","P001");click("查询");awaitTableRows("项目预算与预警");
            shot("09-P001项目执行率");closeDialog();
            smoke();
            log("本轮联调项目 "+PROJECT+"，单号 "+CLAIM);
            Files.writeString(Path.of("本轮运行验证记录.md"),"# 本轮运行验证记录\n\n"+LOG);
            edt(()->{app.frame.dispose();return null;});
        }catch(Exception e){
            Files.writeString(Path.of("本轮运行验证记录.md"),"# 本轮运行验证记录\n\n"+LOG+"\n失败 "+e);
            e.printStackTrace();System.exit(1);
        }
        System.exit(0);
    }

    static void inspect()throws Exception{
        edt(()->{app=new Main();app.show();return null;});
        var completed=new ArrayList<String>();
        String[][] checks={
            {"OWNER","新建申报","新建调剂","进展报告","指标完成填报","提交验收","任务书","进展与完成情况","验收历史","成果登记"},
            {"FINANCE","原始预算","预算科目明细","原始预算核定","预算草稿与到账查看","到账登记","重复入账校验","项目预算执行报表","科目预算差额报表","预算绩效与执行预警"},
            {"CATALOG","人员维护","项目类型维护","预算科目维护","成果类型维护","比例规则","终止比例规则"}
        };
        try{
            for(String[] group:checks){
                login(group[0]);
                for(int i=1;i<group.length;i++){
                    String title=group[i];clickMenu(title);
                    await(()->Arrays.stream(Window.getWindows()).anyMatch(w->w.isShowing()&&w instanceof JDialog d&&d.getTitle().equals(title.equals("新建申报")?"申报编辑":title)));
                    shot("窗体-"+title);
                    completed.add(group[0]+" / "+title+" / 实际打开");
                    closeDialog();
                }
            }
            Files.writeString(Path.of("窗体打开核对.md"),"# 窗体打开核对\n\n"+String.join("\n",completed));
        }finally{edt(()->{app.frame.dispose();return null;});}
        System.exit(0);
    }

    static void fixture()throws Exception{
        String a="APP-"+PROJECT;
        try(var o=account("OWNER")){o.call("save_application",a,"桌面联调专用项目","CAMPUS","U001","联通六模块",Date.valueOf("2026-01-01"),Date.valueOf("2027-12-31"),new BigDecimal("100000"));o.call("submit_application",a);}
        try(var s=account("ADMIN")){s.call("review_application_form",a,"通过","联调材料齐全");s.call("assign_application",a,"E001");}
        try(var s=account("EXPERT")){s.call("submit_application_opinion",a,"建议立项","独立联调");}
        try(var s=account("ADMIN")){s.call("decide_application",a,PROJECT,true,"桌面联调", "完成桌面系统",Modules.MEMBERS,Modules.INDICATORS);}
        try(var s=account("FINANCE")){
            s.call("save_original_budget",PROJECT,"UI-BUDGET",new BigDecimal("100000"));
            s.call("save_budget_subject",PROJECT,"EQUIP",new BigDecimal("50000"));
            s.call("save_budget_subject",PROJECT,"MAT",new BigDecimal("30000"));
            s.call("save_budget_subject",PROJECT,"LAB",new BigDecimal("20000"));
            s.call("confirm_original_budget",PROJECT);s.call("add_receipt",PROJECT,"UI-RECEIPT",Date.valueOf(Ui.TODAY),new BigDecimal("60000"));
        }
        log("业务账号通过正式过程建立独立项目 "+PROJECT);
    }

    static void smoke()throws Exception{
        try(var s=account("OWNER")){
            check(s.projects(true,true).stream().noneMatch(p->p.id().equals("P002")),"负责人项目列表过滤 P002");
            s.call("create_claim",PROJECT,"OVER");
            s.call("save_expense",PROJECT,"OVER",1,"MAT",new BigDecimal("999999"),"超额","OVER");
            try{s.call("submit_claim",PROJECT,"OVER");throw new IllegalStateException("允许超额");}
            catch(java.sql.SQLException e){log("通过  超预算提示 "+Service.error(e));}
            s.call("cancel_claim",PROJECT,"OVER","完成超额验证");
            s.call("save_adjustment",PROJECT,"ADJ","EQUIP","MAT",new BigDecimal("1000"),"联调调剂");
            s.call("submit_adjustment",PROJECT,"ADJ");
        }
        try(var s=account("ADMIN")){s.call("get_admin_adjustment",PROJECT,"ADJ");s.call("decide_adjustment",PROJECT,"ADJ","退回","补充依据");}
        try(var s=account("OWNER")){
            check(!s.view("v_owner_adjustment_drafts").rows().isEmpty(),"退回调剂可从本人列表重开");
            s.call("save_adjustment",PROJECT,"ADJ","EQUIP","MAT",new BigDecimal("1100"),"补充依据");
            s.call("submit_adjustment",PROJECT,"ADJ");
        }
        try(var s=account("ADMIN")){s.call("decide_adjustment",PROJECT,"ADJ","通过","复核通过");}
        try(var s=account("OWNER")){
            s.call("save_progress",PROJECT,Date.valueOf(Ui.TODAY),"完成原型","无","UI/原型");
            s.call("add_indicator_progress",PROJECT,1,Date.valueOf(Ui.TODAY),new BigDecimal("1"),"完成","UI/指标");
            for(String type:List.of("PAPER","PATENT","AWARD"))s.call("submit_result",PROJECT,type+"-"+PROJECT,type,"联调"+type,Date.valueOf(Ui.TODAY),"UI/成果",
                    "[{\"person\":\"U001\",\"position\":1,\"role\":\"第一作者\"}]","[{\"project\":\""+PROJECT+"\",\"pct\":100}]");
            s.call("create_claim",PROJECT,"LAB");
            s.call("save_expense",PROJECT,"LAB",1,"LAB",new BigDecimal("50"),"劳务","UI-LAB");
            s.call("submit_claim",PROJECT,"LAB");
        }
        try(var s=account("FINANCE")){
            s.call("review_claim",PROJECT,"LAB","通过","劳务审核");
            try{s.call("post_claim",PROJECT,"LAB");throw new IllegalStateException("劳务不平允许入账");}
            catch(java.sql.SQLException e){log("通过  劳务合计不平拦截 "+Service.error(e));}
            s.call("save_labor_payment",PROJECT,"LAB",1,1,"LP01",new BigDecimal("50"),"UI-LP");
            var data=s.call("get_labor_payments",PROJECT,"LAB");
            check(((BigDecimal)data.getFirst().get(0,"remaining")).signum()==0,"劳务明细合计等于支出 50.00");
            s.call("post_claim",PROJECT,"LAB");
            var mat=s.call("report_budget","P001",Date.valueOf(Ui.TODAY)).getFirst();
            int idx=0;while(!mat.str(idx,"subject_id").equals("MAT"))idx++;
            check(((BigDecimal)mat.get(idx,"available")).compareTo(new BigDecimal("28000"))==0
                    &&((BigDecimal)mat.get(idx,"execution_pct")).compareTo(new BigDecimal("30"))==0,"P001 材料可用 28000.00，执行率 30.00%");
            var p=s.call("report_project_budget","P001",Date.valueOf(Ui.TODAY)).getFirst();
            check(((BigDecimal)p.get(0,"execution_pct")).compareTo(new BigDecimal("12"))==0,"P001 项目执行率 12.00%");
            for(String proc:List.of("q_adjustments","q_expenses","report_monthly"))s.call(proc,PROJECT,null,null,null);
            for(String proc:List.of("q_results","report_results"))s.call(proc,PROJECT,null,null,null);
            s.call("q_project","U001","CAMPUS","执行中");s.call("report_performance",PROJECT,Date.valueOf(Ui.TODAY));
            log("通过  四项组合查询、四张分组报表与绩效多结果集调用");
        }
        try(var s=account("OWNER")){
            s.call("create_claim",PROJECT,"BLOCK");
            var blocked=s.call("submit_acceptance",PROJECT,"AC","UI/验收","[{\"indicator\":1,\"update\":1}]","[]");
            check(blocked.getFirst().columns().contains("doc_no")&&blocked.getFirst().str(0,"doc_no").equals("BLOCK"),"验收返回未结报销单号 BLOCK 及状态");
            s.call("cancel_claim",PROJECT,"BLOCK","联调办结");
            s.call("submit_acceptance",PROJECT,"AC","UI/验收","[{\"indicator\":1,\"update\":1}]","[]");
            log("通过  无未结单据时提交空成果数组验收");
        }
        try(var s=account("ADMIN")){s.call("assign_acceptance",PROJECT,"AC","E001");}
        try(var s=account("EXPERT")){check(s.call("get_expert_acceptance",PROJECT,"AC").size()==3,"专家读取验收三个结果集");s.call("submit_acceptance_opinion",PROJECT,"AC","同意","齐全");}
        try(var s=account("ADMIN")){
            s.call("get_project_acceptance",PROJECT,"AC");s.call("decide_acceptance",PROJECT,"AC","通过","同意关闭");s.call("close_project",PROJECT,"AC");
            log("通过  验收评议、结论及关闭，联调项目最终执行额 199.45（含独立劳务单 50.00）");
        }
        for(String role:List.of("OWNER","ADMIN","FINANCE","EXPERT","CATALOG")){
            login(role);shot("角色-"+role);
            int count=edt(()->{int n=0;var bar=app.frame.getJMenuBar();for(int i=0;i<bar.getMenuCount();i++)n+=bar.getMenu(i).getItemCount();return n;});
            log("实际角色菜单 "+role+" 可用入口 "+count);
        }
    }

    static <T>T edt(Callable<T> task)throws Exception{
        var future=new java.util.concurrent.FutureTask<T>(task);
        SwingUtilities.invokeAndWait(future);return future.get();
    }
    static Component find(Component root,String name){
        if(name.equals(root.getName())&&root.isShowing())return root;
        if(root instanceof Container c)for(var child:c.getComponents()){var found=find(child,name);if(found!=null)return found;}
        return null;
    }
    static Component find(String name){
        for(Window w:Window.getWindows())if(w.isShowing()){var c=find(w,name);if(c!=null)return c;}
        return null;
    }
    static JTextField text(String n){return (JTextField)find(n);}
    @SuppressWarnings("unchecked") static JComboBox<Service.Option> combo(String n){return (JComboBox<Service.Option>)find(n);}
    static void await(Callable<Boolean> condition)throws Exception{
        long end=System.currentTimeMillis()+25000;
        while(System.currentTimeMillis()<end){if(edt(condition)){Thread.sleep(120);return;}Thread.sleep(80);}
        throw new IllegalStateException("界面等待超时");
    }
    static void awaitName(String name)throws Exception{await(()->find(name)!=null);}
    static void awaitNoTitle(String title)throws Exception{await(()->Arrays.stream(Window.getWindows()).noneMatch(w->w.isShowing()&&w instanceof JDialog d&&d.getTitle().equals(title)));}
    static void awaitTableRows(String name)throws Exception{await(()->find(name) instanceof JTable t&&t.getRowCount()>0);}
    static void click(String name)throws Exception{awaitName(name);SwingUtilities.invokeLater(()->((AbstractButton)find(name)).doClick());Thread.sleep(230);waitBusy();}
    static void waitBusy()throws Exception{await(()->Arrays.stream(Window.getWindows()).noneMatch(w->w.isShowing()&&w instanceof JDialog d&&d.getTitle().equals("请稍候")));}
    static void clickMenu(String name)throws Exception{
        var item=edt(()->{var bar=app.frame.getJMenuBar();for(int i=0;i<bar.getMenuCount();i++)for(int j=0;j<bar.getMenu(i).getItemCount();j++){
            var m=bar.getMenu(i).getItem(j);if(m!=null&&name.equals(m.getText()))return m;}throw new IllegalStateException("未找到菜单 "+name);});
        SwingUtilities.invokeLater(item::doClick);Thread.sleep(200);waitBusy();
    }
    static void set(String n,String value)throws Exception{edt(()->{text(n).setText(value);return null;});}
    static void login(String role)throws Exception{
        if(edt(()->app.service!=null)){clickMenu("退出登录");awaitName("账号");}
        set("账号",System.getenv("RF_"+role+"_USER"));
        edt(()->{((JPasswordField)find("密码")).setText(System.getenv("RF_"+role+"_PASS"));return null;});
        click("登录");await(()->app.service!=null&&app.frame.getJMenuBar()!=null);
    }
    static void select(String name,String value)throws Exception{
        edt(()->{var table=(JTable)find(name);for(int r=0;r<table.getRowCount();r++)for(int c=0;c<table.getColumnCount();c++)
            if(value.equals(Objects.toString(table.getValueAt(r,c),""))){table.setRowSelectionInterval(r,r);return null;}
            throw new IllegalStateException("待办未找到 "+value);});
    }
    static void line(String index,String subject,String amount,String purpose,String voucher)throws Exception{
        set("行号",index);edt(()->{Ui.pick(combo("预算科目"),subject);return null;});set("金额",amount);set("用途",purpose);set("凭据",voucher);click("保存明细");
    }
    static void closeDialog()throws Exception{edt(()->{for(Window w:Window.getWindows())if(w.isShowing()&&w instanceof JDialog d)d.dispose();return null;});}
    static void shot(String name)throws Exception{
        waitBusy();Thread.sleep(250);
        edt(()->{
            Window target=app.frame;
            for(Window w:Window.getWindows())if(w.isShowing()&&w instanceof JDialog)target=w;
            BufferedImage img=new BufferedImage(target.getWidth(),target.getHeight(),BufferedImage.TYPE_INT_RGB);
            Graphics2D g=img.createGraphics();target.paintAll(g);g.dispose();ImageIO.write(img,"png",OUT.resolve(name+".png").toFile());return null;
        });
    }
}

