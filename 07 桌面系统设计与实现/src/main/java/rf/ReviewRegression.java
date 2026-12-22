package rf;

import javax.swing.*;
import java.awt.*;
import java.math.BigDecimal;
import java.nio.file.*;
import java.sql.Date;
import static rf.VerifyUi.*;

final class ReviewRegression {
    static final String ID="REV-"+System.currentTimeMillis();

    static void choose(String name,String id)throws Exception{
        edt(()->{Ui.pick(combo(name),id);return null;});
    }
    static void openApplication(String id)throws Exception{
        clickMenu("申报草稿与退回");select("申报草稿与退回",id);
        click("打开 / 办理");
        await(()->java.util.Arrays.stream(Window.getWindows()).anyMatch(w->w.isShowing()&&w instanceof JDialog d&&d.getTitle().equals("申报历史")));
        dismiss("申报历史");awaitName("项目名称");
    }
    static void dismiss(String title)throws Exception{
        edt(()->{for(Window w:Window.getWindows())if(w.isShowing()&&w instanceof JDialog d&&d.getTitle().equals(title))d.dispose();return null;});
    }
    static void openDecision(String id)throws Exception{
        clickMenu("申报管理待办");select("申报管理待办",id);click("打开 / 办理");
        await(()->java.util.Arrays.stream(Window.getWindows()).anyMatch(w->w.isShowing()&&w instanceof JDialog d&&d.getTitle().equals("申报材料与意见")));
        dismiss("申报材料与意见");awaitName("立项决定");click("立项决定");awaitName("新项目编号");
    }
    static void prepare(String id)throws Exception{
        try(var s=account("OWNER")){
            s.call("save_application",id,"原始题名 A","CAMPUS","U001","回归目标",Date.valueOf("2026-01-01"),Date.valueOf("2027-12-31"),new BigDecimal("1000"));
            s.call("submit_application",id);
        }
        try(var s=account("ADMIN")){s.call("review_application_form",id,"退回","请修订题名和估算");}
    }
    static void advance(String id)throws Exception{
        try(var s=account("ADMIN")){s.call("review_application_form",id,"通过","复核齐全");s.call("assign_application",id,"E001");}
        try(var s=account("EXPERT")){s.call("submit_application_opinion",id,"同意","复核");}
    }
    static void showIndicatorHistory(Component component){
        if(component instanceof JTabbedPane tabs && tabs.getTabCount()>1)tabs.setSelectedIndex(1);
        if(component instanceof Container container)
            for(Component child:container.getComponents())showIndicatorHistory(child);
    }
    static void run()throws Exception{
        try{
            Files.createDirectories(OUT);
            prepare(ID);edt(()->{app=new Main();app.show();return null;});
            login("OWNER");openApplication(ID);
            check(!edt(()->text("申报编号").isEditable()),"退回申报编号只读");
            set("项目名称","退回修订 B");set("估算（元）","1200.50");
            shot("修订01-退回修改后直接提交");click("提交申报");
            try(var s=account("ADMIN")){
                var row=s.call("get_admin_application",ID).getFirst();
                check(row.str(0,"title").equals("退回修订 B")&&((BigDecimal)row.get(0,"estimate")).compareTo(new BigDecimal("1200.50"))==0,"管理员读回题名 B、估算 1200.50，状态 "+row.str(0,"status"));
            }
            closeDialog();
            try(var s=account("ADMIN")){s.call("review_application_form",ID,"退回","再次校验保存失败");}
            openApplication(ID);set("项目名称","保存失败后可改 C");set("估算（元）","bad");click("提交申报");
            await(()->java.util.Arrays.stream(Window.getWindows()).anyMatch(w->w.isShowing()&&w instanceof JDialog d&&d.getTitle().equals("操作未完成")));
            shot("修订02-保存失败保留输入");dismiss("操作未完成");
            check(edt(()->text("项目名称").getText().equals("保存失败后可改 C")&&text("估算（元）").isEditable()),"失败后原输入保留且可编辑");
            try(var s=account("OWNER")){var r=s.call("get_application_draft",ID).getFirst();check(r.str(0,"status").equals("退回"),"保存失败时仍为退回状态");}
            set("估算（元）","1300.75");click("提交申报");closeDialog();advance(ID);
            login("ADMIN");openDecision(ID);choose("批准","0");set("决定理由","本轮不予立项-界面回归");
            check(!edt(()->text("新项目编号").isEnabled()),"不予立项时批准专用字段禁用");
            shot("修订03-不予立项仅填写理由");click("保存 / 办理");
            try(var s=account("OWNER")){
                var rows=s.view("v_owner_applications");int r=0;while(!rows.str(r,"app_id").equals(ID))r++;
                check(rows.str(r,"status").equals("不予立项")&&rows.str(r,"decided_by").equals("A001")&&rows.str(r,"decision_note").equals("本轮不予立项-界面回归"),"不予立项读回状态、决定人 A001 及原理由");
                check(s.call("q_project",null,null,null).getFirst().rows().stream().noneMatch(row->row.contains("保存失败后可改 C")),"不予立项未生成项目");
            }
            closeDialog();
            String approved=ID+"-A";prepare(approved);
            try(var s=account("OWNER")){s.call("submit_application",approved);}advance(approved);
            openDecision(approved);set("新项目编号",ID);set("决定理由","批准分支回归");set("任务书内容","阶段指标回归");set("考核指标","[]");
            click("保存 / 办理");await(()->java.util.Arrays.stream(Window.getWindows()).anyMatch(w->w.isShowing()&&w instanceof JDialog d&&d.getTitle().equals("操作未完成")));
            shot("修订04-批准缺指标明确提示");dismiss("操作未完成");
            try(var s=account("ADMIN")){check(s.call("get_admin_application",approved).getFirst().str(0,"status").equals("待立项决定"),"批准缺指标时仍待立项决定");}
            set("考核指标",Modules.INDICATORS);click("保存 / 办理");closeDialog();
            login("OWNER");clickMenu("指标完成填报");awaitName("关联报告（独立填报可空）");choose("项目编号",ID);
            set("完成值（可空）","0.50");set("证据","回归/独立指标");shot("修订05-指标独立填报");click("保存 / 办理");closeDialog();
            try(var s=account("OWNER")){s.call("save_progress",ID,Date.valueOf(Ui.TODAY),"关联报告回归","无","回归/报告");}
            clickMenu("指标完成填报");awaitName("关联报告（独立填报可空）");choose("项目编号",ID);choose("关联报告（独立填报可空）",Ui.TODAY);
            set("完成值（可空）","1.00");set("证据","回归/关联指标");shot("修订06-选择已有报告填报");click("保存 / 办理");closeDialog();
            try(var s=account("OWNER")){
                var history=s.call("get_project_progress",ID).get(1);
                check(history.rows().size()==2,"指标历史共两条");
                check(history.rows().stream().anyMatch(row->row.get(history.columns().indexOf("period_end"))==null),"独立填报 period_end 为 NULL");
                check(history.rows().stream().anyMatch(row->Ui.TODAY.equals(java.util.Objects.toString(row.get(history.columns().indexOf("period_end")),""))),"关联填报 period_end 为已有报告日期 "+Ui.TODAY);
            }
            clickMenu("进展与完成情况");awaitName("项目编号");choose("项目编号",ID);click("查询");edt(()->{
                for(Window window:Window.getWindows())if(window.isShowing())showIndicatorHistory(window);
                return null;
            });shot("修订07-两条指标历史");closeDialog();
            log("2026-12-11 普通业务账号 Swing 回归全部通过，申报 "+ID+"，执行中项目 "+ID);
            Files.writeString(Path.of("审稿修订回归记录.md"),"# 审稿修订回归记录\n\n"+LOG);
            edt(()->{app.frame.dispose();return null;});System.exit(0);
        }catch(Exception e){Files.writeString(Path.of("审稿修订回归记录.md"),"# 审稿修订回归记录\n\n"+LOG+"\n失败 "+e);e.printStackTrace();System.exit(1);}
    }
}
