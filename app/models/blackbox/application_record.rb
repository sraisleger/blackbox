# frozen_string_literal: true

module Blackbox
  class ApplicationRecord < ActiveRecord::Base
    self.abstract_class = true
  end
end
