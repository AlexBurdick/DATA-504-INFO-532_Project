
import com.sun.net.httpserver.HttpServer;
import com.sun.net.httpserver.HttpExchange;
import java.net.InetSocketAddress;
import java.net.URLDecoder;
import java.sql.*;
import java.io.*;
import java.nio.file.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
import oracle.jdbc.pool.OracleDataSource;
import oracle.jdbc.OracleTypes;

public class WebServer {

    static Connection conn;

    public static void main(String[] args) throws Exception {

        //connect to oracle
        Console console = System.console();
        String username = console.readLine("Username: ");
        String password = new String(console.readPassword("Password: "));

        OracleDataSource ds = new OracleDataSource();
        ds.setURL("jdbc:oracle:thin:@castor.cc.binghamton.edu:1521:ACAD111");
        conn = ds.getConnection(username, password);

        System.out.println("Connected to Oracle successfully.");

        HttpServer server = HttpServer.create(
            new InetSocketAddress("127.0.0.1", 8080), 0
        );

        server.createContext("/", WebServer::serveFile);
        server.createContext("/view", WebServer::viewTable);
        server.createContext("/action", WebServer::handleAction);

        server.start();

        System.out.println("Web server running on port 8080.");
    }

    //serve webpage files
    static void serveFile(HttpExchange exchange) throws IOException {

        String path = exchange.getRequestURI().getPath();

        switch (path) {
            case "/":
            case "/index.html":
                send(exchange, 200, Files.readString(Paths.get("index.html")), "text/html");
                break;

            case "/style.css":
                send(exchange, 200, Files.readString(Paths.get("style.css")), "text/css");
                break;

            case "/script.js":
                send(exchange, 200, Files.readString(Paths.get("script.js")), "application/javascript");
                break;

            default:
                send(exchange, 404, "File not found.", "text/plain");
        }
    }

    //view database tables
    static void viewTable(HttpExchange exchange) throws IOException {

        String table = exchange.getRequestURI().getQuery();

        Map<String, String> tables = Map.of(
            "students", "show_students",
            "courses", "show_courses",
            "classes", "show_classes",
            "enrollments", "show_g_enrollments",
            "prerequisites", "show_prerequisites",
            "logs", "show_logs",
            "course_credit", "show_course_credit",
            "score_grade", "show_score_grade"
        );

        if (table == null || !tables.containsKey(table)) {
            send(exchange, 400, "Invalid table.", "text/plain");
            return;
        }

        try {
            String result = callFunction(tables.get(table));
            send(exchange, 200, result, "text/html");

        } catch (SQLException e) {
            send(exchange, 500, e.getMessage(), "text/plain");
        }
    }

    //handle form submissions
    static void handleAction(HttpExchange exchange) throws IOException {

        if (!exchange.getRequestMethod().equals("POST") ||
            !"1".equals(exchange.getRequestHeaders().getFirst("X-School-Request"))) {

            send(exchange, 403, "Invalid request.", "text/plain");
            return;
        }

        try {
            String action = exchange.getRequestURI().getQuery();

            String body = new String(
                exchange.getRequestBody().readNBytes(16385),
                StandardCharsets.UTF_8
            );

            if (body.length() > 16384) {
                throw new IllegalArgumentException("Request too large.");
            }

            Map<String, String> data = parseForm(body);

            String result = performAction(action, data);

            send(exchange, 200, result, "text/html");

        } catch (Exception e) {
            send(exchange, 400, e.getMessage(), "text/plain");
        }
    }

