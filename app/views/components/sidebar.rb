# frozen_string_literal: true

module Blackbox
  module Views
    module Components
      class Sidebar < Phlex::HTML
        def initialize(current_plugin: nil)
          @current_plugin = current_plugin
        end

        def view_template
          mp = Blackbox::MOUNT_PATH
          aside(class: 'w-64 h-full bg-base-300 border-r border-base-content/10 p-4 space-y-4 flex-shrink-0 overflow-y-auto') do
            nav_section('Engine') do
              nav_link('Dashboard', "#{mp}/", active: @current_plugin.nil?)
              nav_link('Agents', "#{mp}/agents")
              nav_link('Sessions', "#{mp}/sessions")
              nav_link('Workspace', "#{mp}/workspace")
              nav_link('Analytics', "#{mp}/analytics")
            end

            if defined?(Blackbox::PluginSystem) && Blackbox::PluginSystem.dashboard_registry.all.any?
              nav_section('Plugins') do
                Blackbox::PluginSystem.dashboard_registry.all.each do |dash|
                  nav_link(
                    dash[:name],
                    "#{mp}/plugins/#{dash[:route_segment]}",
                    active: @current_plugin == dash[:identifier]
                  )
                end
              end
            end

            nav_section('System') do
              nav_link('Events', "#{mp}/events")
            end
          end
        end

        private

        def nav_section(title, &)
          div(class: 'space-y-2') do
            h2(class: 'text-xs font-semibold uppercase tracking-wider text-base-content/40') { title }
            div(class: 'space-y-1', &)
          end
        end

        def nav_link(label, href, active: false)
          classes = if active
                      'block px-3 py-2 rounded-lg bg-primary text-primary-content font-medium'
                    else
                      'block px-3 py-2 rounded-lg hover:bg-base-200 text-base-content/70'
                    end
          a(href: href, class: classes) { label }
        end
      end
    end
  end
end
