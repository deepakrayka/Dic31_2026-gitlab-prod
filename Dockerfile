FROM ubuntu/apache2:latest

RUN apt-get update && apt-get install -y \
    curl \
    dnsutils \
    ca-certificates \
    certbot \
    openssl \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /var/www/html

COPY index.html .
COPY entrypoint.sh /

RUN chmod +x /entrypoint.sh

EXPOSE 80 443

ENTRYPOINT ["/entrypoint.sh"]
