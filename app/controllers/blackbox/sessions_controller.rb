# frozen_string_literal: true

module Blackbox
  class SessionsController < ApplicationController
    layout false

    def index
      @sessions = Blackbox::Conx.active.recent(50)
      @version = Blackbox::VERSION

      view = Blackbox::Views::SessionsView.new(
        sessions: @sessions,
        version: @version
      )

      html = Blackbox::Views::ApplicationLayout.new(
        title: "Sessions — Blackbox",
        view: view
      ).call

      render html: html.html_safe
    end

    def show
      @conx = Blackbox::Conx.find_by(id: params[:id])
      return render_not_found unless @conx

      @messages = @conx.msgs.active.order(:created_at)
      @version = Blackbox::VERSION

      view = Blackbox::Views::SessionChatView.new(
        session: @conx,
        messages: @messages,
        version: @version
      )

      html = Blackbox::Views::ApplicationLayout.new(
        title: "#{@conx.name || 'Session'} — Blackbox",
        view: view
      ).call

      render html: html.html_safe
    end

    private

    def render_not_found
      html = Blackbox::Views::ApplicationLayout.new(
        title: "Not Found — Blackbox",
        view: Blackbox::Views::NotFoundView.new(message: "Session not found")
      ).call
      render html: html.html_safe, status: :not_found
    end
  end
end
