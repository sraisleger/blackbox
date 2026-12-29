module Vybz
  module Techniques
    module Generative
      class Conditional < Base
        def initialize(technique, condition_proc)
          super()
          @technique = technique
          @condition = condition_proc
        end

        def use(context)
          validate_context!(context)
          
          if @condition.call(context)
            @technique.use(context)
          end
        end
        
        def to_js
          { type: 'Conditional', technique: JSON.parse(@technique.to_js) }.to_json
        end
      end
    end
  end
end
