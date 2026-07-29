# CLAUDE.md

Project instructions for agents working in this repository.

## Layering — where a change belongs

This gem is the **business wrapper**. It sits on `grafana-api`, a 100% generated transport gem
whose `lib/**` is regenerated from Grafana's OpenAPI document and must never be hand-edited.

| Concern | Lives in |
| --- | --- |
| HTTP, auth, (de)serialization, path building, generated models | `grafana-api` — never here |
| Adding the `/api` prefix, choosing token vs Basic | **here** — {Grafana::Client} |
| Reaching nested sub-clients, working around the four accessors that raise | **here** — {Grafana::Resource#sub} |
| Millisecond conversion, pagination, envelope unwrapping, value objects | **here** |
| One error surface, actionable messages | **here** — `Grafana::Client::Error` and subclasses |

**Arbitration.** If a change makes the raw API *nicer*, it belongs here. If it changes what the
transport emits, it belongs in the pinned spec + `mise run generate` **in the other repo** —
never as a monkey patch here, and never by editing `grafana-api/lib/**`, which the next
regeneration silently drops.

## The transport dependency

`Gemfile` resolves `grafana-api` from a **sibling checkout** (`../grafana-api`) when one exists,
and from GitHub (`jbox-web/grafana-api`) otherwise. `Gemfile.lock` is gitignored so the two
paths never clash.

The transport keeps the name **`grafana-api`** — a settled decision, not an open question. It is
not on RubyGems, and the name there is already taken by an unrelated 2016 gem
(`lightspeedretail/ruby-grafana-api`, v0.1.2). So the gemspec's `add_dependency 'grafana-api'`
only resolves to the right gem because the `Gemfile` overrides its source. Consequence, to face
before any RubyGems release of `grafana-client` and not by renaming: either the name is reclaimed
from its dormant owner, or `grafana-client` stays a `github:` dependency too. Publishing as-is
would silently install the foreign 2016 gem, which satisfies `>= 0.1`.

## Facts about Grafana this design rests on

Verified against 13.0.1+security-01, not assumed. Do not "simplify" any of these away:

- **`servers` is `/api`**, so generated paths are bare. `Client#base_url` adds the prefix, and is
  idempotent. Without it every call 404s against the frontend router — a failure that reads like
  a missing resource, which is why it is absorbed rather than documented.
- **Both `basic` and `api_key` are declared on every operation**, so HTTP Basic is applied
  natively by the transport. No hand-built Base64 header (contrast openobserve-client, which
  needs one). A token is the raw `Authorization` value, hence the explicit `Bearer` prefix.
- **There is no organization parameter.** No `X-Grafana-Org-Id` header is declared anywhere in
  the document. The current org belongs to the credential; a Basic session moves with
  `POST /api/user/using/{org_id}`, a token cannot move at all. So nothing threads `org_id`
  through calls the way openobserve-client does — `Client#organization` reads it once and
  memoises, and `use_organization` clears that memo.
- **Timestamps are milliseconds**, not the microseconds OpenObserve uses. `Coerce::PER_SECOND`
  is 1000 here for that reason.
- **Search pages are 1-based.** `Resource#paginate` starts at page 1; asking for page 0 returns
  the first page again and would loop forever.
- **There is no `GET /api/dashboards`.** Listing dashboards is `/search` with `type=dash-db`.
- **Writes return envelopes.** `POST /datasources` answers `{datasource:, id:, message:}` and
  `GET /dashboards/uid/{uid}` answers `{dashboard:, meta:}`. Both are unwrapped; the dashboard
  envelope stays reachable through `Dashboards#get_with_meta`, since `meta` carries the folder
  and the provisioning state.
- **Provisioning marks objects read-only in the UI.** Every alerting write takes `editable:`,
  which sends `X-Disable-Provenance` — a **string** on the wire, not a boolean.
- **`ProvisionedAlertRule` requires `org_id`** and Grafana will not infer it, so
  `Alerting::Rules` fills it from the session unless the caller stated one.
- **Alerting is provisioning-only.** Silences and runtime state are absent from the OpenAPI
  document, therefore absent from the transport, therefore absent here. Do not reach for them
  through a raw Faraday call — that is hand-written transport, which this layering forbids.

## Tests

TDD, and the unit suite is **network-free**: the transport class is an `instance_double`, so a
spec that needs a stubbed HTTP call is a spec written at the wrong layer. Responses are built
with `Grafana::Api::Response.new(data:, status:, headers:)`.

The e2e suite (`bin/rake spec:e2e`) writes for real against a **disposable** dockerized instance
on port 7008 (grafana-api's canary uses 7007). Never point it at a live one. It is self-gated on
`GRAFANA_E2E`, so the default run stays offline.

An assertion in the e2e suite that a datasource health probe *fails* is deliberate: the canary
datasource points at a Prometheus that is not there, and what is being tested is that Grafana's
explanation survives into the error message instead of being flattened to `HTTP 400`.

## Validate

```sh
mise run dev:deps
bin/rubocop                # => 0 offenses across the whole project
bin/rspec                  # => all green, offline
bin/rake spec:e2e          # => green, needs Docker
```

Keeping `bin/rubocop` at zero offenses is the point: one tolerated offense is how the next one
gets missed. When a cop fires on a spec, fix the spec — the four that fired during the initial
build were all pointing at something real (duplicated top-level describes, self-comparing
equality assertions, an over-stuffed example).

## Secrets

Credentials come **only** from the environment: `GRAFANA_URL`, `GRAFANA_TOKEN`, `GRAFANA_USER`,
`GRAFANA_PASSWORD`. Never hard-code or commit them. The e2e credentials in
`docker-compose.e2e.yml` are not an exception: that instance is created and destroyed by the
suite and only ever listens on loopback.
