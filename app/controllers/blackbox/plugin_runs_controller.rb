# frozen_string_literal: true

module Blackbox
  class PluginRunsController < ApplicationController
    layout false

    def show
      @plugin_identifier = params[:plugin_id]
      @run_id = params[:run_id]

      @run = Blackbox::PluginRunner.find(@run_id)
      return render_not_found unless @run

      @definition = Blackbox::PluginSystem.registry.find(@plugin_identifier)

      view = Blackbox::Views::RunTranscriptView.new(
        run: @run,
        definition: @definition,
        plugin_identifier: @plugin_identifier
      )

      html = Blackbox::Views::ApplicationLayout.new(
        title: "Run #{@run_id} — Blackbox",
        view: view,
        current_plugin: @plugin_identifier
      ).call

      render html: html.html_safe
    end

    private

    def render_not_found
      html = Blackbox::Views::ApplicationLayout.new(
        title: "Not Found — Blackbox",
        view: Blackbox::Views::NotFoundView.new(
          message: "Run not found: #{@run_id}"
        )
      ).call

      render html: html.html_safe, status: :not_found
    end
  end
end
