# frozen_string_literal: true

module Blackbox
  class PluginDashboardsController < ApplicationController
    layout false

    def show
      @plugin_identifier = params[:plugin_id]
      @dashboard = Blackbox::PluginSystem.dashboard_registry.find(@plugin_identifier)

      return render_not_found unless @dashboard

      @definition = @dashboard[:definition]
      @version = Blackbox::VERSION

      view_class = resolve_dashboard_view(@plugin_identifier)

      if view_class
        view = view_class.new(
          definition: @definition,
          version: @version,
          plugin_data: collect_plugin_data(@definition)
        )

        html = Blackbox::Views::ApplicationLayout.new(
          title: "#{@definition.name} — Blackbox",
          view: view,
          current_plugin: @plugin_identifier
        ).call

        render html: html.html_safe
      else
        render_fallback_dashboard
      end
    end

    private

    def resolve_dashboard_view(plugin_identifier)
      class_name = "Blackbox::Views::#{plugin_identifier.classify}DashboardView"
      class_name.constantize
    rescue NameError
      nil
    end

    def collect_plugin_data(definition)
      {
        enabled: Blackbox::PluginSystem.registry.enabled?(definition.identifier),
        entry_points: definition.entry_points,
        category: definition.category
      }
    end

    def render_not_found
      html = Blackbox::Views::ApplicationLayout.new(
        title: "Not Found — Blackbox",
        view: Blackbox::Views::NotFoundView.new(
          message: "No dashboard registered for '#{@plugin_identifier}'"
        )
      ).call

      render html: html.html_safe, status: :not_found
    end

    def render_fallback_dashboard
      html = Blackbox::Views::ApplicationLayout.new(
        title: "#{@definition.name} — Blackbox",
        view: Blackbox::Views::PluginPlaceholderView.new(
          plugin_name: @definition.name,
          plugin_description: @definition.description,
          plugin_identifier: @definition.identifier
        ),
        current_plugin: @plugin_identifier
      ).call

      render html: html.html_safe
    end
  end
end
