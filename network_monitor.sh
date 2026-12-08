
#!/bin/bash

# =====================================================
# PROJECT: Bash-Based Network Monitoring and Remote
# System Administration Tool
#
# This script runs on the Administration-VM.
# It monitors Server01 and Server02 using SSH.
# =====================================================


# =====================================================
# CONFIGURATION
# =====================================================

# Linux username used to connect to remote servers
SSH_USER="samiahmed90"

# Array containing the IP addresses of both servers
SERVERS=("192.168.70.11" "192.168.70.12")

# Array containing the names of both servers
# SERVERS[0] matches SERVER_NAMES[0]
# SERVERS[1] matches SERVER_NAMES[1]
SERVER_NAMES=("Server01" "Server02")

# Name of the folder where monitoring reports will be saved
REPORT_DIR="reports"

# Create the reports folder if it does not already exist
mkdir -p "$REPORT_DIR"


# =====================================================
# FUNCTION 1: DISPLAY MAIN MENU
# =====================================================

display_menu() {

    # Clear the terminal screen
    clear

    # Display the program title
    echo "================================================"
    echo "       BASH NETWORK MONITORING TOOL"
    echo "         REMOTE SYSTEM ADMINISTRATION"
    echo "================================================"

    echo ""

    # Display the available menu options
    echo "1. Check All Servers"
    echo "2. Check Individual Server"
    echo "3. Collect System Information"
    echo "4. Check Server Health"
    echo "5. View Previous Reports"
    echo "6. Generate Monitoring Report"
    echo "7. Remote Command Execution"
    echo "8. Exit"

    echo ""
    echo "================================================"

}


# =====================================================
# FUNCTION 2: CHECK SERVER CONNECTIVITY
# =====================================================

check_server() {

    # Store the first argument passed to this function
    # Example: check_server "192.168.70.11"
    SERVER="$1"

    echo ""
    echo "Checking server: $SERVER"

    # Send one ping packet to the server
    # -c 1 means send only one packet
    # -W 2 means wait up to 2 seconds
    # /dev/null hides normal and error output
    if ping -c 1 -W 2 "$SERVER" > /dev/null 2>&1
    then

        # This runs if the ping command succeeds
        echo "Network Status: ONLINE"

        # Return status 0 means success
        return 0

    else

        # This runs if the ping command fails
        echo "Network Status: OFFLINE"

        # Return status 1 means failure
        return 1

    fi

}


# =====================================================
# FUNCTION 3: SELECT INDIVIDUAL SERVER
# =====================================================

select_server() {

    # Display the server selection menu
    echo ""
    echo "========================================"
    echo "SELECT A REMOTE SERVER"
    echo "========================================"

    echo "1. Server01 (192.168.70.11)"
    echo "2. Server02 (192.168.70.12)"
    echo "3. Return to Main Menu"

    echo ""

    # Ask the user to enter a selection
    # -r prevents backslashes from being treated specially
    read -r -p "Enter your choice: " SERVER_CHOICE

    # Check which option the user selected
    case "$SERVER_CHOICE" in

        1)

            # Select the first server IP from the array
            SELECTED_SERVER="${SERVERS[0]}"

            # Select the first server name
            SELECTED_NAME="${SERVER_NAMES[0]}"

            # Return 0 to indicate successful selection
            return 0
            ;;

        2)

            # Select the second server IP
            SELECTED_SERVER="${SERVERS[1]}"

            # Select the second server name
            SELECTED_NAME="${SERVER_NAMES[1]}"

            # Return 0 to indicate successful selection
            return 0
            ;;

        3)

            # Return 1 to indicate the user wants to go back
            return 1
            ;;

        *)

            # Handle any invalid selection
            echo "Invalid selection."

            return 1
            ;;

    esac

}


# =====================================================
# FUNCTION 4: COLLECT REMOTE SYSTEM INFORMATION
# =====================================================

