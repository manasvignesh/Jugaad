FROM node:22-bookworm-slim

# Install curl/unzip & Godot 4.7.2 Linux headless binary for authoritative verification
RUN apt-get update && apt-get install -y --no-install-recommends curl ca-certificates unzip libfontconfig1 && rm -rf /var/lib/apt/lists/* \
  && curl -L --fail -o /tmp/godot.zip "https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip" \
  && unzip /tmp/godot.zip -d /usr/local/bin/ \
  && mv /usr/local/bin/Godot_v4.7.2-stable_linux.x86_64 /usr/local/bin/godot \
  && chmod +x /usr/local/bin/godot \
  && rm -f /tmp/godot.zip

WORKDIR /app
COPY godot /app/godot
COPY server /app/server

RUN godot --headless --path /app/godot --import --quit || true
WORKDIR /app/server
RUN npm ci && npm run build

ENV NODE_ENV=production
ENV HOST=0.0.0.0
ENV PORT=8787
ENV GODOT_BIN=/usr/local/bin/godot
ENV GODOT_PROJECT_DIR=/app/godot
ENV ENABLE_GODOT_VERIFIER=true
ENV DB_PATH=/app/server/data/jugaad.sqlite

EXPOSE 8787
CMD ["npm", "start"]
