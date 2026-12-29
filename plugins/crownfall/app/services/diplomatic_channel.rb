module Blackbox
  module Crownfall
    class DiplomaticChannel
      attr_reader :sender_id, :target_id, :type, :status, :rounds_active,
                  :created_round, :spy_mission

      CHANNEL_TYPES = [:delegate, :ambassador, :spy].freeze

      def initialize(sender_id:, target_id:, type:, round: 0, spy_mission: :intel)
        @sender_id = sender_id
        @target_id = target_id
        @type = type
        @status = type == :spy ? :active : :pending
        @rounds_active = 0
        @created_round = round
        @spy_mission = spy_mission
      end

      def pending? = @status == :pending
      def active? = @status == :active
      def rejected? = @status == :rejected
      def captured? = @status == :captured

      def accept!
        @status = :active if @type == :delegate
        self
      end

      def reject!
        @status = :rejected
        self
      end

      def capture!
        @status = :captured
        self
      end

      def close!
        @status = :closed
        self
      end

      def increment_round!
        @rounds_active += 1 if active?
        self
      end

      def detection_chance(base = 5)
        return 0 unless @type == :spy && active?
        base + (@rounds_active * 3)
      end

      def to_h
        { sender_id: @sender_id, target_id: @target_id, type: @type,
          status: @status, rounds_active: @rounds_active,
          spy_mission: @spy_mission }
      end
    end

    class DiplomaticChannelManager
      attr_reader :channels

      def initialize
        @channels = []
      end

      def send_channel(sender_id, target_id, type, round: 0, spy_mission: :intel)
        existing = @channels.find do |c|
          c.sender_id == sender_id && c.target_id == target_id &&
            c.type == type && c.active?
        end
        return existing if existing

        channel = DiplomaticChannel.new(
          sender_id: sender_id, target_id: target_id,
          type: type, round: round, spy_mission: spy_mission
        )
        @channels << channel
        channel
      end

      def pending_for(faction_id)
        @channels.select { |c| c.target_id == faction_id && c.pending? }
      end

      def active_channels_for(faction_id)
        @channels.select { |c| c.sender_id == faction_id && c.active? }
      end

      def active_delegates(faction_id)
        active_channels_for(faction_id).select { |c| c.type == :delegate }
      end

      def active_ambassadors(faction_id)
        active_channels_for(faction_id).select { |c| c.type == :ambassador }
      end

      def active_spies(faction_id)
        active_channels_for(faction_id).select { |c| c.type == :spy }
      end

      def spies_in(faction_id)
        @channels.select { |c| c.target_id == faction_id && c.type == :spy && c.active? }
      end

      def delegate_count(faction_id)
        active_delegates(faction_id).size
      end

      def has_delegate?(sender_id, target_id)
        @channels.any? do |c|
          c.sender_id == sender_id && c.target_id == target_id &&
            c.type == :delegate && c.active?
        end
      end

      def has_ambassador?(sender_id, target_id)
        @channels.any? do |c|
          c.sender_id == sender_id && c.target_id == target_id &&
            c.type == :ambassador && c.active?
        end
      end

      def find_pending(sender_id, target_id, type)
        @channels.find do |c|
          c.sender_id == sender_id && c.target_id == target_id &&
            c.type == type && c.pending?
        end
      end

      def close_all_between(faction_a, faction_b)
        @channels.each do |c|
          if (c.sender_id == faction_a && c.target_id == faction_b) ||
             (c.sender_id == faction_b && c.target_id == faction_a)
            c.close! if c.active?
          end
        end
      end

      def accept_channel(sender_id, target_id, type)
        ch = find_pending(sender_id, target_id, type)
        ch&.accept!
        ch
      end

      def reject_channel(sender_id, target_id, type)
        ch = find_pending(sender_id, target_id, type)
        ch&.reject!
        ch
      end

      def increment_all_spies!
        @channels.each { |c| c.increment_round! if c.type == :spy && c.active? }
      end

      def remove_channel(channel)
        @channels.delete(channel)
      end

      def cleanup!
        @channels.reject! { |c| c.rejected? || c.status == :closed }
      end

      def fog_reduction_for(faction_id, target_id)
        delegates = @channels.count do |c|
          c.sender_id == faction_id && c.target_id == target_id &&
            c.type == :delegate && c.active?
        end
        has_spy = @channels.any? do |c|
          c.sender_id == faction_id && c.target_id == target_id &&
            c.type == :spy && c.active?
        end
        has_ambassador = @channels.any? do |c|
          c.sender_id == faction_id && c.target_id == target_id &&
            c.type == :ambassador && c.active?
        end

        reduction = delegates
        reduction += 2 if has_spy
        reduction += 1 if has_ambassador
        reduction
      end
    end
  end
end
