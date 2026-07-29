# frozen_string_literal: true

module Grafana
  # The business-facing Grafana client. One instance targets one Grafana instance; there is no
  # global singleton, so several may coexist.
  #
  # Configuration is read from the environment by default — `GRAFANA_URL`, `GRAFANA_TOKEN`,
  # `GRAFANA_USER`, `GRAFANA_PASSWORD` — and may be overridden per instance.
  #
  # @example
  #   grafana = Grafana::Client.new                          # from ENV
  #   grafana = Grafana::Client.new(                         # explicit
  #     url:   "https://grafana.example.org",
  #     token: "glsa_xxxxxxxx",
  #   )
  class Client
    # Environment variable holding the Grafana URL (e.g. `https://grafana.example.org`).
    ENV_URL      = 'GRAFANA_URL'
    # Environment variable holding a service account token.
    ENV_TOKEN    = 'GRAFANA_TOKEN'
    # Environment variable holding the account login, for HTTP Basic.
    ENV_USER     = 'GRAFANA_USER'
    # Environment variable holding the account password, for HTTP Basic.
    ENV_PASSWORD = 'GRAFANA_PASSWORD'

    # The path prefix Grafana's OpenAPI document declares under `servers`. The generated paths
    # are bare, so the transport only reaches the API when its base URL carries this.
    API_PREFIX = '/api'

    # @return [String] the Grafana URL, as the caller gave it (no `/api` suffix)
    attr_reader :url

    # @param url [String] instance URL; defaults to ENV["GRAFANA_URL"]
    # @param token [String, nil] service account token; defaults to ENV["GRAFANA_TOKEN"]
    # @param user [String, nil] account login; defaults to ENV["GRAFANA_USER"]
    # @param password [String, nil] account password; defaults to ENV["GRAFANA_PASSWORD"]
    # @raise [Grafana::Client::Error] if the URL or every credential is missing
    def initialize(
      url: ENV.fetch(ENV_URL, nil),
      token: ENV.fetch(ENV_TOKEN, nil),
      user: ENV.fetch(ENV_USER, nil),
      password: ENV.fetch(ENV_PASSWORD, nil)
    )
      @url          = require_config!(url, ENV_URL)
      @token        = presence(token)
      @user         = presence(user)
      @password     = presence(password)
      @transport    = nil
      @organization = nil
      @dashboards   = nil
      @folders      = nil
      @datasources  = nil
      @annotations  = nil
      @queries      = nil
      @search       = nil
      @alerting     = nil

      require_credential!
    end

    # The URL the transport is given: the caller's URL plus the `/api` prefix the generated
    # paths omit (they are bare because the document puts `/api` in `servers`). Without it every
    # request reaches Grafana's frontend router and comes back 404 — a failure that reads like a
    # missing resource rather than a misconfiguration, which is exactly why it is absorbed here.
    #
    # Idempotent: a URL that already ends in `/api` is left alone.
    #
    # @return [String]
    def base_url
      @base_url ||= begin
        trimmed = url.to_s.chomp('/')
        trimmed.end_with?(API_PREFIX) ? trimmed : "#{trimmed}#{API_PREFIX}"
      end
    end

    # The underlying grafana-api transport client. Lazily built and memoised, one per instance
    # (no global state).
    #
    # Unlike OpenObserve, every Grafana operation declares both the `basic` and `api_key`
    # schemes, so HTTP Basic is applied natively by the transport and needs no hand-built
    # header. A token is the raw `Authorization` value, hence the explicit `Bearer` prefix.
    #
    # @return [Grafana::Api::Client]
    def transport
      @transport ||=
        if @token
          Grafana::Api::Client.new(base_url: base_url, api_key: "Bearer #{@token}")
        else
          Grafana::Api::Client.new(base_url: base_url, username: @user, password: @password)
        end
    end

    # The raw transport connection — the single HTTP choke-point domains call through.
    #
    # @return [Grafana::Api::Connection]
    def connection
      transport.connection
    end

    # The organization the credential currently acts in.
    #
    # Grafana has no per-request organization parameter, so this is a property of the session
    # rather than something threaded through calls. It costs one `GET /api/org` and is memoised
    # for the life of the client; {#use_organization} clears it.
    #
    # @return [Grafana::Record]
    def organization
      @organization ||= Record.from(Grafana::Api::Org.new(connection).list.data)
    end

    # The current organization's id. Provisioned alert rules must carry it, and no caller should
    # have to look it up by hand.
    #
    # @return [Integer, nil]
    def organization_id
      organization['id']
    end

    # Switch the session to another organization.
    #
    # Grafana has no per-request organization parameter: the current org is a property of the
    # credential. A Basic-authenticated session can move between orgs with this call; a service
    # account token cannot, because it is issued for one organization and stays there.
    #
    # @param org_id [Integer] the target organization id
    # @return [void]
    # @raise [Grafana::Client::Error] when authenticated by token
    def use_organization(org_id)
      if @token
        raise Error, 'cannot switch organization with a token: a service account token is ' \
                     'bound to the organization it was created in — use user/password instead'
      end

      Grafana::Api::User::Using.new(connection).create(org_id: org_id)
      @organization = nil
      nil
    end

    # @return [Grafana::Dashboards] dashboards, their versions and permissions
    def dashboards
      @dashboards ||= Dashboards.new(self)
    end

    # @return [Grafana::Folders] folders, the containers dashboards and alert rules live in
    def folders
      @folders ||= Folders.new(self)
    end

    # @return [Grafana::Datasources] datasources and their health
    def datasources
      @datasources ||= Datasources.new(self)
    end

    # @return [Grafana::Annotations] annotations — the events overlaid on panels
    def annotations
      @annotations ||= Annotations.new(self)
    end

    # @return [Grafana::Queries] datasource queries (`/ds/query`)
    def queries
      @queries ||= Queries.new(self)
    end

    # @return [Grafana::Search] search across dashboards and folders
    def search
      @search ||= Search.new(self)
    end

    # @return [Grafana::Alerting] alert rules, contact points, policies, mute timings, templates
    def alerting
      @alerting ||= Alerting.new(self)
    end

    private

    def presence(value)
      value unless value.nil? || value.to_s.empty?
    end

    def require_config!(value, env_key)
      return value unless value.nil? || value.to_s.empty?

      raise Error, "missing Grafana configuration: pass it explicitly or set #{env_key}"
    end

    # Either a token or a complete user/password pair. A half-supplied pair is rejected rather
    # than silently sending an unauthenticated request that Grafana answers with a puzzling 401.
    def require_credential!
      return if @token
      return if @user && @password

      missing = @user ? ENV_PASSWORD : ENV_TOKEN
      raise Error, "missing Grafana credential: pass a token or a user/password pair, or set #{missing}"
    end
  end
end
