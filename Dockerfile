FROM node:24-alpine

ENV NODE_ENV=production
WORKDIR /usr/src/app
COPY app/package.json app/package-lock.json ./
RUN npm ci --omit=dev
COPY app/server.js app/index.html ./

USER node
EXPOSE 3000
HEALTHCHECK --interval=5s --timeout=3s --start-period=5s --retries=3 \
  CMD ["node", "-e", "fetch('http://127.0.0.1:3000/healthz').then(r => { if (!r.ok) process.exit(1) }).catch(() => process.exit(1))"]
CMD ["node", "server.js"]
