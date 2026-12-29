# frozen_string_literal: true

require_relative '../data/assets'

module Llminull
  class HallwayView < Phlex::HTML
    def view_template
      div(
        class: 'relative flex-1 w-full h-full bg-black overflow-hidden flex flex-col',
        data: {
          controller: 'llminull-canvas',
          "llminull-canvas-zoom-speed-value": '1.002',
          "llminull-canvas-frames-value": JSON.generate(Llminull::Assets.walkways)
        }
      ) do
        canvas(
          data: { "llminull-canvas-target": 'viewport' },
          class: 'absolute inset-0 w-full h-full block',
          style: 'image-rendering: auto;'
        )
        transition_trigger
        movement_controls
      end
    end

    private

    def transition_trigger
      button(
        class: 'hidden transition-trigger',
        "hx-get": "#{Blackbox::MOUNT_PATH}/api/plugins/llminull/rooms/archival_antechamber",
        "hx-target": '#main-viewport',
        "hx-swap": 'innerHTML'
      ) { 'Enter' }
    end

    def movement_controls
      div(class: 'absolute bottom-8 left-1/2 -translate-x-1/2 z-20 flex gap-4 opacity-50 hover:opacity-100 transition-opacity') do
        button(
          class: 'btn btn-square btn-outline text-gray-400 rounded-none',
          data: { action: 'mousedown->llminull-canvas#startMoving mouseup->llminull-canvas#stopMoving mouseleave->llminull-canvas#stopMoving' }
        ) do
          i(class: 'fa-solid fa-chevron-up')
        end
      end
    end
  end
end
