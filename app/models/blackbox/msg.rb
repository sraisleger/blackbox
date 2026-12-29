# frozen_string_literal: true

module Blackbox
  class Msg < Blackbox::ApplicationRecord
    self.table_name = "msgs"

    belongs_to :conx, class_name: "Blackbox::Conx", optional: true, foreign_key: :conx_id

    scope :recent, ->(limit = 50) { order(created_at: :desc).limit(limit) }
    scope :by_type, ->(type) { where(type: type) }
    scope :active, -> { where(deleted_at: nil) }

    def role
      (data && data["role"]) || type || "unknown"
    end

    def content
      body
    end
  end
end
