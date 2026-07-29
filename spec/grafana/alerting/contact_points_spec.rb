# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Alerting::ContactPoints do
  subject(:contact_points) { described_class.new(client) }

  let(:client) { Grafana::Client.new(url: 'https://grafana.example.org', token: 'tok') }
  let(:api) { instance_double(Grafana::Api::V1) }

  before { allow(Grafana::Api::V1).to receive(:new).and_return(api) }

  def response(data)
    Grafana::Api::Response.new(data: data, status: 200, headers: {})
  end

  it 'lists contact points, optionally by name' do
    allow(api).to receive(:provisioning_contact_points).and_return(response([{ 'uid' => 'c1' }]))

    expect(contact_points.list(name: 'ops').first).to be_a Grafana::ContactPoint
    expect(api).to have_received(:provisioning_contact_points).with(name: 'ops')
  end

  it 'deletes and returns nil' do
    allow(api).to receive(:provisioning_contact_points_delete).and_return(response({}))

    expect(contact_points.delete('c1')).to be_nil
  end
end
