# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Alerting::Templates do
  subject(:templates) { described_class.new(client) }

  let(:client) { Grafana::Client.new(url: 'https://grafana.example.org', token: 'tok') }
  let(:api) { instance_double(Grafana::Api::V1) }

  before { allow(Grafana::Api::V1).to receive(:new).and_return(api) }

  def response(data)
    Grafana::Api::Response.new(data: data, status: 200, headers: {})
  end

  it 'lists notification templates' do
    allow(api).to receive(:provisioning_templates).and_return(response([{ 'name' => 'default' }]))

    expect(templates.list.map { |t| t['name'] }).to eq %w[default]
  end

  it 'deletes by name and returns nil' do
    allow(api).to receive(:provisioning_templates_delete).and_return(response({}))

    expect(templates.delete('default')).to be_nil
  end
end
