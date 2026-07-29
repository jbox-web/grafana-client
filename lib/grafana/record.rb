# frozen_string_literal: true

module Grafana
  # Base for the gem's value objects (Dashboard, Folder, Datasource, Annotation, AlertRule, …).
  # A thin, read-only view over a response payload: string keys are preserved and the full
  # payload stays reachable through {#raw} / {#[]}, so nothing the API returned is ever hidden
  # by the wrapper.
  #
  # The transport deserializes some responses into generated model objects rather than hashes,
  # so {.from} normalises both shapes into a plain hash first.
  class Record
    # @return [Hash] the payload
    attr_reader :raw

    # Build from a raw response payload — a Hash, or a generated transport model.
    # @param payload [Hash, Object, nil]
    # @return [Grafana::Record]
    def self.from(payload)
      new(normalize(payload))
    end

    # Generated models answer to `#to_hash`; anything else is expected to be a Hash already.
    # Keys are stringified so `record['uid']` works whichever shape came back.
    #
    # @api private
    def self.normalize(payload)
      return {} if payload.nil?
      return payload.transform_keys(&:to_s) if payload.is_a?(Hash)
      return payload.to_hash.transform_keys(&:to_s) if payload.respond_to?(:to_hash)

      {}
    end

    def initialize(raw)
      @raw = raw || {}
    end

    # Read any field by its Grafana key.
    # @param key [String, Symbol]
    def [](key)
      raw[key.to_s]
    end

    # @return [String, Integer, nil] the object id
    def id
      self['id']
    end

    # @return [String, nil] the object uid — Grafana's stable identifier, preferred over id
    def uid
      self['uid']
    end

    # Two records are equal when they are the same class and wrap the same payload.
    # @param other [Object]
    # @return [Boolean]
    def ==(other)
      other.instance_of?(self.class) && raw == other.raw
    end
    alias eql? ==

    # @return [Integer] a hash consistent with {#==}, so records key Hashes / Sets correctly
    def hash
      [self.class, raw].hash
    end

    # @return [Hash] the payload
    def to_h
      raw
    end
  end
end
