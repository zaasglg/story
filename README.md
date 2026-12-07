# ALASH | M-1917

Workforce management platform with a Flutter mobile client and FastAPI backend. Implemented modules include phone and password authentication, explicit four-role RBAC, workers, five cities, brigades, objects, assignment history, and profile change approval.

Cloud deployment instructions: [`DEPLOY.md`](DEPLOY.md).

## Local startup

1. Copy `.env.example` to `.env` and replace development secrets.
2. Start Docker Desktop.
3. Run:

```bash
docker compose up --build
```

Compose starts PostgreSQL, Redis, migrations, bootstrap provisioning, the API, and Flutter Web. Open:

- Flutter Web: http://localhost:8080
- API documentation: http://localhost:8000/api/v1/docs
- Readiness: http://localhost:8000/health/ready

For development with automatic container rebuilds, run:

```bash
docker compose up -d --build
docker compose watch
```

Changes under `backend/src`, `backend/alembic`, and the Flutter source/assets rebuild
only the affected services. The static `mobile` service is independent of API startup,
so UI rebuilds do not recreate the backend dependency chain. The backend restarts
automatically after a crash or Docker restart (unless explicitly stopped).
Refresh the browser after the `mobile` rebuild completes. Mobile session checks retry
temporary network/server failures every five seconds without clearing saved credentials.
Stop watch mode with `Ctrl+C`; the containers continue running until
`docker compose down` is executed.

Login uses a phone number and password, with no SMS confirmation. Set a separate password for each bootstrap user in `.env` (`M1917_BOOTSTRAP_USERS_JSON`). Passwords are stored as salted scrypt hashes.

To set or reset an existing employee's password interactively:

```bash
docker compose exec backend python -m backend.set_password +77000000004
```

This revokes the employee's previous sessions. Migration `20261011_0014` adds password hashes and invalidates old OTP challenges and sessions. Existing accounts need a password before they can log in; bootstrap provisioning initializes only accounts without a password.

Production requires independent JWT and client-hashing secrets (`M1917_OTP_PEPPER`, retained for compatibility), a unique Fernet `M1917_PII_ENCRYPTION_KEY`, and `M1917_ENVIRONMENT=production`. SMS configuration is no longer needed.

## Demo data

After bootstrap provisioning, populate the development database manually:

```bash
docker compose exec backend python -m backend.demo_seed --date 2026-10-11
```

The command inserts linked sample workers, brigades, objects, schedules, attendance, work days, payroll, equipment, company finance, announcements, notifications, chat and support tickets. It preserves bootstrap passwords and existing demo records; repeating the same date does not duplicate business rows. It requires the four bootstrap accounts from `.env.example` and refuses production environments. The date anchors a 15-day schedule; omit it to use today's date in Asia/Almaty.

Eight additional workers use phones `+77000000101` through `+77000000108` and the development password `Demo-worker-2026!`. Existing accounts keep their current passwords. Data and names are fictional; the command does not send SMS or push notifications.

## Verification

```bash
cd backend
uv sync
uv run ruff check src tests alembic
uv run pytest
uv run alembic upgrade head

cd ../mobile
flutter pub get
flutter analyze
flutter test
```

Flutter currently defaults to the local API at `http://localhost:8000/api/v1`. Override it for a production build with `--dart-define=API_BASE_URL=https://api.m1917.kz/api/v1`.

For Android emulators, run Flutter with `--dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1`. Physical devices should use an HTTPS development endpoint or the host machine's reachable address.

## Authentication contract

The API exposes `/api/v1/auth/login` (phone, password, device_name), `/api/v1/auth/refresh`, `/api/v1/auth/logout`, `/api/v1/me`, `/api/v1/me/permissions`, and session management under `/api/v1/me/sessions`. Only pre-provisioned active employees with a password can log in. Login attempts are rate limited by phone and IP. Authentication requests reject unknown fields, including `role`; the trusted role always comes from PostgreSQL.

Secure token writes are sequential to avoid concurrent web encryption-key initialization. A storage-read failure rejects the request instead of leaving it pending; session restoration falls back to login when storage is unavailable. Public login endpoints do not require an existing stored session.

## Payroll workflow

