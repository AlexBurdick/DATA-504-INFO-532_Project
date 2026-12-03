import javax.swing.*;
import java.awt.*;
import java.sql.*;
import java.awt.event.WindowAdapter;
import java.awt.event.WindowEvent;
import oracle.jdbc.pool.OracleDataSource;

public class SchoolApp {

    private static SchoolService school;
    private static JTextArea output;

    public static void main(String[] args) throws Exception {
        // 1. Login dialog
        JTextField userField = new JTextField();
        JPasswordField passField = new JPasswordField();
        Object[] message = { "Username:", userField, "Password:", passField };
        int option = JOptionPane.showConfirmDialog(null, message, "Connect to Oracle",
                JOptionPane.OK_CANCEL_OPTION);
        
        if (option != JOptionPane.OK_OPTION) {
            System.exit(0);
        }

        try {
            OracleDataSource ds = new OracleDataSource();
            ds.setURL("jdbc:oracle:thin:@castor.cc.binghamton.edu:1521:ACAD111");
            Connection conn = ds.getConnection(userField.getText(), new String(passField.getPassword()));
            school = new SchoolService(conn);
        } catch (SQLException e) {
            JOptionPane.showMessageDialog(null, "Login failed: " + e.getMessage(), "Error", JOptionPane.ERROR_MESSAGE);
            System.exit(1);
        }

        // 2. Main window
        JFrame frame = new JFrame("School Registration System");
        frame.setDefaultCloseOperation(JFrame.DO_NOTHING_ON_CLOSE);
        frame.setSize(1000, 700);
        frame.setLayout(new BorderLayout());

        output = new JTextArea();
        output.setEditable(false);
        output.setFont(new Font("Monospaced", Font.PLAIN, 12));
        JScrollPane scroll = new JScrollPane(output);

        // 3. Button panel (3 columns)
        JPanel buttons = new JPanel(new GridLayout(0, 3, 5, 5));
        buttons.setBorder(BorderFactory.createEmptyBorder(10, 10, 10, 10));

        // --- Task 2: Individual Show Tables ---
        buttons.add(button("Show Students",      () -> school.getStudentsResultSet()));
        buttons.add(button("Show Courses",       () -> school.getCoursesResultSet()));
        buttons.add(button("Show Course Credit", () -> school.getCourseCreditResultSet()));
        buttons.add(button("Show Classes",       () -> school.getClassesResultSet()));
        buttons.add(button("Show Enrollments",   () -> school.getGEnrollmentsResultSet()));
        buttons.add(button("Show Score Grades",  () -> school.getScoreGradeResultSet()));
        buttons.add(button("Show Prereqs Table", () -> school.getPrerequisitesTableResultSet()));
        buttons.add(button("Show Logs",          () -> school.getLogsResultSet()));
        buttons.add(button("Show Table Names",   () -> school.getTableNamesResultSet()));

        // --- Task 3: Show Students in a Class ---
        buttons.add(button("Show Students in Class", () -> {
            String classId = JOptionPane.showInputDialog("Enter Class ID (e.g., c0001):");
            if (classId != null && !classId.trim().isEmpty()) {
                return school.getStudentsInClassResultSet(classId.trim());
            }
            return null;
        }));

        // --- Task 4: Course Prerequisites ---
        buttons.add(button("Show Course Prereqs", () -> {
            String dept = JOptionPane.showInputDialog("Enter Department (e.g., CS):");
            if (dept == null) return null;
            String courseStr = JOptionPane.showInputDialog("Enter Course Number (e.g., 432):");
            if (courseStr == null) return null;
            int courseNum = Integer.parseInt(courseStr.trim());
            return school.getPrerequisitesResultSet(dept.trim(), courseNum);
        }));

        // --- Task 5: Enroll ---
        buttons.add(actionButton("Enroll Graduate", () -> {
            String bNum = JOptionPane.showInputDialog("Enter Student B#:");
            if (bNum == null) return null;
            String classId = JOptionPane.showInputDialog("Enter Class ID:");
            if (classId == null) return null;
            school.enrollGraduate(bNum.trim(), classId.trim());
            return "Student " + bNum.trim() + " successfully enrolled in " + classId.trim() + "!";
        }));

        // --- Task 6: Drop ---
        buttons.add(actionButton("Drop Graduate", () -> {
            String bNum = JOptionPane.showInputDialog("Enter Student B#:");
            if (bNum == null) return null;
            String classId = JOptionPane.showInputDialog("Enter Class ID to drop:");
            if (classId == null) return null;
            school.dropGraduate(bNum.trim(), classId.trim());
            return "Student " + bNum.trim() + " successfully dropped from " + classId.trim() + ".";
        }));

        // --- Task 7: Delete Student ---
        buttons.add(actionButton("Delete Student", () -> {
            String bNum = JOptionPane.showInputDialog("Enter Student B# to delete:");
            if (bNum == null) return null;
            school.deleteStudent(bNum.trim());
            return "Student " + bNum.trim() + " deleted successfully.";
        }));

        // Add a close button to gracefully exit
        JButton closeBtn = new JButton("Exit Application");
        closeBtn.setBackground(new Color(220, 50, 50));
        closeBtn.setForeground(Color.WHITE);
        closeBtn.setFont(new Font("Arial", Font.BOLD, 14));
        closeBtn.addActionListener(e -> {
            try {
                school.close();
            } catch (SQLException ex) {
                // ignore
            }
            System.exit(0);
        });

        // Layout setup
        frame.add(buttons, BorderLayout.NORTH);
        frame.add(scroll, BorderLayout.CENTER);
        frame.add(closeBtn, BorderLayout.SOUTH);

        // Handle the window close (X) button
        frame.addWindowListener(new WindowAdapter() {
            public void windowClosing(WindowEvent e) {
                try {
                    school.close();
                } catch (SQLException ex) {
                    // ignore
                }
                System.exit(0);
            }
        });

        frame.setVisible(true);
    }

