require_relative 'tool_context'

module Blackbox
  module Crownfall
    module Tool
      def self.register_all!
        Blackbox::Tool::Registry.register(EvaluateBoardState)
        Blackbox::Tool::Registry.register(CalculateAttackOdds)
        Blackbox::Tool::Registry.register(GetTerritoryInfo)
        Blackbox::Tool::Registry.register(GetSupplyInfo)
        Blackbox::Tool::Registry.register(GetDiplomacyStatus)
        Blackbox::Tool::Registry.register(GetThreatAssessment)
        Blackbox::Tool::Registry.register(GetTechInfo)
        Blackbox::Tool::Registry.register(GetPopulationInfo)
        extend_all_tools!
      end

      def self.extend_all_tools!
        constants.each do |c|
          const = const_get(c)
          next unless const.is_a?(Class) && const < Blackbox::Tool::BaseTool
          const.extend(Context) unless const.singleton_class.ancestors.include?(Context)
        end
      end
    end
  end
end