Boss can inspect `/boss/ledger?period=2026-10-01` and post `/boss/ledger/{id}/corrections` with `expected_amount`, `new_amount`, `reason`, and an `Idempotency-Key` header. Correction history is available through GET on the same path. Original entries remain unchanged; payroll totals use the latest revision. Setting `new_amount` to zero reverses the entry's effect.

Admin uses `/admin/payroll/calculation` to calculate approved work-day earnings, then creates `/admin/financial-requests` with an `Idempotency-Key` header. Salary, bonus, penalty, advance, and payment requests remain `PENDING_BOSS` until Boss approves or rejects through `/boss/approvals/{id}/approve` or `/reject`. Only approval posts a ledger entry. Worker `/workers/me/finance?period=2026-10-01` returns own approved totals. Periods start on the first day of the month; currencies remain separate. Approved entries cannot be edited or deleted; corrections preserve the original and append revisioned adjustments.

## Work access and rating

Admin grants/revokes `/admin/work-authorizations`. A worker's `/workers/me/pass` returns BLOCKED without a valid authorization; valid passes include a QR PNG and opaque token valid for two minutes. `/admin/pass-scans` consumes the token once and rechecks current access. The initial policy requires one generic work authorization; detailed authorization types remain pending. Work-day creation requires authorization for its date. Rating starts at 5, stays between 0 and 5, and uses immutable events; attendance records generate absence penalties and 14-consecutive-calendar-day rewards. Historical absence events survive attendance corrections and archival.

QR attendance is available to Master through **QR-сканер** and to Admin through
**Записать приход или уход** in the scanner. Scanning determines the direction
automatically: no open shift → arrival, open shift → departure. The worker only
shows a fresh QR; neither worker nor master selects start/end. The endpoints
`POST /master/shift-scans` and `/admin/shift-scans` accept `qr_payload`; legacy
clients may still send `action` (`CHECK_IN` / `CHECK_OUT` / `AUTO`). Client-supplied
timestamps and unknown fields are rejected.

Masters can mark only workers actively assigned to their own active brigade and
an active object. Admins can mark any assigned worker. Worker and Boss cannot
record QR attendance. Arrival requires current work authorization. Departure can
close an overnight shift even when authorization was revoked after arrival.
The first two minutes after arrival are protected against accidental departure,
including scans from other devices with different QR tokens. Shifts older than
24 hours require administrator correction. A second arrival after a completed
shift on the same object-local date is rejected; the current attendance model
supports one shift per worker per date. Reused/expired QRs and conflicting manual
attendance do not overwrite records. Admin resolves conflicts with attendance forms.

Migration `20261031_0019` adds immutable scan events with worker, brigade, object,
city, actor names/IDs, timezone, action and server timestamp snapshots. Later name
or assignment changes do not rewrite those events. Attendance, audit and QR
consumption commit atomically; PostgreSQL serializes scans for each worker.
Duration is elapsed server time without automatic break deductions. Existing
work-day volumes and payroll approval remain separate; scanning does not invent
m³ or approve payroll.

Worker **История смен** uses `GET /workers/me/attendance-history` with `limit`
(1–100, default 25) and `offset`; it contains only the authenticated worker's
attendance, duration and original scan events. Pre-migration/manual attendance has
no fabricated QR events. Archived attendance is excluded from these views; its scan
events remain stored. The worker dashboard and history refresh every 15 seconds.

Master opens **Моя бригада сегодня** by default. `GET /master/attendance-summary`
is restricted to the MASTER role and the master's current active assignments:
assignment owner, brigade owner and profile master must agree. Inactive/archived
workers, archived brigades, ended and future assignments are excluded. Each row
shows schedule, object, brigade, attendance state, arrival/departure and elapsed
hours; workers without a schedule remain visible as **Без расписания**. Dates use
the object's timezone. An open overnight shift stays visible after midnight;
old or conflicting open shifts are flagged for administrator correction. Rows from
a worker's previous brigade are not exposed after reassignment. Totals cover the
whole authorized team, with `limit` (1–100) and `offset` for the list. No private
profile data, earnings or unrelated scan events are returned.

The master page refreshes every five seconds while visible; a successful QR scan
also refreshes the team summary immediately. **Сканировать QR** opens the scanner,
and **Состав бригады** opens the existing team directory. This is a read-only view;
administrators continue to manage schedules and correct attendance.

