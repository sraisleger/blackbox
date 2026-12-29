require "ops"

module Blackbox
  module Work
    mattr_accessor :workgroup, :default_timeout, :max_concurrent_tasks,
                   :storage_backend, :task_pool, :router, :default_interfaces

    self.default_timeout = 30
    self.max_concurrent_tasks = 10
    self.storage_backend = :memory
    self.task_pool = []
    self.router = :events_router
  end
end

# Phase 0: Workspace pipeline foundation
require_relative 'work/pipeline/pipeline_context'
require_relative 'work/spaces/base'
require_relative 'work/spaces/lambda'
require_relative 'work/pipeline/pipeline'

# Phase 1: Interaction framework
require_relative 'work/interactions/base'
require_relative 'work/interactions/supervised'
require_relative 'work/interactions/collaborative'
require_relative 'work/interactions/ad_hoc'

# Phase 1: Workspace implementations
require_relative 'work/spaces/standard'

# Phase 2: Remaining interaction ports
require_relative 'work/interactions/autonomous'
require_relative 'work/interactions/conversational'
require_relative 'work/interactions/managed'
require_relative 'work/interactions/conflict'
require_relative 'work/interactions/economic'
require_relative 'work/interactions/event_driven'
require_relative 'work/interactions/narrative'

# Phase 2: Workspace implementations
require_relative 'work/spaces/lite'

# Phase 3: Container workspace + registry + addressing
require_relative 'work/spaces/container'
require_relative 'work/spaces/registry'
require_relative 'work/spaces/addressing'

# Phase 4: Worker interaction + roles
require_relative 'work/interactions/worker'
require_relative 'work/interactions/workspace'
require_relative 'work/interactions/roles/worker'

# Core workspace infrastructure
require_relative 'work/interfaces/interface'
require_relative 'work/interfaces/interface_factory'
require_relative 'work/interfaces/interface_registry'
require_relative 'work/workgroup'
require_relative 'work/interfaces/adapter'
require_relative 'work/interfaces/chat'
require_relative 'work/interfaces/file_system'
require_relative 'work/interfaces/mcp_prompts'
require_relative 'work/interfaces/mcp_resources'
require_relative 'work/interfaces/mcp_tools'
require_relative 'work/interfaces/memory'
require_relative 'work/interfaces/messaging'
require_relative 'work/interfaces/primer'
require_relative 'work/interfaces/report'
require_relative 'work/interfaces/task_pool'
require_relative 'work/workstation'

# Note: AR models (Session, Transcript, WorkflowExecution, WorkflowStep, Flow::Workflow)
# are in app/models/blackbox/work/ and are autoloaded by Rails Zeitwerk
