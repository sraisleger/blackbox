module Blackbox
  module Work
    module Flow
      class Workflow < Blackbox::Obj
        # Maps from Obj schema to Workflow attributes:
        # - name: name (directly mapped)
        # - description: description (directly mapped)
        # - content: definition (YAML or JSON defining the workflow steps)
        # - parent_id: agent_role_id (the role that owns this workflow)
        # - data: model_config and execution settings
        # - status: workflow status (draft, published, archived)

        # Define jsonb_accessors for data
        jsonb_accessor :data,
                       model_config: [:json, { default: {} }],
                       execution_settings: [:json, { default: {} }]

        # Associations
        has_many :steps, -> { order(seq: :asc) },
                 class_name: 'Blackbox::Work::Flow::Step',
                 foreign_key: :parent_id,
                 dependent: :destroy

        has_many :executions,
                 class_name: 'Blackbox::Work::Flow::Execution',
                 foreign_key: :parent_id,
                 dependent: :destroy

        belongs_to :creator,
                   class_name: 'User',
                   foreign_key: :owner_id,
                   optional: true

        # Validations
        validates :name, presence: true
        validates :content, presence: true

        # Callbacks
        before_save :validate_yaml

        # Ensure type is set correctly for new instances
        after_initialize do
          self.type = 'Blackbox::Work::Flow::Workflow' if type.blank?
        end

        # Scopes
        scope :published, -> { where(status: 'published') }
        scope :drafts, -> { where(status: 'draft') }
        scope :templates, -> { where(frmt: 'template') }

        # Convenience methods
        def yaml_definition
          content
        end

        def yaml_definition=(value)
          self.content = value
        end

        def is_template?
          frmt == 'template'
        end

        def published?
          status == 'published'
        end

        # Generate steps from YAML definition
        def generate_steps!
          return false unless valid?

          begin
            yaml = YAML.safe_load(content)
            steps_data = yaml['steps'] || []

            # Clear existing steps
            steps.destroy_all

            # Create new steps
            steps_data.each_with_index do |step_data, index|
              create_step_from_definition(step_data, index)
            end

            true
          rescue StandardError => e
            errors.add(:content, "Invalid YAML: #{e.message}")
            false
          end
        end

        private

        def validate_yaml
          YAML.safe_load(content)
          true
        rescue StandardError => e
          errors.add(:content, "Invalid YAML: #{e.message}")
          throw(:abort)
        end

        def create_step_from_definition(step_data, index)
          step_name = step_data.is_a?(Hash) ? step_data.keys.first : step_data.to_s
          step_config = step_data.is_a?(Hash) ? step_data.values.first : {}

          steps.create!(
            name: step_name,
            frmt: determine_step_type(step_name, step_config),
            seq: index,
            data: { configuration: step_config }
          )
        end

        def determine_step_type(name, config)
          return 'tool' if name.start_with?('$(')
          return 'llm' if config.is_a?(Hash) && config['prompt'].present?
          return 'conditional' if config.is_a?(Hash) && config['if'].present?

          'generic'
        end
      end
    end
  end
end
