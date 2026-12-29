# frozen_string_literal: true

module Blackbox
  module Work
    module Flow
      # A single step in a Flow::Workflow definition. Obj-backed like the rest
      # of the flow namespace — seq is the position, frmt the step type
      # (tool/llm/conditional/generic), data the step configuration.
      class Step < Blackbox::Obj
        STEP_TYPES = %w[tool llm conditional generic].freeze

        belongs_to :workflow,
                   class_name: 'Blackbox::Work::Flow::Workflow',
                   foreign_key: :parent_id

        validates :name, presence: true

        scope :ordered, -> { order(seq: :asc) }

        after_initialize do
          self.type = 'Blackbox::Work::Flow::Step' if type.blank?
          self.status = 'active' if status.blank?
        end

        def active?
          status == 'active'
        end

        def configuration
          (data || {})['configuration'] || {}
        end

        def configuration=(value)
          self.data = (data || {}).merge('configuration' => value)
        end
      end
    end
  end
end
