require 'monitor'

module Blackbox
  module Actor
    class Registry
      include MonitorMixin

      def initialize
        super()
        @actors = {}
        @by_role = {}
      end

      def register(actor)
        synchronize do
          raise Error, "Actor already registered: #{actor.id}" if @actors.key?(actor.id)
          @actors[actor.id] = actor
          if actor.profile&.role
            @by_role[actor.profile.role.to_sym] ||= []
            @by_role[actor.profile.role.to_sym] << actor
          end
          EventBus.publish('actor.registered', {
            actor_id: actor.id,
            name: actor.name,
            role: actor.profile&.role
          })
          actor
        end
      end

      def unregister(actor_id)
        synchronize do
          actor = @actors.delete(actor_id)
          return nil unless actor
          if actor.profile&.role
            @by_role[actor.profile.role.to_sym]&.delete(actor)
            @by_role.delete(actor.profile.role.to_sym) if @by_role[actor.profile.role.to_sym]&.empty?
          end
          EventBus.publish('actor.unregistered', {
            actor_id: actor_id,
            name: actor.name
          })
          actor
        end
      end

      def find(actor_id)
        synchronize { @actors[actor_id] }
      end

      def find_by_name(name)
        synchronize { @actors.values.find { |a| a.name == name } }
      end

      def find_by_role(role)
        synchronize { (@by_role[role.to_sym] || []).dup }
      end

      def all
        synchronize { @actors.values.dup }
      end

      def count
        synchronize { @actors.size }
      end

      def registered?(actor_id)
        synchronize { @actors.key?(actor_id) }
      end

      def clear!
        synchronize do
          @actors.clear
          @by_role.clear
        end
      end

      def to_h
        synchronize do
          {
            count: @actors.size,
            roles: @by_role.transform_values(&:count),
            actors: @actors.values.map(&:to_h)
          }
        end
      end
    end
  end
end
