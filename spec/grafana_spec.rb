# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana do
  it 'eager loads: every file defines the constant its path implies' do
    expect { described_class.eager_load! }.not_to raise_error
  end

  it 'exposes a version' do
    expect(described_class.gem_version).to be_a Gem::Version
    expect(Grafana::VERSION::STRING).to match(/\A\d+\.\d+\.\d+/)
  end

  it 'shortcuts to the client' do
    expect(described_class.new(url: 'https://grafana.example.org', token: 'tok'))
      .to be_a Grafana::Client
  end

  it 'shares the root namespace with the transport gem without colliding' do
    expect(Grafana::Api::Client).to be_a Class
    expect(Grafana::Client).to be_a Class
  end
end
