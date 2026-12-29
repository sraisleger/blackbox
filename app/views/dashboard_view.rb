# frozen_string_literal: true

module Blackbox
  module Views
    class DashboardView < Phlex::HTML
      def initialize(version:, wired_active:, vent_loaded:, work_loaded:, plugins:, recent_events:)
        @version = version
        @wired_active = wired_active
        @vent_loaded = vent_loaded
        @work_loaded = work_loaded
        @plugins = plugins
        @recent_events = recent_events
      end

      def view_template
        div(class: 'space-y-6') do
          div(class: 'space-y-1') do
            h1(class: 'text-2xl font-bold text-primary') { 'Blackbox Engine' }
            p(class: 'text-base-content/60') { "Event-sourced AI agent framework — v#{@version}" }
          end

          div(class: 'grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4') do
            status_card('Wired', @wired_active ? 'ACTIVE' : 'INACTIVE', @wired_active, 'Behavioral runtime')
            status_card('Vent', @vent_loaded ? 'LOADED' : 'NOT LOADED', @vent_loaded, 'Event sourcing')
            status_card('Work Namespace', @work_loaded ? 'LOADED' : 'NOT LOADED', @work_loaded,
                        'Extended workspace module')
            status_card('Plugins', "#{@plugins.length} loaded", true, 'Registered plugins')
          end

          div(class: 'card card-bordered bg-base-100 shadow-lg') do
            div(class: 'card-body') do
              h2(class: 'card-title') { 'Installed Plugins' }
              div(class: 'overflow-x-auto') do
                table(class: 'table table-zebra') do
                  thead do
                    tr do
                      th { 'Plugin' }
                      th { 'Version' }
                      th { 'Category' }
                      th { 'Dashboard' }
                      th { 'Status' }
                    end
                  end
                  tbody do
                    @plugins.each do |plugin|
                      plugin_row(plugin)
                    end
                  end
                end
              end
            end
          end

          render Components::EventFeed.new(pattern: '*', limit: 20)
        end
      end

      private

      def status_card(title, label, active, description)
        div(class: 'card card-bordered bg-base-100 shadow-lg') do
          div(class: 'card-body') do
            h2(class: 'card-title') { title }
            div(class: 'flex items-center gap-2') do
              span(class: "badge #{active ? 'badge-primary' : 'badge-ghost'}") { label }
            end
            p(class: 'text-sm text-base-content/50 mt-2') { description }
          end
        end
      end

      def plugin_row(plugin)
        tr do
          td { plugin.name }
          td(class: 'font-mono text-sm') { plugin.version }
          td do
            plugin.category.each { |cat| span(class: 'badge badge-sm badge-outline mr-1') { cat.to_s } }
          end
          td do
            if plugin.dashboard?
              a(href: "#{Blackbox::MOUNT_PATH}/plugins/#{plugin.dashboard_config[:route_segment]}",
                class: 'link link-primary text-sm') { 'Open →' }
            else
              span(class: 'text-base-content/30 text-sm') { '—' }
            end
          end
          td do
            enabled = Blackbox::PluginSystem.registry.enabled?(plugin.identifier)
            span(class: "badge badge-sm #{enabled ? 'badge-success' : 'badge-ghost'}") do
              enabled ? 'enabled' : 'disabled'
            end
          end
        end
      end

      def event_row(event)
        tr do
          td(class: 'font-mono text-sm') { event.name }
          td(class: 'text-sm text-base-content/50') { event.timestamp.strftime('%H:%M:%S') }
          td(class: 'font-mono text-xs text-base-content/40 max-w-xs truncate') do
            event.data.inspect.truncate(80)
          end
        end
      end
    end
  end
end
