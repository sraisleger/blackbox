require_relative '../../spec_helper'
require_relative '../../support/poker'

RSpec.describe Blackbox::Poker::Profiles do
  describe 'ALL_PROFILES' do
    it 'contains 6 profiles' do
      expect(Blackbox::Poker::Profiles::ALL_PROFILES.size).to eq(6)
    end

    it 'includes all expected profile names' do
      names = Blackbox::Poker::Profiles::ALL_PROFILES.map { |p| p::NAME }
      expect(names).to contain_exactly(
        'tight_aggressive', 'loose_aggressive', 'tight_passive',
        'loose_passive', 'gto_balanced', 'maniac'
      )
    end
  end

  describe '[] lookup' do
    it 'looks up profiles by name symbol' do
      expect(Blackbox::Poker::Profiles[:tight_aggressive]).to eq(Blackbox::Poker::Profiles::TightAggressive)
      expect(Blackbox::Poker::Profiles[:maniac]).to eq(Blackbox::Poker::Profiles::Maniac)
    end

    it 'looks up profiles by name string' do
      expect(Blackbox::Poker::Profiles['gto_balanced']).to eq(Blackbox::Poker::Profiles::GTOBalanced)
    end

    it 'returns nil for unknown profiles' do
      expect(Blackbox::Poker::Profiles[:unknown]).to be_nil
    end
  end

  describe Blackbox::Poker::Profiles::TightAggressive do
    it 'has correct trait values' do
      expect(described_class.traits[:aggression]).to eq(0.7)
      expect(described_class.traits[:looseness]).to eq(0.25)
      expect(described_class.traits[:bluff_frequency]).to eq(0.15)
    end

    it 'has instructions containing action format' do
      expect(described_class.instructions).to include('ACTION:')
      expect(described_class.instructions).to include('FOLD')
      expect(described_class.instructions).to include('RAISE')
    end

    it 'allows all 6 poker tools' do
      expect(described_class.allowed_tools.size).to eq(6)
      expect(described_class.allowed_tools).to include('poker_evaluate_hand')
    end

    it 'builds an Actor::Profile' do
      profile = described_class.build_profile
      expect(profile).to be_a(Blackbox::Actor::Profile)
      expect(profile.name).to eq('tight_aggressive')
      expect(profile.metadata[:poker_traits]).to include(aggression: 0.7)
    end
  end

  describe Blackbox::Poker::Profiles::Maniac do
    it 'has highest aggression' do
      expect(described_class.traits[:aggression]).to eq(0.95)
      expect(described_class.traits[:looseness]).to eq(0.75)
    end
  end

  describe Blackbox::Poker::Profiles::TightPassive do
    it 'has low aggression and looseness' do
      expect(described_class.traits[:aggression]).to eq(0.30)
      expect(described_class.traits[:looseness]).to eq(0.15)
    end

    it 'has fewer allowed tools (no bet sizing)' do
      expect(described_class.allowed_tools).not_to include('poker_get_bet_sizing')
    end
  end
end
