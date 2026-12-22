# Stage 1: Dependencies
FROM node:20-alpine AS builder
WORKDIR /app
COPY package.json ./
RUN npm install --omit=dev

# Stage 2: Minimal Hardened Runtime
FROM node:20-alpine
LABEL maintainer="srinutechguru@gmail.com"
LABEL org.opencontainers.image.source="https://github.com/srinutechguru/p01-3tier-nodejs-mysql-nginx"

RUN addgroup -S stggroup && adduser -S stguser -G stggroup
WORKDIR /app

COPY --from=builder /app/node_modules ./node_modules
COPY server.js package.json ./

RUN chown -R stguser:stggroup /app
USER stguser

EXPOSE 5000
HEALTHCHECK --interval=15s --timeout=3s --start-period=10s --retries=3 \
  CMD wget -qO- http://localhost:5000/health || exit 1

CMD ["node", "server.js"]
