# frozen_string_literal: true

module Llminull
  class RoomView < Phlex::HTML
    def initialize(room_data:)
      @room_data = room_data
    end

    def view_template
      div(
        class: 'w-full h-full bg-cover bg-center relative',
        style: "background-image: url('#{@room_data[:bg_image]}');",
        data: { controller: 'llminull-room' }
      ) do
        hooks_panel
        exit_button
        render Components::HookModal.new if @room_data[:hooks]&.any? { |h| h[:interaction] == :modal }
      end
    end

    private

    def hooks_panel
      div(class: 'absolute bottom-10 left-10 p-8 bg-black/80 border border-gray-800') do
        h2(class: 'text-2xl uppercase tracking-widest mb-4') { @room_data[:title] }
        div(class: 'flex flex-col gap-2') do
          @room_data[:hooks].each do |hook|
            button(
              class: 'btn btn-outline text-gray-400 rounded-none text-left',
              data: { "llminull-room-target": 'hook', hook_id: hook[:id], room_id: @room_data[:id],
                      interaction: hook[:interaction] || 'text' },
              "hx-post": "#{Blackbox::MOUNT_PATH}/api/plugins/llminull/hooks/#{hook[:id]}",
              "hx-swap": 'none'
            ) { "[ #{hook[:label]} ]" }
          end
        end
      end
    end

    def exit_button
      button(
        class: 'absolute top-10 right-10 btn btn-square btn-outline text-gray-400',
        "hx-get": "#{Blackbox::MOUNT_PATH}/api/plugins/llminull/hallway",
        "hx-target": '#main-viewport'
      ) do
        i(class: 'fa-solid fa-arrow-left')
      end
    end
  end
end
