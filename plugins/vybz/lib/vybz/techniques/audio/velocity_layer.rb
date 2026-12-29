module Vybz
  module Techniques
    module Audio
      class VelocityLayer < Base
        def initialize(layers)
          super()
          @layers = layers.sort_by { |layer| layer[:velocity] }
        end

        def use(context)
          validate_context!(context)
          velocity = context.respond_to?(:velocity) ? context.velocity : 100
          
          # Find the appropriate layer based on velocity
          matched_layer = @layers.find { |layer| velocity <= layer[:velocity] } || @layers.last
          technik = matched_layer[:technique]
          technik.use(context) if technik
        end
        
        def to_js
          { type: 'VelocityLayer', layers: @layers.map { |l| { velocity: l[:velocity], technique: JSON.parse(l[:technique].to_js) } } }.to_json
        end
      end
    end
  end
end
