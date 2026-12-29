# frozen_string_literal: true

module Blackbox
  module Views
    class PluginPlaceholderView < Phlex::HTML
      def initialize(plugin_name:, plugin_description:, plugin_identifier:)
        @plugin_name = plugin_name
        @plugin_description = plugin_description
        @plugin_identifier = plugin_identifier
      end

      def view_template
        div(class: "space-y-6") do
          div(class: "space-y-1") do
            h1(class: "text-2xl font-bold text-primary") { @plugin_name }
            p(class: "text-base-content/60") { @plugin_description }
          end

          div(class: "alert alert-info") do
            span { "Dashboard UI for #{@plugin_name} has not been implemented yet." }
          end

          div(class: "card card-bordered bg-base-100 shadow-lg") do
            div(class: "card-body") do
              h2(class: "card-title") { "Plugin Info" }
              div(class: "space-y-2") do
                info_row("Identifier", @plugin_identifier)
                info_row("Status", "Loaded — no dashboard view registered")
              end
            end
          end
        end
      end

      private

      def info_row(label, value)
        div(class: "flex justify-between") do
          span(class: "text-base-content/50") { label }
          span(class: "font-mono text-sm") { value }
        end
      end
    end
  end
end
