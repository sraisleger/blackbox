# frozen_string_literal: true

module Blackbox
  class DashboardController < ApplicationController
    layout false

    def index
      @version = Blackbox::VERSION
      @wired_active = defined?(Blackbox::Wired) ? Blackbox::Wired.active? : false
      @vent_loaded = defined?(::Vent)
      @work_loaded = defined?(Blackbox::Work)

      view = Blackbox::Views::DashboardView.new(
        version: @version,
        wired_active: @wired_active,
        vent_loaded: @vent_loaded,
        work_loaded: @work_loaded,
        plugins: Blackbox::PluginSystem.registry.all,
        recent_events: Blackbox::EventBus.recent_events(20)
      )

      html = Blackbox::Views::ApplicationLayout.new(
        title: "Blackbox Engine v#{@version}",
        view: view
      ).call

      render html: html.html_safe
    end
  end
end
