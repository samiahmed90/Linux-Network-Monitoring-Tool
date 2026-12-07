
#!/bin/bash

# =====================================================
# Bash-Based Network Monitoring and Remote
# System Administration Tool
#
# Central Management VM: Administration-VM
# =====================================================


# =====================================================
# CONFIGURATION
# =====================================================

SSH_USER="samiahmed90"

SERVERS=("192.168.70.11" "192.168.70.12")

SERVER_NAMES=("Server01" "Server02")

REPORT_DIR="reports"

mkdir -p "$REPORT_DIR"


# =====================================================
# FUNCTION 1: DISPLAY MAIN MENU
# =====================================================

display_menu() {

    clear

    echo "================================================"
    echo "       BASH NETWORK MONITORING TOOL"
    echo "         REMOTE SYSTEM ADMINISTRATION"
    echo "================================================"

    echo ""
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

    SERVER="$1"

    echo ""
    echo "Checking server: $SERVER"

    if ping -c 1 -W 2 "$SERVER" > /dev/null 2>&1
    then

        echo "Network Status: ONLINE"
        return 0

    else

        echo "Network Status: OFFLINE"
        return 1

    fi

}


# =====================================================
# FUNCTION 3: SELECT INDIVIDUAL SERVER
# =====================================================

select_server() {

    echo ""
    echo "========================================"
    echo "SELECT A REMOTE SERVER"
    echo "========================================"

    echo "1. Server01 (192.168.70.11)"
    echo "2. Server02 (192.168.70.12)"
    echo "3. Return to Main Menu"

    echo ""

    read -r -p "Enter your choice: " SERVER_CHOICE

    case "$SERVER_CHOICE" in

        1)

            SELECTED_SERVER="${SERVERS[0]}"
            SELECTED_NAME="${SERVER_NAMES[0]}"
            return 0
            ;;

        2)

            SELECTED_SERVER="${SERVERS[1]}"
            SELECTED_NAME="${SERVER_NAMES[1]}"
            return 0
            ;;

        3)

            return 1
            ;;

        *)

            echo "Invalid selection."
            return 1
            ;;

    esac

}


# =====================================================
# FUNCTION 4: COLLECT REMOTE SYSTEM INFORMATION
# =====================================================

