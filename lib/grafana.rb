# frozen_string_literal: true

# require ruby dependencies
require 'erb'
require 'json'

# require external dependencies
require 'zeitwerk'

# Transport layer this wrapper is built on. Requiring it here makes `Grafana::Api`
# available to every domain and lets callers `require "grafana-client"` alone.
require 'grafana-api'

# Idiomatic, business-oriented Ruby wrapper over the Grafana HTTP API. It sits on top of the
# {https://github.com/jbox-web/grafana-api grafana-api} transport layer and absorbs the raw
# API's rough edges (the `/api` base path, the sub-clients that raise, millisecond timestamps,
# the provisioning-only alerting surface) behind a stable, ergonomic surface.
# See {Grafana::Client}.
module Grafana
  class << self
    # The Zeitwerk loader owning this gem's `lib/grafana/` tree. The transport gem runs its own
    # loader over `lib/grafana-api/` for `Grafana::Api`; the two share the `Grafana` root
    # namespace but never the same directory.
    #
    # @return [Zeitwerk::Loader]
    attr_reader :loader
  end

  # Convenience shortcut for {Grafana::Client#initialize Grafana::Client.new}.
  #
  # @return [Grafana::Client]
  def self.new(...)
    Client.new(...)
  end

  # Eager load this gem's tree. Used by the spec suite to prove every file defines the constant
  # its path implies; callers may use it to avoid autoload work at runtime.
  #
  # @return [void]
  def self.eager_load!
    @loader.eager_load
  end
end

# load zeitwerk
Grafana.instance_variable_set(
  :@loader,
  Zeitwerk::Loader.for_gem.tap do |loader|
    loader.ignore("#{__dir__}/grafana-client.rb")
    loader.setup
  end
)
