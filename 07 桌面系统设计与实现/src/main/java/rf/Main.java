package rf;

import javax.swing.*;
import javax.swing.plaf.FontUIResource;
import java.awt.*;
import java.awt.event.*;
import java.util.Arrays;

public final class Main {
    public static void main(String[] args) throws Exception {
        if (args.length == 1 && args[0].equals("--review-regression")) {
            ReviewRegression.run();
            return;
        }
        if (args.length == 1 && args[0].equals("--verify-ui")) {
            VerifyUi.run();
            return;
        }
        if (args.length == 1 && args[0].equals("--inspect-ui")) {
            VerifyUi.inspect();
            return;
        }
        SwingUtilities.invokeLater(() -> {
            try { new Main().show(); }
            catch (Exception e) { Ui.error(null, e); }
        });
    }

    final JFrame frame = new JFrame("科研项目经费与成果管理系统");
    final Db.Config config;
    final JLabel identity = Ui.label(" ");
    final JPanel body = new JPanel(new BorderLayout());
    Service service;

    Main() throws Exception {
        UIManager.setLookAndFeel(UIManager.getSystemLookAndFeelClassName());
        var font = new FontUIResource("Microsoft YaHei UI", Font.PLAIN, 14);
        for (Object key : UIManager.getDefaults().keySet()) {
            if (UIManager.get(key) instanceof FontUIResource) UIManager.put(key, font);
        }
        config = Db.Config.load();
        frame.setDefaultCloseOperation(WindowConstants.DISPOSE_ON_CLOSE);
        frame.addWindowListener(new WindowAdapter() {
            @Override public void windowClosed(WindowEvent event) { closeSession(); }
        });
        frame.setSize(1180, 780);
        frame.setMinimumSize(new Dimension(940, 640));
        frame.setLocationRelativeTo(null);
    }

    void show() {
        var header = Ui.panel();
        header.setBackground(Ui.INK);
        var title = Ui.label("科研项目经费与成果管理系统");
        title.setForeground(Color.WHITE);
        title.setFont(title.getFont().deriveFont(Font.BOLD, 24));
        identity.setForeground(new Color(0xBFE9EC));
        header.add(title, BorderLayout.WEST);
        header.add(identity, BorderLayout.EAST);
        frame.add(header, BorderLayout.NORTH);
        frame.add(body);
        login();
        frame.setVisible(true);
    }

    void content(JPanel panel) {
        body.removeAll();
        body.add(panel);
        body.revalidate();
        body.repaint();
    }

    void login() {
        closeSession();
        frame.setJMenuBar(null);
        identity.setText("业务账号登录");
        var center = Ui.panel();
        var box = new JPanel(new GridBagLayout());
        box.setOpaque(false);
        var form = Ui.bar();
        form.add(Ui.label("账号"));
        var user = Ui.text("账号", "", 13);
        form.add(user);
        form.add(Ui.label("密码"));
        var password = new JPasswordField(14);
        password.setName("密码");
        form.add(password);
        var login = Ui.button("登录", () -> {
            char[] secret = password.getPassword();
            try {
                service = Ui.waitFor(center, () -> new Service(config, Ui.required(user.getText(), "账号"), secret));
                password.setText("");
                desktop();
            } catch (Exception e) {
                Ui.error(center, e);
            } finally {
                Arrays.fill(secret, (char) 0);
            }
        });
        form.add(login);
        password.addActionListener(e -> login.doClick());
        box.add(form);
        center.add(box);
        center.add(Ui.label("数据库 " + config.host() + ":" + config.port() + " / " + config.schema()), BorderLayout.SOUTH);
        content(center);
        user.requestFocusInWindow();
    }

    void desktop() {
        identity.setText(service.user + "  ·  " + service.roleNames());
        var menus = new JMenuBar();
        Modules.install(this, menus);
        var session = new JMenu("会话");
        var exit = new JMenuItem("退出登录");
        exit.addActionListener(e -> login());
        session.add(exit);
        menus.add(session);
        frame.setJMenuBar(menus);
        var home = Ui.panel();
        home.add(Ui.label("通过菜单打开业务列表。登录人员编号  " + service.person), BorderLayout.NORTH);
        content(home);
    }

    private void closeSession() {
        if (service != null) {
            try { service.close(); }
            catch (Exception e) { System.err.println(Service.error(e)); }
            service = null;
        }
    }
}
