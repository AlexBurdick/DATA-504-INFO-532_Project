import com.sun.net.httpserver.HttpServer;
import java.net.InetSocketAddress;
import java.sql.*;
import java.io.*;
import java.nio.file.*;
import oracle.jdbc.pool.OracleDataSource;

public class WebServer {

    static Connection conn;

    public static void main(String[] args) throws Exception {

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

        //serve webpage files
        server.createContext("/", exchange -> {

            String path = exchange.getRequestURI().getPath();

            String filename;
            String contentType;

            switch (path) {
                case "/":
                case "/index.html":
                    filename = "index.html";
                    contentType = "text/html";
                    break;

                case "/style.css":
                    filename = "style.css";
                    contentType = "text/css";
                    break;

                case "/script.js":
                    filename = "script.js";
                    contentType = "application/javascript";
                    break;

                default:
                    exchange.sendResponseHeaders(404, -1);
                    exchange.close();
                    return;
            }

            byte[] response = Files.readAllBytes(Paths.get(filename));

            exchange.getResponseHeaders().set("Content-Type", contentType);
            exchange.sendResponseHeaders(200, response.length);

            OutputStream os = exchange.getResponseBody();
            os.write(response);
            os.close();
        });

        //display database tables
        server.createContext("/view", exchange -> {

            StringBuilder response = new StringBuilder();
            String table = exchange.getRequestURI().getQuery();
            String functionName;
            int status = 200;

            switch (table == null ? "" : table) {
                case "students":
                    functionName = "show_students";
                    break;

                case "courses":
                    functionName = "show_courses";
                    break;

                case "classes":
                    functionName = "show_classes";
                    break;

                case "enrollments":
                    functionName = "show_g_enrollments";
                    break;

                case "prerequisites":
                    functionName = "show_prerequisites";
                    break;

                case "logs":
                    functionName = "show_logs";
                    break;

                case "course_credit":
                    functionName = "show_course_credit";
                    break;

                case "score_grade":
                    functionName = "show_score_grade";
                    break;

                default:
                    exchange.sendResponseHeaders(400, -1);
                    exchange.close();
                    return;
            }

            try (CallableStatement cs = conn.prepareCall(
                "begin ? := school_pkg." + functionName + "; end;"
            )) {

                cs.registerOutParameter(1, oracle.jdbc.OracleTypes.CURSOR);
                cs.execute();

                try (ResultSet rs = (ResultSet) cs.getObject(1)) {

                    ResultSetMetaData meta = rs.getMetaData();
                    int columns = meta.getColumnCount();

                    //create table headers
                    response.append("<table><tr>");

                    for (int i = 1; i <= columns; i++) {
                        response.append("<th>" + meta.getColumnName(i) + "</th>");
                    }

                    response.append("</tr>");

                    //display table rows
                    while (rs.next()) {
                        response.append("<tr>");

                        for (int i = 1; i <= columns; i++) {

                            String value = rs.getString(i);

                            if (value == null) {
                                value = "";
                            }

                            value = value.replace("&", "&amp;")
                                         .replace("<", "&lt;")
                                         .replace(">", "&gt;");

                            response.append("<td>" + value + "</td>");
                        }

                        response.append("</tr>");
                    }

                    response.append("</table>");
                }

            } catch (SQLException e) {
                response.setLength(0);
                response.append("Unable to retrieve records.");
                status = 500;
            }

            byte[] data = response.toString().getBytes(
                java.nio.charset.StandardCharsets.UTF_8
            );

            exchange.getResponseHeaders().set(
                "Content-Type", "text/html; charset=UTF-8"
            );

            exchange.sendResponseHeaders(status, data.length);
            exchange.getResponseBody().write(data);
            exchange.close();
        });

        server.start();

        System.out.println("Web server running on port 8080.");
    }
}