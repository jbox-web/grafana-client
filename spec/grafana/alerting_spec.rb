# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Alerting do
  subject(:alerting) { described_class.new(client) }

  let(:client) { Grafana::Client.new(url: 'https://grafana.example.org', token: 'tok') }

  it 'exposes one memoised sub-domain per provisioning resource' do
    expect(alerting.rules).to be_a(Grafana::Alerting::Rules).and be alerting.rules
    expect(alerting.contact_points).to be_a(Grafana::Alerting::ContactPoints).and be alerting.contact_points
    expect(alerting.policies).to be_a(Grafana::Alerting::Policies).and be alerting.policies
    expect(alerting.mute_timings).to be_a(Grafana::Alerting::MuteTimings).and be alerting.mute_timings
    expect(alerting.templates).to be_a(Grafana::Alerting::Templates).and be alerting.templates
  end
end
