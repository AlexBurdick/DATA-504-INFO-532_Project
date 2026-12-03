import java.sql.CallableStatement;
import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import oracle.jdbc.OracleTypes;

public class SchoolService {

    // Private member variables
    private Connection conn;

    // Constructor
    public SchoolService(Connection conn) {
        this.conn = conn;
    }

    // -----------------------------------------
    // Data-returning methods (for the Swing GUI)
    // -----------------------------------------

    public ResultSet getStudentsResultSet() throws SQLException {
        String query = "begin ? := school_pkg.show_students; end;";
        CallableStatement cs = conn.prepareCall(query);
        cs.registerOutParameter(1, OracleTypes.CURSOR);
        cs.execute();
        return (ResultSet) cs.getObject(1);
    }

    public ResultSet getCoursesResultSet() throws SQLException {
        String query = "begin ? := school_pkg.show_courses; end;";
        CallableStatement cs = conn.prepareCall(query);
        cs.registerOutParameter(1, OracleTypes.CURSOR);
        cs.execute();
        return (ResultSet) cs.getObject(1);
    }

    public ResultSet getCourseCreditResultSet() throws SQLException {
        String query = "begin ? := school_pkg.show_course_credit; end;";
        CallableStatement cs = conn.prepareCall(query);
        cs.registerOutParameter(1, OracleTypes.CURSOR);
        cs.execute();
        return (ResultSet) cs.getObject(1);
    }

    public ResultSet getClassesResultSet() throws SQLException {
        String query = "begin ? := school_pkg.show_classes; end;";
        CallableStatement cs = conn.prepareCall(query);
        cs.registerOutParameter(1, OracleTypes.CURSOR);
        cs.execute();
        return (ResultSet) cs.getObject(1);
    }

    public ResultSet getGEnrollmentsResultSet() throws SQLException {
        String query = "begin ? := school_pkg.show_g_enrollments; end;";
        CallableStatement cs = conn.prepareCall(query);
        cs.registerOutParameter(1, OracleTypes.CURSOR);
        cs.execute();
        return (ResultSet) cs.getObject(1);
    }

    public ResultSet getScoreGradeResultSet() throws SQLException {
        String query = "begin ? := school_pkg.show_score_grade; end;";
        CallableStatement cs = conn.prepareCall(query);
        cs.registerOutParameter(1, OracleTypes.CURSOR);
        cs.execute();
        return (ResultSet) cs.getObject(1);
    }

    public ResultSet getPrerequisitesTableResultSet() throws SQLException {
        String query = "begin ? := school_pkg.show_prerequisites; end;";
        CallableStatement cs = conn.prepareCall(query);
        cs.registerOutParameter(1, OracleTypes.CURSOR);
        cs.execute();
        return (ResultSet) cs.getObject(1);
    }

    public ResultSet getLogsResultSet() throws SQLException {
        String query = "begin ? := school_pkg.show_logs; end;";
        CallableStatement cs = conn.prepareCall(query);
        cs.registerOutParameter(1, OracleTypes.CURSOR);
        cs.execute();
        return (ResultSet) cs.getObject(1);
    }

    public ResultSet getTableNamesResultSet() throws SQLException {
        String query = "begin ? := school_pkg.get_table_names; end;";
        CallableStatement cs = conn.prepareCall(query);
        cs.registerOutParameter(1, OracleTypes.CURSOR);
        cs.execute();
        return (ResultSet) cs.getObject(1);
    }

    // -----------------------------------------
    // Parameterized data-returning methods
    // -----------------------------------------

    public ResultSet getStudentsInClassResultSet(String classId) throws SQLException {
        String query = "begin ? := school_pkg.show_class_students(?); end;";
        CallableStatement cs = conn.prepareCall(query);
        cs.registerOutParameter(1, OracleTypes.CURSOR);
        cs.setString(2, classId);
        cs.execute();
        return (ResultSet) cs.getObject(1);
    }

    public ResultSet getPrerequisitesResultSet(String dept, int courseNum) throws SQLException {
        String query = "begin school_pkg.get_all_prerequisites(?, ?, ?); end;";
        CallableStatement cs = conn.prepareCall(query);
        cs.setString(1, dept);
        cs.setInt(2, courseNum);
        cs.registerOutParameter(3, OracleTypes.CURSOR);
        cs.execute();
        return (ResultSet) cs.getObject(3);
    }

    // -----------------------------------------
    // Void procedures (no rows returned)
    // -----------------------------------------

    public void enrollGraduate(String bNum, String classId) throws SQLException {
        String query = "begin school_pkg.enroll_graduate(?, ?); end;";
        try (CallableStatement cs = conn.prepareCall(query)) {
            cs.setString(1, bNum);
            cs.setString(2, classId);
            cs.execute();
        }
    }

    public void dropGraduate(String bNum, String classId) throws SQLException {
        String query = "begin school_pkg.drop_graduate(?, ?); end;";
        try (CallableStatement cs = conn.prepareCall(query)) {
            cs.setString(1, bNum);
            cs.setString(2, classId);
            cs.execute();
        }
    }

    public void deleteStudent(String bNum) throws SQLException {
        String query = "begin school_pkg.delete_student(?); end;";
        try (CallableStatement cs = conn.prepareCall(query)) {
            cs.setString(1, bNum);
            cs.execute();
        }
    }

    // -----------------------------------------
    // Connection lifecycle
    // -----------------------------------------

    public void close() throws SQLException {
        if (conn != null && !conn.isClosed()) {
            conn.close();
        }
        System.out.println("Database connection closed.");
    }

} // End class