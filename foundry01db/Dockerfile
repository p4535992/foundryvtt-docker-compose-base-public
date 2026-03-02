ARG POSTGRES_TAG
FROM postgres:${POSTGRES_TAG}
RUN localedef -i en_US -c -f UTF-8 -A /usr/share/locale/locale.alias en_US.UTF-8
ENV LANG en_US.utf8

# added by p4535992: troubleshooting and file-management tools
RUN apt-get update && apt-get install -y \
    wget \
    mc \
    unzip \
    zip \
    gzip \
    tar \
    net-tools \
    telnet \
    && rm -rf /var/lib/apt/lists/*

RUN mkdir -p /opt/scripts
COPY scripts/custom_postgres_init.sh /opt/scripts/
#RUN chmod +x /opt/scripts/*.sh
