# frozen_string_literal: true

require 'open3'
require 'net/http'

# Lifecycle of the disposable Grafana the end-to-end suite runs against.
#
# Owned here rather than by the rake task so a bare `rspec spec/e2e` still works: the task only
# arms the suite (GRAFANA_E2E). Everything this module talks to is throwaway — see
# docker-compose.e2e.yml.
module E2E
  module Instance
    COMPOSE_FILE = File.expand_path('../../../docker-compose.e2e.yml', __dir__)

    # The wrapper takes the bare instance URL: adding the `/api` prefix the transport needs is
    # precisely one of the things it exists to do.
    URL        = 'http://localhost:7008'
    HEALTH_URL = "#{URL}/api/health".freeze

    # Test-only credentials, matching docker-compose.e2e.yml. Not a secret: the instance is
    # created and destroyed by this file and only ever listens on loopback.
    USER     = 'admin'
    PASSWORD = 'Complexpass#123'

    # How long the container may take to answer /api/health. Generous: a cold CI runner pulls
    # the image first.
    BOOT_TIMEOUT = 180

    module_function

    # @return [Grafana::Client] the wrapper under test, pointed at the throwaway instance
    def client
      Grafana::Client.new(url: URL, user: USER, password: PASSWORD)
    end

    def up
      compose('up', '-d')
      wait_until(BOOT_TIMEOUT, 'Grafana to answer /api/health') { healthy? }
    end

    def down
      compose('down', '-v')
    end

    def healthy?
      uri = URI(HEALTH_URL)
      Net::HTTP.start(uri.host, uri.port, open_timeout: 2, read_timeout: 2) do |http|
        http.get(uri.request_uri).is_a?(Net::HTTPSuccess)
      end
    rescue StandardError
      false
    end

    # Polls instead of sleeping: readiness is "eventually true" with no published bound, so a
    # fixed sleep is either flaky or wasteful.
    def wait_until(timeout, what)
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + timeout
      loop do
        result = yield
        return result if result
        if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
          raise "timed out after #{timeout}s waiting for #{what}"
        end

        sleep 1
      end
    end

    def compose(*args)
      out, status = Open3.capture2e('docker', 'compose', '-f', COMPOSE_FILE, *args)
      raise "docker compose #{args.join(' ')} failed:\n#{out}" unless status.success?

      out
    end
  end
end
