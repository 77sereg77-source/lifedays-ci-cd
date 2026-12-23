#!/usr/bin/env bash
set -Eeuo pipefail

BUILD="${1:?Build number required}"
[[ "$BUILD" =~ ^[0-9]+$ ]] || exit 1

BASE="/opt/lifedays"
RELEASE="$BASE/releases/$BUILD"
PREVIOUS="$(readlink -f "$BASE/current" 2>/dev/null || true)"
PIDFILE="$BASE/gunicorn.pid"
LOGFILE="$BASE/gunicorn.log"
ARCHIVE="$BASE/incoming/$BUILD.tar.gz"

mkdir -p "$BASE/releases"
test -f "$ARCHIVE"

mkdir -p "$RELEASE"
tar -xzf "$ARCHIVE" -C "$RELEASE"

python3 -m venv "$RELEASE/.venv"
"$RELEASE/.venv/bin/python" -m pip install -r "$RELEASE/requirements.txt"

process_alive() {
    local state
    state="$(ps -o stat= -p "$1" 2>/dev/null || true)"
    [[ -n "$state" && "$state" != Z* ]]
}

stop_app() {
    if [[ -f "$PIDFILE" ]]; then
        local pid
        pid="$(cat "$PIDFILE")"

        if [[ "$pid" =~ ^[0-9]+$ ]] && process_alive "$pid"; then
            kill -TERM "$pid" 2>/dev/null || true

            for _ in {1..30}; do
                process_alive "$pid" || break
                sleep 1
            done

            if process_alive "$pid"; then
                echo "Gunicorn did not stop gracefully; sending SIGKILL"
                kill -KILL "$pid" 2>/dev/null || true
            fi

            for _ in {1..5}; do
                process_alive "$pid" || break
                sleep 1
            done
        fi

        rm -f "$PIDFILE"
    fi
}

start_app() {
    (
        cd "$BASE/current"
        nohup "$BASE/current/.venv/bin/gunicorn" \
            --workers 2 \
            --bind 0.0.0.0:8000 \
            --pid "$PIDFILE" \
            app:app >> "$LOGFILE" 2>&1 </dev/null &
    )
}

wait_for_health() {
    for _ in {1..30}; do
        if curl -fsS --max-time 2 \
            http://127.0.0.1:8000/health >/dev/null; then
            return 0
        fi
        sleep 1
    done
    return 1
}

switch_release() {
    ln -sfn "$1" "$BASE/current.next"
    mv -Tf "$BASE/current.next" "$BASE/current"
}

stop_app
switch_release "$RELEASE"
start_app

if wait_for_health; then
    rm -f "$ARCHIVE"
    echo "Deployment $BUILD successful"
    exit 0
fi

echo "Deployment failed; rolling back"
stop_app

if [[ -n "$PREVIOUS" && -d "$PREVIOUS" ]]; then
    switch_release "$PREVIOUS"
    start_app

    if wait_for_health; then
        echo "Rollback successful: $PREVIOUS"
    else
        echo "CRITICAL: rollback application did not become healthy"
    fi
else
    echo "No previous release available for rollback"
fi

exit 1
