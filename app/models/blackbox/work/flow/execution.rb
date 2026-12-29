# frozen_string_literal: true

module Blackbox
  module Work
    module Flow
      # A run of a Flow::Workflow. Obj-backed: status lifecycle on objs.status,
      # options/results on objs.data, log output on objs.summary.
      class Execution < Blackbox::Obj
        STATUSES = %w[pending running completed failed cancelled].freeze

        belongs_to :workflow,
                   class_name: 'Blackbox::Work::Flow::Workflow',
                   foreign_key: :parent_id

        validates :status, inclusion: { in: STATUSES }

        scope :recent, -> { order(created_at: :desc) }

        after_initialize do
          self.type = 'Blackbox::Work::Flow::Execution' if type.blank?
          self.status = 'pending' if status.blank?
        end

        def started_at
          created_at
        end

        def completed_at
          updated_at if %w[completed failed cancelled].include?(status)
        end

        def duration
          return nil unless started_at.present?
          return completed_at - started_at if completed_at.present?
          return Time.current - started_at if status == 'running'
          nil
        end

        def start!
          update(status: 'running')
        end

        def complete!(results = {})
          self.data = (data || {}).merge('results' => results)
          update(status: 'completed')
        end

        def fail!(error_message)
          append_to_log("Error: #{error_message}")
          update(status: 'failed')
        end

        def cancel!
          update(status: 'cancelled')
        end

        def append_to_log(message)
          self.summary = "#{summary}\n#{Time.current}: #{message}".lstrip
          save
        end
      end
    end
  end
end
