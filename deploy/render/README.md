# Deploying on Render with one PostgreSQL database

All microservices share **one** Render PostgreSQL database. Each service keeps its tables in **its own schema**
(`identity`, `recruitment`, `candidate`, `interview`, `subscription`, `notification`, `analytics`), so Flyway histories
and tables never collide. Flyway creates each schema on first start; nothing to create by hand.

How it works, per service:
- `*_DB_URL=jdbc:postgresql://HOST:5432/DBNAME?currentSchema=<schema>`: queries use the service's schema
- `SPRING_FLYWAY_SCHEMAS` / `SPRING_FLYWAY_DEFAULT_SCHEMA=<schema>`: migrations and history go to that schema

Render gives an internal URL like `postgresql://USER:PASSWORD@HOST/DBNAME`. Use HOST (e.g. `dpg-xxxx-a`), port 5432,
DBNAME, USER as `*_DB_USERNAME` and PASSWORD as `POSTGRES_PASSWORD`.

For each service: New > Web Service > this repo > Runtime Docker > Dockerfile at repo root, then paste its `.env` file
from this folder into Environment > Add from .env. Replace every placeholder. `MODULE` and `APP_JAR` are passed to the
Docker build. Replace the `http://<service>:10000` URLs with each service's internal address from Render.

Kafka and S3 storage are not offered by Render: use an external provider and fill `KAFKA_BOOTSTRAP_SERVERS`
(plus `SPRING_KAFKA_PROPERTIES_SECURITY_PROTOCOL`, `..._SASL_MECHANISM`, `..._SASL_JAAS_CONFIG` if it needs SASL)
and the `MINIO_*` variables.
