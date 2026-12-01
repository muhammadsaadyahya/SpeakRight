# Technical prep: Backend

_Generated from `backend/app/learn/tech/backend/` (edit the JSON, then re-run `scripts/tech_bank_md.py`)._

Source: Drafted for SpeakRight (owner review pending): backend engineering for web/mobile apps (FastAPI and Node.js examples).

11 topics, 132 questions. Each question: depth, type, and the points a good answer covers (the judge's checklist).

## Contents

- **1. APIs and frameworks**: BE-1 REST API design, BE-2 Inside backend frameworks: FastAPI and Node.js
- **2. Data and auth**: BE-3 Databases from the backend, BE-4 Authentication and authorization, BE-5 Caching in the backend
- **3. Async work, reliability and quality**: BE-6 Background jobs and message queues, BE-7 Error handling, logging and observability, BE-8 Testing backends, BE-9 Backend security (OWASP basics), BE-10 Deploying and scaling backends, BE-11 Concurrency and race conditions in backends

---

## 1. APIs and frameworks

### BE-1 · REST API design

_Resources and verbs, status codes, request validation, pagination, filtering, versioning, idempotency, documentation_  
File: `be_rest_api.json`

**Key points**

- Design APIs around resources (/users/42/orders) and HTTP verbs; keep them stateless and consistent.
- Return correct status codes and a consistent error body; validate every input on the server.
- Large lists need pagination (cursor for big/fast-changing data), filtering and sorting parameters.
- Version the API (/v1) so old clients keep working; prefer adding fields over changing them.
- Idempotency keys for unsafe retries; document with OpenAPI (FastAPI generates it automatically).

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What makes a good REST API? | resource-based URLs, nouns not verbs; correct HTTP methods and status codes; stateless, consistent naming and errors; documented |
| 2 | Fundamentals | Theory | Which status code would you return for: created, invalid input, not logged in, forbidden, not found, server crash? | 201 Created; 400 or 422 for invalid input; 401 not authenticated, 403 forbidden; 404 not found, 500 server error |
| 3 | Fundamentals | Daily life | Explain an API with a daily-life example. | a restaurant menu and waiter; you order from the menu (defined requests); the kitchen is hidden (implementation); you get a defined response (your dish) |
| 4 | Fundamentals | Theory | PUT vs PATCH vs POST? | POST creates (not idempotent); PUT replaces the whole resource (idempotent); PATCH updates part of it; choose by semantics |
| 5 | Intermediate | Theory | Offset vs cursor pagination: when do you use each? | offset: simple, jump to page N, slow on deep pages; cursor: fast and stable for large or changing data; infinite scroll prefers cursor; admin tables may use offset |
| 6 | Intermediate | Theory | How should an API report errors? | correct status code; consistent JSON body: code, message, details/fields; no stack traces or secrets; tell clients whether to retry |
| 7 | Intermediate | Scenario | Design the endpoints for a simple notes app. | GET /notes (paginated), POST /notes; GET/PATCH/DELETE /notes/{id}; auth: only the owner's notes; validation and timestamps |
| 8 | Intermediate | Theory | How do you version an API, and why? | /v1 in the path or a header; mobile clients update slowly; breaking changes go to a new version; deprecate old versions with notice |
| 9 | Intermediate | Theory | Why must validation happen on the server even if the client validates? | clients can be bypassed (curl, modified apps); server is the source of truth; protects the database and security; client validation is only for UX |
| 10 | Advanced | Theory | What is HATEOAS, and do real APIs use it? | responses include links to related actions; clients discover the API by following links; rarely fully used in practice; most APIs rely on documentation instead |
| 11 | Advanced | Scenario | A client retries 'POST /payments' after a timeout. How do you prevent a duplicate payment? | idempotency key header; store key + response; return the stored response on retry; unique constraint in the database |
| 12 | Advanced | Theory | REST vs GraphQL vs gRPC for a backend serving a mobile app and internal services? | REST: simple, cacheable public API; GraphQL: flexible fields for complex UIs; gRPC: fast typed service-to-service; mix is common |

### BE-2 · Inside backend frameworks: FastAPI and Node.js

_Request lifecycle, routing, middleware, dependency injection, ASGI/WSGI, the Node event loop, async I/O_  
File: `be_frameworks.json`

**Key points**

- A request passes through the server (Uvicorn/Node), middleware (logging, CORS, auth), routing, validation, the handler, then serialisation of the response.
- FastAPI: ASGI, async, Pydantic validation, dependency injection (Depends) for DB sessions/auth, auto OpenAPI docs.
- Node.js: single-threaded event loop with non-blocking I/O; CPU-heavy work blocks every request (use worker threads or separate services).
- Async I/O helps when waiting on network/DB; it doesn't make CPU work faster.
- Middleware is for cross-cutting concerns; keep business logic in services, not in route handlers.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What happens to a request inside a framework like FastAPI or Express? | server receives it; middleware runs (logging, CORS, auth); router picks the handler, input validated; handler runs, response serialised and sent |
| 2 | Fundamentals | Theory | What is middleware? Give examples. | code that runs before/after every request; logging, CORS, authentication, compression; cross-cutting concerns; order matters |
| 3 | Fundamentals | Daily life | Explain the Node.js event loop with a daily-life example. | one waiter serving many tables; takes an order, gives it to the kitchen, serves another table while it cooks; doesn't stand waiting at the kitchen; but if the waiter starts cooking himself, everyone waits |
| 4 | Fundamentals | Theory | What is dependency injection in FastAPI, and why is it useful? | Depends() provides things a handler needs (DB session, current user, settings); handlers don't create their own dependencies; easy to swap in tests; reusable and composable |
| 5 | Intermediate | Theory | Why does a CPU-heavy task in a Node.js request handler slow down all users? | single thread runs JavaScript; the event loop is blocked; other requests wait; use worker threads, a queue or another service |
| 6 | Intermediate | Theory | When does async/await actually improve performance? | when waiting on I/O (DB, HTTP, files); the server handles other requests while waiting; no gain for CPU-bound work; blocking calls inside async code ruin it |
| 7 | Intermediate | Theory | WSGI vs ASGI? | WSGI: synchronous Python interface (Flask, Django classic); ASGI: async, supports WebSockets and long connections (FastAPI); ASGI handles many concurrent I/O-bound requests; both need a server (Gunicorn/Uvicorn) |
| 8 | Intermediate | Scenario | In FastAPI you call a synchronous library (e.g. heavy audio processing) inside an async endpoint. What goes wrong and how do you fix it? | it blocks the event loop; all other requests stall; run it in a thread pool (run_in_threadpool) or a process pool; or offload to a background worker |
| 9 | Intermediate | Theory | How do you structure a backend project so it stays maintainable? | routes thin, logic in services; separate data access layer; config from environment; tests per layer |
| 10 | Advanced | Theory | How does Pydantic validation help security and reliability? | rejects wrong types and missing fields early; limits sizes (max_length); clear 422 errors; prevents bad data reaching the database |
| 11 | Advanced | Scenario | You need to handle 10,000 concurrent WebSocket connections. Node.js or FastAPI, and what matters more? | both can do it with async I/O; memory per connection and OS limits; horizontal scaling with sticky routing / pub-sub; the language matters less than architecture |
| 12 | Advanced | Theory | What is the difference between concurrency and parallelism in backend servers? | concurrency: many tasks in progress, interleaved; parallelism: running at the same time on multiple cores; async gives concurrency on one thread; multiple workers/processes give parallelism |

---

## 2. Data and auth

### BE-3 · Databases from the backend

_ORMs vs SQL, connection pools, transactions, the N+1 problem, migrations, choosing indexes_  
File: `be_db_access.json`

**Key points**

- ORMs (SQLAlchemy, Prisma, Django ORM) map tables to objects: faster development, but hide expensive queries.
- Connection pools reuse database connections; opening one per request is slow and can exhaust the database.
- Wrap related writes in a transaction so they succeed or fail together.
- N+1 problem: one query for a list + one per item; fix with joins/eager loading or batching.
- Schema changes go through versioned migrations (Alembic, Prisma migrate); add indexes for real query patterns.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is an ORM, and what are its pros and cons? | maps tables/rows to classes/objects; faster development, less SQL; can generate inefficient queries; hides what's happening; learn the SQL it emits |
| 2 | Fundamentals | Theory | Why use a connection pool? | opening connections is slow; reuse a set of open connections; limits concurrent connections to the database; configure pool size |
| 3 | Fundamentals | Daily life | Explain a connection pool with a daily-life example. | a taxi stand with a fixed number of taxis waiting; passengers take a ready taxi instead of buying a car; taxis come back for the next passenger; too few taxis means a queue |
| 4 | Fundamentals | Theory | What is a database migration? | versioned script that changes the schema; applied in order on every environment; tracked in git; can be rolled back |
| 5 | Intermediate | Theory | What is the N+1 query problem, and how do you fix it? | 1 query for the list, then 1 per item; 100 items = 101 queries; fix with JOIN / eager loading / IN batch query; detect with query logging |
| 6 | Intermediate | Scenario | Creating an order must insert the order, its items, and reduce stock. How do you make it safe? | one database transaction; roll back on any failure; lock or conditionally update stock (stock >= qty); handle concurrency |
| 7 | Intermediate | Theory | Raw SQL vs ORM: when would you drop down to raw SQL? | complex reporting queries; performance-critical paths; database-specific features; keep it parameterised |
| 8 | Intermediate | Theory | How do you choose which indexes to add? | look at actual slow queries (logs, EXPLAIN); index WHERE, JOIN and ORDER BY columns; composite index order matters; indexes slow writes |
| 9 | Intermediate | Scenario | Your API is fast locally but slow in production with real data. What do you check first? | slow query log / APM traces; missing indexes on large tables; N+1 queries; connection pool exhaustion |
| 10 | Advanced | Theory | How do you run migrations without downtime? | backwards-compatible steps (expand, migrate, contract); add nullable column, backfill, then enforce; avoid long locks on big tables; deploy code and schema in safe order |
| 11 | Advanced | Theory | What is optimistic locking, and when would a backend use it? | version column checked on update; update fails if someone changed the row; no locks held while the user edits; good when conflicts are rare |
| 12 | Advanced | Scenario | Reads are overwhelming your primary database. What backend changes help? | cache hot reads (Redis); read replicas for read-only queries; optimise queries and indexes; paginate and avoid SELECT * |

### BE-4 · Authentication and authorization

_Password hashing, sessions vs JWT, access and refresh tokens, OAuth/Google login, roles and permissions_  
File: `be_auth.json`

**Key points**

- Authentication proves who the user is; authorization decides what they can do.
- Hash passwords with bcrypt/Argon2 (salted, slow); never store or log plain passwords.
- Sessions: server-side state + cookie, easy to revoke. JWT: signed stateless token; use short-lived access tokens + refresh tokens.
- OAuth 2.0 / OpenID Connect for 'Login with Google'; don't build your own crypto.
- Authorization: role-based (RBAC) or attribute-based checks on every request, on the server; check ownership of resources (no IDOR).

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | Authentication vs authorization? | authentication: who you are; authorization: what you're allowed to do; authentication first; 401 vs 403 |
| 2 | Fundamentals | Theory | How should passwords be stored? | hashed with bcrypt/Argon2; unique salt per password; slow on purpose; never plain text or reversible encryption |
| 3 | Fundamentals | Daily life | Explain access tokens with a daily-life example. | a hotel key card; front desk checks your ID once (login); card opens your room until checkout (expiry); lost card can be deactivated |
| 4 | Fundamentals | Theory | What is a JWT? | JSON Web Token: header, payload, signature; server verifies the signature, no session lookup; payload is readable, not secret; has an expiry |
| 5 | Intermediate | Theory | Sessions vs JWT: trade-offs? | sessions: easy revoke, needs shared store; JWT: stateless, scales easily; JWT hard to revoke before expiry; short-lived access + refresh tokens |
| 6 | Intermediate | Theory | What are refresh tokens, and why use them? | long-lived token to get new short access tokens; access token leaks are short-lived; refresh tokens stored securely and revocable; rotate on use |
| 7 | Intermediate | Scenario | Implement 'Login with Google' in your app at a high level. | redirect to Google (OAuth 2.0 / OIDC); user consents, app gets an authorization code; backend exchanges it for tokens, verifies ID token; create/find the user, issue your own session/token |
| 8 | Intermediate | Theory | What is IDOR (insecure direct object reference)? | user changes an id in the URL to access others' data; /orders/124 instead of /orders/123; check ownership on every request; never trust ids from the client alone |
| 9 | Intermediate | Theory | What is RBAC? | role-based access control; permissions attached to roles (admin, editor, viewer); users get roles; simple to manage; ABAC for finer rules |
| 10 | Advanced | Theory | Where should a web app store tokens: localStorage or cookies? | localStorage readable by JavaScript: XSS can steal it; HttpOnly Secure SameSite cookies are safer from XSS; cookies need CSRF protection; mobile: secure storage (Keychain/Keystore) |
| 11 | Advanced | Scenario | How would you implement 'log out from all devices'? | track sessions/refresh tokens per device; revoke them all; short access token expiry limits the window; or bump a token version on the user |
| 12 | Advanced | Theory | How do you protect a login endpoint from brute force? | rate limit per IP and per account; slow hashing; account lockout or CAPTCHA after failures; MFA |

### BE-5 · Caching in the backend

_Redis, cache-aside, TTLs, invalidation, HTTP caching headers, what not to cache_  
File: `be_caching.json`

**Key points**

- Cache expensive or frequent reads (DB queries, external API calls, computed results) in memory or Redis.
- Cache-aside: read cache -> on miss load from DB and store with a TTL; on write, update DB then delete the key.
- HTTP caching: Cache-Control, ETag/If-None-Match (304) lets browsers/CDNs avoid re-downloading.
- Invalidation and stale data are the main risk; TTLs are the safety net.
- Don't cache per-user sensitive data in shared caches without keys per user; watch memory and hot keys.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | Why add a cache to a backend? | faster responses; less load on the database/external APIs; lower cost; handles read spikes |
| 2 | Fundamentals | Theory | What is Redis, and why is it popular for caching? | in-memory key-value store; very fast; data structures, TTLs, pub/sub; shared by many app servers |
| 3 | Fundamentals | Daily life | Explain caching with a daily-life example. | keeping frequently used spices on the counter instead of the store room; faster to reach; limited counter space; refill when they run out or go stale |
| 4 | Fundamentals | Theory | What is a TTL? | time to live for a cache entry; entry expires automatically; limits staleness; choose by how often data changes |
| 5 | Intermediate | Theory | Explain cache-aside for reads and writes. | read: cache first, miss -> DB -> store in cache; write: update DB then delete cache key; next read refills; simple and common |
| 6 | Intermediate | Theory | What are ETag and Cache-Control headers for? | Cache-Control: how long clients/CDNs may cache; ETag: version fingerprint of a response; client sends If-None-Match, server replies 304 if unchanged; saves bandwidth |
| 7 | Intermediate | Scenario | Your app calls a weather API that allows 1,000 calls/day. How do you use caching? | cache by city with a TTL (e.g. 10 minutes); many users share one result; stays within the rate limit; serve stale if the API fails |
| 8 | Intermediate | Theory | What should you not cache, or cache carefully? | sensitive per-user data in shared keys; rapidly changing critical data (balances); huge objects that evict everything else; anything where staleness causes harm |
| 9 | Intermediate | Scenario | Users see old profile pictures after updating them. What's wrong? | cache not invalidated on update; CDN/browser caching the same URL; delete the cache key on write; use versioned image URLs |
| 10 | Advanced | Theory | What is a cache stampede, and how do you prevent it in the backend? | hot key expires, many requests rebuild it at once; lock so only one rebuilds; stale-while-revalidate; TTL jitter |
| 11 | Advanced | Theory | In-process cache vs Redis: trade-offs? | in-process: fastest, no network; not shared, lost on restart, inconsistent across servers; Redis: shared and consistent; combine: small local cache in front of Redis |
| 12 | Advanced | Scenario | How would you cache LLM responses in an AI backend? | exact cache by hash of prompt + model + params; semantic cache for similar questions (careful); TTL and versioned prompts; never share personal answers across users |

---

## 3. Async work, reliability and quality

### BE-6 · Background jobs and message queues

_Why move work out of requests, task queues (Celery, BullMQ), retries, idempotency, scheduled jobs, webhooks_  
File: `be_async_jobs.json`

**Key points**

- Slow or unreliable work (emails, image/audio processing, reports, third-party calls) should not block the HTTP request.
- Put a job on a queue (Redis/RabbitMQ/SQS); workers process it; the API returns immediately with a job id.
- Retries with backoff, a dead-letter queue, and idempotent jobs (they may run twice).
- Scheduled jobs (cron) for periodic work; use locks so only one instance runs.
- Report progress via polling, WebSockets or notifications; webhooks let other systems notify you.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | Why use background jobs? | keep API responses fast; work that takes long or may fail; retry automatically; scale workers separately |
| 2 | Fundamentals | Theory | Name examples of work that belongs in a background job. | sending emails/SMS; resizing images, transcoding; generating reports/PDFs; calling slow third-party APIs |
| 3 | Fundamentals | Daily life | Explain a job queue with a daily-life example. | dropping clothes at a dry cleaner; you get a token and leave; they clean when they can; you collect later or get a call when ready |
| 4 | Fundamentals | Theory | What tools are used for task queues? | Celery/RQ (Python), BullMQ (Node); brokers: Redis, RabbitMQ, SQS; Kafka for event streams; managed queues in the cloud |
| 5 | Intermediate | Theory | Why must jobs be idempotent? | queues deliver at least once; a job may be retried after a partial run; running twice must not double charge/send; use job ids and checks |
| 6 | Intermediate | Scenario | Design 'export my data as a PDF' for a large account. | POST /exports creates a job, returns id; worker builds the PDF, uploads to storage; GET /exports/{id} shows status; notify with a download link |
| 7 | Intermediate | Theory | What is a dead-letter queue? | where jobs go after max retries; stops poison jobs looping; inspect and replay; alert on growth |
| 8 | Intermediate | Theory | How do you run a scheduled job safely when you have 5 app servers? | only one should run it; distributed lock or a single scheduler; or a managed scheduler; idempotent job design |
| 9 | Intermediate | Theory | How should a backend receive webhooks safely? | verify signatures; respond 2xx quickly, process async; dedupe by event id; handle out-of-order events |
| 10 | Advanced | Scenario | A job calls an external API that is down for an hour. How should your system behave? | exponential backoff retries; circuit breaker to stop hammering it; jobs wait in the queue; alert; DLQ after max attempts |
| 11 | Advanced | Theory | How do you monitor background workers? | queue length and job age; success/failure rates; processing time; alerts when backlog grows |
| 12 | Advanced | Theory | Task queue vs event streaming (Kafka): when do you use each? | task queue: work to be done once by a worker; stream: events kept and consumed by many services; Kafka allows replay; task queues are simpler for jobs |

### BE-7 · Error handling, logging and observability

_Exception handling, error responses, structured logs, log levels, correlation ids, metrics, tracing, redacting secrets_  
File: `be_errors_logging.json`

**Key points**

- Handle errors at boundaries: convert exceptions into clean API errors; never leak stack traces or secrets to clients.
- Structured logs (JSON) with levels (DEBUG, INFO, WARNING, ERROR) and a request/correlation id.
- Never log passwords, tokens, API keys or full personal data; redact them.
- Metrics (rate, errors, duration) feed dashboards and alerts; traces follow a request across services.
- Timeouts and fallbacks for every external call.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | Why shouldn't you return stack traces to API clients? | reveal internal code and libraries; security risk; confusing for users; log internally, return a clean message |
| 2 | Fundamentals | Theory | What are log levels, and when do you use each? | DEBUG: detailed development info; INFO: normal events; WARNING: unexpected but handled; ERROR: failures needing attention |
| 3 | Fundamentals | Daily life | Explain logging with a daily-life example. | a ship's logbook or a flight black box; records what happened and when; read when something goes wrong; useless if too vague or full of noise |
| 4 | Fundamentals | Theory | What must never be logged? | passwords and tokens; API keys and secrets; full card numbers; unnecessary personal data |
| 5 | Intermediate | Theory | What is structured logging? | logs as JSON key-value fields; easy to search and filter; consistent fields (request id, user id, latency); works with log tools (ELK, Loki) |
| 6 | Intermediate | Theory | What is a correlation (request) id? | unique id per request; included in every log line; passed to downstream services; lets you follow one request |
| 7 | Intermediate | Scenario | Users report random 500 errors. How do you investigate? | find errors in logs by time and endpoint; trace a failing request; check recent deploys and dependencies; reproduce, fix, add a test and alert |
| 8 | Intermediate | Theory | What are the RED metrics? | Rate: requests per second; Errors: failed requests; Duration: latency percentiles; per endpoint/service |
| 9 | Intermediate | Theory | How should a backend handle errors from external providers? | timeouts; retry transient errors with backoff; map to clear error codes; fallback provider or graceful message |
| 10 | Advanced | Scenario | How do you make sure API keys sent in headers never end up in logs or error traces? | redaction filter on logs; don't log raw headers; scrub exception messages; tests that check logs for key patterns |
| 11 | Advanced | Theory | Logs vs metrics vs traces: which answers which question? | metrics: is something wrong, how much; traces: where in the request; logs: what exactly happened; together for debugging |
| 12 | Advanced | Theory | What makes a good alert? | based on user impact (error rate, latency SLO); actionable; not noisy; has a runbook |

### BE-8 · Testing backends

_Unit, integration and end-to-end tests, mocking external services, test databases, fixtures, CI_  
File: `be_testing.json`

**Key points**

- Unit tests check small pieces of logic in isolation; integration tests check components together (API + DB); end-to-end tests check full user flows.
- Test pyramid: many fast unit tests, fewer integration tests, few slow E2E tests.
- Mock or fake external services (payment, LLM providers) so tests are fast, free and deterministic.
- Use a separate test database (or in-memory/containers) with fixtures; tests must be independent.
- Run tests in CI on every push; test error paths, not just happy paths.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | Unit vs integration vs end-to-end tests? | unit: one function/class in isolation; integration: several parts together (API + DB); E2E: the whole system like a user; speed and cost increase from unit to E2E |
| 2 | Fundamentals | Theory | What is the test pyramid? | many unit tests; fewer integration tests; few E2E tests; balance speed and confidence |
| 3 | Fundamentals | Daily life | Explain unit vs integration testing with a daily-life example. | checking each car part separately (unit); then checking the engine with the gearbox (integration); then a test drive (end-to-end); each catches different problems |
| 4 | Fundamentals | Theory | Why mock external services in tests? | fast and free; deterministic results; test error cases easily (timeouts, 500s); no real side effects (charges, emails) |
| 5 | Intermediate | Theory | How do you test code that uses the database? | separate test database or in-memory/container; reset state between tests (transactions/fixtures); seed known data; test real queries in integration tests |
| 6 | Intermediate | Scenario | How would you test an endpoint that calls an LLM provider? | fake provider returning fixed responses; test success, invalid JSON, timeout, rate-limit fallback; assert keys are sent correctly and never logged; no network in tests |
| 7 | Intermediate | Theory | What are fixtures? | reusable setup for tests; e.g. a test client, a database, a user; pytest fixtures with scopes; keep tests short and consistent |
| 8 | Intermediate | Theory | What should tests cover beyond the happy path? | invalid input; auth failures; external failures; edge cases (empty, large, concurrent) |
| 9 | Intermediate | Theory | Why run tests in CI? | every push is checked automatically; catches regressions before merge; same environment for everyone; blocks broken deploys |
| 10 | Advanced | Theory | What is test-driven development, and is it always worth it? | write the failing test first, then the code; forces clear requirements and testable design; slower at first; great for logic-heavy code, less for exploratory work |
| 11 | Advanced | Theory | What makes tests flaky, and how do you fix them? | depend on time, order, network or randomness; shared state between tests; fix with isolation, fakes, fixed seeds/clocks; quarantine and fix, don't ignore |
| 12 | Advanced | Scenario | How would you test that your API handles 1,000 requests per second? | load test tool (k6, Locust); staging environment like production; measure latency percentiles and errors; find the bottleneck and repeat |

### BE-9 · Backend security (OWASP basics)

_Injection, broken access control, XSS/CSRF from the backend side, CORS, secrets, rate limiting, dependency risks_  
File: `be_security.json`

**Key points**

- Never build SQL or shell commands from user input; use parameterised queries.
- Broken access control is the top risk: check permissions and ownership on every request.
- CORS controls which browser origins may call your API; it is not authentication.
- Secrets in environment/secret managers, HTTPS everywhere, security headers, rate limiting.
- Keep dependencies updated and scanned; validate file uploads (type, size) and never trust client input.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is SQL injection, and how do you prevent it? | user input changes the SQL query; e.g. ' OR 1=1 --; parameterised queries / ORM; least-privilege database user |
| 2 | Fundamentals | Theory | What is CORS? | browser rule controlling which origins can call your API; server sends Access-Control-Allow-Origin; protects users' browsers, not your server; not a replacement for auth |
| 3 | Fundamentals | Daily life | Explain the principle of least privilege with a daily-life example. | a house cleaner gets a key to the house, not to the safe; each person gets only the access they need; limits damage if the key is lost; same for services and database users |
| 4 | Fundamentals | Theory | Why must every endpoint check authorization? | clients can call any URL directly; hidden buttons aren't security; check role and ownership server-side; broken access control is the top risk |
| 5 | Intermediate | Theory | What is CSRF, and how does a backend defend against it? | another site makes the user's browser send a request with their cookies; SameSite cookies; CSRF tokens for state-changing requests; not an issue for pure token-in-header APIs |
| 6 | Intermediate | Scenario | Your API accepts file uploads. What security checks do you add? | size limits; check real content type (magic bytes), not just the extension; store outside the web root / in object storage; scan for malware, random file names |
| 7 | Intermediate | Theory | How should secrets be managed? | environment variables or a secrets manager; never in git; different per environment; rotate and audit access |
| 8 | Intermediate | Theory | Why rate limit APIs? | stop brute force and scraping; protect from overload; control costs; fair usage |
| 9 | Intermediate | Theory | What is SSRF? | server-side request forgery; attacker makes your server fetch internal URLs; e.g. cloud metadata endpoints; validate/allowlist outgoing URLs |
| 10 | Advanced | Theory | How do vulnerable dependencies affect backend security, and what do you do? | libraries can have known vulnerabilities; automated scanning (Dependabot, pip-audit, npm audit); update regularly; pin versions and review new packages |
| 11 | Advanced | Scenario | A BYOK app receives users' API keys in headers. How do you keep them safe? | HTTPS only; never store or log them; redact from errors and traces; use them only for that request |
| 12 | Advanced | Theory | What security headers should a backend send? | Strict-Transport-Security; Content-Security-Policy (for HTML); X-Content-Type-Options: nosniff; frame protection |

### BE-10 · Deploying and scaling backends

_Docker, environments and config, CI/CD, reverse proxies, horizontal scaling, health checks, zero-downtime deploys_  
File: `be_deploy_scale.json`

**Key points**

- Package the app in a Docker image; configure it with environment variables per environment (dev, staging, prod).
- Run behind a reverse proxy / load balancer (Nginx, cloud LB) with HTTPS; multiple stateless instances for scale and availability.
- CI/CD: test -> build image -> deploy; rolling or blue-green deploys with health checks; quick rollback.
- Scale: profile first, cache, optimise queries, move work to queues, then add instances; the database is often the bottleneck.
- Graceful shutdown, readiness/liveness checks, and backups.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | Why containerise a backend with Docker? | same environment everywhere; includes runtime and dependencies; easy to deploy and scale; isolated from the host |
| 2 | Fundamentals | Theory | Why use environment variables for configuration? | same code in dev/staging/prod; secrets not in code; twelve-factor app practice; easy to change without rebuilding |
| 3 | Fundamentals | Daily life | Explain horizontal scaling with a daily-life example. | a bank opens more counters when the queue grows; each counter serves customers independently; a manager directs people (load balancer); any counter can serve any customer (stateless) |
| 4 | Fundamentals | Theory | What is a reverse proxy like Nginx used for? | TLS termination (HTTPS); load balancing across instances; serving static files, compression; rate limiting, buffering |
| 5 | Intermediate | Theory | What is CI/CD? | continuous integration: test every change automatically; continuous delivery/deployment: release automatically; faster, safer releases; pipelines with build and deploy stages |
| 6 | Intermediate | Theory | Liveness vs readiness checks? | liveness: is the process alive (restart if not); readiness: can it serve traffic now (e.g. DB connected); load balancer only sends traffic to ready instances; avoid restart loops |
| 7 | Intermediate | Scenario | How do you deploy a new version without users noticing? | rolling update across instances; readiness checks before traffic; backwards-compatible DB changes; fast rollback |
| 8 | Intermediate | Theory | Why must app servers be stateless to scale horizontally? | any instance can serve any request; sessions/files in shared stores; instances can be added/removed freely; no sticky sessions needed |
| 9 | Intermediate | Scenario | Your backend runs on a laptop for development. What changes before real users use it? | proper hosting with HTTPS; secrets management; database backups and monitoring; logging, error tracking, CI/CD |
| 10 | Advanced | Scenario | Traffic grew 10x and the API is slow. How do you find and fix the bottleneck? | measure: APM, slow query logs, CPU/memory; database: indexes, caching, replicas; move slow work to queues; then scale instances |
| 11 | Advanced | Theory | What is graceful shutdown, and why does it matter? | stop taking new requests; finish in-flight requests; close connections cleanly; prevents errors during deploys |
| 12 | Advanced | Theory | PaaS vs VPS vs Kubernetes for a small team? | PaaS (Render, Railway, Fly): easiest, less control; VPS: cheap, full control, you manage everything; Kubernetes: powerful, complex; small teams start with PaaS |

### BE-11 · Concurrency and race conditions in backends

_Race conditions, locks, atomic operations, database-level concurrency, distributed locks, idempotency_  
File: `be_concurrency.json`

**Key points**

- Many requests run at the same time; read-modify-write sequences can interleave and corrupt data (race conditions).
- Fix in the database: atomic updates (UPDATE stock = stock - 1 WHERE stock > 0), transactions, row locks (SELECT FOR UPDATE), unique constraints.
- Optimistic concurrency with version numbers when conflicts are rare.
- In-memory locks only work inside one process; across servers use database locks or distributed locks (Redis/etcd) carefully.
- Idempotency keys make retries safe.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a race condition? | result depends on timing of concurrent operations; two requests read the same value, both write; lost updates or overselling; appears only under load |
| 2 | Fundamentals | Daily life | Give a daily-life example of a race condition. | two people booking the last train seat at the same moment; both see it free; both pay; without coordination the seat is sold twice |
| 3 | Fundamentals | Theory | Why is 'read stock, check, then write stock - 1' unsafe? | another request can read in between; both decrease from the same value; stock goes negative or wrong; must be atomic |
| 4 | Fundamentals | Theory | How does a database transaction help with concurrency? | groups operations atomically; isolation level controls visibility; locks protect rows being changed; rollback on failure |
| 5 | Intermediate | Scenario | Two users click 'buy' on the last item. How do you guarantee only one succeeds? | atomic conditional update WHERE stock > 0; check rows affected; or SELECT FOR UPDATE in a transaction; return 'sold out' to the other |
| 6 | Intermediate | Theory | Pessimistic vs optimistic locking? | pessimistic: lock before changing; optimistic: detect conflict on write with a version; pessimistic for high contention; optimistic for rare conflicts |
| 7 | Intermediate | Theory | Why don't in-memory locks work with multiple servers? | each server has its own memory; lock only protects one process; use the database or a distributed lock; or design to avoid shared mutable state |
| 8 | Intermediate | Theory | How do unique constraints help prevent duplicates? | database rejects duplicate values; safe even with concurrent requests; e.g. unique email, unique idempotency key; handle the error gracefully |
| 9 | Intermediate | Scenario | A 'like' counter loses updates under heavy traffic. How do you fix it? | atomic increment in SQL or Redis INCR; or store likes as rows and count; batch updates; avoid read-modify-write in app code |
| 10 | Advanced | Theory | What are the dangers of Redis distributed locks? | lock may expire while the holder still works; clock and network issues; use leases + fencing tokens; prefer database constraints when possible |
| 11 | Advanced | Theory | What is a deadlock in a database, and how do you avoid it? | two transactions wait for each other's locks; database kills one; lock rows in a consistent order; keep transactions short |
| 12 | Advanced | Scenario | A payment webhook arrives twice at the same time. How do you make processing safe? | unique event id with a unique constraint; insert-first, process if insert succeeds; transaction around status update; state machine only moves forward |
