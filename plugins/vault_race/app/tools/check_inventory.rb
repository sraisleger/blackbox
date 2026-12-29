module Blackbox
  module VaultRace
    module Tool
      class CheckInventory < Blackbox::Tool::BaseTool
        name "escape_check_inventory"
        description "List current team inventory and who holds what."

        def self.execute(**)
          engine = current_engine
          {
            items: engine.inventory.item_ids,
            holders: engine.inventory.item_ids.each_with_object({}) do |id, h|
              h[id] = engine.inventory.holder_of(id)
            end
          }
        end
      end
    end
  end
end
