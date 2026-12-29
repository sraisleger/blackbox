module Vybz
  module Behavior
    class GenerativeEngine
      def self.install(workspace:)
        Blackbox::EventBus.publish('vybz.behavior.installed', {
          workspace: workspace&.box_name
        })
      end

      def self.generate(pattern_type:, key:, bpm: 120)
        {
          pattern_type: pattern_type,
          key: key,
          bpm: bpm,
          generated: true
        }
      end
    end
  end
end