Admin **Посещаемость** uses `GET /admin/attendance-summary`, filtered by `work_date`,
`city_id` and `object_id`, with the same pagination. Totals describe the full filtered
day rather than the current page. The view combines scheduled workers and actual
attendance, shows arrived/working/finished/not-arrived/absent counts and elapsed
hours, and refreshes every five seconds while visible. Missing scans become
**Не вышел** only after the scheduled shift ends in the object's timezone;
before that they are **Ещё не пришёл**. Workers without a schedule or attendance
are not assumed absent. Inferred absences are read-only and do not create rating
penalties automatically. QR rows use the arrival context snapshots for filtering,
while each event still exposes its own original context. Manual rows without a
schedule have unknown object/city and are excluded when those filters are selected.

Development validation includes SQLite API tests, Flutter widget tests and an
opt-in PostgreSQL concurrency test:

```bash
cd backend
M1917_TEST_POSTGRES_URL=postgresql+asyncpg://USER:PASSWORD@HOST:PORT/TEST_DB uv run pytest tests/test_shift_postgres.py -q
```

Use a dedicated test PostgreSQL server whose user can create/drop databases. The
test creates and removes its own temporary database. The new migration was checked
with upgrade, downgrade and re-upgrade on an isolated PostgreSQL server. A global
`alembic check` currently reports unrelated existing identity-model differences
(`users`/`employee_profiles`); the new scan-event table matches its ORM metadata.