    //perform database operations
    static String performAction(String action, Map<String, String> d)
        throws SQLException {

        String bnum = d.get("bnum");
        String classid = d.get("classid");
        String dept = d.get("dept_code");

        switch (action) {

            case "add_student":

                update(
                    "insert into students " +
                    "(B#, first_name, last_name, st_level, gpa, email, bdate) " +
                    "values (?, ?, ?, ?, ?, ?, ?)",

                    bnum,
                    d.get("first_name"),
                    d.get("last_name"),
                    d.get("st_level"),
                    d.get("gpa").isEmpty() ? null : Double.parseDouble(d.get("gpa")),
                    d.get("email"),
                    d.get("bdate").isEmpty() ? null : java.sql.Date.valueOf(d.get("bdate"))
                );

                return success("Student added successfully.");

            case "delete_student":

                callProcedure("delete_student", bnum);

                return success("Student deleted successfully.");

            case "add_course":

                int course = Integer.parseInt(d.get("course_num"));

                conn.setAutoCommit(false);

                try {
                    update(
                        "insert into courses values (?, ?, ?)",
                        dept, course, d.get("title")
                    );

                    update(
                        "insert into course_credit (course#, credits) " +
                        "select ?, ? from dual where not exists " +
                        "(select 1 from course_credit where course# = ?)",
                        course, course < 500 ? 4 : 3, course
                    );

                    conn.commit();

                } catch (SQLException e) {
                    conn.rollback();
                    throw e;

                } finally {
                    conn.setAutoCommit(true);
                }

                return success("Course added successfully.");

            case "delete_course":

                if (update(
                    "delete from courses where dept_code = ? and course# = ?",
                    dept, Integer.parseInt(d.get("course_num"))
                ) == 0) {
                    throw new SQLException("The course does not exist.");
                }

                return success("Course deleted successfully.");

            case "add_class":

                update(
                    "insert into classes " +
                    "(classid, dept_code, course#, sect#, year, semester, " +
                    "\"LIMIT\", class_size, room) " +
                    "values (?, ?, ?, ?, ?, ?, ?, ?, ?)",

                    classid,
                    dept,
                    Integer.parseInt(d.get("course_num")),
                    Integer.parseInt(d.get("sect_num")),
                    Integer.parseInt(d.get("year")),
                    d.get("semester"),
                    Integer.parseInt(d.get("limit")),
                    Integer.parseInt(d.get("class_size")),
                    d.get("room")
                );

                return success("Class added successfully.");

            case "delete_class":

                if (update(
                    "delete from classes where classid = ?", classid
                ) == 0) {
                    throw new SQLException("The classid is invalid.");
                }

                return success("Class deleted successfully.");

            case "class_students":

                try (PreparedStatement ps = conn.prepareStatement(
                    "select classid from classes where classid = ?"
                )) {
                    ps.setString(1, classid);

                    try (ResultSet rs = ps.executeQuery()) {
                        if (!rs.next()) {
                            throw new SQLException("The classid is invalid.");
                        }
                    }
                }

                return callFunction("show_class_students", classid);

            case "course_prerequisites":

                try (CallableStatement cs = conn.prepareCall(
                    "begin school_pkg.get_all_prerequisites(?, ?, ?); end;"
                )) {
                    cs.setString(1, dept);
                    cs.setInt(2, Integer.parseInt(d.get("course_num")));
                    cs.registerOutParameter(3, OracleTypes.CURSOR);
                    cs.execute();

                    try (ResultSet rs = (ResultSet) cs.getObject(3)) {
                        return formatTable(rs);
                    }
                }

            case "enroll_student":

                callProcedure("enroll_graduate", bnum, classid);

                return success("Student enrolled successfully.");

            case "drop_student":

                callProcedure("drop_graduate", bnum, classid);

                return success("Student dropped successfully.");

            case "enrollment_status":

                return query(
                    "select s.B#, s.first_name, s.last_name, " +
                    "c.classid, c.dept_code, c.course#, " +
                    "c.year, c.semester, e.score, sg.lgrade " +
                    "from students s " +
                    "join g_enrollments e on s.B# = e.g_B# " +
                    "join classes c on e.classid = c.classid " +
                    "left join score_grade sg on e.score = sg.score " +
                    "where s.B# = ?",
                    bnum
                );

            default:
                throw new IllegalArgumentException("Invalid action.");
        }
    }

    //execute insert and delete statements
    static int update(String sql, Object... values) throws SQLException {

        try (PreparedStatement ps = conn.prepareStatement(sql)) {

            for (int i = 0; i < values.length; i++) {
                ps.setObject(i + 1, values[i]);
            }

            return ps.executeUpdate();
        }
    }

