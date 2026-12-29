# frozen_string_literal: true

module Blackbox
  class Inference < Blackbox::ApplicationRecord
    self.table_name = "inferences"

    scope :recent, ->(limit = 50) { order(created_at: :desc).limit(limit) }
    scope :by_provider, ->(provider) { where(provider: provider) }
    scope :successful, -> { where(status: "success") }
    scope :failed, -> { where.not(status: "success") }

    def self.total_cost
      sum(:cost)
    end

    def self.total_tokens
      sum(:total_tokens)
    end

    def self.by_provider_breakdown
      group(:provider).sum(:cost)
    end

    def self.by_model_breakdown
      group(:model).sum(:cost)
    end

    def self.error_rate
      total = count
      return 0 if total.zero?
      (where.not(status: "success").count.to_f / total * 100).round(2)
    end

    def self.avg_latency
      average(:latency_ms)&.round(2) || 0
    end
  end
end
