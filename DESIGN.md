# widgex_new - Flamelex Ecosystem App Generator

## Purpose

`widgex_new` is a Mix archive that provides the `mix widgex.new` command for scaffolding new Scenic applications that follow the Flamelex ecosystem patterns. It generates apps that:

- Use the Fluxus state management pattern (state/reducer/mutator)
- Include dual-mode startup (standalone or embedded in Flamelex)
- Follow the Widgex layout system
- Have proper PubSub integration
- Include API layer skeleton for programmatic access

## Installation

```bash
# From local path during development
mix archive.install path/to/widgex_new

# Eventually from Hex
mix archive.install hex widgex_new
```

## Usage

```bash
# Create a new app
mix widgex.new my_app

# With options
mix widgex.new my_app --module MyCustomModule

# Generate additional components
mix widgex.gen.scene my_scene
mix widgex.gen.component my_component
```

## Generated Project Structure

```
my_app/
├── .formatter.exs
├── .gitignore
├── mix.exs
├── README.md
├── config/
│   └── config.exs
├── lib/
│   ├── my_app.ex                    # Application entry point
│   ├── app.ex                       # Scenic config, dual-mode startup
│   │
│   ├── api/                         # Public API layer
│   │   └── my_app_api.ex
│   │
│   ├── core/                        # Core domain logic
│   │   ├── exec/                    # Execution layer (processes)
│   │   │   ├── core_supervisor.ex
│   │   │   └── core_manager.ex
│   │   └── core_proc/               # Process implementations
│   │       ├── core_process.ex
│   │       ├── core_state.ex
│   │       ├── core_reducer.ex
│   │       └── core_mutator.ex
│   │
│   ├── gui/                         # Scenic GUI layer
│   │   ├── scenes/
│   │   │   └── root/
│   │   │       ├── root_scene.ex
│   │   │       ├── root_scene_state.ex
│   │   │       ├── root_scene_reducer.ex
│   │   │       ├── root_scene_mutator.ex
│   │   │       ├── root_scene_renderizer.ex
│   │   │       └── root_scene_user_input_handler.ex
│   │   └── components/
│   │       └── readme.txt
│   │
│   └── utils/
│       └── pubsub.ex
│
└── test/
    ├── test_helper.exs
    └── my_app_test.exs
```

## Key Templates

### mix.exs

```elixir
defmodule <%= @mod %>.MixProject do
  use Mix.Project

  def project do
    [
      app: :<%= @app %>,
      version: "0.1.0",
      elixir: "~> 1.14",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  def application do
    [
      mod: {<%= @mod %>.App, []},
      extra_applications: [:logger, :crypto]
    ]
  end

  defp deps do
    [
      {:scenic, "~> 0.11"},
      {:scenic_driver_local, "~> 0.11"},
      {:scenic_widget_contrib, path: "../scenic-widget-contrib"},
      {:uuid, "~> 1.1"},
      {:jason, "~> 1.4"},
      {:wormhole, "~> 2.0"}
    ]
  end
end
```

### app.ex (Dual-Mode Startup)

```elixir
defmodule <%= @mod %>.App do
  use Application

  def start(_type, _args) do
    children = base_children() ++ gui_children()
    Supervisor.start_link(children, strategy: :one_for_one, name: <%= @mod %>.Supervisor)
  end

  defp base_children do
    [
      {Registry, keys: :duplicate, name: <%= @mod %>.Registry},
      {<%= @mod %>.Core.Supervisor, []}
    ]
  end

  defp gui_children do
    if started_by_flamelex?() do
      []  # Flamelex manages Scenic
    else
      [{Scenic, [scenic_config()]}]
    end
  end

  defp started_by_flamelex? do
    Application.get_env(:<%= @app %>, :started_by_flamelex?, false)
  end

  defp scenic_config do
    [
      name: :<%= @app %>_viewport,
      size: {1200, 800},
      default_scene: {<%= @mod %>.GUI.Scenes.Root, []},
      drivers: [
        [
          module: Scenic.Driver.Local,
          name: :local,
          window: [title: "<%= @mod %>", resizeable: true]
        ]
      ]
    ]
  end
end
```

### Root Scene State

```elixir
defmodule <%= @mod %>.GUI.Scenes.Root.State do
  @moduledoc """
  State for the root scene.
  """

  defstruct [
    frame: nil,           # Current viewport frame
    initialized: false    # Whether scene has completed init
  ]

  def new(opts \\ []) do
    struct(__MODULE__, opts)
  end
end
```

### Root Scene Reducer

```elixir
defmodule <%= @mod %>.GUI.Scenes.Root.Reducer do
  @moduledoc """
  Processes actions and returns new state.
  """

  alias <%= @mod %>.GUI.Scenes.Root.{State, Mutator}

  def process(%State{} = state, {:viewport_resize, new_frame}) do
    Mutator.set_frame(state, new_frame)
  end

  def process(%State{} = state, _action) do
    # Unhandled action, return state unchanged
    state
  end
end
```

### Root Scene Mutator

