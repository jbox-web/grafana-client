# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Annotations do
  subject(:annotations) { described_class.new(client) }

  let(:client) { Grafana::Client.new(url: 'https://grafana.example.org', token: 'tok') }
  let(:api) { instance_double(Grafana::Api::Annotations) }
  let(:now) { Time.utc(2026, 7, 29, 12, 0, 0) }

  before { allow(Grafana::Api::Annotations).to receive(:new).and_return(api) }

  def response(data)
    Grafana::Api::Response.new(data: data, status: 200, headers: {})
  end

  describe '#list' do
    it 'converts the window to milliseconds' do
      allow(api).to receive(:list).and_return(response([]))

      annotations.list(last: 3600, now: now)

      expect(api).to have_received(:list).with(
        hash_including(from: (now.to_i - 3600) * 1000, to: now.to_i * 1000)
      )
    end

    it 'returns value objects' do
      allow(api).to receive(:list).and_return(response([{ 'id' => 1, 'text' => 'deploy' }]))

      expect(annotations.list(last: 60, now: now).first).to be_a Grafana::Annotation
    end

    it 'joins tags the way the API expects' do
      allow(api).to receive(:list).and_return(response([]))

      annotations.list(last: 60, now: now, tags: %w[deploy prod])

      expect(api).to have_received(:list).with(hash_including(tags: %w[deploy prod]))
    end

    it 'requires a lower bound' do
      expect { annotations.list }.to raise_error Grafana::Client::Error, /lower bound/
    end
  end

  describe '#create' do
    it 'converts time and time_end to milliseconds' do
      allow(api).to receive(:create).and_return(response('id' => 1))

      annotations.create(text: 'deploy', time: now, time_end: now + 60, tags: ['prod'])

      expect(api).to have_received(:create) do |args|
        command = args[:post_annotations_cmd]
        expect(command.time).to eq now.to_i * 1000
        expect(command.time_end).to eq (now.to_i + 60) * 1000
        expect(command.text).to eq 'deploy'
      end
    end
  end

  describe '#delete' do
    it 'returns nil' do
      allow(api).to receive(:delete).and_return(response({}))

      expect(annotations.delete(1)).to be_nil
    end
  end

  describe '#tags' do
    it 'lists the known annotation tags' do
      allow(api).to receive(:tags).and_return(response('result' => { 'tags' => [{ 'tag' => 'prod' }] }))

      expect(annotations.tags.map { |t| t['tag'] }).to eq %w[prod]
    end
  end
end