    // -----------------------------------------
    // Helper methods for buttons
    // -----------------------------------------

    @FunctionalInterface
    interface ResultSetSupplier { ResultSet get() throws Exception; }
    @FunctionalInterface
    interface ActionSupplier { String run() throws Exception; }

    private static JButton button(String label, ResultSetSupplier supplier) {
        JButton b = new JButton(label);
        b.addActionListener(e -> {
            try {
                ResultSet rs = supplier.get();
                if (rs != null) {
                    output.append("--- " + label + " ---\n");
                    output.append(formatResultSet(rs) + "\n");
                    output.setCaretPosition(output.getDocument().getLength());
                    rs.close();
                }
            } catch (Exception ex) {
                output.append("Error: " + ex.getMessage() + "\n");
                output.setCaretPosition(output.getDocument().getLength());
            }
        });
        return b;
    }

    private static JButton actionButton(String label, ActionSupplier action) {
        JButton b = new JButton(label);
        b.addActionListener(e -> {
            try {
                String result = action.run();
                if (result != null) {
                    output.append(result + "\n");
                    output.setCaretPosition(output.getDocument().getLength());
                }
            } catch (Exception ex) {
                output.append("Error: " + ex.getMessage() + "\n");
                output.setCaretPosition(output.getDocument().getLength());
            }
        });
        return b;
    }

    private static String formatResultSet(ResultSet rs) throws SQLException {
        ResultSetMetaData meta = rs.getMetaData();
        int cols = meta.getColumnCount();
        StringBuilder sb = new StringBuilder();
        for (int i = 1; i <= cols; i++) {
            sb.append(meta.getColumnName(i));
            if (i < cols) sb.append("\t");
        }
        sb.append("\n");
        boolean found = false;
        while (rs.next()) {
            found = true;
            for (int i = 1; i <= cols; i++) {
                sb.append(rs.getString(i));
                if (i < cols) sb.append("\t");
            }
            sb.append("\n");
        }
        if (!found) sb.append("No rows found.\n");
        return sb.toString();
    }
}