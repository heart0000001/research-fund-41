package rf;

import java.math.BigDecimal;
import java.sql.SQLException;
import java.util.*;

final class Service implements AutoCloseable {
    record Option(String id, String label) {
        @Override public String toString() { return id.isEmpty() ? label : id + "  " + label; }
    }

    final String user;
    final String person;
    private final Set<String> roles;
    private final Db db;

    Service(Db.Config config, String user, char[] password) throws SQLException {
        db = new Db(config, user, password);
        try {
            this.user = user;
            var enabled = db.select("SELECT ROLE_NAME FROM information_schema.ENABLED_ROLES");
            roles = new HashSet<>();
            for (var row : enabled.rows()) roles.add(row.getFirst().toString());
            if (Collections.disjoint(roles, Set.of("f41_owner", "f41_admin", "f41_finance",
                    "f41_expert", "f41_reader", "f41_catalog"))) {
                throw new IllegalArgumentException("该账号没有启用课设业务角色，请核对默认角色");
            }
            var identity = db.select("SELECT person_id FROM v_signed_in");
            if (identity.rows().isEmpty()) throw new IllegalArgumentException("该账号未绑定有效人员，或人员已停用");
            person = identity.str(0, "person_id");
        } catch (SQLException | RuntimeException e) {
            db.close();
            throw e;
        }
    }

    boolean has(String role) { return roles.contains("f41_" + role); }

    String roleNames() {
        var names = new ArrayList<String>();
        String[][] labels = {{"owner","项目负责人"},{"admin","科研管理"},{"finance","财务"},
                {"expert","评审专家"},{"catalog","基础维护"},{"reader","授权查询"}};
        for (var entry : labels) if (has(entry[0])) names.add(entry[1]);
        return String.join(" / ", names);
    }

    Db.Table view(String name) throws SQLException {
        if (!name.matches("v_[a-z_]+")) throw new IllegalArgumentException("视图名无效");
        return db.select("SELECT * FROM " + name);
    }

    List<Db.Table> call(String name, Object... args) throws SQLException { return db.call(name, args); }

    List<Option> options(int index) throws SQLException {
        return options(call("list_entry_options").get(index));
    }

    List<Option> projects(boolean owner, boolean executing) throws SQLException {
        return options(db.select("SELECT project_id,title FROM v_project_file WHERE (?=0 OR pi_id=?)"
                + " AND (?=0 OR status='执行中') ORDER BY project_id", owner, person, executing));
    }

    static List<Option> options(Db.Table table) {
        return table.rows().stream()
                .map(row -> new Option(row.get(0).toString(), Objects.toString(row.get(1), ""))).toList();
    }

    void submitApplication(Object[] currentValues) throws SQLException {
        call("save_application",currentValues);
        call("submit_application",currentValues[0]);
    }

    boolean createClaim(String project, String claim) throws SQLException {
        call("create_claim", project, claim);
        return true;
    }

    List<Db.Table> claim(boolean finance, String project, String number) throws SQLException {
        return call(finance ? "get_finance_claim" : "get_owner_claim", project, number);
    }

    static BigDecimal money(String value) {
        try {
            var amount = new BigDecimal(value.strip()).setScale(2, java.math.RoundingMode.UNNECESSARY);
            if (amount.precision() > 14) throw new ArithmeticException();
            return amount;
        } catch (ArithmeticException | NumberFormatException e) {
            throw new IllegalArgumentException("金额或数值须为十进制数，最多两位小数，总长度最多十四位");
        }
    }

    static String error(Throwable e) {
        if (e instanceof NumberFormatException) return "序号须为有效整数，请检查输入。";
        if (e instanceof SQLException sql) {
            return switch (sql.getErrorCode()) {
                case 1045 -> "数据库登录失败，请核对业务账号和密码。";
                case 1044, 1142, 1370 -> "数据库未授予该业务权限（" + sql.getErrorCode() + "）。";
                case 1062 -> "编号或唯一字段重复，请检查现有记录。";
                case 1452 -> "关联记录无效，请检查项目、科目、人员或成果编号及对应关系。";
                case 1406 -> "部分输入超过数据库允许的长度。";
                default -> Objects.toString(sql.getMessage(), "数据库操作失败");
            };
        }
        return Objects.toString(e.getMessage(), "操作失败");
    }

    @Override public void close() throws SQLException { db.close(); }
}
