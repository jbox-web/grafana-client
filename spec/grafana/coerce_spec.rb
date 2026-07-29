# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Coerce do
  let(:time) { Time.utc(2026, 7, 29, 12, 0, 0) }

  describe '.millis' do
    it 'reads a Time as epoch milliseconds' do
      expect(described_class.millis(time)).to eq time.to_i * 1000
    end

    it 'reads a Numeric as epoch seconds, never as milliseconds' do
      expect(described_class.millis(1_700_000_000)).to eq 1_700_000_000_000
    end

    it 'parses a String' do
      expect(described_class.millis('2026-07-29T12:00:00Z')).to eq time.to_i * 1000
    end

    it 'passes nil through' do
      expect(described_class.millis(nil)).to be_nil
    end

    it 'refuses anything that is not a point in time' do
      expect { described_class.millis(Object.new) }.to raise_error Grafana::Client::Error
    end
  end

  describe '.window' do
    it 'builds a millisecond pair from an explicit range' do
      from = time - 3600
      expect(described_class.window(from: from, to: time)).to eq [from.to_i * 1000, time.to_i * 1000]
    end

    it 'derives the lower bound from a trailing window' do
      expect(described_class.window(last: 3600, now: time))
        .to eq [(time.to_i - 3600) * 1000, time.to_i * 1000]
    end

    it 'requires a lower bound' do
      expect { described_class.window(to: time) }.to raise_error Grafana::Client::Error, /lower bound/
    end

    it 'refuses an inverted window' do
      expect { described_class.window(from: time, to: time - 60) }
        .to raise_error Grafana::Client::Error, /before its end/
    end
  end
end