The Admin panel's **QR-сканер** supports camera scanning and manual token entry.
The worker's pass screen provides **Кодты көшіру** for devices without a camera.
Camera access starts only after an explicit tap and stops during submission, when
leaving the screen or when the app enters the background. Web camera access needs
HTTPS or localhost and camera permission. Android/iOS/macOS permission declarations
are included; Linux/Windows retain manual entry. Web decoding may load its fallback
decoder on first use (see [mobile_scanner documentation](https://pub.dev/packages/mobile_scanner)).

The scanner shows server-verified identity, allowance/block status and issued gear.
Repeated camera frames send one request per scan. After each attempt the operator
must explicitly choose the next pass; expired/reused tokens and network failures
never show an allowed result. After an uncertain network outcome request a new QR,
because the previous token might already be consumed. Physical-camera and native
release-device acceptance testing is still required.

## Administrative lists

All 14 administrative resource lists use `GET /admin/catalog/{resource}` with
database-side search, filters, stable sorting and pagination. Parameters are `q`,
`status`, `city_id`, inclusive `date_from`/`date_to`, `sort` (`date`, `name`,
`status`, `amount` where supported), `direction`, `limit` (1–100, default 25),
and `offset`. The response includes `items`, filtered `total`, lookup `labels`
for the current page and supported filters/sorts. Unknown resources/sorts/statuses
are rejected. Archived records are excluded. The same existing per-resource
permission checks apply to lists and `/{record_id}` details; ORM authentication
fields are never serialized. Existing list/mutation endpoints remain compatible.

Search is global, not limited to the loaded page: it includes names, employee IDs,
phone numbers for employees, related worker/object![alt text](image.png)/equipment names, references,
comments and categories where applicable. Dates apply to each section's business
date (shift/attendance/work date, expense date, payroll period, issue date,
tariff/authorization start), or creation date otherwise. City filtering uses the
record/object city, or the current employee profile city for employee-linked rows.
Offset pages can shift when records are created/changed concurrently; refresh
reloads data rather than providing a frozen snapshot.

Flutter debounces search, resets the page after filter/sort changes and supports
25/50/100 rows per page. Additional filters collapse on small screens. The fresh
server detail page displays translated labels and resolves foreign references
without downloading entire employee/object lists for the browsing screen.
Create/edit forms retain their existing reference selectors; searchable paginated
form selectors are a separate improvement if reference catalogs grow large.

## Profile and security screens

All roles can open **Профиль и безопасность** from the header. Active sessions show
device names, login/refresh activity and the current device. Individual revocation
and `DELETE /me/other-sessions` are scoped to the authenticated account. Existing
WebSocket and push recipient checks reject revoked sessions.

`POST /me/password` requires the current password and a new password (8–128
characters, different from the current one), with five attempts per 15 minutes.
Other sessions are revoked; the current session is retained. Password values are
not returned or included in audit events. Login and password updates serialize on
the user row. Worker profile changes use the existing approval workflow, now with
own request history (`GET /workers/me/change-requests`) and optional administrator
decision comments. The form requests name/city changes; sensitive passport edits
are handled directly with the administrator. Unknown request fields such as roles
are rejected. Identical pending profile submissions reuse the existing request.

The login screen includes administrator-assisted recovery instructions, not an
automated SMS reset. No SMS provider is configured. Operators must independently
verify identity before running the existing interactive password-reset command
documented in DEPLOY.md. Migration `20261022_0015` adds profile decision comments.

## Communications transport

The provider-independent `communications.dispatch.dispatch_one` processor handles one due outbox row under PostgreSQL `FOR UPDATE SKIP LOCKED`. It checks active user/session/device state before submission, honors the three-day expiry, bounds each provider call, and records per-device outcomes in `push_deliveries` (`20261006_0013`). Temporary errors retry with capped exponential delay, up to five attempts per device; already accepted submissions are not repeated during ordinary retries. Invalid tokens are revoked with a fingerprint condition so a concurrent token rotation is not revoked by an old rejection. Provider exception text is never persisted.

`COMPLETED` means queue processing finished, not that the phone displayed or received an alert. Delivery is at-least-once: a crash after provider acceptance but before commit can duplicate a submission. FCM collapse IDs/tags and foreground-client deduplication reduce duplicates, without an exactly-once guarantee. The adapter receives no private title/body. PostgreSQL concurrent-worker acceptance tests and real-device delivery remain pending. Compose includes a separate `push-worker`, disabled by default until Firebase is configured. See [push setup](DEPLOY.md#push-уведомления-firebase).

POST `/me/push-devices` accepts `installation_id` (UUID), `platform` (`android`, `ios`, `web`), and `token`. Registration updates the same user's installation and binds it to the current authenticated session. GET lists only own devices; DELETE `/me/push-devices/{id}` revokes an own device. Another user's active token cannot be claimed; explicitly revoked tokens may be registered again. Tokens are encrypted using the PII key and omitted from API responses and audit snapshots; validation responses omit submitted values. Flutter includes opt-in notification settings for all roles, token registration/rotation, cleanup before logout, and authenticated navigation on notification tap. Consent and installation IDs are scoped per user. Firebase is not initialized when build-time push is disabled.

New announcement/direct-chat notifications stage one `push_outbox` row in the same database transaction, with a three-day expiry. Chat retries do not stage duplicates, and rollback removes both notification and staged delivery. Migration `20261006_0012` adds these tables; it does not enqueue historical notifications. The Firebase Admin transport sends generic lock-screen text and a notification UUID only. Without a Firebase project, client push and the worker remain disabled; the worker does not consume the queue. Do not treat the queue as confirmed push delivery.

An open chat subscribes to `/chats/{id}/events` over WebSocket. The first frame carries an access token (never a URL/query parameter). Origin, active session, role and thread membership are validated; access is rechecked before every hint and on heartbeats. Only `ready`, `changed` and `heartbeat` frames travel over the socket, never private message bodies. Committed messages publish Redis Pub/Sub hints across API processes; idempotent HTTP retries do not publish duplicates. A failed publish does not undo a saved message. The client immediately refreshes through the authorized history API, reconnects with fresh credentials, and refreshes on resume/reconnect. HTTP polling every 10 seconds remains a disconnected fallback; a healthy connection reconciles once a minute because Pub/Sub is lossy. Background/disposed screens stop their connection. The history button loads older messages with `/chats/{id}/messages?before_id={message_id}&limit=50`; foreign cursors are denied. IDs deduplicate displayed history. If an offline gap exceeds an entire page, the cached window resets so older-page loading can recover the gap. WebSocket works without Firebase; background OS push still requires Firebase setup.

Worker/Master Flutter screens include announcements, general/direct chats, and own support tickets. `/me/support-tickets` accepts `subject`, `body`, and an optional `client_request_id`. Retries with the same key and content return the original ticket; changed content returns 409. Keys are scoped to the requester. `/admin/support-tickets` and its `/{id}/resolve` endpoint are restricted to Admin/Boss. Ticket lists support `limit` (1–100, default 50) and `offset`. The mobile list currently shows the first page.

The 112 button opens a confirmation before handing `tel:112` to the device's phone handler. It does not collect location or contact emergency services through the backend. Copying the number is available when the handler is unsupported. Automated tests replace the launcher and never initiate a real call. Native-device phone-handler behavior still needs release-device acceptance testing. Live push requires Firebase configuration and device acceptance testing.

## Company finance

Boss manages `/boss/revenues` and `/boss/bank-accounts`. Revenue starts as DRAFT; Boss confirms it with `/boss/revenues/{id}/approve` and expenses with `/boss/expenses/{id}/approve`. Editing resets confirmation. `/boss/finance`, `/boss/profit`, and `/boss/finance/object/{id}` sum only approved, non-archived entries, with optional date/city/object filters and separate currencies. Existing expenses migrate to DRAFT and need confirmation. Payroll ledger entries are not automatically counted as expenses, preventing duplicate accounting. Company bank values are encrypted and excluded from audit snapshots. Other roles receive 403 on these routes.

## Workforce contract

### Boss application

The Flutter Boss panel includes payout approval/rejection, revenue and expense
confirmation, revenue and expense create/edit/archive forms, and company bank
account create/edit/archive forms with IBAN checksum validation. Editing approved
income or expenses resets confirmation; financial reports include only approved
records, grouped separately by currency.

The finance report has inclusive date, city and object filters with apply/reset
controls. The monthly ledger preserves original entries and opens a history page
showing the latest corrected amount. Corrections require a reason, send the current
expected amount and retain an idempotency key across retries. A zero amount reverses
the entry's effect. Concurrent changes produce an instruction to reload history.
Financial decisions and archival require confirmation.

### Admin application

The Flutter management panel now provides employee, object, brigade, schedule,
attendance, work-day, equipment and expense create/edit/archive forms. Related
records are selected by name. Assignments can be replaced or ended without losing
history. Inventory supports stock adjustments, issue and return. Tariffs are
effective-dated: creating a new tariff retains previous rates.

Admins can create financial requests, calculate salary from approved work days,
cancel pending requests, approve/reject profile changes, and grant/edit/revoke
work authorizations. Financial submission retries retain their idempotency key.
Approved financial requests are not edited or deleted; decisions remain with Boss.
The authorization editor and master selector are Admin-only API operations.

Open the admin account, choose a section, then use **Добавить**, **Изменить** or
the record-specific action. Expand a record to inspect all fields. Archive,
assignment termination, profile decisions and permit revocation require confirmation.
Expense lists load 100 entries per page; search applies to the displayed page.

Equipment items support an optional uploaded image. In **Оборудование → Добавить /
Изменить**, use **Загрузить фото**, **Заменить фото** or **Убрать фото**, then save.
JPEG, PNG and WebP files up to 5 MB are accepted, decoded, resized to 768 px and
re-encoded without original metadata. Migration `20261031_0020` stores image bytes
in PostgreSQL and adds nullable `photo_url` to equipment items; existing stock is
unchanged. Only Admin uploads/changes images. Admin/Boss can view them, and workers
can view images of equipment in their own issue history. Master has no equipment
image access. Images appear in catalog rows, record details and worker equipment.
`POST /admin/equipment-photos` returns a reference for equipment create/update;
`GET /equipment-photos/{id}` requires authentication and equipment access. Sending
`photo_url: null` removes the reference; omitting it during an update preserves the
current image. Replacing/removing an image does not change stock or issue history.

Equipment endpoints support inventory, stock movements, issue/return, and worker-owned history. Expense endpoints under `/admin/expenses` and `/boss/expenses` support CRUD, date/city/object/category filters, and daily/monthly/object totals. Reports keep currencies separate and exclude archived expenses. These records do not post payroll or financial approval ledger entries.

- WORKER: own private profile, sanitized public directory, and profile change requests.
- MASTER: assigned team, brigade, and objects; phone, passport, and financial fields are excluded.
- ADMIN: worker and organization CRUD, assignments, and change-request decisions.
- BOSS: read-only workforce/organization views; ADMIN mutations are not inherited.

Deletes archive records. Reassigning a worker closes the previous effective-dated assignment. Passport values are encrypted and never written to audit snapshots.

| Роль          | Логин (телефон) | Пароль    |
| ------------- | --------------- | --------- |
| Руководитель  | `+77000000001`  | `password` |
| Администратор | `+77000000002`  | `password` |
| Мастер        | `+77000000003`  | `password` |
| Работник      | `+77000000004`  | `password` |
