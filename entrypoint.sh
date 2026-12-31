#!/bin/bash
set -e

APP_ENV="${APP_ENV:-development}"
FQDN="${FQDN:-localhost}"
LETSENCRYPT_EMAIL="${LETSENCRYPT_EMAIL:-}"

CERT_DIR="/etc/letsencrypt/live/${FQDN}"
FULLCHAIN="${CERT_DIR}/fullchain.pem"
PRIVKEY="${CERT_DIR}/privkey.pem"

echo "================================"
echo "Environment: ${APP_ENV}"
echo "Domain: ${FQDN}"
echo "================================"

echo "ServerName ${FQDN}" > /etc/apache2/conf-available/servername.conf
a2enconf servername >/dev/null

# Start Apache first so HTTP challenge can be served
apache2ctl configtest
apache2ctl -D FOREGROUND &
APACHE_PID=$!

# Wait for Apache to start
for i in $(seq 1 30); do
    if curl -fsS http://127.0.0.1/ >/dev/null 2>&1; then
        break
    fi
    sleep 1
done

if [ "$APP_ENV" != "development" ]; then

    if [ ! -f "$FULLCHAIN" ] || [ ! -f "$PRIVKEY" ]; then

        if [ -n "$LETSENCRYPT_EMAIL" ] && [ "$FQDN" != "localhost" ]; then
            echo "Requesting SSL certificate..."

            certbot certonly \
                --webroot \
                -w /var/www/html \
                --cert-name "$FQDN" \
                -d "$FQDN" \
                --email "$LETSENCRYPT_EMAIL" \
                --agree-tos \
                --non-interactive || echo "WARNING: Certificate request failed. HTTP remains available."
        else
            echo "WARNING: Domain or email is missing."
        fi
    fi

    if [ -f "$FULLCHAIN" ] && [ -f "$PRIVKEY" ] &&
       openssl x509 -in "$FULLCHAIN" -noout -checkend 0 -checkhost "$FQDN"; then

        echo "Configuring HTTPS..."

        a2enmod ssl >/dev/null

        cat > /etc/apache2/sites-available/000-default-ssl.conf <<SSL
<VirtualHost *:443>
    ServerName ${FQDN}
    DocumentRoot /var/www/html

    SSLEngine on
    SSLCertificateFile ${FULLCHAIN}
    SSLCertificateKeyFile ${PRIVKEY}

    <Directory /var/www/html>
        Options FollowSymLinks
        AllowOverride All
        Require all granted
    </Directory>
</VirtualHost>
SSL

        a2ensite 000-default-ssl.conf >/dev/null
        apache2ctl configtest && apache2ctl graceful
        echo "HTTPS configuration enabled."
    else
        echo "HTTP only. Valid SSL certificate not available."
    fi
fi

wait "$APACHE_PID"
