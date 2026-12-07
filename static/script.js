
// =====================================
// LOAD SERVER INFORMATION
// =====================================

async function loadServers() {

    const container = document.getElementById("server-container");

    container.textContent = "Loading server information...";

    try {

        // Request monitoring data from Flask
        const response = await fetch("/api/servers");

        if (!response.ok) {
            throw new Error("Unable to retrieve server information");
        }

        const servers = await response.json();

        // Calculate server totals
        const total = servers.length;

        const online = servers.filter(
            server => server.status === "Online"
        ).length;

        const offline = servers.filter(
            server => server.status !== "Online"
        ).length;

        // Update overview cards
        document.getElementById("total-servers").textContent = total;
        document.getElementById("online-servers").textContent = online;
        document.getElementById("offline-servers").textContent = offline;

        // Clear previous server information
        container.innerHTML = "";

        // Create a card for each server
        servers.forEach(server => {

            const card = document.createElement("div");

            card.className = "server-card";

            if (server.status === "Online") {

                const healthClass =
                    server.health === "Healthy" ? "healthy" : "warning";

                const warnings = server.warnings || [];

                card.innerHTML = `
                    <h3>${server.name}</h3>

                    <p><strong>IP Address:</strong> ${server.ip}</p>

                    <p><strong>Hostname:</strong> ${server.hostname}</p>

                    <p><strong>Status:</strong>
                        <span class="online">${server.status}</span>
                    </p>

                    <p><strong>Health:</strong>
                        <span class="${healthClass}">
                            ${server.health}
                        </span>
                    </p>

                    <hr>

                    <p><strong>CPU Cores:</strong> ${server.cpu_cores}</p>

                    <p><strong>CPU Load:</strong> ${server.cpu_load}</p>

                    <p><strong>Memory Usage:</strong>
                        ${server.memory_usage}%
                    </p>

                    <p><strong>Disk Usage:</strong>
                        ${server.disk_usage}%
                    </p>

                    <p><strong>Uptime:</strong> ${server.uptime}</p>

                    <p><strong>Warnings:</strong>
                        ${warnings.length ? warnings.join(", ") : "None"}
                    </p>
                `;

            } else {

                card.innerHTML = `
                    <h3>${server.name}</h3>

                    <p><strong>IP Address:</strong> ${server.ip}</p>

                    <p><strong>Status:</strong>
                        <span class="offline">${server.status}</span>
                    </p>

                    <p><strong>Error:</strong>
                        ${server.error || "Unable to retrieve server information"}
                    </p>
                `;

            }

            container.appendChild(card);

        });

        // Update last refresh time
        document.getElementById("last-updated").textContent =
            "Last updated: " + new Date().toLocaleString();

    } catch (error) {

        container.textContent = "Dashboard error: " + error.message;

    }

}


// =====================================
// LOAD AVAILABLE REPORTS
// =====================================

async function loadReports() {

    const select = document.getElementById("report-select");

    try {

        // Request the report list from Flask
        const response = await fetch("/api/reports");

        if (!response.ok) {
            throw new Error("Unable to retrieve reports");
        }

        const reports = await response.json();

        // Clear existing options
        select.innerHTML = "";

        if (reports.length === 0) {

            const option = document.createElement("option");

            option.value = "";
            option.textContent = "No reports available";

            select.appendChild(option);

            return;
        }

        // Add the default option
        const defaultOption = document.createElement("option");

        defaultOption.value = "";
        defaultOption.textContent = "Select a monitoring report";

        select.appendChild(defaultOption);

        // Add each report to the dropdown
        reports.forEach(filename => {

            const option = document.createElement("option");

            option.value = filename;
            option.textContent = filename;

            select.appendChild(option);

        });

    } catch (error) {

        select.innerHTML = "";

        const option = document.createElement("option");

        option.value = "";
        option.textContent = "Error loading reports";

        select.appendChild(option);

        console.error(error);

    }

}


// =====================================
// VIEW SELECTED REPORT
// =====================================

async function viewReport() {

    const select = document.getElementById("report-select");

    const container = document.getElementById("report-container");

    const filename = select.value;

    if (!filename) {

        container.textContent = "Please select a report first.";

        return;
    }

    container.textContent = "Loading report...";

    try {

        // Request the selected report from Flask
        const response = await fetch(
            "/reports/" + encodeURIComponent(filename)
        );

        if (!response.ok) {
            throw new Error("Unable to open the selected report");
        }

        const reportContent = await response.text();

        // Display report contents safely as plain text
        const pre = document.createElement("pre");

        pre.textContent = reportContent;

        container.innerHTML = "";

        container.appendChild(pre);

    } catch (error) {

        container.textContent = "Report error: " + error.message;

    }

}


// =====================================
// AUTOMATIC DASHBOARD REFRESH
// =====================================

// Load information when the page opens
loadServers();

loadReports();

// Refresh server information every 30 seconds
setInterval(loadServers, 30000);
