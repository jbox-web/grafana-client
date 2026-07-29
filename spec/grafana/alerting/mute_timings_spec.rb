# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Alerting::MuteTimings do
  subject(:mute_timings) { described_class.new(client) }

  let(:client) { Grafana::Client.new(url: 'https://grafana.example.org', token: 'tok') }
  let(:api) { instance_double(Grafana::Api::V1) }

  before { allow(Grafana::Api::V1).to receive(:new).and_return(api) }

  def response(data)
    Grafana::Api::Response.new(data: data, status: 200, headers: {})
  end

  it 'addresses a mute timing by name, not by uid' do
    allow(api).to receive(:provisioning_mute_timings_get).and_return(response('name' => 'weekends'))

    expect(mute_timings.get('weekends')).to be_a Grafana::MuteTiming
    expect(api).to have_received(:provisioning_mute_timings_get).with(name: 'weekends')
  end

  it 'raises NotFound on 404' do
    allow(api).to receive(:provisioning_mute_timings_get)
      .and_raise(Grafana::Api::ApiError.new('nope', status: 404))

    expect { mute_timings.get('ghost') }.to raise_error Grafana::Client::NotFound
  end
end
