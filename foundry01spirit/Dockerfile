ARG FOUNDRY01SPIRIT_BASE_IMAGE=eclipse-temurin:21-jre
FROM ${FOUNDRY01SPIRIT_BASE_IMAGE}

WORKDIR /app

# Quarkus fast-jar output is expected under foundry01spirit/build/quarkus-app.
COPY build/quarkus-app/ /app/

RUN mkdir -p /var/log/foundry01spirit
