# frozen_string_literal: true

module Blackbox
  module Views
    class SessionChatView < Phlex::HTML
      def initialize(session:, messages:, version:)
        @session = session
        @messages = messages
        @version = version
      end

      def view_template
        div(class: "space-y-6", data: { controller: "chat", "chat-session-id-value": @session.id }) do
          div(class: "space-y-1") do
            h1(class: "text-2xl font-bold text-primary") { @session.name || "Session #{@session.id}" }
            p(class: "text-base-content/60") { "Type: #{@session.type || 'general'} — #{@messages.length} messages" }
          end

          div(class: "card card-bordered bg-base-100 shadow-lg") do
            div(class: "card-body p-0") do
              div(class: "flex-1 overflow-y-auto max-h-[60vh] p-4 space-y-3",
                  data: { "chat-target": "messages" }) do
                if @messages.any?
                  @messages.each { |msg| message_bubble(msg) }
                else
                  p(class: "text-base-content/40 text-center py-8") { "No messages in this session yet." }
                end
              end

              div(class: "border-t border-base-content/10 p-4") do
                div(class: "flex gap-2") do
                  input(
                    type: "text",
                    class: "input input-bordered flex-1",
                    placeholder: "Type a message...",
                    data: { "chat-target": "input", action: "keydown->chat#sendOnEnter" }
                  )
                  button(class: "btn btn-primary", data: { action: "click->chat#send" }) { "Send" }
                end
              end
            end
          end
        end
      end

      private

      def message_bubble(msg)
        role = msg.role || "unknown"
        bubble_class = case role
                       when /user|human/ then "chat-end"
                       when /assistant|agent|ai/ then "chat-start"
                       else "chat-start"
                       end
        badge_class = case role
                      when /user|human/ then "badge-primary"
                      when /assistant|agent|ai/ then "badge-secondary"
                      when /system/ then "badge-ghost"
                      else "badge-ghost"
                      end

        div(class: "chat #{bubble_class}") do
          div(class: "chat-header mb-1") do
            span(class: "badge badge-sm #{badge_class}") { role }
            span(class: "text-xs text-base-content/30 ml-2") do
              msg.created_at&.strftime("%H:%M:%S") || ""
            end
          end
          div(class: "chat-bubble #{role.match?(/user|human/) ? 'chat-bubble-primary' : ''}") do
            msg.content || "(empty)"
          end
        end
      end
    end
  end
end
