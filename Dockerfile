# ====== Etapa DEV (para "ng serve") ======
FROM node:20-alpine AS dev
WORKDIR /usr/src/app
RUN apk add --no-cache bash
ENV NG_CLI_ANALYTICS=ci
EXPOSE 4200
# Si alguien ejecuta esta imagen directamente, inicia el dev server
CMD ["bash","-lc","npm start -- --host 0.0.0.0 --port 4200 --poll 2000"]

# ====== Etapa BUILDER (compilación de producción) ======
FROM node:20-alpine AS builder
WORKDIR /usr/src/app
# Espera que el proyecto ya exista (package.json) para hacer el build
COPY package*.json ./
RUN npm ci
COPY . .
# Angular 17+ usa salida en dist/<app>/browser para producción
RUN npm run build -- --configuration=production

# ====== Etapa PROD (Nginx sirviendo estáticos) ======
FROM nginx:alpine AS prod
# Ajusta el nombre de la carpeta 'credigas-front' si cambias el nombre del proyecto
COPY --from=builder /usr/src/app/dist/credigas-front/browser /usr/share/nginx/html
EXPOSE 80
CMD ["nginx","-g","daemon off;"]
