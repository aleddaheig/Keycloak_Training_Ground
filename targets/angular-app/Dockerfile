# Build stage: compiles the Angular app WITH source maps on purpose.
# Exposed source maps are themselves a finding (source-map-explorer target).
FROM node:22-alpine AS build
WORKDIR /app

COPY package.json ./
RUN npm install

COPY . .
RUN npx ng build --configuration production

# Serve stage
FROM nginx:1.27-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist/lab-angular-app/browser /usr/share/nginx/html
EXPOSE 80
