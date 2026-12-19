# E-CommerceStore – Multi-Service Node.js App on AWS with Terraform & Docker

A microservices-based e-commerce application (4 Node.js backend services + React frontend) containerized with **Docker**, published to **Docker Hub**, and deployed to **AWS EC2** using **Terraform** (VPC, subnet, security group, EC2 and user-data).

**GitHub Repository:** https://github.com/karan11619/E-CommerceStore

**AWS Region:** `ap-south-1` (Mumbai)

**Application URL:** http://13.233.108.99 (`ec2-13-233-108-99.ap-south-1.compute.amazonaws.com`)

---

## Architecture

```text
                         ┌──────────────────────────┐
                         │        Developer         │
                         │  docker compose build    │
                         │  docker compose push     │
                         └────────────┬─────────────┘
                                      │
                                      ▼
                         ┌──────────────────────────┐
                         │        Docker Hub        │
                         │  karan11619/ecom-*       │
                         │  (5 public images)       │
                         └────────────┬─────────────┘
                                      │  docker pull (user-data)
                                      ▼
   terraform apply ──►  ┌──────────────────────────────────────────────┐
                         │ VPC 10.0.0.0/16  (ecommerce-vpc)             │
                         │                                              │
                         │  Internet Gateway ── Route table 0.0.0.0/0   │
                         │                                              │
                         │  ┌────────────────────────────────────────┐  │
                         │  │ Public Subnet 10.0.1.0/24 (ap-south-1a)│  │
                         │  │                                        │  │
                         │  │  EC2 Ubuntu 22.04 (t3.small)           │  │
                         │  │  SG: 80, 3000 public | 3001-3004 VPC   │  │
                         │  │                                        │  │
                         │  │  Docker network: ecom-net              │  │
                         │  │   frontend (nginx)        :80 / :3000  │  │
                         │  │      ├── user-service     :3001        │  │
                         │  │      ├── product-service  :3002        │  │
                         │  │      ├── cart-service     :3003        │  │
                         │  │      └── order-service    :3004        │  │
                         │  │                │                       │  │
                         │  │                └── mongo  :27017       │  │
                         │  └────────────────────────────────────────┘  │
                         └──────────────────────┬───────────────────────┘
                                                │ HTTP :80
                                                ▼
                                       ┌──────────────────┐
                                       │     End User     │
                                       └──────────────────┘
```

### Mermaid Architecture

```mermaid
flowchart TB
    DEV["Developer"] --> BUILD["Docker Build<br/>5 Services"]
    BUILD --> HUB["Docker Hub<br/>karan11619/ecom-*"]
    TF["Terraform"] --> VPC

    subgraph VPC["VPC 10.0.0.0/16"]
        IGW["Internet Gateway"]
        subgraph SUB["Public Subnet 10.0.1.0/24"]
            subgraph EC2["EC2 Ubuntu 22.04 - Security Group"]
                FE["frontend (nginx)<br/>:80"]
                US["user-service<br/>:3001"]
                PS["product-service<br/>:3002"]
                CS["cart-service<br/>:3003"]
                OS["order-service<br/>:3004"]
                DB["MongoDB<br/>:27017"]
            end
        end
    end

    HUB -->|docker pull via user-data| EC2
    USER["End User"] --> IGW --> FE
    FE -->|/api/auth, /api/users| US
    FE -->|/api/products, /api/categories| PS
    FE -->|/api/cart| CS
    FE -->|/api/orders, /api/payments| OS
    CS --> PS
    OS --> US
    OS --> PS
    OS --> CS
    US --> DB
    PS --> DB
    CS --> DB
    OS --> DB
```

---

# Application

The application has the following parts:

| Service | Port | Responsibility | Sample response (`GET /`) |
|---|---|---|---|
| User Service | 3001 | Registration, login (JWT), profile | `User Service Running` |
| Product Service | 3002 | Products and categories | `Product Service Running` |
| Cart Service | 3003 | Shopping cart | `Cart Service Running` |
| Order Service | 3004 | Orders and payments | `Order Service Running` |
| Frontend | 80 | React app served by nginx, plus API routing | Homepage, `/status` → `Frontend is Live` |
| MongoDB | 27017 | Database for all services | – |

Each backend also exposes `GET /health` (JSON).

---

# Main Deployment Steps

# Part 1 – Application Setup (Docker)

## 1. Create Dockerfiles

Each backend service uses the same pattern (`backend/<service>/Dockerfile`):

