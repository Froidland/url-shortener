FROM node:24-alpine

RUN npm install -g pnpm

WORKDIR /app

# Keeps the store on the same filesystem as the node_modules volume so pnpm can hard link from it.
ENV pnpm_config_store_dir=/app/node_modules/.pnpm-store

RUN chown node:node /app

USER node

COPY --chown=node:node package.json pnpm-lock.yaml pnpm-workspace.yaml ./

RUN pnpm install --frozen-lockfile

EXPOSE 5173
