
const forms = {
    add_student: {
        title: "Add Student",
        fields: [
            ["bnum", "Student B#", "text"],
            ["first_name", "First Name", "text"],
            ["last_name", "Last Name", "text"],
            ["st_level", "Student Level",
                ["freshman", "sophomore", "junior", "senior", "master", "PhD"]],
            ["gpa", "GPA", "number"],
            ["email", "Email", "email"],
            ["bdate", "Birth Date", "date"]
        ]
    },

    delete_student: {
        title: "Delete Student",
        fields: [
            ["bnum", "Student B#", "text"]
        ]
    },

    add_course: {
        title: "Add Course",
        fields: [
            ["dept_code", "Department Code", "text"],
            ["course_num", "Course Number", "number"],
            ["title", "Course Title", "text"]
        ]
    },

    delete_course: {
        title: "Delete Course",
        fields: [
            ["dept_code", "Department Code", "text"],
            ["course_num", "Course Number", "number"]
        ]
    },

    course_prerequisites: {
        title: "Find Course Prerequisites",
        fields: [
            ["dept_code", "Department Code", "text"],
            ["course_num", "Course Number", "number"]
        ]
    },

    add_class: {
        title: "Add Class",
        fields: [
            ["classid", "Class ID", "text"],
            ["dept_code", "Department Code", "text"],
            ["course_num", "Course Number", "number"],
            ["sect_num", "Section Number", "number"],
            ["year", "Year", "number"],
            ["semester", "Semester",
                ["Spring", "Summer 1", "Summer 2", "Fall", "Winter"]],
            ["limit", "Class Limit", "number"],
            ["class_size", "Class Size", "number"],
            ["room", "Room", "text"]
        ]
    },

    delete_class: {
        title: "Delete Class",
        fields: [
            ["classid", "Class ID", "text"]
        ]
    },

    class_students: {
        title: "View Students in Class",
        fields: [
            ["classid", "Class ID", "text"]
        ]
    },

    enroll_student: {
        title: "Enroll Student",
        fields: [
            ["bnum", "Student B#", "text"],
            ["classid", "Class ID", "text"]
        ]
    },

    drop_student: {
        title: "Drop Student",
        fields: [
            ["bnum", "Student B#", "text"],
            ["classid", "Class ID", "text"]
        ]
    },

    enrollment_status: {
        title: "View Enrollment Status",
        fields: [
            ["bnum", "Student B#", "text"]
        ]
    }
};

//switch between sections
function showSection(sectionId) {
    document.querySelectorAll("section").forEach(section => {
        section.style.display = "none";
    });

    document.getElementById(sectionId).style.display = "block";
    document.getElementById("formArea").innerHTML = "";
    document.getElementById("results").innerHTML = "";
}

//display database tables
async function viewTable(table) {
    document.getElementById("formArea").innerHTML = "";

    try {
        const response = await fetch("/view?" + encodeURIComponent(table));
        await displayResponse(response);
    } catch (error) {
        showError(error.message);
    }
}

//create an input form
function showForm(action) {
    const config = forms[action];

    document.getElementById("results").innerHTML = "";

    let html = `<h3>${config.title}</h3>`;
    html += `<form id="actionForm">`;

    config.fields.forEach(field => {
        const [name, label, type] = field;

        html += `<label for="${name}">${label}</label>`;

        if (Array.isArray(type)) {
            html += `<select id="${name}" name="${name}" required>`;

            type.forEach(option => {
                html += `<option value="${option}">${option}</option>`;
            });

            html += `</select>`;
        } else {
            const optional = ["gpa", "email", "bdate"].includes(name);
            const step = name === "gpa" ? 'step="0.01" min="0" max="4"' : "";

            html += `<input id="${name}" name="${name}"
                     type="${type}" ${step}
                     ${optional ? "" : "required"}>`;
        }
    });

    html += `<button type="submit">${config.title}</button>`;
    html += `</form>`;

    document.getElementById("formArea").innerHTML = html;

    document.getElementById("actionForm").addEventListener("submit", event => {
        event.preventDefault();
        submitForm(action, event.target);
    });
}

//send form information to java
async function submitForm(action, form) {
    if (action.startsWith("delete_") || action === "drop_student") {
        if (!confirm("Are you sure you want to continue?")) {
            return;
        }
    }

    const data = new URLSearchParams(new FormData(form));

    try {
        const response = await fetch("/action?" + encodeURIComponent(action), {
            method: "POST",
            headers: {
                "Content-Type": "application/x-www-form-urlencoded",
                "X-School-Request": "1"
            },
            body: data.toString()
        });

        await displayResponse(response);

        if (response.ok &&
            (action.startsWith("add_") || action.startsWith("delete_"))) {
            form.reset();
        }

    } catch (error) {
        showError(error.message);
    }
}

//display server results
async function displayResponse(response) {
    const data = await response.text();

    if (response.ok) {
        document.getElementById("results").innerHTML = data;
    } else {
        showError(data);
    }
}

//display error messages
function showError(message) {
    const results = document.getElementById("results");
    results.innerHTML = "";

    const error = document.createElement("p");
    error.className = "error";
    error.textContent = message;

    results.appendChild(error);
}
