FROM alpine:latest

# Install backup and scheduling dependencies
# added by p4535992: troubleshooting and file-management tools
# note: on Alpine, telnet is provided by busybox-extras
RUN apk add --no-cache \
    bash \
    tar \
    gzip \
    coreutils \
    busybox-suid \
    postgresql-client \
    wget \
    mc \
    unzip \
    zip \
    net-tools \
    busybox-extras

# Working directory for backup artifacts
WORKDIR /opt/backup

# Backup script
COPY backup.sh /usr/local/bin/backup.sh

# Cron template and runtime entrypoint
COPY crontab.txt /etc/backup/default-crontab.txt
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/backup.sh /usr/local/bin/entrypoint.sh

# Generate crontab from env and run cron in foreground
CMD ["/usr/local/bin/entrypoint.sh"]
