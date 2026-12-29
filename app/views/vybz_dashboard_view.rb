# frozen_string_literal: true

module Blackbox
  module Views
    class VybzDashboardView < Phlex::HTML
      def initialize(definition:, version:, plugin_data:)
        @definition = definition
        @version = version
        @plugin_data = plugin_data
        @runs = collect_runs
      end

      def view_template
        div(class: "space-y-6") do
          header_section
          status_cards
          agents_section
          tools_section
          runs_section
          event_feed
        end
      end

      private

      def header_section
        div(class: "space-y-1") do
          h1(class: "text-2xl font-bold text-primary") { @definition.name }
          p(class: "text-base-content/60") { @definition.description }
        end
      end

      def status_cards
        div(class: "grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4") do
          stat_card("Agents", @definition.agent_entry_points.length.to_s, "fa-solid fa-users")
          stat_card("Tools", @definition.tool_entry_points.length.to_s, "fa-solid fa-screwdriver-wrench")
          stat_card("Interactions", @definition.interaction_entry_points.length.to_s, "fa-solid fa-arrows-rotate")
          stat_card("Runs", @runs.length.to_s, "fa-solid fa-play")
        end
      end

      def agents_section
        div(class: "card card-bordered bg-base-100 shadow-lg") do
          div(class: "card-body") do
            h2(class: "card-title") { "AI Agents" }
            div(class: "overflow-x-auto") do
              table(class: "table table-zebra") do
                thead do
                  tr do
                    th { "Agent" }
                    th { "Role" }
                    th { "Status" }
                  end
                end
                tbody do
                  @definition.agent_entry_points.each do |entry|
                    agent_row(entry)
                  end
                end
              end
            end
          end
        end
      end

      def tools_section
        div(class: "card card-bordered bg-base-100 shadow-lg") do
          div(class: "card-body") do
            h2(class: "card-title") { "Tools" }
            div(class: "overflow-x-auto") do
              table(class: "table table-zebra") do
                thead do
                  tr do
                    th { "Tool" }
                    th { "Description" }
                  end
                end
                tbody do
                  @definition.tool_entry_points.each do |entry|
                    tool_row(entry)
                  end
                end
              end
            end
          end
        end
      end

      def runs_section
        div(class: "card card-bordered bg-base-100 shadow-lg") do
          div(class: "card-body") do
            div(class: "flex items-center justify-between") do
              h2(class: "card-title") { "Production Sessions" }
              form(action: "/blackbox/plugins/vybz/run", method: "post", class: "flex gap-2") do
                input(type: "text", name: "prompt",
                      placeholder: "e.g. create a session called My Song",
                      class: "input input-bordered input-sm w-64")
                button(type: "submit", class: "btn btn-primary btn-sm") { "Start" }
              end
            end
            if @runs.any?
              div(class: "overflow-x-auto mt-4") do
                table(class: "table table-sm") do
                  thead do
                    tr do
                      th { "Run ID" }
                      th { "Status" }
                      th { "Events" }
                      th { "Duration" }
                      th { "Started" }
                    end
                  end
                  tbody do
                    @runs.first(10).each { |run| run_row(run) }
                  end
                end
              end
            else
              p(class: "text-base-content/40 text-sm mt-4") { "No runs yet. Start a production session above." }
            end
          end
        end
      end

      def event_feed
        render Components::EventFeed.new(pattern: "vybz.**", limit: 20)
      end

      def agent_row(entry)
        name = entry[:class_name].split("::").last
        tr do
          td(class: "font-mono text-sm") { name }
          td(class: "text-sm text-base-content/60") { name.underscore.humanize }
          td do
            span(class: "badge badge-sm badge-success") { "ready" }
          end
        end
      end

      def tool_row(entry)
        name = entry[:class_name].split("::").last
        tr do
          td(class: "font-mono text-sm") { name }
          td(class: "text-sm text-base-content/60") { tool_description(entry[:class_name]) }
        end
      end

      def run_row(run)
        tr do
          td(class: "font-mono text-xs") { run.id }
          td do
            badge_class = case run.status.to_s
                          when "completed" then "badge-success"
                          when "failed" then "badge-error"
                          when "running" then "badge-primary"
                          else "badge-ghost"
                          end
            span(class: "badge badge-sm #{badge_class}") { run.status.to_s }
          end
          td(class: "text-sm") { run.events.length.to_s }
          td(class: "text-sm text-base-content/60") { format_duration(run.duration) }
          td(class: "text-sm text-base-content/40") { run.started_at&.strftime("%H:%M:%S") }
        end
      end

      def stat_card(label, value, icon)
        div(class: "card card-bordered bg-base-100 shadow-lg") do
          div(class: "card-body") do
            div(class: "flex items-center gap-3") do
              i(class: "#{icon} text-2xl text-primary") {}
              div do
                div(class: "text-2xl font-bold") { value }
                p(class: "text-sm text-base-content/50") { label }
              end
            end
          end
        end
      end

      def collect_runs
        return [] unless defined?(Blackbox::PluginRunner)

        Blackbox::PluginRunner.runs_for("vybz")
      rescue
        []
      end

      def tool_description(class_name)
        klass = class_name.constantize rescue nil
        return "—" unless klass && klass.respond_to?(:tool_description)

        klass.tool_description
      rescue
        "—"
      end

      def format_duration(seconds)
        return "—" unless seconds
        return "<1s" if seconds < 1
        "#{seconds.round(1)}s"
      end
    end
  end
end
