#!/usr/bin/env bash
# Starts the dev server, connects the phone to it and runs the app on it.
#
#   tool/dev_server/run_app.sh                  a simulator, an emulator, a cable
#   tool/dev_server/run_app.sh --lan            a phone on the same Wi-Fi
#   tool/dev_server/run_app.sh --as lan         as the user "lan": two phones
#                                               with one name are one user
#   tool/dev_server/run_app.sh --server-only    the server and the phone, no app
#
# Anything else goes to `flutter run`, such as `-d <device>`. A server that is
# already running is used as it is, and left running.
set -euo pipefail

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_DIR="$(cd "$SERVER_DIR/../.." && pwd)"
PORT="${PORT:-4010}"
LOCAL_URL="http://localhost:$PORT"
LOG="$SERVER_DIR/data/server.log"
SECONDS_TO_START=30

over_wifi=false
runs_app=true
user=""
flutter_arguments=()
while [ $# -gt 0 ]; do
  case "$1" in
    --lan) over_wifi=true ;;
    --server-only) runs_app=false ;;
    --as)
      user="${2:-}"
      if ! [[ "$user" =~ ^[A-Za-z0-9_-]+$ ]]; then
        echo "--as takes a name of letters, numbers, - and _" >&2
        exit 1
      fi
      shift
      ;;
    *) flutter_arguments+=("$1") ;;
  esac
  shift
done

is_up() { curl --silent --fail --max-time 2 --output /dev/null "$LOCAL_URL/control/state"; }

is_port_taken() { (exec 3<>"/dev/tcp/localhost/$PORT") 2>/dev/null; }

start_server() {
  if is_port_taken; then
    echo "Something else uses port $PORT. Try: PORT=4011 $0" >&2
    exit 1
  fi
  [ -d "$SERVER_DIR/node_modules" ] || (cd "$SERVER_DIR" && npm install --no-fund --no-audit)
  mkdir -p "$SERVER_DIR/data"
  local options=(--port "$PORT")
  if $over_wifi; then options+=(--lan); fi
  node "$SERVER_DIR/src/main.js" "${options[@]}" >"$LOG" 2>&1 &
  server_pid=$!
  trap 'kill "$server_pid" 2>/dev/null || true' EXIT
  for ((second = 0; second < SECONDS_TO_START; second++)); do
    if is_up; then return; fi
    if ! kill -0 "$server_pid" 2>/dev/null; then break; fi
    sleep 1
  done
  echo "The dev server did not start:" >&2
  cat "$LOG" >&2
  exit 1
}

# An Android phone reaches this computer's port as its own.
connect_android() {
  command -v adb >/dev/null || return 0
  adb devices | awk '$2 == "device" { print $1 }' | while read -r device; do
    adb -s "$device" reverse "tcp:$PORT" "tcp:$PORT" >/dev/null </dev/null
    echo "Connected    $device"
  done
}

url_for_app() {
  if ! $over_wifi; then echo "$LOCAL_URL"; return; fi
  sed -n 's/^ *Over the Wi-Fi *//p' "$LOG" | head -n 1
}

server_pid=""
if is_up; then
  if $over_wifi; then
    echo "A dev server is running already. Stop it first: --lan needs one of its own." >&2
    exit 1
  fi
  echo "Dev server   $LOCAL_URL (running already)"
else
  start_server
  echo "Dev server   $LOCAL_URL (its log: $LOG)"
fi
echo "Control page $LOCAL_URL/control"
connect_android

url="$(url_for_app)"
if [ -z "$url" ]; then
  echo "This computer is on no Wi-Fi." >&2
  exit 1
fi

defines=(--dart-define="DEV_SERVER_URL=$url")
if [ -n "$user" ]; then defines+=(--dart-define="DEV_SERVER_USER=$user"); fi

if $runs_app; then
  cd "$APP_DIR"
  flutter run --flavor dev -t lib/main_dev.dart "${defines[@]}" \
    ${flutter_arguments[@]+"${flutter_arguments[@]}"}
elif [ -n "$server_pid" ]; then
  echo "For the app  ${defines[*]}"
  echo "Press Ctrl+C to stop the server."
  wait "$server_pid"
fi
