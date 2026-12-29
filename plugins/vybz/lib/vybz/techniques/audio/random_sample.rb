module Vybz
  module Techniques
    module Audio
      class RandomSample < Base
        def initialize(techniques)
          super()
          @techniques = techniques
        end

        def use(context)
          validate_context!(context)
          technique = @techniques.sample
          technique.use(context) if technique
        end
        
        def to_js
          { type: 'RandomSample', techniques: @techniques.map { |t| JSON.parse(t.to_js) } }.to_json
        end
      end
    end
  end
end
