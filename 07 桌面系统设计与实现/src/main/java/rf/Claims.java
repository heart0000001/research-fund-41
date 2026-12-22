package rf;

import javax.swing.*;
import java.awt.*;
import java.math.BigDecimal;
import java.util.List;

final class Claims {
    static void open(Main app, boolean finance) throws Exception {
        var service = app.service;
        var pane = Ui.panel();
        var queue = Ui.table("报销列表");
        var controls = Ui.bar();
        String view = finance ? "v_finance_claim_tasks" : "v_owner_claim_drafts";
        var rows = new Db.Table[1];
        Runnable refresh = () -> {
            try {
                rows[0] = Ui.waitFor(pane, () -> service.view(view));
                Ui.show(queue, rows[0]);
            } catch (Exception e) { Ui.error(pane, e); }
        };
        controls.add(Ui.label(finance ? "财务报销待办" : "本人报销草稿与退回单"));
        controls.add(Ui.button("刷新待办", refresh));
        controls.add(Ui.button("打开选中报销单", () -> {
            try {
                int row = Ui.selected(queue);
                detail(app, finance, rows[0].str(row, "project_id"), rows[0].str(row, "claim_no"), refresh);
            } catch (Exception e) { Ui.error(pane, e); }
        }));
        if (!finance) {
            var projects = Ui.combo("联调项目", Ui.waitFor(app.frame.getRootPane(), () -> service.projects(true, true)));
            var number = Ui.text("新报销单号", "", 12);
            controls.add(projects);
            controls.add(number);
            controls.add(Ui.button("新建报销单", () -> {
                try {
                    String p = Ui.required(Ui.id(projects), "项目");
                    String n = Ui.required(Ui.value(number), "报销单号");
                    Ui.waitFor(pane, () -> service.createClaim(p, n));
                    number.setText("");
                    refresh.run();
                    detail(app, false, p, n, refresh);
                } catch (Exception e) { Ui.error(pane, e); }
            }));
        }
        pane.add(controls, BorderLayout.NORTH);
        pane.add(Ui.scroll(queue));
        app.content(pane);
        refresh.run();
    }

