# frozen_string_literal: true

module Blackbox
  class Conx < Blackbox::ApplicationRecord
    self.table_name = "conxs"

    has_many :msgs, class_name: "Blackbox::Msg", foreign_key: :conx_id

    scope :active, -> { where(deleted_at: nil) }
    scope :recent, ->(limit = 20) { order(created_at: :desc).limit(limit) }
    scope :by_type, ->(type) { where(type: type) }

    def message_count
      msgs.active.count
    end
  end
end
