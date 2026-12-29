require_relative 'tool_context'

module Blackbox
  module VaultRace
    module Tool
      def self.register_all!
        Blackbox::Tool::Registry.register(InspectObject)
        Blackbox::Tool::Registry.register(CombineItems)
        Blackbox::Tool::Registry.register(ShareClue)
        Blackbox::Tool::Registry.register(AttemptLock)
        Blackbox::Tool::Registry.register(RequestHint)
        Blackbox::Tool::Registry.register(CheckInventory)
        Blackbox::Tool::Registry.register(ReviewTeamLog)
        extend_all_tools!
      end
    end
  end
end
