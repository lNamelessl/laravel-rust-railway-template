# Laravel Rust Production Starter on Railway

[Laravel Rust](https://laravel.com/rust/docs) is the Laravel framework written in Rust: routing, an ORM, migrations, queues, scheduling, sessions and Inertia. This starter deploys a Laravel Rust app **with the production pieces already wired**: a web service that runs the migrations and serves the app, a queue worker, a scheduler and Postgres. **Nothing to fill in at deploy time.** Every secret is generated per deployment, and every setting is derived from the platform or baked into the image.

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/deploy/laravel-rust-production-starter)

**What is pinned:** the `laravel/rust` skeleton at tag **v0.3.0** (commit `fbfe5334`), the framework crate `laravel-rust` **0.3.0** (both 2026-12-08), Rust 1.100.1, Node 24.24 and PostgreSQL 18.7. Every dependency's exact version is in `Cargo.lock`. **Beta software:** Laravel Rust is pre-1.0 and may ship breaking changes before 1.0. v0.3.0 is its tenth release in under two weeks, so this template builds one exact version.

## After deploying — see it working in five steps

There are no deploy-form prompts. Four services come up: **web**, **worker**, **scheduler** and **Postgres**. The first build compiles the application, so give it about eight minutes.

1. **Wait for the web service to go green.** Railway requests `GET /up` before it marks a deployment successful, so green means the migrations ran and the app is answering.
2. **Open the web service's public URL.** You get the skeleton's welcome page: an Inertia page rendered by Rust, with React, TypeScript and Tailwind assets built during the Docker build.
3. **See the scheduler work.** In the **scheduler** service's Deploy Logs, one task is listed every minute: `app::console::dispatch_demo_run` with its duration.
4. **See the worker work.** In the **worker** service's Deploy Logs, the job it queued follows within seconds: `jobs::record_demo_run::RecordDemoRun 21.9ms`. Each run is stored as a row in the `demo_runs` table.
5. **Take the code, and turn the demo off** when you start building. Both are described below.

If a service cannot reach Postgres, its Deploy Logs print the application's error and what to check. Fix the variable and Railway redeploys the service.

## Variables (all automatic)

| Setting | Value | Where it comes from |
|---|---|---|
| `APP_KEY` | 32 random characters, new in every deployment | Generated on **web** at deploy time. **worker** and **scheduler** reference it, so all three encrypt with the same key. |
| `APP_URL` | The public URL of the web service | Derived from the Railway domain |
| `DATABASE_URL` | The private Postgres URL | Wired to the Postgres service |
| `POSTGRES_PASSWORD`, `PGDATA`, `PGHOST`, `PGPASSWORD`, `DATABASE_URL` on Postgres | Random password, volume path, private hostname | Generated or derived by Railway on the Postgres service |
| `APP_ENV`, `APP_DEBUG` | `production`, `false` | Baked into the image |
| `SESSION_DRIVER`, `CACHE_STORE`, `QUEUE_CONNECTION` | `database` | Baked into the image. Sessions, cache and queued jobs live in Postgres, so no Redis is needed and every service sees the same data. |
| `LOG_CHANNEL` | `stderr` | Baked into the image, so logs reach Deploy Logs |
| `STARTER_DEMO` | `true` | Baked into the image. Set it to `false` on **scheduler** to stop the demo job. |
| Listen address and port | All interfaces, Railway's `PORT` | Handled by `entrypoint.sh` |

Keep `APP_KEY` as it is. It encrypts session cookies and anything else the application encrypts: replacing it logs everyone out and makes anything encrypted with the old key unreadable.

## Honest limits (measured on Railway)

