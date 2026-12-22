# Servidor do duelo online (ADR-76): o próprio jogo, sem tela.
#   docker build -f server.Dockerfile -t neon-pvp .
#   docker run -p 9080:9080 neon-pvp
FROM debian:12-slim AS build
ARG GODOT=4.8-stable
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip libfontconfig1 \
    && curl -fsSL -o /tmp/godot.zip "https://github.com/godotengine/godot-builds/releases/download/${GODOT}/Godot_v${GODOT}_linux.x86_64.zip" \
    && unzip -q /tmp/godot.zip -d /opt && mv "/opt/Godot_v${GODOT}_linux.x86_64" /opt/godot && chmod +x /opt/godot
COPY game /app/game
RUN rm -rf /app/game/tests && /opt/godot --headless --path /app/game --import

FROM debian:12-slim
RUN apt-get update && apt-get install -y --no-install-recommends libfontconfig1 && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home neon
COPY --from=build /opt/godot /opt/godot
COPY --from=build --chown=neon /app/game /app/game
USER neon
ENV PORT=9080
EXPOSE 9080
CMD ["/opt/godot", "--headless", "--path", "/app/game", "res://src/net/pvp_server.tscn"]
