#!/bin/bash
# Send haptic events to the Haptic Master bridge, and diagnose the chain when
# nothing buzzes.
#
#   ./haptic-test.sh                  cycle through every pattern
#   ./haptic-test.sh single sos       send only these
#   ./haptic-test.sh --list           list known patterns
#   ./haptic-test.sh --check          diagnose without sending anything
#
# The chain is:  this script -> app on :3000 -> CGEvent Hyper+U
#                -> Logi Options+ Smart Action -> mouse motor
# --check tells you how far down that chain things actually get.

set -uo pipefail

HOST=127.0.0.1
PORT=3000
DELAY=${DELAY:-1.5}

# The app refuses http(s) origins (that is the anti-CSRF gate in WebServer.swift).
# An extension-style origin is what the real extension sends.
ORIGIN="chrome-extension://haptic-test"

# Every pattern HapticEngine.swift implements. The app UI and the browser
# extension only expose the first five; the rest are reachable only from here.
PATTERNS=(single double pulse heartbeat triple gallop long sos engine_start blaster)

say() { printf '%s\n' "$*"; }

send() {
    local pattern=$1 code
    code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 \
        -H "Origin: $ORIGIN" \
        -H 'Content-Type: application/json' \
        -d "{\"channel\":1,\"pattern\":\"$pattern\"}" \
        "http://$HOST:$PORT/haptic" 2>/dev/null)
    case "$code" in
        200) say "  $(printf '%-13s' "$pattern") sent (200)" ;;
        403) say "  $(printf '%-13s' "$pattern") REFUSED (403) - origin rejected by the app" ;;
        000) say "  $(printf '%-13s' "$pattern") no response - is Haptic Master running?"; return 1 ;;
        *)   say "  $(printf '%-13s' "$pattern") unexpected HTTP $code" ;;
    esac
}

check() {
    say "Haptic Master chain check"
    say ""

    say "1. app process"
    if pgrep -f 'Haptic Master' >/dev/null; then
        say "   running (pid $(pgrep -f 'Haptic Master' | head -1))"
    else
        say "   NOT RUNNING  -> open '/Applications/Haptic Master.app'"
    fi

    say "2. listening socket"
    local bind
    bind=$(lsof -nP -iTCP:$PORT -sTCP:LISTEN 2>/dev/null | tail -1 | awk '{print $9}')
    if [ -n "$bind" ]; then
        say "   bound on $bind"
        [ "$bind" = "127.0.0.1:$PORT" ] || say "   (expected 127.0.0.1:$PORT - loopback only)"
    else
        say "   nothing listening on port $PORT"
    fi

    say "3. bridge responds"
    local ok web
    ok=$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 -H "Origin: $ORIGIN" \
         -d '{"pattern":"single"}' "http://$HOST:$PORT/haptic" 2>/dev/null)
    web=$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 -H 'Origin: https://evil.example' \
          -d '{"pattern":"single"}' "http://$HOST:$PORT/haptic" 2>/dev/null)
    say "   extension origin -> $ok   (want 200)"
    say "   web page origin  -> $web   (want 403)"

    say "4. Accessibility (required to post keystrokes)"
    say "   Testing whether THIS shell can post Hyper+U..."
    local err
    err=$(osascript -e 'tell application "System Events" to key code 32 using {command down, shift down, control down, option down}' 2>&1)
    if [ -z "$err" ]; then
        say "   this shell CAN post keystrokes"
        say "   -> if the mouse just buzzed, Options+ is fine and the app needs"
        say "      Accessibility. If it did NOT buzz, the Options+ Smart Action"
        say "      is not catching Hyper+U."
    else
        say "   this shell cannot: ${err##*: }"
        say "   -> error 1002 means Accessibility is missing. The same applies to"
        say "      Haptic Master: add it under System Settings > Privacy &"
        say "      Security > Accessibility and switch it on."
    fi

    say ""
    say "Open the pane with:"
    say "  open 'x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility'"
}

case "${1:-}" in
    --check) check; exit 0 ;;
    --list)  printf '%s\n' "${PATTERNS[@]}"; exit 0 ;;
    -h|--help) sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
esac

if [ $# -gt 0 ]; then
    to_send=("$@")
else
    to_send=("${PATTERNS[@]}")
fi

say "Sending ${#to_send[@]} pattern(s) to $HOST:$PORT (${DELAY}s apart)"
for p in "${to_send[@]}"; do
    send "$p" || { say ""; say "Bridge unreachable. Run: $0 --check"; exit 1; }
    sleep "$DELAY"
done
say "Done. No buzz? Run: $0 --check"
