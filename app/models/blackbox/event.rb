# frozen_string_literal: true

module Blackbox
  class Event < Blackbox::ApplicationRecord
    self.table_name = "events"

    scope :recent, ->(limit = 50) { order(occurred_at: :desc).limit(limit) }
    scope :chronological, -> { order(occurred_at: :asc) }
    scope :by_type, ->(type) { where(type: type) }
    scope :by_action, ->(action) { where(action: action) }
    scope :active, -> { where(deleted_at: nil) }
  end
end
