module Blackbox
  module VaultRace
    module Tool
      module Context
        def current_engine
          Blackbox::VaultRace::Tool.current_engine
        end

        def current_agent_id
          Blackbox::VaultRace::Tool.current_agent_id
        end
      end

      class << self
        attr_accessor :current_engine, :current_agent_id

        def with_context(engine, agent_id)
          previous_engine = @current_engine
          previous_agent_id = @current_agent_id
          @current_engine = engine
          @current_agent_id = agent_id
          yield
        ensure
          @current_engine = previous_engine
          @current_agent_id = previous_agent_id
        end

        def register_all!
          Blackbox::Tool::Registry.register(InspectObject)
          Blackbox::Tool::Registry.register(CombineItems)
          Blackbox::Tool::Registry.register(ShareClue)
          Blackbox::Tool::Registry.register(AttemptLock)
          Blackbox::Tool::Registry.register(RequestHint)
          Blackbox::Tool::Registry.register(CheckInventory)
          Blackbox::Tool::Registry.register(ReviewTeamLog)
        end

        def extend_all_tools!
          constants.each do |c|
            const = const_get(c)
            next unless const.is_a?(Class) && const < Blackbox::Tool::BaseTool
            const.extend(Context) unless const.singleton_class.ancestors.include?(Context)
          end
        end
      end
    end
  end
end