collect_system_info() {

    # First argument: IP address of the remote server
    SERVER="$1"

    # Second argument: type of information to collect
    # Possible values: info, health, or full
    MODE="$2"

    # Check network connectivity before attempting SSH
    # The ! symbol reverses the result of check_server
    if ! check_server "$SERVER"
    then

        # Stop this function if the server is unreachable
        return 1

    fi

    echo ""
    echo "Connecting through SSH..."

    # Connect to the remote Linux server using SSH
    if ssh -o BatchMode=yes -o ConnectTimeout=5 \
        "$SSH_USER@$SERVER" "bash -s $MODE" <<'REMOTE'

# =====================================================
# COMMANDS BELOW RUN ON THE REMOTE SERVER
# =====================================================

# Store the mode passed to the remote Bash process
MODE="$1"


# -----------------------------------------------------
# COLLECT BASIC SYSTEM INFORMATION
# -----------------------------------------------------

# Retrieve the remote server's hostname
HOSTNAME=$(hostname)

# Retrieve the IPv4 address of the project network interface
# enp0s8 is the internal network interface
# awk prints the fourth field, which contains the IP address
PROJECT_IP=$(ip -4 -o addr show enp0s8 | awk '{print $4}')

# Retrieve how long the server has been running
UPTIME=$(uptime -p)

# Retrieve the number of available CPU cores
CPU_CORES=$(nproc)

# Retrieve the one-minute CPU load average
# awk prints the first field from /proc/loadavg
CPU_LOAD=$(awk '{print $1}' /proc/loadavg)


# -----------------------------------------------------
# CALCULATE MEMORY USAGE PERCENTAGE
# -----------------------------------------------------

MEMORY_USAGE=$(awk '

# Read the total physical memory
/MemTotal:/ {total=$2}

# Read the memory available for use
/MemAvailable:/ {available=$2}

# Calculate the percentage of memory being used
END {

    # Make sure total memory is greater than zero
    if (total > 0)

        # Calculate used memory and print a rounded percentage
        printf "%.0f", ((total-available)/total)*100

}' /proc/meminfo)


# -----------------------------------------------------
# CALCULATE ROOT DISK USAGE PERCENTAGE
# -----------------------------------------------------

# Check disk usage for the root filesystem
DISK_USAGE=$(df -P / | awk 'NR==2 {

    # Remove the percentage symbol from the fifth field
    gsub("%","",$5)

    # Print the disk usage number
    print $5

}')


# =====================================================
# HEALTH MONITORING
# =====================================================

# Run this section for health mode or full mode
if [ "$MODE" = "health" ] || [ "$MODE" = "full" ]
then

    echo ""
    echo "SERVER HEALTH INFORMATION"
    echo "----------------------------------------"

    # Display CPU, memory, and disk information
    echo "CPU Load Average: $CPU_LOAD"
    echo "CPU Cores: $CPU_CORES"
    echo "Memory Usage: ${MEMORY_USAGE}%"
    echo "Disk Usage: ${DISK_USAGE}%"

    # Start with no warnings
    # 0 means no warning has been detected
    WARNING=0


    # Check whether disk usage is 80% or higher
    if [ "$DISK_USAGE" -ge 80 ]
    then

        echo "WARNING: Disk usage is above 80%"

        # Change WARNING to 1 because an issue was detected
        WARNING=1

    fi


    # Check whether memory usage is 85% or higher
    if [ "$MEMORY_USAGE" -ge 85 ]
    then

        echo "WARNING: Memory usage is above 85%"

        # Record the memory warning
        WARNING=1

    fi


    # Compare CPU load average with the number of CPU cores
    # -v passes the shell values into AWK
    # Exit successfully if load is greater than cores
    if awk -v load="$CPU_LOAD" -v cores="$CPU_CORES" \
        'BEGIN {exit !(load > cores)}'
    then

        echo "WARNING: CPU load exceeds CPU core count"

        # Record the CPU warning
        WARNING=1

    fi


    # Check whether any health warnings were detected
    if [ "$WARNING" -eq 0 ]
    then

        # No warnings were detected
        echo "Health Status: HEALTHY"

    else

        # At least one warning was detected
        echo "Health Status: WARNING"

    fi

fi


# =====================================================
# DETAILED SYSTEM INFORMATION
# =====================================================

# Run this section for info mode or full mode
if [ "$MODE" = "info" ] || [ "$MODE" = "full" ]
then

    echo ""
    echo "REMOTE SYSTEM INFORMATION"
    echo "----------------------------------------"

    # Display the collected server information
    echo "Hostname: $HOSTNAME"
    echo "Project Network IP: $PROJECT_IP"
    echo "Uptime: $UPTIME"
    echo "CPU Cores: $CPU_CORES"

    echo ""

    # Display detailed memory information
    # free -h uses human-readable units such as MB and GB
    echo "Memory Information:"
    free -h

    echo ""

    # Display detailed root disk information
    # -h displays sizes in human-readable units
    echo "Disk Information:"
    df -h /

fi

# =====================================================
# END OF REMOTE COMMANDS
# =====================================================

REMOTE
    then

        # This runs if the SSH command succeeds
        echo ""
        echo "SSH Status: CONNECTION SUCCESSFUL"

        return 0

    else

        # This runs if the SSH command fails
        echo ""
        echo "SSH Status: CONNECTION FAILED"

        return 1

    fi

}


# =====================================================
# FUNCTION 5: CHECK ALL SERVERS
# =====================================================

check_all_servers() {

    # Initialize server counters
    ONLINE_COUNT=0
    OFFLINE_COUNT=0

    echo ""
    echo "CHECKING ALL REMOTE SERVERS"

    # Loop through every IP address in the SERVERS array
    for SERVER in "${SERVERS[@]}"
    do

        echo ""
        echo "----------------------------------------"

        # Check whether the current server is reachable
        if check_server "$SERVER"
        then

            # Increase online counter by one
            ((ONLINE_COUNT++))

        else

            # Increase offline counter by one
            ((OFFLINE_COUNT++))

        fi

    done

    # Display the final monitoring summary
    echo ""
    echo "========================================"
    echo "MONITORING SUMMARY"
    echo "========================================"

    # ${#SERVERS[@]} calculates the number of servers in the array
    echo "Total Servers: ${#SERVERS[@]}"
    echo "Online Servers: $ONLINE_COUNT"
    echo "Offline Servers: $OFFLINE_COUNT"

}


# =====================================================
# FUNCTION 6: VIEW PREVIOUS REPORTS
# =====================================================

view_reports() {

    echo ""
    echo "========================================"
    echo "PREVIOUS MONITORING REPORTS"
    echo "========================================"

    # Enable nullglob so unmatched *.txt patterns
    # become an empty array instead of literal text
    shopt -s nullglob

    # Store all text report file paths in an array
    REPORTS=("$REPORT_DIR"/*.txt)

    # Turn nullglob back off
    shopt -u nullglob

    # Check whether the reports array is empty
    if [ "${#REPORTS[@]}" -eq 0 ]
    then

        echo "No reports found."

        # Leave the function if there are no reports
        return

    fi

    # Display the name of each report
    for REPORT in "${REPORTS[@]}"
    do

        # basename displays the filename without its folder path
        echo "$(basename "$REPORT")"

    done

    echo ""

    # Ask whether the user wants to display the latest report
    read -r -p "View the latest report? (y/n): " ANSWER

    # Check whether the answer is y or Y
    if [[ "$ANSWER" =~ ^[Yy]$ ]]
    then

        # Find the newest report using its modification time
        # ls -t sorts files from newest to oldest
        # head -n 1 selects the first filename
        LATEST_REPORT=$(ls -t "$REPORT_DIR"/*.txt | head -n 1)

        echo ""
        echo "Displaying: $(basename "$LATEST_REPORT")"
        echo ""

        # Display the contents of the latest report
        cat "$LATEST_REPORT"

    fi

}


# =====================================================
# FUNCTION 7: GENERATE MONITORING REPORT
# =====================================================

generate_report() {

    # Create a report filename using the current date and time
    # %Y%m%d_%H%M%S creates a timestamp
    REPORT_FILE="$REPORT_DIR/system_report_$(date +%Y%m%d_%H%M%S).txt"

    # Group the following commands so their output can be saved
    {

        echo "================================================"
        echo "       NETWORK MONITORING REPORT"
        echo "================================================"

        # Display the date and time when the report is generated
        echo "Report Date: $(date)"

        # Initialize report counters
        ONLINE_COUNT=0
        OFFLINE_COUNT=0
        SSH_FAILURE_COUNT=0

        # Loop through both remote server IP addresses
        for SERVER in "${SERVERS[@]}"
        do

            echo ""
            echo "================================================"
            echo "Checking server: $SERVER"
            echo "================================================"

            # Collect full system information from the server
            if collect_system_info "$SERVER" "full"
            then

                # Count the server as online if collection succeeds
                ((ONLINE_COUNT++))

            else

                # Count the server as offline if collection fails
                ((OFFLINE_COUNT++))

                # Check if ping works even though SSH failed
                # This helps identify possible SSH connection failures
                if ping -c 1 -W 2 "$SERVER" > /dev/null 2>&1
                then

                    # Increase SSH failure counter
                    ((SSH_FAILURE_COUNT++))

                fi

            fi

        done

        # Display the final monitoring summary
        echo ""
        echo "================================================"
        echo "MONITORING SUMMARY"
        echo "================================================"

        echo "Total Servers: ${#SERVERS[@]}"
        echo "Online Servers: $ONLINE_COUNT"
        echo "Offline Servers: $OFFLINE_COUNT"
        echo "SSH Failures: $SSH_FAILURE_COUNT"

        echo ""
        echo "REPORT GENERATION COMPLETED"

    # Redirect errors and normal output into tee
    # tee displays the report in the terminal and saves it to a file
    } 2>&1 | tee "$REPORT_FILE"

    # Display the location of the generated report
    echo ""
    echo "Report saved to: $REPORT_FILE"

}


# =====================================================
# FUNCTION 8: REMOTE COMMAND EXECUTION
# =====================================================

remote_administration() {

    # Keep displaying the remote administration menu
    # until the user chooses to return to the main menu
    while true
    do

        echo ""
        echo "========================================"
        echo "       REMOTE ADMINISTRATION"
        echo "========================================"

        echo "1. Open Interactive SSH Terminal"
        echo "2. Execute a Single Linux Command"
        echo "3. Return to Main Menu"

        echo ""

        # Ask the user to select a remote administration option
        read -r -p "Enter your choice: " REMOTE_CHOICE

        # Decide what action to perform
        case "$REMOTE_CHOICE" in

            # -----------------------------------------
            # OPTION 1: OPEN INTERACTIVE SSH TERMINAL
            # -----------------------------------------

            1)

                # Ask the user to select a server
                if select_server
                then

                    # Check that the selected server is reachable
                    if check_server "$SELECTED_SERVER"
                    then

                        echo ""
                        echo "Opening SSH terminal to $SELECTED_NAME..."
                        echo "Type 'exit' to return to the menu."
                        echo ""

                        # Open an interactive SSH session
                        # -t forces a terminal allocation
                        ssh -t -o BatchMode=yes -o ConnectTimeout=5 \
                            "$SSH_USER@$SELECTED_SERVER"

                        echo ""
                        echo "Remote SSH session ended."

                    fi

                fi

                ;;


            # -----------------------------------------
            # OPTION 2: EXECUTE A SINGLE LINUX COMMAND
            # -----------------------------------------

            2)

                # Ask the user to select a server
                if select_server
                then

                    # Check network connectivity
                    if check_server "$SELECTED_SERVER"
                    then

                        echo ""

                        # Ask the user to enter a Linux command
                        read -r -p "Enter Linux command: " REMOTE_COMMAND

                        # Check that the user entered something
                        if [ -n "$REMOTE_COMMAND" ]
                        then

                            echo ""
                            echo "Executing command on $SELECTED_NAME..."
                            echo ""

                            # Execute the entered command through SSH
                            ssh -t -o BatchMode=yes -o ConnectTimeout=5 \
                                "$SSH_USER@$SELECTED_SERVER" "$REMOTE_COMMAND"

                            echo ""
                            echo "Remote command execution finished."

                        else

                            # Handle an empty command
                            echo "No command entered."

                        fi

                    fi

                fi

                ;;


            # -----------------------------------------
            # OPTION 3: RETURN TO MAIN MENU
            # -----------------------------------------

            3)

                # break exits the current while loop
                break
                ;;


            # -----------------------------------------
            # INVALID SELECTION
            # -----------------------------------------

            *)

                echo "Invalid choice. Please try again."
                ;;

        esac

    done

}


# =====================================================
# MAIN PROGRAM: INTERACTIVE MENU
# =====================================================

# Keep the main menu running until the user exits
while true
do

    # Display the main menu
    display_menu

    # Ask the user to enter an option from 1 to 8
    read -r -p "Enter your choice (1-8): " CHOICE

    # Decide which function to execute
    # based on the user's selection
    case "$CHOICE" in

        # ---------------------------------------------
        # OPTION 1: CHECK ALL SERVERS
        # ---------------------------------------------

        1)

            # Check connectivity to both servers
            check_all_servers
            ;;


        # ---------------------------------------------
        # OPTION 2: CHECK INDIVIDUAL SERVER
        # ---------------------------------------------

        2)

            # Ask the user to select a server
            if select_server
            then

                # Check connectivity to the selected server
                check_server "$SELECTED_SERVER"

            fi

            ;;


        # ---------------------------------------------
        # OPTION 3: COLLECT SYSTEM INFORMATION
        # ---------------------------------------------

        3)

            # Ask the user to select a server
            if select_server
            then

                # Pass two arguments to the function:
                # First argument = selected server IP
                # Second argument = info mode
                collect_system_info "$SELECTED_SERVER" "info"

            fi

            ;;


        # ---------------------------------------------
        # OPTION 4: CHECK SERVER HEALTH
        # ---------------------------------------------

        4)

            # Ask the user to select a server
            if select_server
            then

                # First argument = selected server IP
                # Second argument = health mode
                collect_system_info "$SELECTED_SERVER" "health"

            fi

            ;;


        # ---------------------------------------------
        # OPTION 5: VIEW PREVIOUS REPORTS
        # ---------------------------------------------

        5)

            # Display previously generated text reports
            view_reports
            ;;


        # ---------------------------------------------
        # OPTION 6: GENERATE MONITORING REPORT
        # ---------------------------------------------

        6)

            # Collect information from both servers
            # and save it in a timestamped report
            generate_report
            ;;


        # ---------------------------------------------
        # OPTION 7: REMOTE COMMAND EXECUTION
        # ---------------------------------------------

        7)

            # Open the remote administration submenu
            remote_administration
            ;;


        # ---------------------------------------------
        # OPTION 8: EXIT PROGRAM
        # ---------------------------------------------

        8)

            echo ""
            echo "Thank you for using the monitoring tool."
            echo "Exiting program..."

            # Exit the entire Bash script successfully
            exit 0

            ;;


        # ---------------------------------------------
        # INVALID MAIN MENU SELECTION
        # ---------------------------------------------

        *)

            echo ""
            echo "Invalid choice. Please select 1-8."

            ;;

    esac

    # Pause and wait for the user before showing the menu again
    read -r -p "Press Enter to return to the main menu..."

done
