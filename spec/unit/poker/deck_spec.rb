require_relative '../../spec_helper'
require_relative '../../support/poker'

module Blackbox
  module Poker
    RSpec.describe Card do
      describe '#initialize' do
        it 'creates a valid card' do
          card = Card.new('A', 'h')
          expect(card.rank).to eq('A')
          expect(card.suit).to eq('h')
        end

        it 'rejects invalid rank' do
          expect { Card.new('X', 'h') }.to raise_error(ArgumentError)
        end

        it 'rejects invalid suit' do
          expect { Card.new('A', 'x') }.to raise_error(ArgumentError)
        end
      end

      describe '#value' do
        it 'returns 0 for 2' do
          expect(Card.new('2', 'h').value).to eq(0)
        end

        it 'returns 12 for A' do
          expect(Card.new('A', 'h').value).to eq(12)
        end
      end

      describe '#to_s' do
        it 'returns string representation' do
          expect(Card.new('T', 'c').to_s).to eq('Tc')
        end
      end

      describe '#==' do
        it 'compares rank and suit' do
          expect(Card.new('A', 'h')).to eq(Card.new('A', 'h'))
          expect(Card.new('A', 'h')).not_to eq(Card.new('A', 'd'))
        end
      end

      describe '.parse' do
        it 'parses a string into a Card' do
          card = Card.parse('Ah')
          expect(card.rank).to eq('A')
          expect(card.suit).to eq('h')
        end

        it 'handles uppercase input' do
          card = Card.parse('KD')
          expect(card.rank).to eq('K')
          expect(card.suit).to eq('d')
        end
      end

      describe 'suit predicates' do
        it 'returns true for matching suit' do
          card = Card.new('A', 'h')
          expect(card.h?).to be true
          expect(card.d?).to be false
        end
      end
    end

    RSpec.describe Deck do
      describe '#initialize' do
        it 'creates a standard 52-card deck' do
          deck = Deck.new
          expect(deck.remaining).to eq(52)
        end
      end

      describe '#shuffle!' do
        it 'shuffles the deck' do
          deck = Deck.new
          original = deck.cards.dup
          deck.shuffle!
          expect(deck.cards).not_to eq(original)
          expect(deck.cards.size).to eq(52)
        end
      end

      describe '#deal' do
        it 'deals the requested number of cards' do
          deck = Deck.new
          cards = deck.deal(5)
          expect(cards.size).to eq(5)
          expect(deck.remaining).to eq(47)
        end
      end

      describe '#deal_one' do
        it 'deals a single card' do
          deck = Deck.new
          card = deck.deal_one
          expect(card).to be_a(Card)
          expect(deck.remaining).to eq(51)
        end
      end

      describe '.standard' do
        it 'creates a shuffled deck' do
          deck1 = Deck.standard
          deck2 = Deck.standard
          expect(deck1.remaining).to eq(52)
          expect(deck1.cards).not_to eq(deck2.cards)
        end
      end
    end
  end
end
