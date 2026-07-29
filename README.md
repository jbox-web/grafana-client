# grafana-client

[![CI](https://github.com/jbox-web/grafana-client/actions/workflows/ci.yml/badge.svg)](https://github.com/jbox-web/grafana-client/actions/workflows/ci.yml)
[![docs](https://github.com/jbox-web/grafana-client/actions/workflows/docs.yml/badge.svg)](https://jbox-web.github.io/grafana-client/)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Idiomatic, business-oriented Ruby client for [Grafana](https://grafana.com). A thin,
hand-written wrapper over the [grafana-api](https://github.com/jbox-web/grafana-api) transport
layer, which is generated from Grafana's own OpenAPI document. This gem is where the raw API's
rough edges get smoothed over.

Verified against **Grafana 13.0.1+security-01**.

## What it absorbs

| Rough edge in the raw API | What this gem does |
| --- | --- |
| Generated paths are bare because `servers` is `/api`, so a plain instance URL 404s on everything | {Grafana::Client} takes the bare URL and adds the prefix |
| Listing dashboards is a `/search` call — there is no `GET /api/dashboards` | `grafana.dashboards.list` |
| Reading a dashboard means the nested `Api::Dashboards::Uid`, which has no accessor | `grafana.dashboards.get(uid)` |
| `client.dashboard`, `client.public`, `client.cloudmigration`, `client.groupsync` raise `NoMethodError` | domains reach past them |
| Datasources are split across three transport classes (root, by-uid, by-name) | one `grafana.datasources` domain |
| Writes answer with a `{datasource:, id:, message:}` envelope, so `.uid` is nil on the result | unwrapped |
| A dashboard fetch answers `{dashboard:, meta:}` | unwrapped, with `get_with_meta` when you want the rest |
| Timestamps are epoch **milliseconds** | pass a `Time`, `Date`, `String` or epoch seconds |
| Alerting resources are `provisioning_`-prefixed methods on one class | five sub-domains under `grafana.alerting` |
| Provisioned objects become read-only in the UI, silently | every write takes `editable:` |
| A provisioned alert rule must carry `org_id`, which Grafana will not infer | filled from the session |
| A 4xx explains itself in the response body while the error says only `HTTP 400` | the reason is surfaced in the message |
| Transport errors are `Grafana::Api::ApiError` whatever went wrong | one error surface, `NotFound` / `Unauthorized` / `Forbidden` |

## Installation

```ruby
# Gemfile
gem 'grafana-client', git: 'https://github.com/jbox-web/grafana-client.git'
```

## Configuration

Secrets are **never** hard-coded or committed — only supplied through the environment:

| Variable           | Purpose                                                   |
| ------------------ | --------------------------------------------------------- |
| `GRAFANA_URL`      | the bare instance URL, e.g. `https://grafana.example.org` |
| `GRAFANA_TOKEN`    | service account token (preferred)                          |
| `GRAFANA_USER`     | account login, for HTTP Basic                              |
| `GRAFANA_PASSWORD` | account password, for HTTP Basic                           |

```ruby
require 'grafana-client'

grafana = Grafana::Client.new                                  # from ENV
grafana = Grafana::Client.new(                                 # explicit
  url:   'https://grafana.example.org',
  token: 'glsa_xxxxxxxx'
)
```

Pass the **bare** URL: the `/api` prefix the transport needs is added for you, and passing it
yourself is harmless (it is not doubled). Either credential works — a token is preferred, and
takes precedence when both are given. A user without a password is rejected outright rather
than sent as an anonymous request that comes back as a puzzling 401.

## Usage

### Folders and dashboards

```ruby
folder = grafana.folders.create(title: 'Ops')
grafana.folders.get(folder.uid).title              # => "Ops"
grafana.folders.all                                # auto-paginated, lazy
grafana.folders.delete(folder.uid, force: true)    # force: also drops the alert rules inside

saved = grafana.dashboards.save(
  { 'title' => 'Latency', 'panels' => [] },
  folder_uid: folder.uid, message: 'initial import'
)
dashboard = grafana.dashboards.get(saved.uid)
dashboard.title                                    # => "Latency"
dashboard.panels                                   # => []
grafana.dashboards.versions(saved.uid)
grafana.dashboards.restore(saved.uid, 3)
```

### Search

Hits come back as a flat list mixing dashboards and folders; they are mapped onto the matching
value object, so you match on the class instead of re-reading a string field.

```ruby
grafana.search.run(query: 'cpu')                   # => [Dashboard, Folder, ...]
grafana.search.dashboards(tag: %w[prod])
grafana.search.each(page_size: 50) { |hit| ... }   # lazy, auto-paginated
```

### Datasources

```ruby
grafana.datasources.list
grafana.datasources.by_name('Prometheus')          # a distinct endpoint, not a filter
grafana.datasources.health(uid)                    # the "Save & test" probe
```

### Annotations

Pass any Ruby time type; the millisecond conversion happens here. Reads hand back `Time`
objects, so nothing divides by 1000 by hand.

```ruby
grafana.annotations.create(text: 'deploy v2.3', time: Time.now, tags: %w[deploy prod])
grafana.annotations.list(last: 3600, tags: %w[deploy]).first.at   # => Time
grafana.annotations.list(from: Date.today - 1, to: Time.now)
```

### Queries

```ruby
result = grafana.queries.run(
  datasource_uid: 'prom-uid',
  queries: [{ 'expr' => 'up' }],
  last: 3600
)
result.frames_for('A')
result.errors?
```

Each query is stamped with its `refId` and datasource unless you set them yourself. Grafana's
own relative expressions pass through untouched:

```ruby
grafana.queries.run(datasource_uid: 'prom-uid', queries: [...], from: 'now-6h', to: 'now')
```

### Alerting

```ruby
grafana.alerting.rules.list
grafana.alerting.rules.create(title: 'High CPU', folder_uid: f.uid, rule_group: 'cpu',
                              condition: 'A', data: [...], no_data_state: 'NoData',
                              exec_err_state: 'Alerting', for_: '5m', editable: true)
grafana.alerting.contact_points.create(name: 'ops', type: 'email',
                                       settings: { 'addresses' => 'ops@example.org' })
grafana.alerting.policies.get.receiver
grafana.alerting.mute_timings.get('weekends')      # addressed by name, not uid
grafana.alerting.templates.save('default', template: '{{ define "x" }}...{{ end }}')
```

**`editable:` matters.** Anything written through the provisioning API is marked as provisioned
and becomes **read-only in the Grafana UI** — a surprise the first time it happens. Passing
`editable: true` sends `X-Disable-Provenance` and keeps it editable.

### Organizations

Grafana has no per-request organization parameter: the current org is a property of the
credential, so there is nothing to thread through calls.

```ruby
grafana.organization_id                            # one GET /api/org, memoised
grafana.use_organization(2)                        # Basic sessions only
```

A service account token is bound to the organization it was created in, so `use_organization`
raises on a token-authenticated client rather than failing silently server-side.

## Errors

Every failure is a `Grafana::Client::Error` or a subclass, never a transport class. The original
transport error is preserved as `#cause`.

| Class | Raised when |
| --- | --- |
| `Grafana::Client::NotFound` | a single object was requested by uid or name and Grafana answered 404 |
| `Grafana::Client::Unauthorized` | 401 — the credential itself was rejected |
| `Grafana::Client::Forbidden` | 403 — authenticated, but the role does not allow it |
| `Grafana::Client::Error` | anything else, including configuration mistakes |

An empty list is `[]`, never a `NotFound`: a 404 on a listing means a wrong path, and stays loud.

## Out of scope

- **Silences and alert runtime state.** `/api/alertmanager/…`, `/api/ruler/…` and
  `/api/prometheus/…` are absent from Grafana's OpenAPI document, so the generated transport
  has no methods for them and neither does this gem. A limit of the source, not a choice.
- **The Kubernetes-style apiserver** (`/apis`) — see `grafana-api`'s README.
- **Administration** (users, teams, orgs CRUD, RBAC, service accounts): reachable through
  `grafana.transport`, but not modelled here.

## Tests

- 109 **network-free** unit examples: the transport is an `instance_double`, nothing is stubbed
  at the HTTP level.
- An opt-in **end-to-end** suite (`rake spec:e2e`) that spins up a disposable Grafana and drives
  the whole working set — folders, dashboards, search, annotations, datasources, alerting, plus
  the error surface — against the live REST API, then tears it down. Self-gated on `GRAFANA_E2E`.

## License

MIT — see [LICENSE](LICENSE).
