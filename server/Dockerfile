# Builds the bundle. Nothing of this stage ends up in the image except `dist`.
FROM --platform=$BUILDPLATFORM node:26-alpine AS build
WORKDIR /app
RUN npm install --global pnpm@12
COPY package.json pnpm-lock.yaml ./
# The image already has Node.
RUN pnpm install --frozen-lockfile --no-runtime
COPY tsconfig.json tsdown.config.ts ./
COPY src ./src
RUN pnpm build

FROM node:26-alpine
WORKDIR /app
ENV NODE_ENV=production
COPY migrations ./migrations
COPY --from=build /app/dist ./dist
USER node
EXPOSE 3000
CMD ["node", "--enable-source-maps", "dist/main.mjs"]
