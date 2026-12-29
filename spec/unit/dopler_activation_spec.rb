require 'spec_helper'

RSpec.describe Blackbox::Wired do
  after { described_class.deactivate! }

  describe '.active?' do
    it 'returns false before activation' do
      described_class.deactivate!
      expect(described_class.active?).to be false
    end

    it 'returns true after activation' do
      described_class.activate!(boot: false)
      expect(described_class.active?).to be true
    end
  end

  describe '.activate!' do
    it 'is idempotent — safe to call multiple times' do
      described_class.activate!(boot: false)
      expect { described_class.activate!(boot: false) }.not_to raise_error
    end

    it 'loads the Wired library' do
      described_class.activate!(boot: false)
      expect(defined?(::Wired)).to eq('constant')
    end

    it 'makes Wired::Agent available' do
      described_class.activate!(boot: false)
      expect(defined?(::Wired::Agent)).to eq('constant')
    end

    it 'makes Wired::Workspace available' do
      described_class.activate!(boot: false)
      expect(defined?(::Wired::Workspace)).to eq('constant')
    end

    it 'makes Wired::Layers::BehaviorStack available' do
      described_class.activate!(boot: false)
      expect(defined?(::Wired::Layers::BehaviorStack)).to eq('constant')
    end

    it 'makes Wired::Interactions::BaseInteraction available' do
      described_class.activate!(boot: false)
      expect(defined?(::Wired::Interactions::BaseInteraction)).to eq('constant')
    end

    it 'makes Wired::Clocks::SystemClock available' do
      described_class.activate!(boot: false)
      expect(defined?(::Wired::Clocks::SystemClock)).to eq('constant')
    end

    it 'sets up the wired_events table' do
      described_class.activate!(boot: false)
      expect(ActiveRecord::Base.connection.table_exists?('wired_events')).to be true
    end
  end

  describe '.deactivate!' do
    it 'resets the loaded flag' do
      described_class.activate!(boot: false)
      expect(described_class.active?).to be true
      described_class.deactivate!
      expect(described_class.active?).to be false
    end
  end

  describe '.db_path' do
    before { described_class.instance_variable_set(:@db_path, nil) }

    it 'returns a path ending in .sqlite3' do
      expect(described_class.db_path).to end_with('.sqlite3')
    end

    it 'includes the Blackbox version' do
      expect(described_class.db_path).to include(Blackbox::VERSION)
    end
  end

  describe 'VENDOR_PATH' do
    it 'points to the vendored wired lib directory' do
      path = described_class::VENDOR_PATH
      expect(File.exist?(File.join(path, 'wired.rb'))).to be true
    end
  end
end
