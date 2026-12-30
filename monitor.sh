#!/usr/bin/env bash

APP_PIDS=$(pgrep -u agent-admin -f agent-app-linux-x86)

if [ -z "$APP_PIDS" ]; then
    echo "[FAIL] Agent is not running"
    exit 1
fi

echo "[OK] Agent is running"

PORT_STATUS=$(ss -Hltnp 'sport = :15034')

if [ -z "$PORT_STATUS" ];then
    echo "[FAIL] Port 15034 is not listening"
    exit 1
fi

echo "[OK] Port 15034 is listening"

# Extract agent PID
APP_PID=$(echo "$PORT_STATUS" | grep -oE 'pid=[0-9]+' | head -n 1 | awk -F '=' '{print $2}')

if ! grep -Fxq "$APP_PID" <<< "$APP_PIDS"; then
    echo "[FAIL] Port PID does not match agent process"
    exit 1
fi

# Check firewall status 
UFW_STATUS=$(sudo -n /usr/sbin/ufw status | grep '^Status:' | awk '{print $2}')

if [ "$UFW_STATUS" = "active" ]; then
	echo "[OK] Firewall is active"
elif [ "$UFW_STATUS" = "inactive" ]; then
	echo "[WARNING] Firewall is inactive"
else
	echo "[WARNING] Cannot determine firewall status"
fi

# Collect system resource usage

CPU_USAGE=$(top -bn2 -d 1 | grep 'Cpu(s)' | tail -n 1 | awk -F '[,[:space:]]+' '{printf "%.1f\n", 100 - $8}')

MEM_USAGE=$(free -m | grep '^Mem:' | awk '{printf "%.1f\n", ($2 - $7) / $2 * 100}')

DISK_USED=$(df -h / | tail -n 1 | awk '{print $5}' | tr -d '%')

echo "CPU: ${CPU_USAGE}% MEM: ${MEM_USAGE}% DISK_USED: ${DISK_USED}%"

# Check resource thresholds

if awk -v cpu="$CPU_USAGE" 'BEGIN {exit !(cpu > 20)}'; then
    echo "[WARNING] CPU usage exceeds 20%"
fi

if awk -v mem="$MEM_USAGE" 'BEGIN {exit !(mem > 10)}'; then
    echo "[WARNING] Memory usage exceeds 10%"
fi

if awk -v disk="$DISK_USED" 'BEGIN {exit !(disk > 80)}'; then
    echo "[WARNING] Disk usage exceeds 80%"
fi

TIMESTAMP=$(TZ=Asia/Seoul date '+%Y-%m-%d %H:%M:%S')

# Generate log message
LOG_MESSAGE="[$TIMESTAMP] PID:$APP_PID CPU:${CPU_USAGE}% MEM:${MEM_USAGE}% DISK_USED:${DISK_USED}%"


LOG_FILE="/var/log/agent-app/monitor.log"
MAX_SIZE=$((10 * 1024 * 1024))

# log rotation
if [ -f "$LOG_FILE" ]; then
	LOG_SIZE=$(stat -c '%s' "$LOG_FILE") || exit 1

	if (( LOG_SIZE + ${#LOG_MESSAGE} + 1 > MAX_SIZE )); then
		for i in {8..1}
		do 
			if [ -f "${LOG_FILE}.${i}" ]; then
				mv "${LOG_FILE}.${i}" "${LOG_FILE}.$((i+1))" || exit 1
			fi
		done

		mv "$LOG_FILE" "${LOG_FILE}.1" || exit 1
	fi
fi

# Write log
echo "$LOG_MESSAGE" | tee -a "$LOG_FILE"
