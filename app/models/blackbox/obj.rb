# frozen_string_literal: true

module Blackbox
  class Obj < Blackbox::ApplicationRecord
    self.table_name = "objs"

    belongs_to :parent, class_name: "Blackbox::Obj", optional: true, foreign_key: :parent_id
    belongs_to :owner, class_name: "Blackbox::Obj", optional: true, foreign_key: :owner_id
    belongs_to :group, class_name: "Blackbox::Obj", optional: true, foreign_key: :group_id
    belongs_to :loc, class_name: "Blackbox::Obj", optional: true, foreign_key: :loc_id
    belongs_to :alt, class_name: "Blackbox::Obj", optional: true, foreign_key: :alt_id

    has_many :children, class_name: "Blackbox::Obj", foreign_key: :parent_id
    has_many :owned, class_name: "Blackbox::Obj", foreign_key: :owner_id

    # Minimal jsonb_accessor shim (jsonb_accessor gem is not bundled).
    # Accepts `attr: [type, opts]` specs; only :default is honored — Rails
    # store_accessor provides the attribute accessors on json columns.
    def self.jsonb_accessor(column, **attrs)
      store_accessor column, *attrs.keys

      defaults = attrs.to_h do |name, spec|
        opts = spec.is_a?(Array) ? spec.last : {}
        [name, opts.is_a?(Hash) ? opts[:default] : nil]
      end

      after_initialize do
        defaults.each do |name, default|
          next if default.nil?
          public_send("#{name}=", default.dup) if public_send(name).nil?
        end
      end
    end

    # objs uses app-assigned string PKs (same convention as events)
    before_create { self.id ||= SecureRandom.uuid }

    scope :active, -> { where(deleted_at: nil) }
    scope :by_type, ->(type) { where(type: type) }
    scope :ordered, -> { order(:seq) }

    def soft_delete!
      update!(deleted_at: Time.current)
    end

    def deleted?
      deleted_at.present?
    end
  end
end
