
from flask import Flask, render_template, jsonify, send_from_directory, abort
import subprocess
import os

app = Flask(__name__)

# Remote server configuration
SSH_USER = "samiahmed90"

SERVERS = [
    {
        "name": "Server01",
        "ip": "192.168.70.11"
    },
    {
        "name": "Server02",
        "ip": "192.168.70.12"
    }
]


# =====================================
# COLLECT REMOTE SERVER INFORMATION
# =====================================

def collect_server_info(server):

    ip = server["ip"]

    try:

        # Commands executed on the remote Linux server
        remote_command = """
        HOSTNAME=$(hostname)
        UPTIME=$(uptime -p)
        CPU_CORES=$(nproc)
        CPU_LOAD=$(awk '{print $1}' /proc/loadavg)

        MEMORY_USAGE=$(awk '
        /MemTotal:/ {total=$2}
        /MemAvailable:/ {available=$2}
        END {
            printf "%.0f", ((total-available)/total)*100
        }' /proc/meminfo)

        DISK_USAGE=$(df -P / | awk 'NR==2 {
            gsub("%","",$5)
            print $5
        }')

        echo "$HOSTNAME|$UPTIME|$CPU_CORES|$CPU_LOAD|$MEMORY_USAGE|$DISK_USAGE"
        """

        result = subprocess.run(
            [
                "ssh",
                "-o", "BatchMode=yes",
                "-o", "ConnectTimeout=5",
                f"{SSH_USER}@{ip}",
                "bash -s"
            ],
            input=remote_command,
            capture_output=True,
            text=True,
            timeout=10
        )

        if result.returncode != 0:

            return {
                "name": server["name"],
                "ip": ip,
                "status": "Offline",
                "error": result.stderr.strip() or "SSH connection failed"
            }

        # Separate the returned server information
        values = result.stdout.strip().split("|")

        if len(values) != 6:
            raise ValueError("Unexpected response from remote server")

        hostname, uptime, cpu_cores, cpu_load, memory, disk = values

        # Check server health
        warnings = []

        if int(disk) >= 80:
            warnings.append("High disk usage")

        if int(memory) >= 85:
            warnings.append("High memory usage")

        if float(cpu_load) > int(cpu_cores):
            warnings.append("High CPU load")

        health = "Warning" if warnings else "Healthy"

        return {
            "name": server["name"],
            "ip": ip,
            "status": "Online",
            "hostname": hostname,
            "uptime": uptime,
            "cpu_cores": cpu_cores,
            "cpu_load": cpu_load,
            "memory_usage": memory,
            "disk_usage": disk,
            "health": health,
            "warnings": warnings
        }

    except subprocess.TimeoutExpired:

        return {
            "name": server["name"],
            "ip": ip,
            "status": "Offline",
            "error": "SSH connection timed out"
        }

    except (ValueError, IndexError, OSError) as error:

        return {
            "name": server["name"],
            "ip": ip,
            "status": "Error",
            "error": str(error)
        }


# =====================================
# MAIN DASHBOARD
# =====================================

@app.route("/")
def dashboard():

    return render_template("index.html")


# =====================================
# SERVER MONITORING API
# =====================================

@app.route("/api/servers")
def server_data():

    results = []

    for server in SERVERS:
        results.append(collect_server_info(server))

    return jsonify(results)


# =====================================
# REPORTS VIEWER
# =====================================

@app.route("/api/reports")
def list_reports():

    reports_folder = os.path.join(app.root_path, "reports")

    reports = []

    if not os.path.isdir(reports_folder):
        return jsonify(reports)

    for filename in os.listdir(reports_folder):

        if filename.endswith(".txt"):
            reports.append(filename)

    reports.sort(reverse=True)

    return jsonify(reports)


# Display an individual report
@app.route("/reports/<filename>")
def view_report(filename):

    # Only allow text report filenames
    if not filename.startswith("system_report_") or not filename.endswith(".txt"):
        abort(404)

    reports_folder = os.path.join(app.root_path, "reports")

    return send_from_directory(reports_folder, filename)


# =====================================
# START FLASK APPLICATION
# =====================================

if __name__ == "__main__":

    app.run(
        host="127.0.0.1",
        port=5000,
        debug=False
    )
