module Blackbox
  module VaultRace
    module Tool
      class CombineItems < Blackbox::Tool::BaseTool
        name "escape_combine_items"
        description "Attempt to combine two inventory items. " \
                    "Some combinations produce new tools (e.g. wire + battery = makeshift_key)."

        parameter :item_a, type: 'string', required: true,
          description: "First item ID to combine"
        parameter :item_b, type: 'string', required: true,
          description: "Second item ID to combine"

        def self.execute(item_a:, item_b:, **)
          engine = current_engine
          agent_id = current_agent_id

          engine.combine_items!(item_a, item_b, agent_id)
        end
      end
    end
  end
end
