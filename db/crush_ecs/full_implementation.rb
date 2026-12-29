require 'set'
require_relative 'event_handler'

module Crash
  VERSION = "0.6.0"

  class Component
    # Base component class. In Ruby, you rarely need a strict base class 
    # unless it shares logic, but it's good for architectural clarity.
  end

  class Family
    def entity_list
      raise NotImplementedError, "Subclasses must implement #entity_list"
    end

    def new_entity(entity)
      raise NotImplementedError
    end

    def remove_entity(entity)
      raise NotImplementedError
    end

    def component_added_to_entity(entity, component_class)
      raise NotImplementedError
    end

    def component_removed_from_entity(entity, component_class)
      raise NotImplementedError
    end

    def clean_up
      raise NotImplementedError
    end
  end

  class ComponentMatchingFamily < Family
    attr_reader :entity_list

    def initialize(engine, *components)
      @engine = engine
      @name_to_component_map = {}
      @component_to_name_map = {}
      @entity_map = {}
      @entity_list = []

      components.each do |c|
        @name_to_component_map[c.name] = c
        @component_to_name_map[c] = c.name
      end
    end

    def new_entity(entity)
      add_if_match(entity)
    end

    def component_added_to_entity(entity, component_class)
      add_if_match(entity)
    end

    def component_removed_from_entity(entity, component_class)
      remove_if_match(entity) if @component_to_name_map.key?(component_class)
    end

    def remove_entity(entity)
      remove_if_match(entity)
    end

    def add_if_match(entity)
      return if @entity_map.key?(entity)

      # Check if entity has ALL required components
      has_all_components = @component_to_name_map.keys.all? do |component_class|
        entity.has?(component_class)
      end

      if has_all_components
        @entity_map[entity] = true
        @entity_list << entity
      end
    end

    def remove_if_match(entity)
      if @entity_map.key?(entity)
        @entity_map.delete(entity)
        @entity_list.delete(entity)
      end
    end

    def clean_up
      @entity_list.clear
      @entity_map.clear
    end
  end

  class EntityCounter
    @count = 0

    class << self
      attr_accessor :count

      def increment
        @count += 1
      end

      def reset
        @count = 0
      end
    end
  end

  class Entity
    include EventHandler

    COMPONENT_ADDED_EVENT = :component_added
    COMPONENT_REMOVED_EVENT = :component_removed
    NAME_CHANGED_EVENT = :name_changed

    attr_reader :name
    attr_accessor :components

    def initialize(name = nil)
      if name.nil?
        EntityCounter.increment
        @name = "_entity#{EntityCounter.count}"
      else
        @name = name
      end
      @components = {}
    end

    def name=(new_name)
      if @name != new_name
        previous = @name
        @name = new_name
        emit(NAME_CHANGED_EVENT, self, previous)
      end
    end

    # Merged method to handle adding components, defaulting to the component's class
    def add(component, component_class = component.class)
      remove(component_class) if @components.key?(component_class)
      
      @components[component_class] = component
      emit(COMPONENT_ADDED_EVENT, self, component_class)
      self # Return self for chaining (e.g., entity.add(Pos.new).add(Vel.new))
    end

    def remove(component_class)
      if @components.key?(component_class)
        component = @components.delete(component_class)
        emit(COMPONENT_REMOVED_EVENT, self, component_class)
        component
      end
    end

    def get(component_class)
      @components[component_class]
    end

    def get_all
      @components.values
    end

    def has?(component_class)
      @components.key?(component_class)
    end
  end

  class System
    attr_accessor :priority, :type

    def initialize
      @priority = 0
      @type = self.class
    end

    def add_to_engine(engine)
      # Override in subclasses
    end

    def remove_from_engine(engine)
      # Override in subclasses
    end

    def update
      raise NotImplementedError, "#{self.class} must implement #update"
    end
  end

  class Engine
    include EventHandler

    UPDATE_COMPLETE_EVENT = :update_complete

    attr_reader :updating, :systems, :entities

    def initialize
      @entities = []
      @systems = []
      @entity_names = {}
      @families = {}
      @updating = false
    end

    def add_entity(entity)
      if @entity_names.key?(entity.name)
        raise StandardError, "The entity name '#{entity.name}' is already in use."
      end

      @entities << entity
      @entity_names[entity.name] = entity

      entity.on(Entity::NAME_CHANGED_EVENT) do |e|
        if @entity_names[e.old_name] == e.entity
          @entity_names.delete(e.old_name)
          @entity_names[e.entity.name] = e.entity
        end
      end

      entity.on(Entity::COMPONENT_ADDED_EVENT) do |e, comp_class|
        @families.each_value { |family| family.component_added_to_entity(e, comp_class) }
      end

      entity.on(Entity::COMPONENT_REMOVED_EVENT) do |e, comp_class|
        @families.each_value { |family| family.component_removed_from_entity(e, comp_class) }
      end

      @families.each_value { |family| family.new_entity(entity) }
    end

    def remove_entity(entity)
      entity.off(Entity::NAME_CHANGED_EVENT)
      entity.off(Entity::COMPONENT_ADDED_EVENT)
      entity.off(Entity::COMPONENT_REMOVED_EVENT)

      @families.each_value { |family| family.remove_entity(entity) }
      
      @entity_names.delete(entity.name)
      @entities.delete(entity)
    end

    def remove_all_entities
      # Dup the array so we aren't modifying it while iterating
      @entities.dup.each { |entity| remove_entity(entity) }
    end

    def get_entity_by_name(name)
      @entity_names[name]
    end

    def add_system(system, priority = system.priority)
      system.type = system.class
      system.priority = priority
      system.add_to_engine(self)
      
      @systems << system
      # Keep systems sorted by priority (lower priority numbers run first)
      @systems.sort_by!(&:priority)
    end

    def remove_system(system)
      @systems.delete(system)
      system.remove_from_engine(self)
    end

    def get_system(type)
      @systems.find { |system| system.type == type }
    end

    def remove_all_systems
      @systems.dup.each { |system| remove_system(system) }
    end

    def self.generate_family_key(*components)
      components.map(&:name).sort.join("+")
    end

    def get_entities(*components)
      key = self.class.generate_family_key(*components)
      
      if @families.key?(key)
        @families[key].entity_list
      else
        family = ComponentMatchingFamily.new(self, *components)
        @families[key] = family
        
        @entities.each { |entity| family.new_entity(entity) }
        family.entity_list
      end
    end

    def release_entities(*components)
      key = self.class.generate_family_key(*components)
      if @families.key?(key)
        @families[key].clean_up
        @families.delete(key)
      end
    end

    def update
      @updating = true
      @systems.each(&:update)
      @updating = false
      emit(UPDATE_COMPLETE_EVENT)
    end
  end
end
