# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Alerting::Rules do
  subject(:rules) { described_class.new(client) }

  let(:client) { Grafana::Client.new(url: 'https://grafana.example.org', token: 'tok') }
  let(:api) { instance_double(Grafana::Api::V1) }
  # The transport model enforces what Grafana requires of a provisioned rule, so a realistic
  # payload is the only kind that can be sent.
  let(:definition) do
    {
      title:          'High CPU',
      folder_uid:     'f1',
      rule_group:     'cpu',
      condition:      'A',
      data:           [],
      no_data_state:  'NoData',
      exec_err_state: 'Alerting',
      for_:           '5m',
    }
  end

  before { allow(Grafana::Api::V1).to receive(:new).and_return(api) }

  def response(data)
    Grafana::Api::Response.new(data: data, status: 200, headers: {})
  end

  describe '#list' do
    it 'returns value objects' do
      allow(api).to receive(:provisioning_alert_rules).and_return(response([{ 'uid' => 'r1' }]))

      expect(rules.list.first).to be_a Grafana::AlertRule
    end
  end

  describe '#get' do
    it 'raises NotFound on 404' do
      allow(api).to receive(:provisioning_alert_rules_get)
        .and_raise(Grafana::Api::ApiError.new('nope', status: 404))

      expect { rules.get('ghost') }.to raise_error Grafana::Client::NotFound, /alert rule not found/
    end
  end

  describe '#create' do
    before { allow(client).to receive(:organization_id).and_return(1) }

    it 'builds the provisioned rule from plain keys' do
      allow(api).to receive(:provisioning_alert_rules_post).and_return(response('uid' => 'r1'))

      rules.create(**definition)

      expect(api).to have_received(:provisioning_alert_rules_post) do |args|
        expect(args[:provisioned_alert_rule].title).to eq 'High CPU'
      end
    end

    it 'fills org_id from the session so callers never look it up' do
      allow(api).to receive(:provisioning_alert_rules_post).and_return(response('uid' => 'r1'))

      rules.create(**definition)

      expect(api).to have_received(:provisioning_alert_rules_post) do |args|
        expect(args[:provisioned_alert_rule].org_id).to eq 1
      end
    end

    it 'leaves an explicit org_id alone, since a cross-org write is legitimate' do
      allow(api).to receive(:provisioning_alert_rules_post).and_return(response('uid' => 'r1'))

      rules.create(**definition, org_id: 9)

      expect(api).to have_received(:provisioning_alert_rules_post) do |args|
        expect(args[:provisioned_alert_rule].org_id).to eq 9
      end
    end

    it 'can disable provenance so the rule stays editable in the UI' do
      allow(api).to receive(:provisioning_alert_rules_post).and_return(response('uid' => 'r1'))

      rules.create(**definition, editable: true)

      expect(api).to have_received(:provisioning_alert_rules_post)
        .with(hash_including(x_disable_provenance: 'true'))
    end
  end

  describe '#delete' do
    it 'returns nil' do
      allow(api).to receive(:provisioning_alert_rules_delete).and_return(response({}))

      expect(rules.delete('r1')).to be_nil
    end
  end
end
