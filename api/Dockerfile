FROM node:24-alpine AS builder

WORKDIR /usr/src/app

# npm runs node-gyp for better-sqlite3, even though it ships prebuilt binaries.
RUN apk add --no-cache python3 make g++

COPY package*.json ./
RUN npm install

COPY . .

RUN npm run build
RUN npm prune --omit=dev

FROM node:24-alpine

WORKDIR /usr/src/app

COPY --from=builder /usr/src/app/node_modules ./node_modules
COPY --from=builder /usr/src/app/dist ./dist
COPY package*.json ./

RUN apk add --no-cache ffmpeg

EXPOSE 3333

CMD [ "node", "dist/main" ]