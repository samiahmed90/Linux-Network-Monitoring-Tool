
# Import Flask tools needed to build the web dashboard
from flask import Flask, render_template, jsonify, send_from_directory, abort

# subprocess allows Python to execute external commands, such as SSH
import subprocess

# os provides functions for working with folders and files
import os


# Create the Flask application
app = Flask(__name__)


# =====================================
# REMOTE SERVER CONFIGURATION
# =====================================

# Username used to connect to remote Linux servers through SSH
SSH_USER = "samiahmed90"

# Store the names and IP addresses of the remote servers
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

# This function collects system information from one remote server
def collect_server_info(server):

    # Get the IP address from the server dictionary
    ip = server["ip"]

    # Try to connect and collect information
    # If something goes wrong, the except sections handle the error
    try:

        # These Linux commands will execute on the remote server
        remote_command = """
        # Get the remote server's hostname
        HOSTNAME=$(hostname)

        # Get how long the server has been running
        UPTIME=$(uptime -p)

        # Get the number of available CPU cores
        CPU_CORES=$(nproc)

        # Get the 1-minute CPU load average
        CPU_LOAD=$(awk '{print $1}' /proc/loadavg)

        # Calculate memory usage percentage
        MEMORY_USAGE=$(awk '
        # Read the total amount of memory
        /MemTotal:/ {total=$2}

        # Read the amount of available memory
        /MemAvailable:/ {available=$2}

        # Calculate used memory as a percentage
        END {
            printf "%.0f", ((total-available)/total)*100
        }' /proc/meminfo)

        # Get the disk usage percentage for the root partition
        DISK_USAGE=$(df -P / | awk 'NR==2 {
            # Remove the percentage symbol
            gsub("%","",$5)

            # Display the disk usage number
            print $5
        }')

        # Send all collected information back in one line
        # The | symbol separates each value
        echo "$HOSTNAME|$UPTIME|$CPU_CORES|$CPU_LOAD|$MEMORY_USAGE|$DISK_USAGE"
        """

        # Use SSH to connect to the remote Linux server
        result = subprocess.run(

            # SSH command and connection settings
            [
                "ssh",

                # Do not ask for a password interactively
                "-o", "BatchMode=yes",

                # Stop trying to establish the connection after 5 seconds
                "-o", "ConnectTimeout=5",

                # Combine the SSH username and server IP address
                f"{SSH_USER}@{ip}",

                # Start Bash on the remote server and read commands from input
                "bash -s"
            ],

            # Send the Linux commands to the remote server
            input=remote_command,

            # Capture the output and error messages from SSH
            capture_output=True,

            # Return command output as normal text instead of bytes
            text=True,

            # Stop the command if it takes longer than 10 seconds
            timeout=10
        )

        # Check whether the SSH command completed successfully
        if result.returncode != 0:

            # Return an Offline status if the SSH connection failed
            return {
                "name": server["name"],
                "ip": ip,
                "status": "Offline",

                # Include the SSH error message if one is available
                "error": result.stderr.strip() or "SSH connection failed"
            }

        # Remove extra whitespace and separate the returned values
        # The | symbol is used to split the information into six parts
        values = result.stdout.strip().split("|")

        # Make sure the remote server returned all six expected values
        if len(values) != 6:

            # Raise an error if the response is incomplete or unexpected
            raise ValueError("Unexpected response from remote server")

        # Store each returned value in its own variable
        hostname, uptime, cpu_cores, cpu_load, memory, disk = values


        # =====================================
        # CHECK SERVER HEALTH
        # =====================================

        # Create an empty list to store health warnings
        warnings = []

        # Check whether disk usage is 80% or higher
        if int(disk) >= 80:
            warnings.append("High disk usage")

        # Check whether memory usage is 85% or higher
        if int(memory) >= 85:
            warnings.append("High memory usage")

        # Compare CPU load with the number of CPU cores
        if float(cpu_load) > int(cpu_cores):
            warnings.append("High CPU load")

        # If warnings exist, mark the server as Warning
        # Otherwise, mark the server as Healthy
        health = "Warning" if warnings else "Healthy"


        # Return the collected server information as a dictionary
        # Flask will later convert this information into JSON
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

            # Include any health warnings
            "warnings": warnings
        }


    # Handle cases where the SSH command takes too long
    except subprocess.TimeoutExpired:

        # Return an Offline status with a timeout message
        return {
            "name": server["name"],
            "ip": ip,
            "status": "Offline",
            "error": "SSH connection timed out"
        }


    # Handle other errors, such as invalid responses or operating system errors
    except (ValueError, IndexError, OSError) as error:

        # Return an Error status and the error description
        return {
            "name": server["name"],
            "ip": ip,
            "status": "Error",
            "error": str(error)
        }


# =====================================
# MAIN DASHBOARD
# =====================================

# When someone visits the main dashboard URL (/)
@app.route("/")
def dashboard():

    # Load and display the index.html webpage
    return render_template("index.html")


# =====================================
# SERVER MONITORING API
# =====================================

# Create an API endpoint that provides server monitoring information
@app.route("/api/servers")
def server_data():

    # Create an empty list to store the results
    results = []

    # Go through each server in the SERVERS list
    for server in SERVERS:

        # Collect information from the current server
        # Then add the result to the results list
        results.append(collect_server_info(server))

    # Convert the Python list into JSON
    # The dashboard's JavaScript can use this information
    return jsonify(results)


# =====================================
# REPORTS VIEWER
# =====================================

# Create an API endpoint that returns the available text reports
@app.route("/api/reports")
def list_reports():

    # Get the full path to the reports folder
    reports_folder = os.path.join(app.root_path, "reports")

    # Create an empty list to store report filenames
    reports = []

    # Check whether the reports folder exists
    if not os.path.isdir(reports_folder):

        # Return an empty JSON list if the folder does not exist
        return jsonify(reports)

    # Go through every file inside the reports folder
    for filename in os.listdir(reports_folder):

        # Only include files that end with .txt
        if filename.endswith(".txt"):
            reports.append(filename)

    # Sort report filenames in reverse order
    # Timestamped filenames will generally put the newest report first
    reports.sort(reverse=True)

    # Return the list of report filenames as JSON
    return jsonify(reports)


# =====================================
# DISPLAY AN INDIVIDUAL REPORT
# =====================================

# This route receives the report filename from the URL
@app.route("/reports/<filename>")
def view_report(filename):

    # Only allow filenames that start with system_report_
    # and end with .txt
    # Reject other filenames with a 404 error
    if not filename.startswith("system_report_") or not filename.endswith(".txt"):
        abort(404)

    # Get the full path to the reports folder
    reports_folder = os.path.join(app.root_path, "reports")

    # Send the requested report file to the browser
    return send_from_directory(reports_folder, filename)


# =====================================
# START FLASK APPLICATION
# =====================================

# Check whether this Python file is being run directly
if __name__ == "__main__":

    # Start the Flask web server
    app.run(

        # Allow access only from the local machine
        host="127.0.0.1",

        # Run the dashboard on port 5000
        port=5000,

        # Disable debug mode
        debug=False
    )
