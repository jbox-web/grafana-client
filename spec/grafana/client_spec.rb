# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Client do
  let(:url) { 'https://grafana.example.org' }

  describe 'configuration' do
    it 'reads everything from the environment' do
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with('GRAFANA_URL', nil).and_return(url)
      allow(ENV).to receive(:fetch).with('GRAFANA_TOKEN', nil).and_return('tok')
      allow(ENV).to receive(:fetch).with('GRAFANA_USER', nil).and_return(nil)
      allow(ENV).to receive(:fetch).with('GRAFANA_PASSWORD', nil).and_return(nil)

      client = described_class.new

      expect(client.url).to eq url
    end

    it 'raises when no URL is available' do
      expect { described_class.new(url: nil, token: 'tok') }
        .to raise_error Grafana::Client::Error, /GRAFANA_URL/
    end

    it 'raises when no credential is available' do
      expect { described_class.new(url: url, token: nil, user: nil, password: nil) }
        .to raise_error Grafana::Client::Error, /GRAFANA_TOKEN/
    end

    it 'accepts a user/password pair as a credential' do
      expect { described_class.new(url: url, user: 'admin', password: 'secret') }.not_to raise_error
    end

    it 'rejects a user without a password' do
      expect { described_class.new(url: url, user: 'admin', password: nil) }
        .to raise_error Grafana::Client::Error, /GRAFANA_PASSWORD/
    end
  end

  describe '#base_url' do
    it 'appends the /api prefix the transport needs' do
      expect(described_class.new(url: url, token: 'tok').base_url).to eq "#{url}/api"
    end

    it 'does not double the prefix when the caller already supplied it' do
      expect(described_class.new(url: "#{url}/api", token: 'tok').base_url).to eq "#{url}/api"
    end

    it 'tolerates a trailing slash' do
      expect(described_class.new(url: "#{url}/", token: 'tok').base_url).to eq "#{url}/api"
    end
  end

  describe '#transport' do
    it 'passes a token through as a Bearer Authorization header' do
      allow(Grafana::Api::Client).to receive(:new)

      described_class.new(url: url, token: 'tok').transport

      expect(Grafana::Api::Client).to have_received(:new)
        .with(base_url: "#{url}/api", api_key: 'Bearer tok')
    end

    it 'passes user/password through as native HTTP Basic' do
      allow(Grafana::Api::Client).to receive(:new)

      described_class.new(url: url, user: 'admin', password: 'secret').transport

      expect(Grafana::Api::Client).to have_received(:new)
        .with(base_url: "#{url}/api", username: 'admin', password: 'secret')
    end

    it 'prefers the token when both credentials are supplied' do
      allow(Grafana::Api::Client).to receive(:new)

      described_class.new(url: url, token: 'tok', user: 'admin', password: 'secret').transport

      expect(Grafana::Api::Client).to have_received(:new).with(hash_including(api_key: 'Bearer tok'))
    end

    it 'memoises the transport' do
      client = described_class.new(url: url, token: 'tok')
      built  = client.transport

      expect(client.transport).to be built
    end
  end

  # Grafana carries no organization parameter: the current org is a property of the credential
  # (a service account token is bound to one), and a Basic-authenticated session switches with
  # POST /api/user/using/{org_id}. So there is nothing to thread through every call the way
  # openobserve-client threads org_id — only an explicit switch.
  describe '#use_organization' do
    it 'switches the session organization' do
      client = described_class.new(url: url, user: 'admin', password: 'secret')
      using  = instance_double(Grafana::Api::User::Using, create: nil)
      allow(Grafana::Api::User::Using).to receive(:new).and_return(using)
      allow(client).to receive(:connection)

      client.use_organization(7)

      expect(using).to have_received(:create).with(org_id: 7)
    end

    it 'refuses to switch when authenticated by token, which is bound to one organization' do
      client = described_class.new(url: url, token: 'tok')

      expect { client.use_organization(7) }
        .to raise_error Grafana::Client::Error, /token/
    end
  end

  describe 'domains' do
    subject(:client) { described_class.new(url: url, token: 'tok') }

    {
      dashboards:  Grafana::Dashboards,
      folders:     Grafana::Folders,
      datasources: Grafana::Datasources,
      annotations: Grafana::Annotations,
      queries:     Grafana::Queries,
      search:      Grafana::Search,
      alerting:    Grafana::Alerting,
    }.each do |domain, klass|
      it "exposes #{domain} as a memoised #{klass}" do
        first = client.public_send(domain)

        expect(first).to be_a klass
        expect(client.public_send(domain)).to be first
      end
    end
  end
end
