module Vybz
  module Tool
    class ReaperAction < Blackbox::Tool::BaseTool
      name 'reaper_action'
      description 'Search and execute Reaper DAW actions via OSC'
      parameter :query, type: 'string', description: 'Action name or description to search for', required: true

      def self.execute(query:, **_opts)
        Vybz::AI::Tools::ReaperActionTool.search(query)
      rescue => e
        { error: e.message, query: query }
      end
    end
  end
end
