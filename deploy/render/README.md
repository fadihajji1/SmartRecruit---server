# Deploying on Render: one database per microservice

Each microservice owns its own database (database-per-service). On Render they all live on **one** PostgreSQL
instance, so you pay for a single database server:

| Service | Database |
|---|---|
| identity-service | `identity_db` |
| recruitment-service | `recruitment_db` |
| candidate-ai-service | `candidate_db` |
| interview-service | `interview_db` |
| subscription-service | `subscription_db` |
| notification-service | `notification_db` |
| analytics-service | `analytics_db` |

## 1. Create the databases (once)

Connect to the Render instance with its **External** URL (psql, pgAdmin or DBeaver) and run:

```sql
CREATE DATABASE identity_db;
CREATE DATABASE recruitment_db;
CREATE DATABASE candidate_db;
CREATE DATABASE interview_db;
CREATE DATABASE subscription_db;
CREATE DATABASE notification_db;
CREATE DATABASE analytics_db;
```

Flyway creates the tables when each service starts.

## 2. Configure each service

Render gives an internal URL like `postgresql://USER:PASSWORD@HOST/DBNAME`. In the `.env` files of this folder, replace
`dpg-XXXX-a` with HOST, `user` with USER and `YOUR_DB_PASSWORD` with PASSWORD, then paste each file into
Render > the service > Environment > Add from .env. Never commit the real password.

For each service: New > Web Service > this repo > Runtime Docker > Dockerfile at repo root. `MODULE` and `APP_JAR`
are passed to the Docker build. Replace the `http://<service>:10000` URLs with each service's internal address from Render.

Kafka and S3 storage are not offered by Render: use an external provider and fill `KAFKA_BOOTSTRAP_SERVERS`
(plus `SPRING_KAFKA_PROPERTIES_SECURITY_PROTOCOL`, `..._SASL_MECHANISM`, `..._SASL_JAAS_CONFIG` if it needs SASL)
and the `MINIO_*` variables.