    //execute select statements
    static String query(String sql, Object... values) throws SQLException {

        try (PreparedStatement ps = conn.prepareStatement(sql)) {

            for (int i = 0; i < values.length; i++) {
                ps.setObject(i + 1, values[i]);
            }

            try (ResultSet rs = ps.executeQuery()) {
                return formatTable(rs);
            }
        }
    }

    //call existing oracle procedures
    static void callProcedure(String name, Object... values)
        throws SQLException {

        String params = String.join(",",
            Collections.nCopies(values.length, "?"));

        try (CallableStatement cs = conn.prepareCall(
            "begin school_pkg." + name + "(" + params + "); end;"
        )) {

            for (int i = 0; i < values.length; i++) {
                cs.setObject(i + 1, values[i]);
            }

            cs.execute();
        }
    }

    //call existing oracle functions
    static String callFunction(String name, Object... values)
        throws SQLException {

        String params = String.join(",",
            Collections.nCopies(values.length, "?"));

        String arguments = values.length == 0 ? "" : "(" + params + ")";

        try (CallableStatement cs = conn.prepareCall(
            "begin ? := school_pkg." + name + arguments + "; end;"
        )) {

            cs.registerOutParameter(1, OracleTypes.CURSOR);

            for (int i = 0; i < values.length; i++) {
                cs.setObject(i + 2, values[i]);
            }

            cs.execute();

            try (ResultSet rs = (ResultSet) cs.getObject(1)) {
                return formatTable(rs);
            }
        }
    }

    //convert results into an html table
    static String formatTable(ResultSet rs) throws SQLException {

        StringBuilder html = new StringBuilder("<table><tr>");

        ResultSetMetaData meta = rs.getMetaData();
        int columns = meta.getColumnCount();

        for (int i = 1; i <= columns; i++) {
            html.append("<th>")
                .append(escape(meta.getColumnLabel(i)))
                .append("</th>");
        }

        html.append("</tr>");

        boolean found = false;

        while (rs.next()) {

            found = true;
            html.append("<tr>");

            for (int i = 1; i <= columns; i++) {
                html.append("<td>")
                    .append(escape(rs.getString(i)))
                    .append("</td>");
            }

            html.append("</tr>");
        }

        if (!found) {
            html.append("<tr><td colspan='")
                .append(columns)
                .append("'>No records found.</td></tr>");
        }

        html.append("</table>");

        return html.toString();
    }

    //read form values
    static Map<String, String> parseForm(String body) {

        Map<String, String> data = new HashMap<>();

        for (String pair : body.split("&")) {

            String[] parts = pair.split("=", 2);

            String key = URLDecoder.decode(parts[0], StandardCharsets.UTF_8);

            String value = parts.length > 1
                ? URLDecoder.decode(parts[1], StandardCharsets.UTF_8)
                : "";

            data.put(key, value.trim());
        }

        return data;
    }

    //escape html characters
    static String escape(String value) {

        if (value == null) {
            return "";
        }

        return value.replace("&", "&amp;")
                    .replace("<", "&lt;")
                    .replace(">", "&gt;")
                    .replace("\"", "&quot;")
                    .replace("'", "&#39;");
    }

    //display success messages
    static String success(String message) {

        return "<p class='success'>" + escape(message) + "</p>";
    }

    //send responses to the webpage
    static void send(HttpExchange exchange, int status,
                     String response, String type) throws IOException {

        byte[] bytes = response.getBytes(StandardCharsets.UTF_8);

        exchange.getResponseHeaders().set(
            "Content-Type", type + "; charset=UTF-8"
        );

        exchange.getResponseHeaders().set("Cache-Control", "no-store");
        exchange.getResponseHeaders().set("X-Content-Type-Options", "nosniff");

        exchange.sendResponseHeaders(status, bytes.length);
        exchange.getResponseBody().write(bytes);
        exchange.close();
    }
}
