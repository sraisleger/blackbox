# frozen_string_literal: true

module Llminull
  module Components
    class ChatSidebar < Phlex::HTML
      def view_template
        div(class: 'w-96 flex flex-col border-l border-gray-900 bg-[#0a0a0a] shadow-2xl z-30 h-full flex-shrink-0 overflow-hidden',
            data: { controller: 'llminull-chat' }) do
          sidebar_header
          chat_feed
          input_area
        end
      end

      private

      def sidebar_header
        div(class: 'p-4 border-b border-gray-900 flex items-center justify-between flex-shrink-0 bg-[#0d0d0d]') do
          h2(class: 'text-xs tracking-[0.2em] text-gray-400 uppercase font-semibold flex items-center gap-2') do
            i(class: 'fa-solid fa-terminal text-xs text-gray-500')
            span { 'Internal State' }
          end
          span(class: 'inline-flex items-center px-2 py-0.5 rounded text-[10px] font-medium bg-emerald-950 text-emerald-400 border border-emerald-800/50') do
            'LIVE'
          end
        end
      end

      def chat_feed
        div(
          class: 'flex-1 overflow-y-auto p-4 space-y-4 font-mono text-sm scrollbar-thin scrollbar-thumb-gray-800',
          data: { "llminull-chat-target": 'feed' }
        ) do
          # Messages are dynamically populated via ActionCable
        end
      end

      def input_area
        div(class: 'p-4 bg-black border-t border-gray-900 flex-shrink-0') do
          form(class: 'flex gap-2', data: { action: 'submit->llminull-chat#submit' }) do
            input(
              type: 'text',
              placeholder: 'Focus your thoughts...',
              class: 'input input-bordered w-full bg-[#111] border-gray-800 text-gray-300 rounded-none focus:outline-none focus:border-gray-500 text-sm',
              data: { "llminull-chat-target": 'input' }
            )
            button(type: 'submit',
                   class: 'btn btn-square btn-outline border-gray-800 rounded-none flex items-center justify-center') do
              i(class: 'fa-solid fa-paper-plane text-gray-500')
            end
          end
        end
      end
    end
  end
end
