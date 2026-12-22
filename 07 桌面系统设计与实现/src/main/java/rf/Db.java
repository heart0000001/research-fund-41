package rf;

import java.io.*;
import java.nio.file.*;
import java.sql.*;
import java.util.*;
import java.util.stream.Collectors;

final class Db implements AutoCloseable {
    record Config(String host, String port, String schema, String sslMode) {
        static Config load() throws IOException {
            var properties = new Properties();
            var file = Path.of("database.properties");
            if (Files.exists(file)) {
                try (var reader = Files.newBufferedReader(file)) { properties.load(reader); }
            }
            return new Config(properties.getProperty("host", "127.0.0.1"),
                    properties.getProperty("port", "33342"),
                    properties.getProperty("database", "research_fund_41"),
                    properties.getProperty("sslMode", "PREFERRED"));
        }

        String url() {
            if (!host.matches("[A-Za-z0-9.-]+") || !port.matches("[0-9]{1,5}")
                    || !schema.matches("[A-Za-z0-9_]+")
                    || !List.of("DISABLED", "PREFERRED", "REQUIRED", "VERIFY_CA", "VERIFY_IDENTITY").contains(sslMode)) {
                throw new IllegalArgumentException("数据库地址、端口、库名或 TLS 模式格式不正确");
            }
            return "jdbc:mysql://" + host + ":" + port + "/" + schema
                    + "?sslMode=" + sslMode + "&noAccessToProcedureBodies=true"
                    + "&connectTimeout=5000&socketTimeout=20000&characterEncoding=UTF-8"
                    + (host.equals("127.0.0.1") || host.equals("localhost") ? "&allowPublicKeyRetrieval=true" : "");
        }
    }

    record Table(List<String> columns, List<List<Object>> rows) {
        Object get(int row, String column) { return rows.get(row).get(columns.indexOf(column)); }
        String str(int row, String column) { return Objects.toString(get(row, column), ""); }
    }

    private final Connection connection;

    Db(Config config, String username, char[] password) throws SQLException {
        connection = DriverManager.getConnection(config.url(), username, new String(password));
    }

    Table select(String sql, Object... values) throws SQLException {
        try (var statement = connection.prepareStatement(sql)) {
            bind(statement, values);
            try (var rs = statement.executeQuery()) { return read(rs); }
        }
    }

    List<Table> call(String procedure, Object... values) throws SQLException {
        if (!procedure.matches("[a-z_]+")) throw new IllegalArgumentException("过程名无效");
        String parameters = Arrays.stream(values).map(v -> "?").collect(Collectors.joining(","));
        try (var statement = connection.prepareCall("{call " + procedure + "(" + parameters + ")}")) {
            bind(statement, values);
            var data = new ArrayList<Table>();
            boolean result = statement.execute();
            while (true) {
                if (result) {
                    try (var rs = statement.getResultSet()) { data.add(read(rs)); }
                } else if (statement.getUpdateCount() == -1) {
                    return List.copyOf(data);
                }
                result = statement.getMoreResults(Statement.CLOSE_CURRENT_RESULT);
            }
        }
    }

    private static void bind(PreparedStatement statement, Object[] values) throws SQLException {
        for (int i = 0; i < values.length; i++) statement.setObject(i + 1, values[i]);
    }

    private static Table read(ResultSet rs) throws SQLException {
        var metadata = rs.getMetaData();
        var columns = new ArrayList<String>();
        for (int i = 1; i <= metadata.getColumnCount(); i++) columns.add(metadata.getColumnLabel(i));
        var rows = new ArrayList<List<Object>>();
        while (rs.next()) {
            var row = new ArrayList<Object>();
            for (int i = 1; i <= columns.size(); i++) row.add(rs.getObject(i));
            rows.add(Collections.unmodifiableList(row));
        }
        return new Table(List.copyOf(columns), List.copyOf(rows));
    }

    @Override public void close() throws SQLException { connection.close(); }
}
