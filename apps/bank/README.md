# bank

Spring Boot service. PostgreSQL settings live in `src/main/resources/application.yaml` and are filled from environment variables.

Each deployment is one bank: set `BANK_IDENTIFIER` (e.g. `city`, `ucb`, `brac`) and `BANK_NAME`. Addresses at this bank look like `name@<identifier>`.

## Environment

Copy the example file and edit it:

```bash
cp .env.example .env
```

`.env` is gitignored. `.env.example` is the committed template.

| Variable | Purpose |
| --- | --- |
| `SPRING_DATASOURCE_URL` | JDBC URL, including the database name |
| `SPRING_DATASOURCE_USERNAME` | Database user |
| `SPRING_DATASOURCE_PASSWORD` | Database password |
| `FIREBASE_SERVICE_ACCOUNT` | Path to the Firebase service-account JSON key for push notifications — or the JSON itself inline (multiline). Leave empty to disable push. |
| `AVATAR_STORAGE_DIR` | Directory for uploaded avatars. Mount a persistent volume here in deployment. |

`application.yaml` references those names directly:

```yaml
spring:
  datasource:
    url: ${SPRING_DATASOURCE_URL}
    username: ${SPRING_DATASOURCE_USERNAME}
    password: ${SPRING_DATASOURCE_PASSWORD}
```

Hibernate uses `ddl-auto: update`, so the schema is updated from entities on startup.

### Local Postgres

`.env.example` targets a database named `bank` on localhost:

```
SPRING_DATASOURCE_URL=jdbc:postgresql://localhost:5432/bank?sslmode=require
SPRING_DATASOURCE_USERNAME=postgres
SPRING_DATASOURCE_PASSWORD=postgres
```

Create that database before starting the app. Drop `sslmode=require` if the local server does not use TLS.

### Neon

Put the host and database in the URL. Keep the user and password in their own variables:

```
SPRING_DATASOURCE_URL=jdbc:postgresql://<host>/<database>?sslmode=require&channelBinding=require
SPRING_DATASOURCE_USERNAME=<user>
SPRING_DATASOURCE_PASSWORD=<password>
```

## Docker

Build from the repository root — the image build needs `libs/common`:

```bash
docker build -f apps/bank/Dockerfile -t synapse/bank .
```

Run with the same environment variables as `bootRun` (see Environment above).
Avatars are written under `AVATAR_STORAGE_DIR` (default `data/avatars`) — mount
a persistent volume there in deployment, the container filesystem is ephemeral.

## Run

From this directory:

```bash
./gradlew bootRun
```

`bootRun` reads `.env` and exports each `KEY=VALUE` line into the process. Lines that are empty, comments, or missing `=` are skipped.

The app listens on port 9090. Set `SERVER_PORT` to use another port.

Running from an IDE does not load `.env`. Export the same three variables in the run configuration, or start the app with `./gradlew bootRun`.
