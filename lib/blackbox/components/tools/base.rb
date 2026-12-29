module Blackbox
  module Components
    module Tools
      class BaseTool
        extend Dry::Initializer

        param :name,        Types::String
        param :description, Types::String
        option :parameters, Types::Hash,  default: proc { {} }

        def call(*args)
          raise NotImplementedError
        end

        def to_json_schema
          {
            name: name,
            description: description,
            parameters: parameters
          }
        end
      end
    end
  end
end