collect_system_info() {

    SERVER="$1"
    MODE="$2"

    # Check network connectivity first

    if ! check_server "$SERVER"
    then
        return 1
    fi

    echo ""
    echo "Connecting through SSH..."

    # Execute commands on the remote server

    if ssh -o BatchMode=yes -o ConnectTimeout=5 \
        "$SSH_USER@$SERVER" "bash -s $MODE" <<'REMOTE'

MODE="$1"

# Collect basic system information

HOSTNAME=$(hostname)

PROJECT_IP=$(ip -4 -o addr show enp0s8 | awk '{print $4}')

UPTIME=$(uptime -p)

CPU_CORES=$(nproc)

CPU_LOAD=$(awk '{print $1}' /proc/loadavg)

# Calculate memory usage percentage

MEMORY_USAGE=$(awk '
/MemTotal:/ {total=$2}
/MemAvailable:/ {available=$2}
END {
    if (total > 0)
        printf "%.0f", ((total-available)/total)*100
}' /proc/meminfo)

# Calculate root disk usage percentage

DISK_USAGE=$(df -P / | awk 'NR==2 {
    gsub("%","",$5)
    print $5
}')


# -----------------------------------------
# HEALTH MONITORING
# -----------------------------------------

if [ "$MODE" = "health" ] || [ "$MODE" = "full" ]
then

    echo ""
    echo "SERVER HEALTH INFORMATION"
    echo "----------------------------------------"

    echo "CPU Load Average: $CPU_LOAD"
    echo "CPU Cores: $CPU_CORES"
    echo "Memory Usage: ${MEMORY_USAGE}%"
    echo "Disk Usage: ${DISK_USAGE}%"

    WARNING=0

    if [ "$DISK_USAGE" -ge 80 ]
    then
        echo "WARNING: Disk usage is above 80%"
        WARNING=1
    fi

    if [ "$MEMORY_USAGE" -ge 85 ]
    then
        echo "WARNING: Memory usage is above 85%"
        WARNING=1
    fi

    if awk -v load="$CPU_LOAD" -v cores="$CPU_CORES" \
        'BEGIN {exit !(load > cores)}'
    then
        echo "WARNING: CPU load exceeds CPU core count"
        WARNING=1
    fi

    if [ "$WARNING" -eq 0 ]
    then
        echo "Health Status: HEALTHY"
    else
        echo "Health Status: WARNING"
    fi

fi


# -----------------------------------------
# DETAILED SYSTEM INFORMATION
# -----------------------------------------

if [ "$MODE" = "info" ] || [ "$MODE" = "full" ]
then

    echo ""
    echo "REMOTE SYSTEM INFORMATION"
    echo "----------------------------------------"

    echo "Hostname: $HOSTNAME"
    echo "Project Network IP: $PROJECT_IP"
    echo "Uptime: $UPTIME"
    echo "CPU Cores: $CPU_CORES"

    echo ""
    echo "Memory Information:"
    free -h

    echo ""
    echo "Disk Information:"
    df -h /

fi

REMOTE
    then

        echo ""
        echo "SSH Status: CONNECTION SUCCESSFUL"
        return 0

    else

        echo ""
        echo "SSH Status: CONNECTION FAILED"
        return 1

    fi

}


# =====================================================
# FUNCTION 5: CHECK ALL SERVERS
# =====================================================

check_all_servers() {

    ONLINE_COUNT=0
    OFFLINE_COUNT=0

    echo ""
    echo "CHECKING ALL REMOTE SERVERS"

    for SERVER in "${SERVERS[@]}"
    do

        echo ""
        echo "----------------------------------------"

        if check_server "$SERVER"
        then
            ((ONLINE_COUNT++))
        else
            ((OFFLINE_COUNT++))
        fi

    done

    echo ""
    echo "========================================"
    echo "MONITORING SUMMARY"
    echo "========================================"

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

    shopt -s nullglob

    REPORTS=("$REPORT_DIR"/*.txt)

    shopt -u nullglob

    if [ "${#REPORTS[@]}" -eq 0 ]
    then

        echo "No reports found."
        return

    fi

    for REPORT in "${REPORTS[@]}"
    do

        echo "$(basename "$REPORT")"

    done

    echo ""

    read -r -p "View the latest report? (y/n): " ANSWER

    if [[ "$ANSWER" =~ ^[Yy]$ ]]
    then

        LATEST_REPORT=$(ls -t "$REPORT_DIR"/*.txt | head -n 1)

        echo ""
        echo "Displaying: $(basename "$LATEST_REPORT")"
        echo ""

        cat "$LATEST_REPORT"

    fi

}


# =====================================================
# FUNCTION 7: GENERATE MONITORING REPORT
# =====================================================

generate_report() {

    REPORT_FILE="$REPORT_DIR/system_report_$(date +%Y%m%d_%H%M%S).txt"

    {

        echo "================================================"
        echo "       NETWORK MONITORING REPORT"
        echo "================================================"

        echo "Report Date: $(date)"

        ONLINE_COUNT=0
        OFFLINE_COUNT=0
        SSH_FAILURE_COUNT=0

        for SERVER in "${SERVERS[@]}"
        do

            echo ""
            echo "================================================"
            echo "Checking server: $SERVER"
            echo "================================================"

            if collect_system_info "$SERVER" "full"
            then
                ((ONLINE_COUNT++))
            else
                ((OFFLINE_COUNT++))

                if ping -c 1 -W 2 "$SERVER" > /dev/null 2>&1
                then
                    ((SSH_FAILURE_COUNT++))
                fi
            fi

        done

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

    } 2>&1 | tee "$REPORT_FILE"

    echo ""
    echo "Report saved to: $REPORT_FILE"

}


# =====================================================
# FUNCTION 8: REMOTE COMMAND EXECUTION
# =====================================================

remote_administration() {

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

        read -r -p "Enter your choice: " REMOTE_CHOICE

        case "$REMOTE_CHOICE" in

            1)

                if select_server
                then

                    if check_server "$SELECTED_SERVER"
                    then

                        echo ""
                        echo "Opening SSH terminal to $SELECTED_NAME..."
                        echo "Type 'exit' to return to the menu."
                        echo ""

                        ssh -t -o BatchMode=yes -o ConnectTimeout=5 \
                            "$SSH_USER@$SELECTED_SERVER"

                        echo ""
                        echo "Remote SSH session ended."

                    fi

                fi

                ;;

            2)

                if select_server
                then

                    if check_server "$SELECTED_SERVER"
                    then

                        echo ""

                        read -r -p "Enter Linux command: " REMOTE_COMMAND

                        if [ -n "$REMOTE_COMMAND" ]
                        then

                            echo ""
                            echo "Executing command on $SELECTED_NAME..."
                            echo ""

                            ssh -t -o BatchMode=yes -o ConnectTimeout=5 \
                                "$SSH_USER@$SELECTED_SERVER" "$REMOTE_COMMAND"

                            echo ""
                            echo "Remote command execution finished."

                        else

                            echo "No command entered."

                        fi

                    fi

                fi

                ;;

            3)

                break
                ;;

            *)

                echo "Invalid choice. Please try again."
                ;;

        esac

    done

}


# =====================================================
# MAIN PROGRAM: INTERACTIVE MENU
# =====================================================

while true
do

    display_menu

    read -r -p "Enter your choice (1-8): " CHOICE

    case "$CHOICE" in

        1)

            check_all_servers
            ;;

        2)

            if select_server
            then
                check_server "$SELECTED_SERVER"
            fi

            ;;

        3)

            if select_server
            then
                collect_system_info "$SELECTED_SERVER" "info"
            fi

            ;;

        4)

            if select_server
            then
                collect_system_info "$SELECTED_SERVER" "health"
            fi

            ;;

        5)

            view_reports
            ;;

        6)

            generate_report
            ;;

        7)

            remote_administration
            ;;

        8)

            echo ""
            echo "Thank you for using the monitoring tool."
            echo "Exiting program..."
            exit 0

            ;;

        *)

            echo ""
            echo "Invalid choice. Please select 1-8."

            ;;

    esac

    echo ""
    read -r -p "Press Enter to return to the main menu..."

done
