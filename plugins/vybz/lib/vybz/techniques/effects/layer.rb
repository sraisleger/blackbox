module Vybz
  module Techniques
    module Effects
      class Layer < Base
        def initialize(techniques)
          super()
          @techniques = techniques
        end

        def use(context)
          validate_context!(context)
          @techniques.each { |t| t.use(context) }
        end
        
        def to_js
          { type: 'Layer', techniques: @techniques.map { |t| JSON.parse(t.to_js) } }.to_json
        end
      end
    end
  end
end
