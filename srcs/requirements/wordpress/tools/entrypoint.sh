#!/bin/sh
set -e

# Passwords come from Docker secrets, never from the image or the .env file.
DB_PASSWORD="$(cat /run/secrets/db_password)"
WP_ADMIN_PASSWORD="$(grep '^WP_ADMIN_PASSWORD=' /run/secrets/credentials | cut -d= -f2-)"
WP_USER_PASSWORD="$(grep '^WP_USER_PASSWORD=' /run/secrets/credentials | cut -d= -f2-)"

: "${DOMAIN_NAME:?DOMAIN_NAME is not set}"
: "${MYSQL_DATABASE:?MYSQL_DATABASE is not set}"
: "${MYSQL_USER:?MYSQL_USER is not set}"
: "${WP_ADMIN_USER:?WP_ADMIN_USER is not set}"
: "${WP_USER:?WP_USER is not set}"

# The subject forbids an administrator name containing "admin".
if echo "$WP_ADMIN_USER" | grep -qi 'admin'; then
    echo "[wordpress] WP_ADMIN_USER must not contain 'admin'" >&2
    exit 1
fi

cd /var/www/html

# Wait (bounded) until MariaDB accepts our user on the WordPress database.
tries=0
until mariadb -h mariadb -u "$MYSQL_USER" -p"$DB_PASSWORD" -e 'SELECT 1' "$MYSQL_DATABASE" > /dev/null 2>&1; do
    tries=$((tries + 1))
    if [ "$tries" -ge 30 ]; then
        echo "[wordpress] cannot reach MariaDB" >&2
        exit 1
    fi
    echo "[wordpress] waiting for MariaDB... ($tries)"
    sleep 2
done

# Each step is idempotent: safe to run again on every container start.
if [ ! -f wp-load.php ]; then
    echo "[wordpress] downloading WordPress"
    wp core download --allow-root
fi

if [ ! -f wp-config.php ]; then
    echo "[wordpress] creating wp-config.php"
    wp config create --allow-root \
        --dbname="$MYSQL_DATABASE" \
        --dbuser="$MYSQL_USER" \
        --dbpass="$DB_PASSWORD" \
        --dbhost=mariadb:3306
fi

if ! wp core is-installed --allow-root 2> /dev/null; then
    echo "[wordpress] installing WordPress"
    wp core install --allow-root \
        --url="https://$DOMAIN_NAME" \
        --title="${WP_TITLE:-Inception}" \
        --admin_user="$WP_ADMIN_USER" \
        --admin_password="$WP_ADMIN_PASSWORD" \
        --admin_email="$WP_ADMIN_EMAIL" \
        --skip-email
fi

if ! wp user get "$WP_USER" --allow-root > /dev/null 2>&1; then
    echo "[wordpress] creating user $WP_USER"
    wp user create --allow-root "$WP_USER" "$WP_USER_EMAIL" \
        --role="${WP_USER_ROLE:-author}" \
        --user_pass="$WP_USER_PASSWORD"
fi

chown -R www-data:www-data /var/www/html

# Replace the shell: php-fpm runs in the foreground (-F) as PID 1.
exec php-fpm8.2 -F
