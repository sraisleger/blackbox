# frozen_string_literal: true

module Llminull
  module Components
    class HookModal < Phlex::HTML
      def view_template
        div(
          data: { "llminull-room-target": "modal" },
          class: "absolute inset-0 hidden bg-black/80 backdrop-blur-sm z-20 flex items-center justify-center"
        ) do
          div(class: "max-w-2xl bg-[#0a0a0a] border border-gray-800 p-8") do
            img(data: { "llminull-room-target": "modalImage" }, class: "w-full mb-4")
            h3(class: "text-lg tracking-widest uppercase mb-4", data: { "llminull-room-target": "modalTitle" })
            p(class: "text-sm text-gray-400 mb-4", data: { "llminull-room-target": "modalDescription" })
            button(class: "btn btn-outline btn-sm text-gray-400", data: { action: "llminull-room#closeModal" }) { "[ Close ]" }
          end
        end
      end
    end
  end
end
