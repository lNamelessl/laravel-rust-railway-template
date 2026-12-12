#!/bin/sh
# Entrypoint of the Laravel Rust Railway starter.
#
#   entrypoint.sh web        wait for Postgres, run the migrations, then serve
#   entrypoint.sh worker     wait for Postgres and the migrations, then run the queue worker
#   entrypoint.sh scheduler  wait for Postgres and the migrations, then run the scheduler
#   entrypoint.sh COMMAND    wait for Postgres, then run the application's COMMAND
#
# Arguments after the role are passed on to the command that runs, such as
# "entrypoint.sh worker --concurrency=4".
set -eu

cd /app

ROLE="${1:-web}"

# Railway passes the port to listen on as PORT. Laravel Rust reads SERVER_HOST and
# SERVER_PORT, and reads PORT only when it runs on Laravel Cloud, so the port is copied
# across here. SERVER_HOST is baked into the image and can still be overridden.
export SERVER_HOST="${SERVER_HOST:-0.0.0.0}"
export SERVER_PORT="${PORT:-8000}"

# --- Hand a mounted volume to the app user -----------------------------------
# A fresh Railway volume is owned by root, and it hides the image's storage/
# directory. When the container starts as root, give that directory to the app
# user and recreate the folders the framework writes to, then continue as that
# user. Without a volume these steps change nothing.
if [ "$(id -u)" = "0" ]; then
    mkdir -p storage/app/private storage/app/public storage/framework/sessions storage/logs
    chown -R app:app storage
    exec su-exec app "$0" "$@"
fi

# --- Wait for Postgres --------------------------------------------------------
# A fresh deployment starts Postgres at the same moment as the application, and
# the database takes a while to accept connections. migrate:status connects and
# exits 0 as soon as it can, so it is the readiness probe. The framework gives up
# on a connection after 30 seconds; timeout caps each try a little above that, in
# case a try hangs anyway.
DB_WAIT_SECONDS="${DB_WAIT_SECONDS:-240}"

# Some answers from the database mean that it is up and has refused what this service sent:
# a wrong user or password, or a database or role that does not exist. Waiting cannot fix
# those, so they are reported at once. Anything else (connection refused, a timeout, a name
# that does not resolve yet, a server that is still starting) is worth waiting for.
database_refused_this_service() {
    printf '%s' "$output" | grep -qi -e "authentication failed" -e "no password" -e '" does not exist' -e "invalid connection"
}

print_next_action() {
    echo "Next action: open the Variables tab of this service and check DATABASE_URL." >&2
    echo "It must be the DATABASE_URL of this project's Postgres service: the user, the" >&2
    echo "password and the database name in it have to be that service's own." >&2
}

wait_for_database() {
    deadline=$(( $(date +%s) + DB_WAIT_SECONDS ))
    shown=0

    while :; do
        if output=$(timeout 45 ./app migrate:status 2>&1); then
            if [ "$shown" = 1 ]; then
                echo "Postgres is ready."
            fi
            return 0
        fi

        if database_refused_this_service; then
            echo "ERROR: Postgres is up, and it refused this service. The application reported:" >&2
            echo "$output" >&2
            print_next_action
            return 1
        fi

        if [ "$shown" = 0 ]; then
            if [ -n "$output" ]; then
                echo "Postgres is not accepting connections yet. The application reported:"
                echo "$output"
            else
                # timeout stopped the probe before it could answer.
                echo "Postgres is not accepting connections yet: the connection attempt timed out."
            fi
            echo "Waiting up to ${DB_WAIT_SECONDS} seconds for it to come up..."
            shown=1
        fi

        if [ "$(date +%s)" -ge "$deadline" ]; then
            echo "ERROR: Postgres did not accept connections within ${DB_WAIT_SECONDS} seconds." >&2
            print_next_action
            return 1
        fi

        sleep 2
    done
}

# --- Wait for the migrations --------------------------------------------------
# Only the web role runs the migrations. The worker and the scheduler start once
# none are pending, so they never read tables that do not exist yet.
wait_for_migrations() {
    deadline=$(( $(date +%s) + DB_WAIT_SECONDS ))
    shown=0

    while timeout 45 ./app migrate:status 2>/dev/null | grep -q pending; do
        if [ "$shown" = 0 ]; then
            echo "Waiting for the web service to run the migrations..."
            shown=1
        fi

        if [ "$(date +%s)" -ge "$deadline" ]; then
            echo "ERROR: migrations are still pending after ${DB_WAIT_SECONDS} seconds." >&2
            echo "Next action: read the deploy log of this project's web service, which runs them at startup." >&2
            return 1
        fi

        sleep 2
    done
}

wait_for_database

if [ "$#" -gt 0 ]; then
    shift
fi

case "$ROLE" in
    web)
        ./app migrate --force
        exec ./app "$@"
        ;;
    worker)
        wait_for_migrations
        exec ./app queue:work "$@"
        ;;
    scheduler)
        wait_for_migrations
        exec ./app schedule:work "$@"
        ;;
    *)
        exec ./app "$ROLE" "$@"
        ;;
esac
