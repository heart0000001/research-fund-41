package rf;

import javax.swing.*;
import javax.swing.table.DefaultTableModel;
import java.awt.*;
import java.sql.Date;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.*;
import java.util.concurrent.Callable;
import java.util.concurrent.ExecutionException;
import java.util.function.Consumer;

final class Ui {
    static final Color INK = new Color(0x172B3A);
    static final Color BLUE = new Color(0x125D75);
    static final Color PAPER = new Color(0xF1F6F7);
    static final String TODAY = LocalDate.now(ZoneId.of("Asia/Shanghai")).toString();
    static final Map<String, String> NAMES = new HashMap<>();

    static {
        String labels = "project_id:项目编号,title:名称,project_title:项目名称,claim_no:报销单号,status:状态,"
                + "pi_id:负责人编号,pi_name:负责人,person_id:人员编号,person_name:姓名,organization:单位,enabled:启用,"
                + "type_id:类型编号,type_name:类型,subject_id:科目编号,subject_name:科目,is_labor:劳务,"
                + "line_no:行号,amount:金额（元）,purpose:用途,voucher:凭据,created_by:创建人,created_at:创建时间,"
                + "submitted_at:提交时间,review_id:审核记录,reviewed_by:审核人,reviewed_at:审核时间,decision:结论,"
                + "note:意见,posted_at:入账时间,posted_by:入账人,app_id:申报编号,applicant:申报人,proposed_pi:拟任负责人,"
                + "start_on:开始日,end_on:结束日,goal:目标,estimate:估算（元）,assigned_count:已指派,opinion_count:已提交,"
                + "assigned_at:指派时间,assigned_by:指派人,expert_id:专家,rule_id:规则版本,valid_from:生效日,valid_to:终止日,"
                + "max_pct:上限（%）,adj_no:调剂编号,round_no:轮次,from_subject:转出科目,to_subject:转入科目,reason:理由,"
                + "decided_at:审批时间,effective_at:生效时间,decided_by:审批人,decision_note:决定理由,"
                + "from_before:转出调前,from_after:转出调后,to_before:转入调前,to_after:转入调后,from_delta:转出变动,to_delta:转入变动,"
                + "from_original:转出原始额度,to_original:转入原始额度,snapshot_count:快照数,"
                + "from_rule:转出规则,to_rule:转入规则,from_name:转出名称,to_name:转入名称,from_effective:转出有效预算,"
                + "from_available:转出可用,to_effective:转入有效预算,decision_id:审批编号,original_amount:原始预算（元）,initial_amount:原始预算（元）,"
                + "approval_ref:批复凭据,approved_total:批复总额（元）,confirmed_by:核定人,confirmed_at:核定时间,"
                + "received_on:到账日,entered_by:登记人,effective_amount:有效预算（元）,spent:执行额（元）,executed_amount:执行额（元）,available:可用预算（元）,"
                + "execution_pct:执行率（%）,received:到账（元）,cash_balance:资金余额（元）,progress_pct:时间进度（%）,warning_reason:预警原因,"
                + "task_text:任务,issued_at:下达时间,duty:分工,indicator_no:指标序号,label:指标名称,target_value:目标值,target_text:定性目标,"
                + "period_end:报告期,narrative:进展,problems:问题,evidence:佐证,update_no:填报序号,achieved_value:完成值,"
                + "achieved_text:定性完成,completion:完成情况,completion_pct:完成度（%）,submitted_by:提交人,"
                + "acceptance_no:验收编号,applied_by:申请人,applied_at:申请时间,doc_type:单据类型,doc_no:单据号,"
                + "closed_at:关项时间,project_status:项目状态,acceptance_status:验收状态,"
                + "result_id:成果编号,share_pct:份额（%）,obtained_on:取得日期,result_equivalent:折算成果数,"
                + "author_order:署名位次,author_role:署名角色,payee_id:发放对象,pay_no:发放序号,payee_name:对象名称,"
                + "paid_amount:已分配（元）,remaining:待分配（元）,posting_month:入账月份,spent_total:支出合计（元）";
        for (String label : labels.split(",")) {
            String[] parts = label.split(":", 2);
            NAMES.put(parts[0], parts[1]);
        }
    }

    static JPanel panel() {
        var p = new JPanel(new BorderLayout(10, 10));
        p.setBorder(BorderFactory.createEmptyBorder(14, 18, 14, 18));
        p.setBackground(PAPER);
        return p;
    }

    static JPanel bar() {
        var panel = new JPanel(new FlowLayout(FlowLayout.LEADING, 8, 4));
        panel.setOpaque(false);
        return panel;
    }

    static JLabel label(String text) {
        var label = new JLabel(text);
        label.setForeground(INK);
        return label;
    }

    static JButton button(String title, Runnable action) {
        var b = new JButton(title);
        b.setName(title);
        b.addActionListener(e -> action.run());
        return b;
    }

    static void error(Component parent, Throwable err) {
        JOptionPane.showMessageDialog(parent, Service.error(err), "操作未完成", JOptionPane.ERROR_MESSAGE);
    }

