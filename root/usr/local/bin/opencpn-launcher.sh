#!/usr/bin/env bash
# Keeps OpenCPN running. Stop it with 'docker compose down'.
# OPENCPN_ARGS (for example "-s" for safe mode) is passed on.
# Fixed user name: o-charts includes $USER in its system identity
export USER=abc
/usr/local/bin/window-watchdog.sh &
while true; do
  # A stale lock or IPC socket from a previous container makes OpenCPN think another
  # instance is running ("existing instance ... too busy"): in a new container OpenCPN
  # often gets the same pid. Remove them when no OpenCPN is running.
  pgrep -x opencpn >/dev/null || rm -f /config/.opencpn/_OpenCPN_SILock /config/.opencpn/opencpn-ipc
  # OPENCPN_DEBUG=1 in .env: OpenCPN runs under gdb and a crash writes a backtrace to
  # /config/.opencpn/crashlog.txt. Without it only the time and exit code are logged.
  if [ "${OPENCPN_DEBUG:-0}" = 1 ] && command -v gdb >/dev/null; then
    # shellcheck disable=SC2086
    gdb -q -batch -ex run -ex "echo \n--- backtrace ---\n" -ex "thread apply all bt 25" \
      --args opencpn ${OPENCPN_ARGS:-} >/tmp/opencpn-gdb.txt 2>&1
    CODE=$?
    # Only a real crash counts; stopping (SIGTERM, docker stop) does not
    if grep -q -E "received signal SIG(SEGV|ABRT|BUS|FPE|ILL)" /tmp/opencpn-gdb.txt; then CODE=139; else CODE=0; fi
  else
    # shellcheck disable=SC2086
    opencpn ${OPENCPN_ARGS:-}
    CODE=$?
  fi
  # 143 = SIGTERM (stop/restart): not a crash
  if [ "$CODE" -ge 128 ] && [ "$CODE" -ne 143 ]; then
    {
      echo "=== $(date '+%F %T') OpenCPN stopped with code $CODE (signal $((CODE-128))) ==="
      tail -n 30 /config/.opencpn/opencpn.log
      [ -f /tmp/opencpn-gdb.txt ] && sed -n '/received signal/,$p' /tmp/opencpn-gdb.txt | head -n 400
      echo
    } >> /config/.opencpn/crashlog.txt
  fi
  rm -f /tmp/opencpn-gdb.txt
  sleep 2
done
