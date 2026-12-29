require 'spec_helper'

RSpec.describe Blackbox::Wired::ClockIntegration do
  before { Blackbox::Wired.activate!(boot: false) }
  after  { Blackbox::Wired.deactivate! }

  describe '.clock_types' do
    it 'returns a hash mapping clock type symbols to Wired classes' do
      types = described_class.clock_types
      expect(types[:system]).to eq(Wired::Clocks::SystemClock)
      expect(types[:phase]).to eq(Wired::Clocks::PhaseClock)
      expect(types[:threshold]).to eq(Wired::Clocks::ThresholdClock)
      expect(types[:composite]).to eq(Wired::Clocks::CompositeClock)
    end

    it 'is memoized' do
      first = described_class.clock_types
      second = described_class.clock_types
      expect(first.object_id).to eq(second.object_id)
    end
  end

  describe '.create_clock' do
    it 'creates a SystemClock by default' do
      clock = described_class.create_clock(:system, name: :test_system, interval: 2.0)
      expect(clock).to be_a(Wired::Clocks::SystemClock)
      expect(clock.name).to eq(:test_system)
      expect(clock.tick_interval).to eq(2.0)
    end

    it 'creates a PhaseClock' do
      clock = described_class.create_clock(:phase, name: :test_phase)
      expect(clock).to be_a(Wired::Clocks::PhaseClock)
    end

    it 'creates a CompositeClock' do
      clock = described_class.create_clock(:composite, name: :test_comp)
      expect(clock).to be_a(Wired::Clocks::CompositeClock)
    end

    it 'returns nil for unknown clock types' do
      expect(described_class.create_clock(:nonexistent)).to be nil
    end
  end

  describe '.register_clock and .resolve_clock' do
    it 'registers and resolves a clock by name' do
      clock = described_class.create_clock(:system, name: :registered_test, interval: 5.0)
      described_class.register_clock(:registered_test, clock)
      expect(described_class.clock_registered?(:registered_test)).to be true
      expect(described_class.resolve_clock(:registered_test)).to eq(clock)
    end

    it 'returns nil for unregistered clocks' do
      expect(described_class.resolve_clock(:unregistered)).to be nil
    end
  end

  describe '.ensure_defaults!' do
    it 'registers a default SystemClock' do
      described_class.ensure_defaults!
      expect(described_class.clock_registered?(:system)).to be true
      clock = described_class.resolve_clock(:system)
      expect(clock).to be_a(Wired::Clocks::SystemClock)
    end
  end

  describe '.all_clocks' do
    it 'returns all registered clocks' do
      described_class.ensure_defaults!
      clocks = described_class.all_clocks
      expect(clocks).not_to be_empty
      expect(clocks).to all(be_a(Wired::Clocks::BaseClock))
    end
  end

  describe '.tick!' do
    it 'manually fires a tick on a SystemClock' do
      clock = described_class.create_clock(:system, name: :manual_tick, interval: 1.0)
      fired = false
      clock.on_tick { |_ctx| fired = true }
      described_class.tick!(clock)
      expect(fired).to be true
    end
  end

  describe '.on_tick' do
    it 'subscribes to TickBus events' do
      sub = described_class.on_tick { |_ctx| }
      expect(sub).to be_a(Proc)
    end
  end

  describe '.enable_tick_handler!' do
    it 'subscribes the TickHandler without error' do
      expect { described_class.enable_tick_handler! }.not_to raise_error
    end
  end

  describe 'clock lifecycle' do
    it 'SystemClock starts and stops' do
      clock = described_class.create_clock(:system, name: :lifecycle_test, interval: 0.1)
      expect(clock).not_to be_running
      clock.start!
      expect(clock).to be_running
      clock.stop!
      expect(clock).not_to be_running
    end

    it 'CompositeClock manages sub-clocks' do
      composite = described_class.create_clock(:composite, name: :comp_test)
      sub = described_class.create_clock(:system, name: :sub, interval: 1.0)
      composite.add_clock(sub)
      expect(composite.clocks).to include(sub)

      composite.start!
      expect(composite).to be_running
      composite.stop!
      expect(composite).not_to be_running
    end
  end
end
