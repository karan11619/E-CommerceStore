# ---- Build stage ----
FROM node:18-alpine AS build
WORKDIR /app
COPY package*.json ./
RUN npm install
COPY . .
# "/" makes the React app call the API on the same host; nginx routes /api/* to the right service
ENV REACT_APP_USER_SERVICE_URL=/ \
    REACT_APP_PRODUCT_SERVICE_URL=/ \
    REACT_APP_CART_SERVICE_URL=/ \
    REACT_APP_ORDER_SERVICE_URL=/ \
    DISABLE_ESLINT_PLUGIN=true \
    GENERATE_SOURCEMAP=false
RUN npm run build

# ---- Runtime stage ----
FROM nginx:1.27-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build /usr/share/nginx/html
EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