    private static void detail(Main app, boolean finance, String p, String n, Runnable after) throws Exception {
        var svc = app.service;
        var data = Ui.waitFor(app.body, () -> svc.claim(finance, p, n));
        var panel = Ui.panel();
        var lines = Ui.table("报销明细");
        var history = Ui.table("历次审核");
        var heading = Ui.label("");
        heading.setFont(heading.getFont().deriveFont(Font.BOLD, 19));
        var dataArea = new JPanel(new GridLayout(2, 1, 0, 7));
        dataArea.setOpaque(false);
        var linePane = Ui.scroll(lines);
        linePane.setBorder(BorderFactory.createTitledBorder("逐行金额与凭据"));
        var historyPane = Ui.scroll(history);
        historyPane.setBorder(BorderFactory.createTitledBorder("历次审核意见"));
        dataArea.add(linePane);
        dataArea.add(historyPane);
        panel.add(heading, BorderLayout.NORTH);
        panel.add(dataArea);
        var actions = new JPanel();
        actions.setOpaque(false);
        actions.setLayout(new BoxLayout(actions, BoxLayout.Y_AXIS));
        panel.add(actions, BorderLayout.SOUTH);
        var dialog = Ui.window(app.body, "报销单详情", panel, 1040, 620);
        var current = new Db.Table[]{data.get(1)};
        var status = data.getFirst().str(0, "status");
        showDetail(heading, lines, history, p, n, status, data);
        Runnable reload = () -> {
            try {
                var result = Ui.waitFor(panel, () -> svc.claim(finance, p, n));
                current[0] = result.get(1);
                showDetail(heading, lines, history, p, n, status, result);
            } catch (Exception e) { Ui.error(panel, e); }
        };
        if (!finance) {
            var subject = Ui.combo("预算科目", Ui.waitFor(app.body, () -> svc.options(2)));
            var index = Ui.text("行号", "1", 3);
            var amount = Ui.text("金额", "", 8);
            var purpose = Ui.text("用途", "", 13);
            var voucher = Ui.text("凭据", "", 12);
            Ui.onRow(lines, row -> {
                var t = current[0];
                index.setText(t.str(row, "line_no"));
                Ui.pickHistory(subject, t.str(row, "subject_id"), t.str(row, "subject_name"));
                amount.setText(t.str(row, "amount"));
                purpose.setText(t.str(row, "purpose"));
                voucher.setText(t.str(row, "voucher"));
            });
            var edit = Ui.bar();
            edit.add(Ui.label("行号")); edit.add(index); edit.add(subject);
            edit.add(Ui.label("金额（元）")); edit.add(amount);
            edit.add(Ui.label("用途")); edit.add(purpose); edit.add(Ui.label("凭据")); edit.add(voucher);
            edit.add(Ui.button("保存明细", () -> execute(panel, svc, "save_expense", reload,
                    () -> new Object[]{p,n,Integer.valueOf(Ui.value(index)),Ui.required(Ui.id(subject),"科目"),
                            Service.money(Ui.value(amount)),Ui.required(Ui.value(purpose),"用途"),Ui.required(Ui.value(voucher),"凭据")})));
            edit.add(Ui.button("删除选中行", () -> execute(panel, svc, "delete_expense", reload,
                    () -> new Object[]{p,n,current[0].get(Ui.selected(lines), "line_no")})));
            actions.add(edit);
        }
        var footer = Ui.bar();
        var note = Ui.text("办理意见", "", 27);
        Runnable complete = () -> { dialog.dispose(); after.run(); };
        if (!finance) {
            footer.add(Ui.button("提交审核", () -> execute(panel, svc, "submit_claim", complete, () -> new Object[]{p,n})));
            footer.add(Ui.label("撤销原因")); footer.add(note);
            footer.add(Ui.button("撤销报销单", () -> execute(panel, svc, "cancel_claim", complete,
                    () -> new Object[]{p,n,Ui.required(Ui.value(note),"撤销原因")})));
        } else if (status.equals("待审核")) {
            footer.add(Ui.label("审核意见")); footer.add(note);
            for (String decision : List.of("退回", "通过")) {
                footer.add(Ui.button(decision.equals("退回") ? "退回报销单" : "审核通过",
                        () -> execute(panel, svc, "review_claim", complete,
                                () -> new Object[]{p,n,decision,Ui.required(Ui.value(note),"审核意见")})));
            }
        } else {
            footer.add(Ui.button("劳务发放明细", () -> {
                try { Modules.labor(panel, svc, p, n); }
                catch (Exception e) { Ui.error(panel, e); }
            }));
            footer.add(Ui.button("确认入账", () -> execute(panel, svc, "post_claim", complete, () -> new Object[]{p,n})));
        }
        footer.add(Ui.button("关闭详情", dialog::dispose));
        actions.add(footer);
        dialog.setVisible(true);
    }

    private static void showDetail(JLabel heading, JTable lines, JTable history, String p, String n, String status, List<Db.Table> data) {
        var total = data.get(1).rows().stream()
                .map(row -> (BigDecimal) row.get(data.get(1).columns().indexOf("amount")))
                .reduce(new BigDecimal("0.00"), BigDecimal::add);
        heading.setText(p + " / " + n + "     " + status + "     合计 " + total.toPlainString() + " 元");
        Ui.show(lines, data.get(1));
        Ui.show(history, data.get(2));
    }

    private static void execute(JPanel panel, Service service, String proc, Runnable next,
                                java.util.function.Supplier<Object[]> args) {
        try {
            Object[] values = args.get();
            Ui.waitFor(panel, () -> service.call(proc, values));
            next.run();
        } catch (Exception e) { Ui.error(panel, e); }
    }

    private Claims() {}
}
