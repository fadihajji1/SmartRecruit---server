# SmartRecruit â€” Local Setup and Testing Guide

## 1. Project Overview

SmartRecruit is a recruitment platform built with Spring Boot microservices.

## 2. Prerequisites

Install the following software before running the project.

| Software       | Requirement           | Download                                                                                               |
| -------------- | --------------------- | ------------------------------------------------------------------------------------------------------ |
| Git            | Latest stable version | [https://git-scm.com/downloads](https://git-scm.com/downloads)                                         |
| Java JDK       | 25 (LTS)              | [https://adoptium.net/temurin/releases/?version=25](https://adoptium.net/temurin/releases/?version=25) |
| Docker Desktop | Latest stable version | [https://www.docker.com/products/docker-desktop/](https://www.docker.com/products/docker-desktop/)     |
| IDE            | Optional              | [https://code.visualstudio.com/](https://code.visualstudio.com/)                                       |

Important: Docker Desktop must be running before starting the project.

## 3. Obtain the Project

#### Clone the Git repository

```powershell
git clone <REPOSITORY_URL>
cd <REPOSITORY_FOLDER>
```

## 4. Configure Environment Variables

Copy `.env.example` to `.env` in the project root. The example includes local development credentials and all configurable port settings.

```powershell
Copy-Item .env.example .env
```

When a port is already in use, change its corresponding setting in `.env`. For the gateway and identity service, `API_GATEWAY_PORT` and `IDENTITY_SERVICE_PORT` set both the application port and its host mapping. Other application `*_SERVICE_PORT` settings configure service destinations inside the Docker network.

CV text sent for analysis is capped at **500,000 characters** in both candidate-ai-service and cv-ml-service. The candidate service truncates extracted text at that limit; the Python service accepts up to the same limit.

### generate jwt secret

1. in powershell:

```
$bytes = New-Object byte[] 32
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
$rng.GetBytes($bytes)
$secret = [Convert]::ToBase64String($bytes)
$rng.Dispose()
$secret
```

2. Copy the generated secret to `JWT_SECRET` in `.env`.

Important: Use a randomly generated JWT secret. Never commit `.env` or share production credentials.

---

## 5. Build and Start the Project

### Local run

Use Java 25. From `SmartRecruit---server-master`, `run-all.bat` builds the backend and frontend before starting the local stack. From the workspace root, `launch-backend-nobuild.bat` starts the backend without rebuilding. Start the ML service separately from the workspace root with `start-ml-service.bat`; it serves on port 8000. Sign in to the local administrator account with the `ADMIN_EMAIL` and `ADMIN_PASSWORD` values in `.env` (do not copy credentials into documentation or source control). Recruiters can add optional LinkedIn-style post text and upload a JPEG, PNG, or WebP image up to 2 MB to a job post.

Docker Compose starts : Configured databases, Redis, Kafka, Kafka UI, MinIO, pgAdmin, Identity Service, and API Gateway.
Docker Compose manages both infrastructure services and application microservices.

Open PowerShell in the project root.

> **Note on Service Profiles:**  
> `profiles: ["app"]` is configured in `docker-compose.yml` for application services (such as `identity-service`, `api-gateway`, etc.) to separate them from infrastructure containers (PostgreSQL databases, MinIO, Kafka, Redis, pgAdmin, Zipkin).
>
> - `docker compose up -d`: Starts only the infrastructure containers.
> - `docker compose --profile app up -d`: Starts all containers, building and running the application services alongside infrastructure.

### Step 1 â€” Start application images from dockerfile (for development only)

```powershell
#### start all containers without building images
docker compose --profile app up -d

# or â€” Start the services without build
docker compose up -d --no-build
```

> **Note**: when starting service in Vscode OR when running Second Command and says port is in use then start use this command to start containers without building:

> docker compose --profile app up -d

### Step 2 â€” Build the services (only for deploying to Kubernetes)

```powershell
# Build services
docker compose build

### or â€” Start all containers and build application services with profile "app"
docker compose --profile app up -d --build
```

### Step 3 â€” Check container status

```powershell
 docker compose ps
```

## 6. Access the Local Services

When the containers are running, use these addresses.

| Component                   | Address                                                                        |
| --------------------------- | ------------------------------------------------------------------------------ |
| API Gateway                 | [http://localhost:8080](http://localhost:8080)                                 |
| Identity Service            | [http://localhost:8082](http://localhost:8082)                                 |
| Identity Service Swagger UI | [http://localhost:8082/swagger-ui.html](http://localhost:8082/swagger-ui.html) |
| Kafka UI                    | [http://localhost:8081](http://localhost:8081)                                 |
| MinIO Console               | [http://localhost:9003](http://localhost:9003)                                 |
| pgAdmin                     | [http://localhost:5050](http://localhost:5050)                                 |
| Identity PostgreSQL         | `localhost:5433`                                                               |
| Recruitment PostgreSQL      | `localhost:5434`                                                               |
| Candidate/AI PostgreSQL     | `localhost:5435`                                                               |
| Subscription PostgreSQL     | `localhost:5436`                                                               |
| Interview PostgreSQL        | `localhost:5437`                                                               |
| Notification PostgreSQL     | `localhost:5438`                                                               |
| Analytics PostgreSQL        | `localhost:5439`                                                               |
| Redis                       | `localhost:6380`                                                               |
| Kafka                       | `localhost:9093`                                                               |
| MinIO S3 API                | [http://localhost:9002](http://localhost:9002)                                 |
| Swagger-ui                  | [http://localhost:8082/swagger-ui.html](http://localhost:8082/swagger-ui.html) |

> **Important:** These are the default addresses. To resolve a port conflict, change the corresponding port value in `.env` and restart the stack with `docker compose up -d`.

> In case of port conflict, change the corresponding port value in `.env` and restart the stack with `docker compose --profile app up -d`. Keep application service ports aligned with each service's actual listening port.

### pgAdmin Server Configuration

When logging into pgAdmin at [http://localhost:5050](http://localhost:5050), use the credentials configured in `.env`.

> **Note:** Because pgAdmin runs inside the Docker network, use the internal service hostname (e.g. `identity-db`) and port `5432`, **not** `localhost` or mapped host ports.

Register each service database under **Servers > Register > Server...**:

| Service            | General: **Name** | Connection: **Host** | Connection: **Port** | Connection: **Maintenance DB** | Connection: **Username** | Connection: **Password** |
| :----------------- | :---------------- | :------------------- | :------------------- | :----------------------------- | :----------------------- | :----------------------- |
| **Identity**       | `Identity DB`     | `identity-db`        | `5432`               | `identity_db`                  | `smartrecruit`           | value from `.env`               |
| **Recruitment**    | `Recruitment DB`  | `recruitment-db`     | `5432`               | `recruitment_db`               | `smartrecruit`           | value from `.env`               |
| **Candidate / AI** | `Candidate DB`    | `candidate-db`       | `5432`               | `candidate_db`                 | `smartrecruit`           | value from `.env`               |
| **Subscription**   | `Subscription DB` | `subscription-db`    | `5432`               | `subscription_db`              | `smartrecruit`           | value from `.env`               |
| **Interview**      | `Interview DB`    | `interview-db`       | `5432`               | `interview_db`                 | `smartrecruit`           | value from `.env`               |
| **Notification**   | `Notification DB` | `notification-db`    | `5432`               | `notification_db`              | `smartrecruit`           | value from `.env`               |
| **Analytics**      | `Analytics DB`    | `analytics-db`       | `5432`               | `analytics_db`                 | `smartrecruit`           | value from `.env`               |

_(Use the `POSTGRES_PASSWORD` from your `.env` file if customized)._

## 7. Initialize MinIO Storage

Open the MinIO Console:

[http://localhost:9003](http://localhost:9003)

Sign in using the values configured in `.env`.

Create the private bucket configured by `MINIO_BUCKET`, normally:

```text
smartrecruit-private
```

If the application requires additional buckets, create them according to the current Identity Service storage configuration.

---

## 8. Test the Identity Service

### Open Swagger UI

[http://localhost:8082/swagger-ui.html](http://localhost:8082/swagger-ui.html)

Review the endpoints exposed by the Identity Service.

### Default Platform Administrator Account

The Identity Service provisions a platform administrator on startup using the credentials configured in `.env`:

- **Email:** value of `ADMIN_EMAIL` in `.env`
- **Password:** value of `ADMIN_PASSWORD` in `.env`
- **Role:** `PLATFORM_ADMINISTRATOR`
- **Status:** `ACTIVE`

Set a private password in `.env`; the insecure `admin` password is rejected outside the `dev` profile. Never use the example development password outside a local environment.

---

## 9. Troubleshooting

### Port already in use

Check the affected port:

```powershell
netstat -ano | findstr :8080
```

If a port is occupied (in use), stop the conflicting application or change its corresponding port value in `.env`, then restart the stack with `docker compose up -d`.
If a port is occupied, stop the conflicting application or change its corresponding port value in `.env`, then restart the stack with `docker compose --profile app up -d`.

---

## 10. Stop the Project

Stop the containers without deleting local data:

```powershell
# stop the containers only but keep the volumes
docker compose stop
# or
# stop the containers and remove the containers but keep the volumes
docker compose down
```

Start them again later with:

```powershell
# Start all containers including application services
docker compose --profile app up -d

# Or start only infrastructure containers
docker compose up -d
```

## 11. Reset the Development Environment

**Warning: This permanently deletes the Docker volumes managed by this Compose project**, including local database records, Redis data, Kafka data, MinIO files, and pgAdmin state.

Use this only when a clean development environment is required:

```powershell
docker compose down --volumes --remove-orphans
docker compose down -v
docker compose up --build -d
docker compose --profile app up --build -d
```

## "docker compose stop" vs "docker compose down" vs "docker compose down -v" command Summary

| Command                  | Stops containers | Removes containers | Removes networks | Removes volumes         |
| ------------------------ | ---------------- | ------------------ | ---------------- | ----------------------- |
| `docker compose stop`    | âœ…               | âŒ                 | âŒ               | âŒ                      |
| `docker compose down`    | âœ…               | âœ…                 | âœ…               | âŒ (named volumes kept) |
| `docker compose down -v` | âœ…               | âœ…                 | âœ…               | âœ… (data deleted)       |

---

## 12. Build and Cache Maintenance

### Clear Maven build output

From your project root, in PowerShell:

```powershell
.\mvnw.cmd clean
```

If you don't have the Maven Wrapper, use:

```powershell
mvn clean
```

This removes generated build output such as `target/`; it does not delete your source code or PostgreSQL data.

or

skip tests

```
mvn clean package -DskipTests
```

### Clear Docker build cache

To remove unused Docker build cache:

```powershell
docker builder prune
```

To remove all unused build cache:

```powershell
docker builder prune --all
```

This does not delete your database volumes.

### Rebuild SmartRecruit application images

After changing Java code or the Dockerfile:

```powershell
docker compose build --no-cache identity-service api-gateway
docker compose up -d --force-recreate identity-service api-gateway
```

This rebuilds those two services without using cached build layers.

### Clear Redis cache

To clear all cached Redis data:

```powershell
docker exec -it smartrecruit-redis redis-cli --no-auth-warning -a "YOUR_REDIS_PASSWORD" FLUSHDB
```

Replace `YOUR_REDIS_PASSWORD` with the value from your `.env` file. This deletes all keys in the selected Redis database, so use it only if that database contains disposable cache data.

```

```

## Deployment

SmartRecruit runs on Kubernetes: locally on kind (`scripts/local-up.ps1`) and on AWS (Terraform, k3s, Helm, GitHub Actions).
See [docs/devops.md](docs/devops.md) for the architecture and [docs/runbook.md](docs/runbook.md) for the procedures.
