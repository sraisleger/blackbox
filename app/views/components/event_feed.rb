# frozen_string_literal: true

module Blackbox
  module Views
    module Components
      class EventFeed < Phlex::HTML
        def initialize(pattern: "*", limit: 50)
          @pattern = pattern
          @limit = limit
        end

        def view_template
          div(class: "card card-bordered bg-base-100 shadow-lg",
              data: { controller: "event-feed", "event-feed-pattern-value": @pattern }) do
            div(class: "card-body") do
              h2(class: "card-title") { "Live Events" }
              div(class: "space-y-1 max-h-96 overflow-y-auto",
                  data: { "event-feed-target": "list" }) do
                recent_events.each do |event|
                  event_line(event)
                end
              end
            end
          end
        end

        private

        def recent_events
          Blackbox::EventBus.recent_events(@limit).reverse
        rescue StandardError
          []
        end

        def event_line(event)
          div(class: "flex items-center gap-2 py-1 border-b border-base-content/5") do
            span(class: "badge badge-sm badge-outline font-mono") { event.name }
            span(class: "text-sm text-base-content/60 flex-1 truncate") do
              event.data.inspect.truncate(100)
            end
            span(class: "text-xs text-base-content/30") do
              event.timestamp.strftime("%H:%M:%S")
            end
          end
        end
      end
    end
  end
end