```dockerfile
FROM node:18-alpine
WORKDIR /app
COPY package*.json ./
RUN npm install --omit=dev
COPY . .
ENV NODE_ENV=production
EXPOSE 3001          # 3002 / 3003 / 3004 for the other services
CMD ["node", "server.js"]
```

The frontend uses a multi-stage build (`frontend/Dockerfile`). React is built with Node, then served by nginx:

```dockerfile
FROM node:18-alpine AS build
WORKDIR /app
COPY package*.json ./
RUN npm install
COPY . .
ENV REACT_APP_USER_SERVICE_URL=/ REACT_APP_PRODUCT_SERVICE_URL=/ \
    REACT_APP_CART_SERVICE_URL=/ REACT_APP_ORDER_SERVICE_URL=/ \
    DISABLE_ESLINT_PLUGIN=true GENERATE_SOURCEMAP=false
RUN npm run build

FROM nginx:1.27-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build /usr/share/nginx/html
EXPOSE 80
```

`frontend/nginx.conf` routes API paths to the backend containers by name:

| Path | Service |
|---|---|
| `/` | React app |
| `/status` | `Frontend is Live` |
| `/api/auth`, `/api/users` | `user-service:3001` |
| `/api/products`, `/api/categories` | `product-service:3002` |
| `/api/cart` | `cart-service:3003` |
| `/api/orders`, `/api/payments` | `order-service:3004` |
| `/health/user` `/health/product` `/health/cart` `/health/order` | the matching backend's `/` |

---

## 2. Build and Test Images Locally

```powershell
docker compose build
docker compose up -d
```

> If ports 80 or 3001–3004 are already in use locally, override them:
> `USER_PORT=13001 PRODUCT_PORT=13002 CART_PORT=13003 ORDER_PORT=13004 FRONTEND_PORT=8088 docker compose up -d`

### Command

```powershell
docker images | findstr ecom
```

### Output

```text
REPOSITORY                        TAG         IMAGE ID       SIZE
karan11619/ecom-frontend          latest      21701db2b695   74.1MB
karan11619/ecom-product-service   latest      ac531aa008c0   263MB
karan11619/ecom-order-service     latest      31d8c0b5c681   271MB
karan11619/ecom-cart-service      latest      be3768d1c370   271MB
karan11619/ecom-user-service      latest      c51cd978bec2   266MB
```

### Screenshot

![Docker images](docs/screenshots/01-docker-images.png)

---

## 3. Tag and Push Images to Docker Hub

The images are already tagged `karan11619/ecom-<service>:latest` by `docker-compose.yml`.

```powershell
docker login
docker compose push user-service product-service cart-service order-service frontend
```

### Output

```text
REPOSITORY                               PUBLIC   PULLS
karan11619/ecom-frontend                 True     30
karan11619/ecom-product-service          True     29
karan11619/ecom-cart-service             True     29
karan11619/ecom-order-service            True     31
karan11619/ecom-user-service             True     31
```

### Screenshot

![Docker Hub repositories](docs/screenshots/02-dockerhub-repos.png)

---

# Part 2 – Infrastructure Provisioning (Terraform)

## 4. Terraform Files

| File | Purpose |
|---|---|
| `terraform/providers.tf` | AWS provider, region `ap-south-1` |
| `terraform/variables.tf` | Region, CIDRs, instance type, key pair, Docker Hub user, image tag |
| `terraform/network.tf` | VPC, Internet Gateway, public subnet, route table + association |
| `terraform/security.tf` | Security group rules |
| `terraform/ec2.tf` | Ubuntu 22.04 AMI lookup + EC2 instance with user-data |
| `terraform/user_data.sh.tpl` | Installs Docker, pulls the 5 images, runs the containers |
| `terraform/outputs.tf` | Public IP, DNS, frontend URL, health URLs |

### Commands

```powershell
cd terraform
terraform init
terraform validate
terraform plan
terraform apply
```

```text
Success! The configuration is valid.
Plan: 7 to add, 0 to change, 0 to destroy.
```

---

## 5. VPC, Public Subnet and Internet Gateway

```text
VPC:              ecommerce-vpc       10.0.0.0/16
Public subnet:    10.0.1.0/24         ap-south-1a   (map public IP = true)
Internet Gateway: ecommerce-igw
Route table:      0.0.0.0/0 → Internet Gateway
```

### Command

```powershell
aws ec2 describe-vpcs --vpc-ids <vpc-id> --output table
aws ec2 describe-subnets --filters Name=vpc-id,Values=<vpc-id> --output table
```

### Output

