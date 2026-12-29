module Blackbox
  module VaultRace
    module Tool
      class InspectObject < Blackbox::Tool::BaseTool
        name "escape_inspect_object"
        description "Examine an object or room feature for clues. " \
                    "Some objects reveal clues when inspected; others are just flavor."

        parameter :object_id, type: 'string', required: true,
          description: "The object ID to inspect"

        def self.execute(object_id:, **)
          engine = current_engine
          agent_id = current_agent_id

          engine.inspect_object!(object_id, agent_id)
        end
      end
    end
  end
end
