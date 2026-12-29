# frozen_string_literal: true

# Type registry concern for behavior plugins (Wired integrations).
# Registers behavior stacks, dimensions, clocks, and prompt enhancers
# with the Wired runtime.
module BehaviorPlugin
  @type_map = {}
  @label_map = {}
  @icon_map = {}
  @description_map = {}

  class << self
    def register(key, class_name, label:, icon:, description:)
      @type_map[key] = class_name
      @label_map[key] = label
      @icon_map[key] = icon
      @description_map[key] = description
    end

    def resolve(key)
      class_name = @type_map[key.to_s]
      return nil unless class_name

      class_name.constantize
    end

    def all_types
      @type_map.keys
    end

    def label_for(key)
      @label_map[key.to_s]
    end

    def icon_for(key)
      @icon_map[key.to_s]
    end

    def description_for(key)
      @description_map[key.to_s]
    end

    def type_options
      @type_map.map { |key, _| [label_for(key), key] }
    end

    def reset!
      @type_map = {}
      @label_map = {}
      @icon_map = {}
      @description_map = {}
    end
  end

  def summary
    self.class.description_for(self.class.key) || ""
  end

  def form_partial_path
    "behaviors/#{self.class.key}/form"
  end
end