```text
+-------------+-----------------+-------------------------+
|    Cidr     |      Name       |          VpcId          |
+-------------+-----------------+-------------------------+
|  10.0.0.0/16|  ecommerce-vpc  |  vpc-0a0b2fb3759c33156  |
+-------------+-----------------+-------------------------+
+-------------+--------------+-----------+-----------------------------+
|     AZ      |    Cidr      | PublicIP  |          SubnetId           |
+-------------+--------------+-----------+-----------------------------+
|  ap-south-1a|  10.0.1.0/24 |  True     |  subnet-0d362e7bb2bfd9bca   |
+-------------+--------------+-----------+-----------------------------+
```

### Screenshot

![VPC subnet IGW](docs/screenshots/04-vpc-subnet-igw.png)

---

## 6. Security Group

Security group `ecommerce-app-sg`:

| Port | Source | Purpose |
|---|---|---|
| 80 | `0.0.0.0/0` | HTTP to frontend |
| 3000 | `0.0.0.0/0` | Frontend alternate port |
| 3001–3004 | `10.0.0.0/16` | Internal service-to-service traffic |
| 22 | `0.0.0.0/0` | SSH |
| All (egress) | `0.0.0.0/0` | Docker Hub pulls, apt |

### Screenshot

![Security group](docs/screenshots/05-security-group.png)

---

## 7. EC2 Instance with Docker (user-data)

```text
Name:  ecommerce-app-server
AMI:   Ubuntu 22.04 LTS (ami-07207f8cc26d60e5b)
Type:  t3.small
State: running
IP:    13.233.108.99
```

The `user_data.sh.tpl` script:

1. Installs Docker CE from the official Docker apt repo
2. Pulls `karan11619/ecom-{user,product,cart,order}-service` and `karan11619/ecom-frontend`, plus `mongo:6`
3. Creates the Docker network `ecom-net`
4. Runs MongoDB, then the 4 backends on ports 3001–3004, then the frontend on ports 80 and 3000
5. Curls every service to confirm it started

### Screenshot

![EC2 instance](docs/screenshots/06-ec2-instance.png)

---

## 8. Terraform Outputs

### Command

```powershell
terraform output
```

### Output

```text
backend_health_urls = {
  "cart" = "http://13.233.108.99/health/cart"
  "order" = "http://13.233.108.99/health/order"
  "product" = "http://13.233.108.99/health/product"
  "user" = "http://13.233.108.99/health/user"
}
frontend_url = "http://ec2-13-233-108-99.ap-south-1.compute.amazonaws.com"
public_dns = "ec2-13-233-108-99.ap-south-1.compute.amazonaws.com"
public_ip = "13.233.108.99"
status_url = "http://13.233.108.99/status"
```

### Screenshot

![Terraform output](docs/screenshots/03-terraform-output.png)

---

# Part 3 – Deployment and Accessibility

## 9. Backend Containers Running on EC2

Taken from the EC2 user-data log (`aws ec2 get-console-output`):

```text
CONTAINER ID  IMAGE                                   STATUS         PORTS                                     NAMES
9b4ab8bea78e  karan11619/ecom-frontend:latest         Up 10 seconds  0.0.0.0:80->80/tcp, 0.0.0.0:3000->80/tcp  frontend
09d9f063f3ba  karan11619/ecom-order-service:latest    Up 10 seconds  0.0.0.0:3004->3004/tcp                    order-service
93d10740e092  karan11619/ecom-cart-service:latest     Up 10 seconds  0.0.0.0:3003->3003/tcp                    cart-service
813df5ff2328  karan11619/ecom-product-service:latest  Up 11 seconds  0.0.0.0:3002->3002/tcp                    product-service
d289225f6f9d  karan11619/ecom-user-service:latest     Up 11 seconds  0.0.0.0:3001->3001/tcp                    user-service
dfa53dfd0342  mongo:6                                 Up 13 seconds  27017/tcp                                 mongo
User Service Running
Product Service Running
Cart Service Running
Order Service Running
Frontend is Live
Deployment complete
```

### Screenshot

![docker ps on EC2](docs/screenshots/07-docker-ps-ec2.png)

---

## 10. Public Endpoint Verification

### Command

```powershell
curl.exe http://13.233.108.99/status
foreach ($s in "user","product","cart","order") { curl.exe http://13.233.108.99/health/$s }
```

### Output

```text
Frontend is Live
User Service Running
Product Service Running
Cart Service Running
Order Service Running
```

### Screenshot

![curl verification](docs/screenshots/08-curl-verification.png)

---

## 11. Frontend Publicly Accessible

URL: http://13.233.108.99

### Screenshot – Homepage

![Frontend homepage](docs/screenshots/09-frontend-homepage.png)

