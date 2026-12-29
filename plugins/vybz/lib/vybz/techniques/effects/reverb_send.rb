module Vybz
  module Techniques
    module Effects
      class ReverbSend < Base
        def initialize(technique, amount_db: -6)
          super()
          @technique = technique
          @amount_db = amount_db
        end

        def use(context)
          validate_context!(context)
          @technique.use(context)
          puts "Applied Reverb send of #{@amount_db}dB to contextual action"
        end
        
        def to_js
          { type: 'ReverbSend', amountDb: @amount_db, technique: JSON.parse(@technique.to_js) }.to_json
        end
      end
    end
  end
end
