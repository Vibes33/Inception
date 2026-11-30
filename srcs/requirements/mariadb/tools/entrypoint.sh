#!/bin/sh
set -e

# Passwords come from Docker secrets, never from the image or the .env file.
DB_PASSWORD="$(cat /run/secrets/db_password)"
DB_ROOT_PASSWORD="$(cat /run/secrets/db_root_password)"

: "${MYSQL_DATABASE:?MYSQL_DATABASE is not set}"
: "${MYSQL_USER:?MYSQL_USER is not set}"

mkdir -p /run/mysqld
chown -R mysql:mysql /run/mysqld /var/lib/mysql

# First start only (the Dockerfile empties /var/lib/mysql, so a fresh volume
# is really empty): create the system tables, the
# WordPress database and its user. Next starts reuse the persisted data.
if [ ! -d /var/lib/mysql/mysql ]; then
    echo "[mariadb] empty data directory, initializing..."
    mariadb-install-db --user=mysql --datadir=/var/lib/mysql --skip-test-db > /dev/null

    # Temporary server, local socket only (no network), just to run the setup SQL.
    mariadbd --user=mysql --skip-networking --socket=/run/mysqld/mysqld.sock &
    pid=$!

    tries=0
    until mariadb-admin --socket=/run/mysqld/mysqld.sock ping --silent > /dev/null 2>&1; do
        tries=$((tries + 1))
        if [ "$tries" -ge 30 ]; then
            echo "[mariadb] temporary server did not start" >&2
            exit 1
        fi
        sleep 1
    done

    mariadb --socket=/run/mysqld/mysqld.sock -u root <<EOF
DELETE FROM mysql.user WHERE User='';
CREATE DATABASE IF NOT EXISTS \`${MYSQL_DATABASE}\`;
CREATE USER IF NOT EXISTS '${MYSQL_USER}'@'%' IDENTIFIED BY '${DB_PASSWORD}';
GRANT ALL PRIVILEGES ON \`${MYSQL_DATABASE}\`.* TO '${MYSQL_USER}'@'%';
ALTER USER 'root'@'localhost' IDENTIFIED BY '${DB_ROOT_PASSWORD}';
FLUSH PRIVILEGES;
EOF

    # Clean shutdown of the temporary server (SIGTERM), then wait for it.
    kill "$pid"
    wait "$pid"
    echo "[mariadb] initialization done"
fi

# Replace the shell: mariadbd becomes PID 1 and receives the signals.
exec mariadbd --user=mysql
