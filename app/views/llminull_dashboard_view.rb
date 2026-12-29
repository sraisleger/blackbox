# frozen_string_literal: true

project_root = File.expand_path("../..", __dir__)
require_relative "#{project_root}/plugins/llminull/app/views/dashboard_layout"
require_relative "#{project_root}/plugins/llminull/app/views/hallway_view"
require_relative "#{project_root}/plugins/llminull/app/views/room_view"
require_relative "#{project_root}/plugins/llminull/app/views/components/chat_sidebar"
require_relative "#{project_root}/plugins/llminull/app/views/components/hook_modal"
require_relative "#{project_root}/plugins/llminull/app/data/rooms"

module Blackbox
  module Views
    class LlminullDashboardView < Phlex::HTML
      def initialize(definition:, version:, plugin_data:)
        @definition = definition
        @version = version
        @plugin_data = plugin_data
      end

      def view_template
        render Llminull::DashboardLayout.new(
          definition: @definition,
          version: @version,
          plugin_data: @plugin_data,
          current_view: :hallway
        )
      end
    end
  end
end
