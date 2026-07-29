# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Alerting::Policies do
  subject(:policies) { described_class.new(client) }

  let(:client) { Grafana::Client.new(url: 'https://grafana.example.org', token: 'tok') }
  let(:api) { instance_double(Grafana::Api::V1) }

  before { allow(Grafana::Api::V1).to receive(:new).and_return(api) }

  def response(data)
    Grafana::Api::Response.new(data: data, status: 200, headers: {})
  end

  it 'reads the routing tree as a single object, not a list' do
    allow(api).to receive(:provisioning_policies).and_return(response('receiver' => 'ops'))

    expect(policies.get).to be_a Grafana::NotificationPolicy
    expect(policies.get['receiver']).to eq 'ops'
  end

  it 'resets the tree to its default' do
    allow(api).to receive(:provisioning_policies_delete).and_return(response({}))

    expect(policies.reset).to be_nil
  end
end
