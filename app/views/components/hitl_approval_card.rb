# frozen_string_literal: true

module Blackbox
  module Views
    module Components
      class HITLApprovalCard < Phlex::HTML
        def initialize(interaction_id:, prompt:, options:)
          @interaction_id = interaction_id
          @prompt = prompt
          @options = options
        end

        def view_template
          div(class: "alert alert-warning shadow-lg",
              data: { controller: "hitl", "hitl-interaction-id-value": @interaction_id }) do
            div(class: "space-y-3 flex-1") do
              h3(class: "font-bold") { "Human Input Required" }
              p(class: "text-sm") { @prompt }

              div(class: "flex gap-2") do
                @options.each do |option|
                  button(
                    class: "btn btn-sm #{button_class(option)}",
                    data: { action: "click->hitl#decide", "hitl-decision-value": option.to_s }
                  ) { option.to_s.humanize }
                end
              end
            end
          end
        end

        private

        def button_class(option)
          case option.to_s
          when /approve|accept|yes/ then "btn-success"
          when /reject|deny|no/ then "btn-error"
          when /override/ then "btn-warning"
          else "btn-primary"
          end
        end
      end
    end
  end
end