```elixir
defmodule <%= @mod %>.GUI.Scenes.Root.Mutator do
  @moduledoc """
  Pure functions for state mutations.
  """

  alias <%= @mod %>.GUI.Scenes.Root.State

  def set_frame(%State{} = state, frame) do
    %{state | frame: frame}
  end

  def mark_initialized(%State{} = state) do
    %{state | initialized: true}
  end
end
```

### Root Scene

```elixir
defmodule <%= @mod %>.GUI.Scenes.Root do
  use Scenic.Scene
  require Logger

  alias <%= @mod %>.GUI.Scenes.Root.{State, Reducer, Renderizer, UserInputHandler}
  alias <%= @mod %>.Utils.PubSub

  @impl Scenic.Scene
  def init(scene, _params, _opts) do
    Logger.info("<%= @mod %> starting...")

    # Get viewport size
    {width, height} = scene.viewport.size
    frame = %{pin: {0, 0}, size: {width, height}}

    # Initialize state
    state = State.new(frame: frame, initialized: true)

    # Build initial graph
    graph = Renderizer.render(Scenic.Graph.build(), scene, state)

    # Subscribe to state changes
    PubSub.subscribe(topic: :<%= @app %>_events)

    scene =
      scene
      |> assign(state: state, graph: graph)
      |> push_graph(graph)

    {:ok, scene}
  end

  @impl Scenic.Scene
  def handle_input(input, context, scene) do
    UserInputHandler.handle_input(input, context, scene)
  end

  @impl Scenic.Scene
  def handle_info({:viewport, {:reshape, {width, height}}}, scene) do
    new_frame = %{pin: {0, 0}, size: {width, height}}
    new_state = Reducer.process(scene.assigns.state, {:viewport_resize, new_frame})
    new_graph = Renderizer.render(Scenic.Graph.build(), scene, new_state)

    scene =
      scene
      |> assign(state: new_state, graph: new_graph)
      |> push_graph(new_graph)

    {:noreply, scene}
  end

  def handle_info(msg, scene) do
    Logger.debug("Unhandled message: #{inspect(msg)}")
    {:noreply, scene}
  end
end
```

### Renderizer

```elixir
defmodule <%= @mod %>.GUI.Scenes.Root.Renderizer do
  @moduledoc """
  Builds the Scenic graph from state.
  """

  import Scenic.Primitives

  alias <%= @mod %>.GUI.Scenes.Root.State

  @background_color {40, 40, 40}
  @text_color :white

  def render(graph, _scene, %State{frame: frame}) do
    {width, height} = frame.size

    graph
    |> rect({width, height}, fill: @background_color)
    |> text("Welcome to <%= @mod %>",
      translate: {width / 2, height / 2},
      text_align: :center,
      fill: @text_color,
      font_size: 32
    )
  end
end
```

### User Input Handler

```elixir
defmodule <%= @mod %>.GUI.Scenes.Root.UserInputHandler do
  @moduledoc """
  Routes user input to appropriate handlers.
  """

  require Logger

  def handle_input({:key, {"escape", :press, _mods}}, _context, scene) do
    Logger.info("Escape pressed, exiting...")
    System.stop(0)
    {:noreply, scene}
  end

  def handle_input(_input, _context, scene) do
    {:noreply, scene}
  end
end
```

### PubSub

```elixir
defmodule <%= @mod %>.Utils.PubSub do
  @moduledoc """
  PubSub system using Registry for efficient message broadcasting.
  """

  @registry <%= @mod %>.Registry

  def subscribe(opts) do
    topic = Keyword.fetch!(opts, :topic)
    Registry.register(@registry, topic, [])
  end

  def broadcast(opts) do
    topic = Keyword.fetch!(opts, :topic)
    msg = Keyword.fetch!(opts, :msg)

    Registry.dispatch(@registry, topic, fn entries ->
      for {pid, _} <- entries, do: send(pid, msg)
    end)
  end
end
```

## Implementation Plan

### Phase 1: Core Generator
1. Create mix.exs for widgex_new archive
2. Implement `Mix.Tasks.Flx.New` with basic scaffolding
3. Create EEx templates for all core files
4. Add validation (app name, module name, Elixir version)

### Phase 2: Template System
1. Implement all templates listed above
2. Add support for options (--no-api, --minimal, etc.)
3. Test generation with actual compilation

### Phase 3: Sub-Generators
1. `mix widgex.gen.scene` - Add new scenes
2. `mix widgex.gen.component` - Add new components
3. `mix widgex.gen.process` - Add new supervised processes

### Phase 4: Flamelex Integration
1. Generate Flamelex wrapper component template
2. Generate RadixState integration template
3. Document integration steps

## Naming Convention

Following the ecosystem pattern:
- **widgex_new** - The generator package (like scenic_new)
- **widgex** prefix for Mix tasks: `mix widgex.new`, `mix widgex.gen.*`
- Generated apps use **Ex** suffix: GlyphEx, QuillEx, etc.

## Dependencies

The generator itself has minimal dependencies:
```elixir
defp deps do
  []  # Archives shouldn't have runtime deps
end
```

Generated projects include:
- scenic
- scenic_driver_local
- scenic_widget_contrib (path dependency initially)
- uuid
- jason
- wormhole
