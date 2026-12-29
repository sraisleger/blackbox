# frozen_string_literal: true

module Llminull
  class EnvironmentState
    attr_reader :current_state

    def initialize
      @current_state = :looping
    end

    def update(trend)
      @current_state = case trend
                       when :increasing then :progressing
                       when :decreasing then :regressing
                       else :looping
                       end
    end

    def looping?
      @current_state == :looping
    end

    def regressing?
      @current_state == :regressing
    end

    def progressing?
      @current_state == :progressing
    end
  end
end
