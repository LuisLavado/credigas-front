¡vamos a armarlo desde cero con Docker! La idea es que no instales Node/Angular en tu máquina: todo corre dentro de contenedores y, en la primera ejecución, el propio contenedor generará la app Angular 19 dentro de tu carpeta.

## 1) Crea la carpeta del proyecto y los archivos base
```
mkdir credigas-app && cd credigas-app
touch Dockerfile docker-compose.yml .dockerignore
```

`.dockerignore` (recomendado para builds rápidos)

```
node_modules
dist
.git
npm-cache
```

## 2) Dockerfile (dev, build y prod en un solo archivo)

Copia esto en `Dockerfile`:
```
# ====== Etapa DEV (para "ng serve") ======
FROM node:20-alpine AS dev
WORKDIR /usr/src/app
RUN apk add --no-cache bash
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
# Ajusta el nombre de la carpeta 'credigas-app' si cambias el nombre del proyecto
COPY --from=builder /usr/src/app/dist/credigas-app/browser /usr/share/nginx/html
EXPOSE 80
CMD ["nginx","-g","daemon off;"]
```

Nota: usamos Node 20 (estable y soportado por Angular 19). Si tu empresa exige otra versión, cámbiala en las 3 etapas.

## 3) docker-compose.yml

Copia esto en `docker-compose.yml`:
```
services:
  dev:
    build:
      context: .
      target: dev
    container_name: credigas-app-dev
    ports:
      - "4200:4200"
    # Montamos tu carpeta de trabajo y aislamos node_modules en un volumen
    volumes:
      - .:/usr/src/app
      - node_modules:/usr/src/app/node_modules
    environment:
      - CHOKIDAR_USEPOLLING=true
    # 1) Crea el proyecto si no existe
    # 2) Instala dependencias
    # 3) Levanta el dev server
    command: >
      bash -lc "
        if [ ! -f angular.json ]; then
          npx -y @angular/cli@19 new credigas-app
          --directory . --skip-git --routing --style=scss --standalone
          --package-manager npm;
        fi &&
        npm install &&
        npm start -- --host 0.0.0.0 --port 4200 --poll 2000
      "
    # Opcional en Linux para evitar archivos como root:
    # user: "${UID:-1000}:${GID:-1000}"

  prod:
    build:
      context: .
      target: prod
    container_name: credigas-app
    ports:
      - "8080:80"
    # El build de prod asume que ya existe el proyecto (ejecuta antes "dev")

volumes:
  node_modules:

```

### Qué hace `dev` en la primera corrida:

* Si no ve `angular.json`, crea una app Angular 19 en esta misma carpeta (`--directory .`) con nombre `credigas-app`.

* Ejecuta `npm install`.

* Arranca el servidor de desarrollo accesible desde tu host.

## 4) Arranca en desarrollo (y genera la app)

Desde la raíz credigas-app:

docker compose up dev


Primera vez: verás la creación del proyecto Angular (aparecerán angular.json, src/, public/, etc.) y luego el serve.

Abre: http://localhost:4200

El código en tu host se hot-reloadea dentro del contenedor.

Si cambias el nombre del proyecto, ajusta también la ruta de dist/<nombre>/browser en el Dockerfile (etapa prod).