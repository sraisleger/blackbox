# frozen_string_literal: true

module Blackbox
  module Work
    module Interactions
      # Event classes persisted on the shared `events` table (STI via `type`).
      # Base carries the object-store-flavored accessors Work::Session's
      # event sourcing calls: polymorphic `record`, `actor` (agents or Objs —
      # stored as actor_id), and `details` (mapped to the payload json).
      module Event
        class Base < Blackbox::Event
          belongs_to :record, polymorphic: true, optional: true

          before_create do
            self.id ||= SecureRandom.uuid
            self.occurred_at ||= Time.current
          end

          ActorRef = Struct.new(:id, :role, keyword_init: true)

          # Agents are runtime objects (Guise actors), not AR rows — persist
          # whatever stable id and role they expose; resolve to an Obj when
          # the id matches one, else an ActorRef for the exporters' .role.
          def actor=(value)
            self.actor_id = value.respond_to?(:id) ? value.id.to_s : value.to_s
            if value.respond_to?(:role)
              self.settings = (settings || {}).merge('actor_role' => value.role.to_s)
            end
          end

          def actor
            return nil if actor_id.nil?

            Blackbox::Obj.find_by(id: actor_id) ||
              ActorRef.new(id: actor_id, role: settings&.dig('actor_role'))
          end

          def details
            payload
          end

          def details=(value)
            self.payload = value
          end

          # Republish through the EventBus so a stored event re-enters the
          # live stream during session replay.
          def replay
            Blackbox::EventBus.publish("work.#{action}", data || {}) if defined?(Blackbox::EventBus)
            self
          end
        end

        class Started < Base; end
        class Completed < Base; end
        class Failed < Base; end
        class Paused < Base; end
        class Resumed < Base; end
        class MessageSent < Base; end
      end
    end
  end
end