### Screenshot – Products page (frontend → nginx → product-service → MongoDB)

![Products page](docs/screenshots/10-products-page.png)

---

# 12. Technology Stack

| Component | Technology |
|---|---|
| Backend | Node.js 18, Express |
| Frontend | React 18, nginx 1.27 |
| Database | MongoDB 6 |
| Containerization | Docker, Docker Compose |
| Container Registry | Docker Hub |
| Infrastructure as Code | Terraform (AWS provider ~> 5.0) |
| Networking | AWS VPC, public subnet, Internet Gateway, route table |
| Compute | AWS EC2, Ubuntu 22.04, t3.small |
| Firewall | AWS Security Group |
| Bootstrapping | EC2 user-data |
| AWS Region | `ap-south-1` |

---

# 13. Project Structure

```text
E-CommerceStore/
│
├── backend/
│   ├── user-service/       (Dockerfile, server.js, routes, models)
│   ├── product-service/    (Dockerfile, ...)
│   ├── cart-service/       (Dockerfile, ...)
│   └── order-service/      (Dockerfile, ...)
│
├── frontend/
│   ├── Dockerfile
│   ├── nginx.conf
│   └── src/
│
├── terraform/
│   ├── providers.tf
│   ├── variables.tf
│   ├── network.tf
│   ├── security.tf
│   ├── ec2.tf
│   ├── user_data.sh.tpl
│   └── outputs.tf
│
├── docs/
│   └── screenshots/
│       ├── 01-docker-images.png
│       ├── 02-dockerhub-repos.png
│       ├── 03-terraform-output.png
│       ├── 04-vpc-subnet-igw.png
│       ├── 05-security-group.png
│       ├── 06-ec2-instance.png
│       ├── 07-docker-ps-ec2.png
│       ├── 08-curl-verification.png
│       ├── 09-frontend-homepage.png
│       └── 10-products-page.png
│
├── docker-compose.yml
└── README.md
```

---

# 14. Security

- Backend ports 3001–3004 are open only inside the VPC (`10.0.0.0/16`). Public traffic enters through nginx on port 80.
- `terraform.tfvars`, `*.tfstate` and `.terraform/` are in `.gitignore`.
- `jwt_secret` is a sensitive Terraform variable. Override it in `terraform.tfvars` for real use.
- Restrict `ssh_cidr` to your own IP for production.

**Sensitive credentials must not be committed to GitHub.**

---

# 15. Cleanup

```powershell
cd terraform
terraform destroy
```

---

# 16. Submission Screenshots

### 1. Docker Images

![Docker images](docs/screenshots/01-docker-images.png)

### 2. Docker Hub Repositories

![Docker Hub](docs/screenshots/02-dockerhub-repos.png)

### 3. Terraform Output

![Terraform output](docs/screenshots/03-terraform-output.png)

### 4. VPC, Subnet, Internet Gateway

![VPC](docs/screenshots/04-vpc-subnet-igw.png)

### 5. Security Group

![Security group](docs/screenshots/05-security-group.png)

### 6. EC2 Instance

![EC2](docs/screenshots/06-ec2-instance.png)

### 7. Containers on EC2

![docker ps](docs/screenshots/07-docker-ps-ec2.png)

### 8. Endpoint Verification

![curl](docs/screenshots/08-curl-verification.png)

### 9. Frontend Homepage

![Homepage](docs/screenshots/09-frontend-homepage.png)

### 10. Products Page

![Products](docs/screenshots/10-products-page.png)

> **Note:** Screenshots 01–08 are renderings of the actual command output captured during deployment. Screenshots 09–10 are captures of the live application.

---

# 17. Final Completion Checklist

- [x] Dockerfiles created for all 5 services
- [x] Each service exposes its port and returns a sample response
- [x] Images built and tested locally
- [x] Images tagged and pushed to Docker Hub (public)
- [x] VPC with public subnet, Internet Gateway and route table (Terraform)
- [x] Security group: HTTP 80/3000 public, 3001–3004 internal
- [x] EC2 instance provisioned (Ubuntu 22.04)
- [x] Docker installed through user-data
- [x] All 5 images pulled and containers running on the correct ports
- [x] Frontend publicly accessible
- [x] Backend containers verified
- [x] Terraform outputs print public IP and DNS
- [x] Documentation with screenshots

---

# Repository

**GitHub:** https://github.com/karan11619/E-CommerceStore

**Docker Hub:** https://hub.docker.com/u/karan11619

**Region:** `ap-south-1`

**Status: READY FOR SUBMISSION 🚀**
