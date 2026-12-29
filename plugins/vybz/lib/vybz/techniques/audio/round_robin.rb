module Vybz
  module Techniques
    module Audio
      class RoundRobin < Base
        def initialize(techniques)
          super()
          @techniques = techniques
          @index = 0
          @mutex = Mutex.new
        end

        def use(context)
          validate_context!(context)
          technique = nil
          @mutex.synchronize do
            technique = @techniques[@index]
            @index = (@index + 1) % @techniques.length
          end
          technique.use(context)
        end
        
        def to_js
          { type: 'RoundRobin', techniques: @techniques.map { |t| JSON.parse(t.to_js) } }.to_json
        end
      end
    end
  end
end
