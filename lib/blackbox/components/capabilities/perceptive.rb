module Blackbox
  module Components
    module Capabilities
      module Perceptive
      def self.description
        "The Perceptive module provides agent perceptions to the agent to give them (sensory-like) information about their environment. Perceptions that the agent regards as important can be convertedd into 'Observations' which then push the perception into a structured object inside working_memory. Observations can still fade out over time if not reinforced, but observations are considerably more difficult to lose track of (forget) than perceptions.  perceptions are atomic memory units that form a 3-tier heirarchy of memory forms: (:active, :passive, :collective) 
          3-Tier Heirarchy Structure of Memory Formation 
          1. active: perceptions must be actively 'observed' by the llm like this: <%= observation(this_is: "how they create the observation", tags: ['array', 'of', 'relevant', :tags) %>
          2.  passive: all other non-active perceptions are stored as a 'passive' perception and begin their 'fade-out' process unless reinforced  
              passive perceptions undergo a summerization process to distill their complexity down to something more manageable (or usable, considering their token context window size)
              generally speaking there is a hard limit of 35% of total token count window usage regardless of its history, (which will degrade the understanding to either an archetype (positive or useful  collective compression) prototype(original, neutral, unknown usefulness, which remain a concept until they are eventually converted to an archetype (a symbolic model that is reinforced collectively), stereotype, or are forgotten (irrelevant) or stereotype (negative (unuseful) collective compression)
          3. collective: "when observations are distilled down to a root form (using :symbolic_form_instead_of_string_form), they become a type of 'endpoint' for similar concepts and related concepts (archetype), which the model can take into context and immediately understand a rather complex form of concept or idea. When these 'archetypes' are distillled by multiple sources, they become part of the 'collective_conscious' of :symbolic_references that will be loaded into an agents working memory upon initialization to help direct the distillation process, the endpoint can be matched against by regular expression, and there may be intermediate forms of compression before the endpoint is reached. 
        
        Types:
          prototypes: "before a perception becomes a symbolic archetype, it is a :prototype, that is, a working model of understanding that can be reduced no further, but has not been observed or 'reached' elsewhere in the agent collective. A prototype remains useful as long as an agent is using it, but it cannot become an archetype until multiple agents reach the same (or very similar) prototype. Once there are multiple similar :prototypes, it gets added to the collective dictionary or symbolic references (known as archetypes)
          archetypes: "a memory that is held collectively by many members of the group, the memory forms a kind of immutable symbolism that is recognized collectively. This reduction of meaning to a symbolic representation is an 'archetype'
          stereotypes: "a memory that forms a generalized connotation that is either low-resolution or wildly inaccurate becomes a 'stereotype', as it may be true to some degree under certain conditions, but the assumption is not generalizable and often inaccurate and serves little purpose. 
          
          All perceptions are generally filtered down to:
            focus(primary)  
            subperceptions(subconscious) 
            When introduced to a thought engine, immediate subperceptions are given as the initial context, with a second layer of 'reinforced' subperceptions from previous experiences. 
            These 'reinforced' subperceptions are simply previous perceptions that seem to have strong relationships with the focus but arent a 'part' of the agents focus. 
            These are constantly being compacted into a smaller and smaller wordspace until they have reached the most basic intelligeable level, at which point they are :symbolised to represent an archetypal symbol. This symbol then forms a base-collective conscious so that all agents that have the same understanding of for example :good_cop_bad_cop_routine will know from the conversational history how to act next.   " 
      end 

      def self.included(base)
        puts "#{base} now has perceptive capabilities. 
        You can list your perceptions with: list_perceptions
        Perceptions are all the things you can observe, if you have memory capabilities, they are the basis of a memory in the system
        
        They are stored in a hash with a timestamp and are automatically removed after a certain amount of time. 
        If you want to remember them, you must record them as a direct observation (primary) or add them as 'tags' to the observation (secondary), which will add them into working memory
        You can record an observation(key, value), recall(key), search(query) and forget(key). 
        You can also recall_with_time(key) to get the timestamp of the observation
        You can pass along observations to other agents with: inform(agent, observations(*keys))"
        # puts observation[:perception] 					
      end 

      def is_perceptive? 
        true 
      end 

      # Perception management
      def observation(key, value)
        @perceptions[key] = {
          value: value,
          timestamp: Time.now
        }
      end
      
      def recall(key)
        perception = @perceptions[key]
        perception[:value] if perception
      end
      
      def recall_with_time(key)
        @perceptions[key]
      end
      
      def forget(key)
        @perceptions.delete(key)
      end
      end
    end
  end
end