| Limit | Reality |
|---|---|
| Idle memory | web, worker and scheduler idle at about 30 to 50 MB each, Postgres at about 60 to 70 MB: roughly 180 to 220 MB in total. |
| First build | A fresh deployment compiles the dependencies three times, once per service, in parallel. Each compile took about 5 minutes on a builder with 4 CPUs, and the services were green 6 to 8 minutes after the deploy started. One compile in nine took 15 minutes on a slower builder, so allow for that. Each build peaks at about 3 GB of memory. |
| Later builds | A push of your own change reuses the compiled dependencies and rebuilds only the application: about 25 seconds of compiling per service, and all three services green again within about a minute. |
| Framework status | Laravel Rust is in beta, before 1.0. Treat an upgrade of `laravel-rust` as a change to review, and read the framework's upgrade guide first. |
| What the app does | It is a skeleton with a welcome page and `GET /api/version`. It has no sign-up, log in or log out pages yet: add them from the [authentication guide](https://laravel.com/rust/docs/authentication). |
| The demo | While on, it writes one row to `demo_runs` a minute and deletes rows older than seven days. Turn it off once you have your own tasks. |
| Cargo features | Only `database-postgres` is compiled in. Before you use Redis or Amazon SQS, add the `redis` or `sqs` feature of `laravel-rust` in `Cargo.toml` and push. |
| File storage | Files on the `local` and `public` disks live on the web service's volume and survive redeploys. The worker and the scheduler do **not** share that volume: a job that must read an uploaded file needs object storage, such as an S3-compatible bucket. |
| Volume size | Railway creates the web volume at its default size of 5 GB. Check Railway's pricing for how volume storage is billed, and shrink or detach the volume if you will not upload files. |
| Email | Mail is written to the log, not sent (`MAIL_MAILER=log`). Configure a mail provider before you rely on email. |
| Custom domain | In production the framework only answers for the host in `APP_URL`. After you add a custom domain, set `APP_URL` to the new `https` address on the web service. |
| Queue throughput | One worker handles one job at a time and polls every three seconds when idle. Add worker replicas, or change its start command to `/app/entrypoint.sh worker --concurrency=4`, when jobs queue up. |
| Probes | Only the web service has an HTTP health check. The worker, the scheduler and Postgres serve no HTTP route. |

## Take the code with you

1. Fork this repository on GitHub, or click **Use this template**.
2. In your Railway project, open the **web** service and edit its **Source** setting so it points at your fork and its `main` branch.
3. Do the same for **worker** and **scheduler**. All three build the same image from your fork. Their variables, start commands and the health check stay as they are.
4. Push a change. Railway rebuilds and redeploys the three services.

After you change `Cargo.toml`, commit the `Cargo.lock` that Cargo writes for it. The Docker build runs `cargo build --locked`, so the two files have to agree.

## What we changed

Everything outside this list is the upstream skeleton, byte for byte. The repository's first commit is the untouched upstream tree.

- `Cargo.toml`: `laravel-rust` is pinned to `=0.3.0`, and its features are `["database-postgres"]`. The skeleton also enables `redis` and `sqs`, which this stack does not use; they make the build about a quarter slower.
- `Cargo.lock` (new): the exact versions of all 398 dependencies, generated by Cargo.
- `src/app.rs`: trust Railway's edge proxy (`100.64.0.0/10`), so the visitor's address, HTTPS and the public host come from the forwarded headers.
- `entrypoint.sh` (new): copies Railway's `PORT` to the framework's `SERVER_PORT`, waits for Postgres in a bounded loop, runs the migrations on the web service, and hands a mounted volume to the application's user.
- `Dockerfile`, `.dockerignore` and `build-metrics.sh` (new): a four-stage build with the dependencies in their own layer, every base image pinned by digest, a non-root application user, the production settings baked in, and the time and memory of each Cargo step printed in the build log.
- The demo: `src/jobs/record_demo_run.rs`, the migration that creates `demo_runs`, the schedule entry in `src/console/mod.rs`, `STARTER_DEMO` in `src/config/services.rs` and `.env.example`.
- `NOTICE.md` and this README. The application's own pages, routes and tests are upstream's.

# Deploy and Host

## About Hosting

Four services are provisioned in one Railway project:

- **web** builds the repository with a multi-stage Dockerfile: Node 24.24 runs `npm ci` and `npm run build`, Rust 1.100.1 compiles the dependencies and then one release binary, and an Alpine 3.24.4 runtime holds the binary, `public/`, `resources/`, `storage/` and `entrypoint.sh`. The base images are pinned by digest in the Dockerfile. The service has the public domain, the health check `up`, and a volume at `/app/storage`.
- **worker** and **scheduler** use the same build with the start commands `/app/entrypoint.sh worker` and `/app/entrypoint.sh scheduler`.
- **Postgres** runs Railway's PostgreSQL 18.7 image, pinned by digest to `sha256:503144c92a2c5787079f7052209391935ea773b679009a2486401dff8af9997b`, with a persistent volume. It has no public domain.

Only the web service runs migrations. The other two wait until none are pending, so a fresh deployment never reads a table that does not exist yet. `/up` answers before any middleware runs, so Railway's health check needs no session and works on any host. A redeploy applies only the migrations that have not run yet.

## Why Deploy

- **One click, zero prompts.** The framework's own deployment guide has you build the assets, compile the binary, generate a key, attach a database, run the migrations, and start a worker and a scheduler. This template does all of it from one page, with a new `APP_KEY` and database password in every deployment.
- **The production shape.** Sessions, cache and queued jobs use Postgres, so the three application services agree with each other and no Redis is needed. A volume keeps uploaded files across redeploys.
- **Worker and scheduler already running.** Laravel Cloud leaves them as toggles to find and switch on. Here you can watch the pipeline before you write a line of code.
- **Pinned and inspectable.** The skeleton tag, the crate version, every dependency in `Cargo.lock` and the base image digests are recorded here and in `NOTICE.md`.
- **Health-gated deploys.** Railway only calls a web deployment successful after `/up` answers.

## Common Use Cases

- The starting point for a new full-stack application in Rust, with its database, queue and schedule already wired.
- A server-rendered React front end through Inertia, with API routes on the same service.
- An API with background work: queued jobs for slow tasks and scheduled tasks for recurring ones.
- A working reference for a production configuration of Laravel Rust.

## Dependencies for

- A **Railway account**. The four services idle at about a fifth of a gigabyte of memory.
- **Rust 1.99 or later and a local Postgres** only if you run the application on your own machine.
- Nothing else at deploy time: no API keys, no SMTP credentials, no Redis. Optional after deploy: an S3-compatible bucket for files that jobs must read, and a mail provider.

### Deployment Dependencies

- Laravel Rust framework crate `laravel-rust` 0.3.0 (MIT, https://github.com/laravel/rust-framework), required by `Cargo.toml` and compiled into the binary.
- Laravel Rust application skeleton `laravel/rust` at tag `v0.3.0`, commit `fbfe5334914f8dcb3808d6ca4233a80dc5bbc2a2` (MIT, https://github.com/laravel/rust). See `NOTICE.md`.
- 398 further Rust dependencies at the exact versions in `Cargo.lock`, and the frontend packages in `package-lock.json`.
- Base images by digest: `node:24.24-alpine3.24`, `rust:1.100.1-alpine3.24` and `alpine:3.24.4`, with the digests recorded in the Dockerfile.
- Railway private networking between the three application services and Postgres. Postgres is not exposed publicly.
