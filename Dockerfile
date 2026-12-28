# OpenWA-OTP gateway for SetupBox — Lightsail Containers
# Upstream: https://github.com/UmangSattawan/OpenWA-OTP (MIT, see LICENSE)
FROM node:22-alpine AS build
WORKDIR /app
RUN corepack enable && corepack prepare pnpm@10 --activate
COPY package.json pnpm-lock.yaml ./
RUN pnpm install --frozen-lockfile
COPY . .
RUN pnpm build && pnpm prune --prod

FROM node:22-alpine AS runtime
ENV NODE_ENV=production \
    PORT=3000 \
    WHATSAPP_PROVIDER=baileys
WORKDIR /app
# Session + app data live here (auth_info/, data/). Lightsail container
# storage is ephemeral: a redeploy/restart can wipe them -> re-pair the
# secondary WhatsApp number and recreate the app/API key. Do not redeploy
# this service casually.
RUN mkdir -p /app/data /app/auth_info && chown -R node:node /app
COPY --from=build --chown=node:node /app/package.json /app/pnpm-lock.yaml ./
COPY --from=build --chown=node:node /app/node_modules ./node_modules
COPY --from=build --chown=node:node /app/dist ./dist
COPY --from=build --chown=node:node /app/src ./src
USER node
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:'+(process.env.PORT||3000)+'/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"
CMD ["node", "src/index.js"]
