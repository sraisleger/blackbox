# frozen_string_literal: true

module Blackbox
  module Views
    class VaultRaceDashboardView < Phlex::HTML
      def initialize(definition:, version:, plugin_data:)
        @definition = definition
        @version = version
        @plugin_data = plugin_data
      end

      def view_template
        div(class: "space-y-6") do
          div(class: "space-y-1") do
            h1(class: "text-2xl font-bold text-primary") { "Vault Race" }
            p(class: "text-base-content/60") { "Escape room race with multi-agent cooperation — v#{@definition.version}" }
          end

          div(class: "grid grid-cols-1 sm:grid-cols-3 gap-4") do
            stat_card("Entry Points", @definition.entry_points.length.to_s, "Registered types")
            stat_card("Categories", @definition.category.join(", "), "Plugin categories")
            stat_card("HITL", @definition.dashboard_config[:hitl] ? "Enabled" : "Disabled", "Human-in-the-loop")
          end

          render Components::RunControls.new(plugin_identifier: "vault_race", label: "Race")

          render Components::EventFeed.new(pattern: "vault_race.**", limit: 50)

          div(class: "card card-bordered bg-base-100 shadow-lg") do
            div(class: "card-body") do
              h2(class: "card-title") { "Registered Components" }
              div(class: "space-y-2") do
                @definition.entry_points.each { |ep| entry_point_row(ep) }
              end
            end
          end
        end
      end

      private

      def filtered_events
        Blackbox::EventBus.recent_events(50).select { |e| e.name.start_with?("vault_race.") }
      end

      def stat_card(title, value, description)
        div(class: "card card-bordered bg-base-100 shadow-lg") do
          div(class: "card-body") do
            h2(class: "card-title text-lg") { title }
            p(class: "text-2xl font-bold text-primary") { value }
            p(class: "text-sm text-base-content/50") { description }
          end
        end
      end

      def event_line(event)
        div(class: "flex items-center gap-2 py-1 border-b border-base-content/5") do
          span(class: "badge badge-sm badge-outline font-mono") { event.name }
          span(class: "text-sm text-base-content/60 flex-1 truncate") { event.data.inspect.truncate(100) }
          span(class: "text-xs text-base-content/30") { event.timestamp.strftime("%H:%M:%S") }
        end
      end

      def entry_point_row(ep)
        div(class: "flex items-center gap-2") do
          span(class: "badge badge-sm badge-primary") { ep[:category].to_s }
          span(class: "font-mono text-sm") { ep[:class_name] }
        end
      end
    end
  end
end
