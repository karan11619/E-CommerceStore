#!/bin/bash
# Bootstraps Docker and runs all 5 e-commerce containers (+ MongoDB)
set -euxo pipefail
exec > >(tee /var/log/user-data.log) 2>&1

# 1. Install Docker
apt-get update -y
apt-get install -y ca-certificates curl
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo $VERSION_CODENAME) stable" > /etc/apt/sources.list.d/docker.list
apt-get update -y
apt-get install -y docker-ce docker-ce-cli containerd.io
systemctl enable --now docker
usermod -aG docker ubuntu

HUB="${dockerhub_user}"
TAG="${image_tag}"

# 2. Pull all images from Docker Hub
for img in user-service product-service cart-service order-service frontend; do
  docker pull "$HUB/ecom-$img:$TAG"
done
docker pull mongo:6

# 3. Shared network so containers resolve each other by name
docker network create ecom-net || true

docker run -d --name mongo --network ecom-net --restart unless-stopped \
  -v mongo-data:/data/db mongo:6

docker run -d --name user-service --network ecom-net --restart unless-stopped -p 3001:3001 \
  -e PORT=3001 -e MONGODB_URI=mongodb://mongo:27017/ecommerce_users -e JWT_SECRET='${jwt_secret}' \
  "$HUB/ecom-user-service:$TAG"

docker run -d --name product-service --network ecom-net --restart unless-stopped -p 3002:3002 \
  -e PORT=3002 -e MONGODB_URI=mongodb://mongo:27017/ecommerce_products \
  "$HUB/ecom-product-service:$TAG"

docker run -d --name cart-service --network ecom-net --restart unless-stopped -p 3003:3003 \
  -e PORT=3003 -e MONGODB_URI=mongodb://mongo:27017/ecommerce_carts \
  -e PRODUCT_SERVICE_URL=http://product-service:3002 \
  "$HUB/ecom-cart-service:$TAG"

docker run -d --name order-service --network ecom-net --restart unless-stopped -p 3004:3004 \
  -e PORT=3004 -e MONGODB_URI=mongodb://mongo:27017/ecommerce_orders \
  -e USER_SERVICE_URL=http://user-service:3001 \
  -e PRODUCT_SERVICE_URL=http://product-service:3002 \
  -e CART_SERVICE_URL=http://cart-service:3003 \
  "$HUB/ecom-order-service:$TAG"

# Frontend last (nginx needs backend names to resolve); port 80 and 3000
docker run -d --name frontend --network ecom-net --restart unless-stopped -p 80:80 -p 3000:80 \
  "$HUB/ecom-frontend:$TAG"

sleep 10
docker ps
for p in 3001 3002 3003 3004; do curl -s "http://localhost:$p/" && echo; done
curl -s http://localhost/status
echo "Deployment complete"
