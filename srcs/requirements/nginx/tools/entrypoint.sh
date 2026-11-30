#!/bin/sh
set -e

: "${DOMAIN_NAME:?DOMAIN_NAME is not set}"

# Self-signed certificate, generated once per container (never stored in git).
if [ ! -f /etc/nginx/ssl/inception.crt ]; then
    echo "[nginx] generating self-signed certificate for $DOMAIN_NAME"
    openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
        -keyout /etc/nginx/ssl/inception.key \
        -out /etc/nginx/ssl/inception.crt \
        -subj "/C=FR/ST=IDF/L=Paris/O=42/OU=student/CN=$DOMAIN_NAME" 2> /dev/null
fi

sed "s/__DOMAIN_NAME__/$DOMAIN_NAME/g" /etc/nginx/inception.conf.template \
    > /etc/nginx/conf.d/inception.conf

# Replace the shell: nginx stays in the foreground as PID 1.
exec nginx -g 'daemon off;'