    static <T> T waitFor(Component parent, Callable<T> work) throws Exception {
        var dialog = new JDialog(SwingUtilities.getWindowAncestor(parent), "请稍候", Dialog.ModalityType.APPLICATION_MODAL);
        dialog.setDefaultCloseOperation(WindowConstants.DO_NOTHING_ON_CLOSE);
        var content = panel();
        content.add(label("正在读取数据库或提交业务…"));
        dialog.setContentPane(content);
        dialog.pack();
        dialog.setLocationRelativeTo(parent);
        var worker = new SwingWorker<T, Void>() {
            @Override protected T doInBackground() throws Exception { return work.call(); }
            @Override protected void done() { dialog.dispose(); }
        };
        worker.execute();
        dialog.setVisible(true);
        try {
            return worker.get();
        } catch (ExecutionException e) {
            if (e.getCause() instanceof Exception cause) throw cause;
            throw e;
        } finally {
            dialog.dispose();
        }
    }

    static JTable table(String name) {
        var table = new JTable();
        table.setName(name);
        table.setRowHeight(25);
        table.setFillsViewportHeight(true);
        table.setAutoCreateRowSorter(true);
        table.setSelectionMode(ListSelectionModel.SINGLE_SELECTION);
        return table;
    }

    static JScrollPane scroll(JTable table) {
        return new JScrollPane(table);
    }

    static void show(JTable table, Db.Table data) {
        String[] labels = data.columns().stream().map(c -> NAMES.getOrDefault(c, c)).toArray(String[]::new);
        Object[][] values = data.rows().stream().map(List::toArray).toArray(Object[][]::new);
        table.setModel(new DefaultTableModel(values, labels) {
            @Override public boolean isCellEditable(int row, int column) { return false; }
        });
        table.setAutoResizeMode(labels.length > 8 ? JTable.AUTO_RESIZE_OFF : JTable.AUTO_RESIZE_SUBSEQUENT_COLUMNS);
        for (int i = 0; i < labels.length; i++) {
            int width = 115;
            for (var row : data.rows().stream().limit(60).toList()) {
                String value = Objects.toString(row.get(i), "");
                width = Math.max(width, Math.min(310, 28 + table.getFontMetrics(table.getFont()).stringWidth(value)));
            }
            table.getColumnModel().getColumn(i).setPreferredWidth(width);
        }
    }

    static int selected(JTable table) {
        int view = table.getSelectedRow();
        if (view < 0) throw new IllegalArgumentException("请先在列表选择一行");
        return table.convertRowIndexToModel(view);
    }

    static JPanel results(List<Db.Table> tables, String... names) {
        var body = new JPanel(new BorderLayout());
        if (tables.isEmpty()) {
            body.add(label("操作已完成"));
            return body;
        }
        var tabs = new JTabbedPane();
        for (int i = 0; i < tables.size(); i++) {
            String title = i < names.length ? names[i] : "结果 " + (i + 1);
            var table = table(title);
            show(table, tables.get(i));
            String suffix = tables.get(i).rows().isEmpty() ? "  （无记录）" : "";
            tabs.addTab(title + suffix, scroll(table));
        }
        body.add(tabs);
        return body;
    }

    static void showResults(Component parent, String title, List<Db.Table> result, String... names) {
        var content = panel();
        content.add(results(result, names));
        content.setPreferredSize(new Dimension(900, 385));
        JOptionPane.showMessageDialog(parent, content, title, JOptionPane.PLAIN_MESSAGE);
    }

    static JTextField text(String name, String initial, int columns) {
        var field = new JTextField(initial, columns);
        field.setName(name);
        return field;
    }

    static String required(String value, String label) {
        if (value == null || value.isBlank()) throw new IllegalArgumentException("请填写" + label);
        return value.strip();
    }

    static String value(JTextField field) {
        return field.getText().strip();
    }

    static String optional(String value) { return value == null || value.isBlank() ? null : value.strip(); }

    static Date date(String value) {
        try { return Date.valueOf(LocalDate.parse(value)); }
        catch (RuntimeException e) { throw new IllegalArgumentException("日期须按 YYYY-MM-DD 填写"); }
    }

    static JComboBox<Service.Option> combo(String name, List<Service.Option> choices) {
        var box = new JComboBox<>(choices.toArray(Service.Option[]::new));
        box.setName(name);
        box.setMaximumRowCount(12);
        return box;
    }

    static String id(JComboBox<Service.Option> box) {
        var item = (Service.Option) box.getSelectedItem();
        return item == null ? null : optional(item.id());
    }

    static void pick(JComboBox<Service.Option> box, String id) {
        for (int i = 0; i < box.getItemCount(); i++) {
            if (box.getItemAt(i).id().equals(id)) { box.setSelectedIndex(i); return; }
        }
        box.setSelectedIndex(-1);
    }

    static void pickHistory(JComboBox<Service.Option> box, String id, String label) {
        pick(box, id);
        if (box.getSelectedIndex() < 0 && !id.isBlank()) {
            box.addItem(new Service.Option(id, label + "（历史值）"));
            box.setSelectedIndex(box.getItemCount() - 1);
        }
    }

    static JDialog window(Component owner, String title, JPanel content, int width, int height) {
        var dialog = new JDialog(SwingUtilities.getWindowAncestor(owner), title, Dialog.ModalityType.APPLICATION_MODAL);
        dialog.setDefaultCloseOperation(WindowConstants.DISPOSE_ON_CLOSE);
        dialog.setContentPane(content);
        dialog.setSize(width, height);
        dialog.setLocationRelativeTo(owner);
        return dialog;
    }

    static void onRow(JTable table, Consumer<Integer> action) {
        table.getSelectionModel().addListSelectionListener(e -> {
            if (!e.getValueIsAdjusting() && table.getSelectedRow() >= 0) action.accept(selected(table));
        });
    }

    private Ui() {}
}
