# frozen_string_literal: true

module Blackbox
  class AnalyticsController < ApplicationController
    layout false

    def index
      @version = Blackbox::VERSION

      stats = {
        total: Blackbox::Inference.count,
        total_cost: Blackbox::Inference.total_cost.to_f,
        total_tokens: Blackbox::Inference.total_tokens,
        error_rate: Blackbox::Inference.error_rate,
        avg_latency: Blackbox::Inference.avg_latency,
        by_provider: Blackbox::Inference.by_provider_breakdown.transform_values(&:to_f),
        by_model: Blackbox::Inference.by_model_breakdown.transform_values(&:to_f),
        recent: Blackbox::Inference.recent(20).map { |i|
          {
            provider: i.provider,
            model: i.model,
            status: i.status,
            cost: i.cost.to_f,
            tokens: i.total_tokens,
            latency: i.latency_ms,
            created_at: i.created_at.iso8601
          }
        }
      }

      view = Blackbox::Views::AnalyticsView.new(
        stats: stats,
        version: @version
      )

      html = Blackbox::Views::ApplicationLayout.new(
        title: "Analytics — Blackbox",
        view: view
      ).call

      render html: html.html_safe
    end
  end
end
