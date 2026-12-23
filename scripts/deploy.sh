#!/usr/bin/env bash
set -euo pipefail

BUILD="${1:?Build number required}"
[[ "$BUILD" =~ ^[0-9]+$ ]] || exit 1

BASE="/opt/lifedays"
RELEASE="$BASE/releases/$BUILD"
PREVIOUS="$(readlink "$BASE/current" || true)"
PIDFILE="$BASE/gunicorn.pid"
LOGFILE="$BASE/gunicorn.log"

mkdir -p "$RELEASE"
tar -xzf "$BASE/incoming/$BUILD.tar.gz" -C "$RELEASE"

python3 -m venv "$RELEASE/.venv"
"$RELEASE/.venv/bin/pip" install -r "$RELEASE/requirements.txt"

start_app() {
    cd "$BASE/current"
    nohup "$BASE/current/.venv/bin/gunicorn" \
        --workers 2 \
        --bind 0.0.0.0:8000 \
        --pid "$PIDFILE" \
        app:app >> "$LOGFILE" 2>&1 &
}

stop_app() {
    if [[ -f "$PIDFILE" ]]; then
        kill "$(cat "$PIDFILE")" 2>/dev/null || true
        rm -f "$PIDFILE"
    fi
}

ln -sfn "$RELEASE" "$BASE/current.next"
mv -Tf "$BASE/current.next" "$BASE/current"

stop_app
start_app

if curl -fsS --retry 10 --retry-connrefused --retry-delay 1 \
    http://127.0.0.1:8000/health; then
    rm -f "$BASE/incoming/$BUILD.tar.gz"
    echo "Deployment $BUILD successful"
else
    stop_app
    if [[ -n "$PREVIOUS" ]]; then
        ln -sfn "$PREVIOUS" "$BASE/current.next"
        mv -Tf "$BASE/current.next" "$BASE/current"
        start_app
    fi
    echo "Deployment failed; rollback attempted"
    exit 1
fi
