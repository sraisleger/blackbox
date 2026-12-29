module Vybz
  module Techniques
    module Effects
      class Probability < Base
        def initialize(technique, probability: 0.5)
          super()
          @technique = technique
          @probability = probability
        end

        def use(context)
          validate_context!(context)
          if rand <= @probability
            @technique.use(context)
          end
        end
        
        def to_js
          { type: 'Probability', probability: @probability, technique: JSON.parse(@technique.to_js) }.to_json
        end
      end
    end
  end
end
