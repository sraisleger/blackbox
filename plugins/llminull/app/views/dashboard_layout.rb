# frozen_string_literal: true

module Llminull
  class DashboardLayout < Phlex::HTML
    def initialize(definition:, version:, plugin_data:, current_view: :hallway)
      @definition = definition
      @version = version
      @plugin_data = plugin_data
      @current_view = current_view
    end

    def view_template
      div(class: 'flex h-full w-full bg-black text-gray-300 font-mono overflow-hidden') do
        div(id: 'main-viewport', class: 'flex-1 h-full relative overflow-hidden flex flex-col bg-black') do
          if @current_view == :hallway
            render HallwayView.new
          else
            render RoomView.new(room_data: @plugin_data[:room_data])
          end
        end
        render Components::ChatSidebar.new
      end
    end
  end
end
