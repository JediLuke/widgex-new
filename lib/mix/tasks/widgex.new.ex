defmodule Mix.Tasks.Widgex.New do
  @shortdoc "Creates a new Scenic application using Widgex patterns"

  @moduledoc """
  Creates a new Scenic application using Widgex patterns.

  ## Usage

      mix widgex.new PATH [--app APP] [--module MODULE]

  ## Arguments

    * `PATH` - The path to create the project in

  ## Options

    * `--app` - The name of the OTP application (defaults to directory name)
    * `--module` - The name of the base module (defaults to CamelCase of app)

  ## Examples

      mix widgex.new my_app
      mix widgex.new ~/projects/my_app --app my_app --module MyApp

  ## Generated Structure

  The generator creates:

    * Fluxus-style state management (state/reducer/mutator pattern)
    * Dual-mode startup (standalone or embedded in Flamelex)
    * Root scene with renderizer and input handler
    * PubSub event system
    * API layer skeleton
    * Core process supervision tree

  """

  use Mix.Task
  import Mix.Generator
  alias WidgexNew.Common

  @switches [
    app: :string,
    module: :string
  ]

  @impl Mix.Task
  def run(argv) do
    Common.elixir_version_check!()

    {opts, argv} = OptionParser.parse!(argv, strict: @switches)

    case argv do
      [] ->
        Mix.raise("Expected PATH to be given. Usage: mix widgex.new PATH")

      [path | _] ->
        app = opts[:app] || Path.basename(Path.expand(path))
        Common.check_application_name!(app, !opts[:app])

        mod = opts[:module] || Macro.camelize(app)
        Common.check_module_name_validity!(mod)
        Common.check_module_name_availability!(mod)
        Common.check_directory_existence!(path)

        generate(app, mod, path)
    end
  end

  defp generate(app, mod, path) do
    # Generate random ports to avoid conflicts between apps
    # Each environment gets unique ports so dev and test can run simultaneously
    tidewave_port_dev = Enum.random(4200..8999)
    tidewave_port_test = Enum.random(4200..8999)
    scenic_mcp_port_dev = Enum.random(4200..8999)
    scenic_mcp_port_test = Enum.random(4200..8999)

    assigns = [
      app: app,
      mod: mod,
      scenic_version: Common.scenic_version(),
      elixir_version: Common.elixir_version(),
      tidewave_port_dev: tidewave_port_dev,
      tidewave_port_test: tidewave_port_test,
      scenic_mcp_port_dev: scenic_mcp_port_dev,
      scenic_mcp_port_test: scenic_mcp_port_test
    ]

    create_directory(path)

    File.cd!(path, fn ->
      create_file(".formatter.exs", Common.formatter())
      create_file(".gitignore", Common.gitignore())
      create_file("mix.exs", mix_exs_template(assigns))
      create_file("README.md", readme_template(assigns))

      create_directory("config")
      create_file("config/config.exs", config_template(assigns))
      create_file("config/dev.exs", dev_config_template(assigns))
      create_file("config/test.exs", test_config_template(assigns))

      create_directory("lib")
      create_file("lib/#{app}.ex", main_module_template(assigns))
      create_file("lib/app.ex", app_template(assigns))
      create_file("lib/assets.ex", assets_template(assigns))

      create_directory("assets")
      create_file("assets/.gitkeep", "")

      # API layer
      create_directory("lib/api")
      create_file("lib/api/#{app}_api.ex", api_template(assigns))

      # Core process layer
      create_directory("lib/core")
      create_directory("lib/core/exec")
      create_file("lib/core/exec/core_supervisor.ex", core_supervisor_template(assigns))
      create_file("lib/core/exec/core_manager.ex", core_manager_template(assigns))

      create_directory("lib/core/core_proc")
      create_file("lib/core/core_proc/core_state.ex", core_state_template(assigns))
      create_file("lib/core/core_proc/core_reducer.ex", core_reducer_template(assigns))
      create_file("lib/core/core_proc/core_mutator.ex", core_mutator_template(assigns))

      # GUI layer
      create_directory("lib/gui")
      create_directory("lib/gui/scenes")
      create_directory("lib/gui/scenes/root")
      create_file("lib/gui/scenes/root/root_scene.ex", root_scene_template(assigns))
      create_file("lib/gui/scenes/root/root_scene_state.ex", root_scene_state_template(assigns))
      create_file("lib/gui/scenes/root/root_scene_reducer.ex", root_scene_reducer_template(assigns))
      create_file("lib/gui/scenes/root/root_scene_mutator.ex", root_scene_mutator_template(assigns))
      create_file("lib/gui/scenes/root/root_scene_renderizer.ex", root_scene_renderizer_template(assigns))
      create_file("lib/gui/scenes/root/root_scene_user_input_handler.ex", root_scene_user_input_handler_template(assigns))

      create_directory("lib/gui/components")
      create_file("lib/gui/components/.gitkeep", "")

      # Utils
      create_directory("lib/utils")
      create_file("lib/utils/pubsub.ex", pubsub_template(assigns))

      # Tests
      create_directory("test")
      create_file("test/test_helper.exs", test_helper_template(assigns))
      create_file("test/#{app}_test.exs", test_template(assigns))

      # Spex (integration tests)
      create_directory("spex")
      create_file("spex/test_helper.exs", spex_test_helper_template(assigns))
      create_file("spex/hello_world_spex.exs", hello_world_spex_template(assigns))

      # Documentation
      create_directory("docs")
      create_file("docs/RENDERIZER_PATTERN.md", renderizer_pattern_template(assigns))
    end)

    print_success_message(app, path)
  end

  defp print_success_message(app, path) do
    Mix.shell().info("""

    Your Flamelex-compatible Scenic app has been created!

    Next steps:

        cd #{path}
        mix deps.get
        iex -S mix              # Start with hot reload support

    Or for quick testing without hot reload:

        mix scenic.run

    The generated app includes:

      * Fluxus-style state management (state/reducer/mutator)
      * Dual-mode startup (standalone or embedded in Flamelex)
      * Interactive color boxes demo widget
      * Root scene with renderizer and input handler
      * PubSub event system
      * API layer with demo function
      * Basic specs for testing
      * Hot reload support (auto-reloads on file save in dev)
      * Architecture docs in docs/ (read RENDERIZER_PATTERN.md!)

    Hot Reload:

      When running with `iex -S mix`, scenes auto-reload when you save files.
      You can also:
        - Click the "↻ Reload" button in the top-right corner
        - Call #{Macro.camelize(app)}.API.hot_reload() from IEx

    To integrate with Flamelex, add to flamelex's config:

        config :#{app}, :start_as_embedded, true

    Run specs:

        mix test

    Happy hacking!
    """)
  end

  # ============================================================
  # Templates
  # ============================================================

  embed_template(:mix_exs, """
  defmodule <%= @mod %>.MixProject do
    use Mix.Project

    def project do
      [
        app: :<%= @app %>,
        version: "0.1.0",
        elixir: "~> <%= @elixir_version %>",
        start_permanent: Mix.env() == :prod,
        deps: deps(),
        # Include spex directory in test paths
        test_paths: ["test", "spex"],
        # Match both *_test.exs and *_spex.exs files
        test_pattern: "*_{test,spex}.exs"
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
        {:scenic, "~> <%= @scenic_version %>"},
        {:scenic_driver_local, "~> <%= @scenic_version %>"},
        # {:scenic_widget_contrib, path: "../scenic-widget-contrib"},
        {:uuid, "~> 1.1"},
        {:jason, "~> 1.4"},
        {:wormhole, "~> 2.0"},

        # Dev/test dependencies
        {:tidewave, "~> 0.1", only: :dev},
        {:bandit, "~> 1.0", only: :dev},

        # Hot reload for Scenic - auto-reloads scenes on file save
        {:scenic_live_reload, "~> 0.3", only: :dev},
        {:exsync, "~> 0.4", only: :dev}
      ]
    end
  end
  """)

  embed_template(:readme, """
  # <%= @mod %>

  A Flamelex-compatible Scenic application.

  ## Getting Started

  ```bash
  mix deps.get
  mix scenic.run
  ```

  Or for development with hot reload:

  ```bash
  iex -S mix
  ```

  ## Structure

  - `lib/api/` - Public API for programmatic access
  - `lib/core/` - Core domain logic and processes
  - `lib/gui/` - Scenic scenes and components
  - `lib/utils/` - Shared utilities (PubSub, etc.)
  - `docs/` - Architecture documentation

  ## Important Documentation

  **Before developing GUI features, read:**

  - [Renderizer Pattern](docs/RENDERIZER_PATTERN.md) - Critical pattern for updating Scenic graphs correctly

  ## Flamelex Integration

  This app can run standalone or embedded in Flamelex. To embed:

  1. Add to Flamelex's config: `config :<%= @app %>, :start_as_embedded, true`
  2. Start the app from Flamelex's supervision tree
  3. Create a wrapper component in Flamelex's GUI layer

  ## Architecture

  This app follows the Fluxus pattern:

  - **State**: Immutable data structures
  - **Reducer**: Pattern matches actions, calls mutators
  - **Mutator**: Pure functions that transform state
  - **Renderizer**: Builds Scenic graph from state (see [docs/RENDERIZER_PATTERN.md](docs/RENDERIZER_PATTERN.md))
  """)

  embed_template(:config, """
  import Config

  config :scenic, :assets, module: <%= @mod %>.Assets

  config :<%= @app %>, :viewport,
    name: :<%= @app %>_viewport,
    size: {1200, 800},
    default_scene: <%= @mod %>.GUI.Scenes.Root,
    drivers: [
      [
        module: Scenic.Driver.Local,
        name: :<%= @app %>_driver,
        on_close: :stop_system,
        window: [title: "<%= @mod %>", resizeable: true]
      ]
    ]

  # Set to true when running embedded in Flamelex (Flamelex manages Scenic viewport)
  config :<%= @app %>, :start_as_embedded, false

  config :logger, level: :info

  import_config "\#{Mix.env()}.exs"
  """)

  embed_template(:dev_config, """
  import Config

  # Dev environment config
  config :<%= @app %>, env: :dev

  # TideWave port for MCP integration - randomly assigned at generation time
  config :<%= @app %>, :tidewave_port, <%= @tidewave_port_dev %>

  # scenic_mcp port - uncomment when scenic_mcp is added as a dependency
  # config :scenic_mcp,
  #   port: <%= @scenic_mcp_port_dev %>,
  #   app_name: "<%= @mod %>"

  # Hot reload config - auto-reloads Scenic scenes when files change
  # This triggers ScenicLiveReload.reload_current_scenes() after code recompile
  config :exsync,
    reload_timeout: 150,
    reload_callback: {ScenicLiveReload, :reload_current_scenes, []}

  config :logger, level: :debug
  """)

  embed_template(:test_config, """
  import Config

  # Test environment config
  config :<%= @app %>, env: :test

  # TideWave port for test - different from dev so both can run simultaneously
  config :<%= @app %>, :tidewave_port, <%= @tidewave_port_test %>

  # scenic_mcp port for test - uncomment when scenic_mcp is added as a dependency
  # config :scenic_mcp,
  #   port: <%= @scenic_mcp_port_test %>,
  #   viewport_name: :<%= @app %>_test_viewport,
  #   driver_name: :<%= @app %>_test_driver,
  #   app_name: "<%= @mod %> (Test)"

  config :logger, level: :warning
  """)

  embed_template(:main_module, """
  defmodule <%= @mod %> do
    @moduledoc \"\"\"
    <%= @mod %> - A Flamelex-compatible Scenic application.
    \"\"\"
  end
  """)

  embed_template(:assets, """
  defmodule <%= @mod %>.Assets do
    @moduledoc \"\"\"
    Scenic assets module for static asset management.
    \"\"\"

    use Scenic.Assets.Static,
      otp_app: :<%= @app %>,
      sources: [
        "assets"
      ]
  end
  """)

  embed_template(:app, """
  defmodule <%= @mod %>.App do
    @moduledoc \"\"\"
    Application entry point with dual-mode startup.

    Runs standalone with its own Scenic viewport, or embedded
    in Flamelex when :start_as_embedded is true.
    \"\"\"

    use Application
    require Logger

    @impl Application
    def start(_type, _args) do
      Logger.info("<%= @mod %> starting...")

      children =
        base_children() ++
        gui_children() ++
        tidewave_children()

      opts = [strategy: :one_for_one, name: <%= @mod %>.Supervisor]
      Supervisor.start_link(children, opts)
    end

    defp base_children do
      [
        {Registry, keys: :duplicate, name: <%= @mod %>.Registry},
        {<%= @mod %>.Core.Supervisor, []}
      ]
    end

    defp gui_children do
      if start_as_embedded?() do
        Logger.info("<%= @mod %> running in embedded mode (Flamelex manages Scenic)")
        []
      else
        Logger.info("<%= @mod %> running in standalone mode")
        [{Scenic, [scenic_config()]}]
      end
    end

    # Conditionally start TideWave server for development MCP integration
    defp tidewave_children do
      tidewave_port = Application.get_env(:<%= @app %>, :tidewave_port)

      if tidewave_port && Code.ensure_loaded?(Tidewave) && Code.ensure_loaded?(Bandit) do
        Logger.info("Starting TideWave server on port \#{tidewave_port}")
        [{Bandit, plug: Tidewave, port: tidewave_port}]
      else
        []
      end
    end

    defp start_as_embedded? do
      Application.get_env(:<%= @app %>, :start_as_embedded, false)
    end

    defp scenic_config do
      Application.get_env(:<%= @app %>, :viewport)
    end
  end
  """)

  embed_template(:api, """
  defmodule <%= @mod %>.API do
    @moduledoc \"\"\"
    Public API for programmatic access to <%= @mod %>.

    This is the stable interface for external callers and for
    GUI components to interact with core state.
    \"\"\"

    alias <%= @mod %>.Core.Manager
    alias <%= @mod %>.Utils.PubSub

    @doc \"\"\"
    Gets the current application state.
    \"\"\"
    def get_state do
      Manager.get_state()
    end

    @doc \"\"\"
    Cycles the color of a box at the given index (0-3).

    This demonstrates the full flow:
    1. API receives call
    2. Dispatches action to Core.Manager
    3. Manager processes via Reducer → Mutator
    4. Broadcasts state change via PubSub
    5. GUI receives broadcast and re-renders

    ## Examples

        iex> <%= @mod %>.API.cycle_box_color(0)
        {:ok, %<%= @mod %>.Core.State{...}}

    \"\"\"
    def cycle_box_color(index) when index in 0..3 do
      result = Manager.dispatch({:cycle_box_color, index})
      broadcast_state_change()
      result
    end

    @doc \"\"\"
    Adds a key to the recent keys display.
    \"\"\"
    def add_key(char) when is_binary(char) do
      result = Manager.dispatch({:add_key, char})
      broadcast_state_change()
      result
    end

    @doc \"\"\"
    Triggers a hot reload of all Scenic scenes.

    In dev mode with `iex -S mix`, files are automatically recompiled
    and scenes reloaded on save. This function provides a manual trigger.

    Returns :ok if scenic_live_reload is available, :not_available otherwise.
    \"\"\"
    def hot_reload do
      if Code.ensure_loaded?(ScenicLiveReload) do
        ScenicLiveReload.reload_current_scenes()
        :ok
      else
        :not_available
      end
    end

    defp broadcast_state_change do
      PubSub.broadcast(topic: :<%= @app %>_events, msg: :state_changed)
    end
  end
  """)

  embed_template(:core_supervisor, """
  defmodule <%= @mod %>.Core.Supervisor do
    @moduledoc \"\"\"
    Top-level supervisor for core processes.
    \"\"\"

    use Supervisor

    def start_link(opts) do
      Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
    end

    @impl Supervisor
    def init(_opts) do
      children = [
        {<%= @mod %>.Core.Manager, []}
      ]

      Supervisor.init(children, strategy: :one_for_one)
    end
  end
  """)

  embed_template(:core_manager, """
  defmodule <%= @mod %>.Core.Manager do
    @moduledoc \"\"\"
    Manages core application state and processes.
    \"\"\"

    use GenServer
    require Logger

    alias <%= @mod %>.Core.{State, Reducer}

    # Client API

    def start_link(opts) do
      GenServer.start_link(__MODULE__, opts, name: __MODULE__)
    end

    def get_state do
      GenServer.call(__MODULE__, :get_state)
    end

    def dispatch(action) do
      GenServer.call(__MODULE__, {:dispatch, action})
    end

    # Server Callbacks

    @impl GenServer
    def init(_opts) do
      Logger.info("<%= @mod %>.Core.Manager starting...")
      {:ok, State.new()}
    end

    @impl GenServer
    def handle_call(:get_state, _from, state) do
      {:reply, state, state}
    end

    @impl GenServer
    def handle_call({:dispatch, action}, _from, state) do
      new_state = Reducer.process(state, action)
      {:reply, {:ok, new_state}, new_state}
    end
  end
  """)

  embed_template(:core_state, """
  defmodule <%= @mod %>.Core.State do
    @moduledoc \"\"\"
    Core application state.

    Contains the canonical application state. GUI subscribes to
    changes via PubSub and renders this state.
    \"\"\"

    @colors [:red, :green, :blue, :yellow, :purple, :orange, :cyan, :magenta]
    @max_keys 10

    defstruct [
      initialized: false,
      # Demo: 4 color boxes that cycle through colors when clicked
      boxes: [:red, :green, :blue, :yellow],
      # Demo: last N keys typed (shows keyboard handling)
      last_keys: []
    ]

    def new(opts \\\\ []) do
      struct(__MODULE__, opts)
    end

    @doc \"\"\"
    Returns the list of available colors for cycling.
    \"\"\"
    def colors, do: @colors

    @doc \"\"\"
    Maximum number of keys to track.
    \"\"\"
    def max_keys, do: @max_keys

    @doc \"\"\"
    Gets the next color in the cycle.
    \"\"\"
    def next_color(current) do
      idx = Enum.find_index(@colors, &(&1 == current)) || 0
      Enum.at(@colors, rem(idx + 1, length(@colors)))
    end
  end
  """)

  embed_template(:core_reducer, """
  defmodule <%= @mod %>.Core.Reducer do
    @moduledoc \"\"\"
    Processes actions and returns new state.

    Pattern matches on action tuples and delegates to Mutator
    for pure state transformations.
    \"\"\"

    alias <%= @mod %>.Core.{State, Mutator}

    def process(%State{} = state, :initialize) do
      Mutator.mark_initialized(state)
    end

    def process(%State{} = state, {:cycle_box_color, index}) when index in 0..3 do
      Mutator.cycle_box_color(state, index)
    end

    def process(%State{} = state, {:add_key, char}) when is_binary(char) do
      Mutator.add_key(state, char)
    end

    def process(%State{} = state, _action) do
      # Unhandled action - return state unchanged
      state
    end
  end
  """)

  embed_template(:core_mutator, """
  defmodule <%= @mod %>.Core.Mutator do
    @moduledoc \"\"\"
    Pure functions for state mutations.

    All functions are pure - they take state and return new state
    without side effects. This makes them easy to test.
    \"\"\"

    alias <%= @mod %>.Core.State

    def mark_initialized(%State{} = state) do
      %{state | initialized: true}
    end

    @doc \"\"\"
    Cycles the color of a box at the given index.
    \"\"\"
    def cycle_box_color(%State{boxes: boxes} = state, index) do
      current_color = Enum.at(boxes, index)
      new_color = State.next_color(current_color)
      new_boxes = List.replace_at(boxes, index, new_color)
      %{state | boxes: new_boxes}
    end

    @doc \"\"\"
    Adds a key to the last_keys list, keeping only the last N.
    \"\"\"
    def add_key(%State{last_keys: keys} = state, char) do
      new_keys = (keys ++ [char]) |> Enum.take(-State.max_keys())
      %{state | last_keys: new_keys}
    end
  end
  """)

  embed_template(:root_scene, """
  defmodule <%= @mod %>.GUI.Scenes.Root do
    @moduledoc \"\"\"
    Root scene for the application.

    This is a "thin GUI" - it renders state from Core and captures
    user input, but doesn't hold canonical application state.
    \"\"\"

    use Scenic.Scene
    require Logger

    alias <%= @mod %>.GUI.Scenes.Root.{State, Reducer, Renderizer, UserInputHandler}
    alias <%= @mod %>.Utils.PubSub
    alias <%= @mod %>.API

    @impl Scenic.Scene
    def init(scene, _params, _opts) do
      Logger.info("<%= @mod %>.GUI.Scenes.Root initializing...")

      # Get viewport size
      {width, height} = scene.viewport.size
      frame = %{pin: {0, 0}, size: {width, height}}

      # Fetch core state (canonical state lives in Core.Manager)
      core_state = API.get_state()

      # Initialize local GUI state (frame, etc.) with reference to core state
      state = State.new(frame: frame, core_state: core_state, initialized: true)

      # Build initial graph
      graph = Renderizer.render(Scenic.Graph.build(), scene, state)

      # Subscribe to core state changes
      PubSub.subscribe(topic: :<%= @app %>_events)

      # Request input events - CRITICAL: without this, no input is received!
      request_input(scene, [:cursor_button, :cursor_pos, :key, :codepoint, :viewport])

      scene =
        scene
        |> assign(state: state, graph: graph)
        |> push_graph(graph)

      {:ok, scene}
    end

    @impl Scenic.Scene
    def handle_input({:viewport, {:reshape, {width, height}}}, _context, scene) do
      new_frame = %{pin: {0, 0}, size: {width, height}}
      new_state = Reducer.process(scene.assigns.state, {:viewport_resize, new_frame})
      new_graph = Renderizer.render(Scenic.Graph.build(), scene, new_state)

      scene =
        scene
        |> assign(state: new_state, graph: new_graph)
        |> push_graph(new_graph)

      {:noreply, scene}
    end

    @impl Scenic.Scene
    def handle_input(input, context, scene) do
      UserInputHandler.handle_input(input, context, scene)
    end

    # Handle core state changes - re-fetch and re-render
    @impl GenServer
    def handle_info(:state_changed, scene) do
      core_state = API.get_state()
      new_state = Reducer.process(scene.assigns.state, {:core_state_changed, core_state})
      new_graph = Renderizer.render(Scenic.Graph.build(), scene, new_state)

      scene =
        scene
        |> assign(state: new_state, graph: new_graph)
        |> push_graph(new_graph)

      {:noreply, scene}
    end

    @impl GenServer
    def handle_info(_msg, scene) do
      {:noreply, scene}
    end
  end
  """)

  embed_template(:root_scene_state, """
  defmodule <%= @mod %>.GUI.Scenes.Root.State do
    @moduledoc \"\"\"
    Local state for the root scene.

    Contains UI-specific state (frame, viewport info) plus a reference
    to the core state. The core_state is the authoritative source of
    application data - we just cache it here for rendering.
    \"\"\"

    defstruct [
      frame: nil,
      core_state: nil,
      initialized: false
    ]

    def new(opts \\\\ []) do
      struct(__MODULE__, opts)
    end
  end
  """)

  embed_template(:root_scene_reducer, """
  defmodule <%= @mod %>.GUI.Scenes.Root.Reducer do
    @moduledoc \"\"\"
    Processes UI actions and returns new local state.
    \"\"\"

    alias <%= @mod %>.GUI.Scenes.Root.{State, Mutator}

    def process(%State{} = state, {:viewport_resize, new_frame}) do
      Mutator.set_frame(state, new_frame)
    end

    def process(%State{} = state, {:core_state_changed, core_state}) do
      Mutator.set_core_state(state, core_state)
    end

    def process(%State{} = state, _action) do
      state
    end
  end
  """)

  embed_template(:root_scene_mutator, """
  defmodule <%= @mod %>.GUI.Scenes.Root.Mutator do
    @moduledoc \"\"\"
    Pure functions for local UI state mutations.
    \"\"\"

    alias <%= @mod %>.GUI.Scenes.Root.State

    def set_frame(%State{} = state, frame) do
      %{state | frame: frame}
    end

    def set_core_state(%State{} = state, core_state) do
      %{state | core_state: core_state}
    end

    def mark_initialized(%State{} = state) do
      %{state | initialized: true}
    end
  end
  """)

  embed_template(:root_scene_renderizer, """
  defmodule <%= @mod %>.GUI.Scenes.Root.Renderizer do
    @moduledoc \"\"\"
    Builds the Scenic graph from state.

    This is a pure function - takes state, returns graph.
    No side effects, easy to test.
    \"\"\"

    import Scenic.Primitives

    alias <%= @mod %>.GUI.Scenes.Root.State

    @background_color {40, 40, 40}
    @text_color :white
    @box_size 100
    @box_gap 20

    # Map color atoms to RGB tuples
    @color_map %{
      red: {220, 60, 60},
      green: {60, 180, 60},
      blue: {60, 100, 220},
      yellow: {220, 200, 60},
      purple: {160, 60, 200},
      orange: {240, 140, 40},
      cyan: {60, 200, 200},
      magenta: {220, 60, 160}
    }

    @reload_button_color {80, 80, 85}

    def render(graph, _scene, %State{frame: frame, core_state: core_state}) do
      {width, height} = frame.size
      boxes = if core_state, do: core_state.boxes, else: [:red, :green, :blue, :yellow]
      last_keys = if core_state, do: core_state.last_keys, else: []

      graph
      |> rect({width, height}, fill: @background_color)
      |> text("<%= @mod %>",
        translate: {width / 2, 60},
        text_align: :center,
        fill: @text_color,
        font_size: 32
      )
      |> text("Click boxes to cycle colors | Type to see keys",
        translate: {width / 2, 100},
        text_align: :center,
        fill: @text_color,
        font_size: 16
      )
      |> render_color_boxes(boxes, {width, height})
      |> render_last_keys(last_keys, {width, height})
      |> render_reload_button(width)
    end

    defp render_reload_button(graph, width) do
      # Hot reload button in top-right corner (only useful in dev with iex -S mix)
      btn_width = 100
      btn_height = 32
      btn_x = width - btn_width - 10
      btn_y = 10

      graph
      |> rrect({btn_width, btn_height, 6},
        fill: @reload_button_color,
        translate: {btn_x, btn_y},
        id: :reload_button
      )
      |> text("↻ Reload",
        translate: {btn_x + btn_width / 2, btn_y + btn_height / 2 + 5},
        text_align: :center,
        fill: @text_color,
        font_size: 14,
        id: :reload_button_text
      )
    end

    @doc \"\"\"
    Returns reload button bounds for hit testing.
    \"\"\"
    def reload_button_bounds(width) do
      btn_width = 100
      btn_height = 32
      btn_x = width - btn_width - 10
      btn_y = 10
      %{x: btn_x, y: btn_y, width: btn_width, height: btn_height}
    end

    defp render_color_boxes(graph, boxes, {width, height}) do
      # Center the boxes horizontally
      total_width = 4 * @box_size + 3 * @box_gap
      start_x = (width - total_width) / 2
      start_y = height / 2 - @box_size / 2

      boxes
      |> Enum.with_index()
      |> Enum.reduce(graph, fn {color, index}, acc ->
        x = start_x + index * (@box_size + @box_gap)
        rgb = Map.get(@color_map, color, {128, 128, 128})

        acc
        |> rect({@box_size, @box_size},
          fill: rgb,
          stroke: {2, :white},
          translate: {x, start_y},
          id: {:box, index}
        )
        |> text(Atom.to_string(color),
          translate: {x + @box_size / 2, start_y + @box_size + 20},
          text_align: :center,
          fill: @text_color,
          font_size: 14
        )
      end)
    end

    defp render_last_keys(graph, keys, {width, height}) do
      keys_text = Enum.join(keys, "")
      display_text = if keys_text == "", do: "(type something...)", else: keys_text

      graph
      |> text("Last keys:",
        translate: {width / 2, height - 80},
        text_align: :center,
        fill: @text_color,
        font_size: 16
      )
      |> text(display_text,
        translate: {width / 2, height - 50},
        text_align: :center,
        fill: :cyan,
        font_size: 24
      )
    end

    # Public helper for hit testing - used by input handler
    def box_bounds do
      %{
        box_size: @box_size,
        box_gap: @box_gap
      }
    end
  end
  """)

  embed_template(:root_scene_user_input_handler, """
  defmodule <%= @mod %>.GUI.Scenes.Root.UserInputHandler do
    @moduledoc \"\"\"
    Routes user input to appropriate handlers.

    Captures input events, determines what was clicked,
    and calls the API to update state.
    \"\"\"

    alias <%= @mod %>.API
    alias <%= @mod %>.GUI.Scenes.Root.Renderizer

    @doc \"\"\"
    Handle user input events.
    \"\"\"
    # Handle mouse click - check what was clicked
    def handle_input({:cursor_button, {:btn_left, 1, _, {x, y}}}, _context, scene) do
      frame = scene.assigns.state.frame

      cond do
        # Check reload button first
        hit_test_reload_button(x, y, frame) ->
          API.hot_reload()
          {:noreply, scene}

        # Check color boxes
        (box_hit = hit_test_box(x, y, frame)) != :miss ->
          {:hit, index} = box_hit
          API.cycle_box_color(index)
          {:noreply, scene}

        # Nothing hit
        true ->
          {:noreply, scene}
      end
    end

    # Handle keyboard input - codepoint gives us the actual character typed
    def handle_input({:codepoint, {char, _mods}}, _context, scene) do
      API.add_key(char)
      {:noreply, scene}
    end

    # Catch-all for other input events
    def handle_input(_input, _context, scene) do
      {:noreply, scene}
    end

    # Check if click coordinates hit the reload button
    defp hit_test_reload_button(click_x, click_y, frame) do
      {width, _height} = frame.size
      %{x: btn_x, y: btn_y, width: btn_w, height: btn_h} = Renderizer.reload_button_bounds(width)

      click_x >= btn_x and click_x <= btn_x + btn_w and
      click_y >= btn_y and click_y <= btn_y + btn_h
    end

    # Check if click coordinates hit one of the boxes
    defp hit_test_box(click_x, click_y, frame) do
      %{box_size: box_size, box_gap: box_gap} = Renderizer.box_bounds()
      {width, height} = frame.size

      total_width = 4 * box_size + 3 * box_gap
      start_x = (width - total_width) / 2
      start_y = height / 2 - box_size / 2

      # Check each box
      Enum.find_value(0..3, :miss, fn index ->
        box_x = start_x + index * (box_size + box_gap)
        box_y = start_y

        if click_x >= box_x and click_x <= box_x + box_size and
           click_y >= box_y and click_y <= box_y + box_size do
          {:hit, index}
        else
          nil
        end
      end)
    end
  end
  """)

  embed_template(:pubsub, """
  defmodule <%= @mod %>.Utils.PubSub do
    @moduledoc \"\"\"
    PubSub system using Registry for efficient message broadcasting.
    \"\"\"

    @registry <%= @mod %>.Registry

    @doc \"\"\"
    Subscribe the current process to a topic.
    \"\"\"
    def subscribe(opts) do
      topic = Keyword.fetch!(opts, :topic)
      Registry.register(@registry, topic, [])
    end

    @doc \"\"\"
    Broadcast a message to all subscribers of a topic.
    \"\"\"
    def broadcast(opts) do
      topic = Keyword.fetch!(opts, :topic)
      msg = Keyword.fetch!(opts, :msg)

      Registry.dispatch(@registry, topic, fn entries ->
        for {pid, _} <- entries, do: send(pid, msg)
      end)
    end
  end
  """)

  embed_template(:test_helper, """
  ExUnit.start()
  """)

  embed_template(:spex_test_helper, """
  # Spex test helper - runs the same ExUnit.start() as unit tests
  ExUnit.start()
  """)

  embed_template(:hello_world_spex, """
  defmodule <%= @mod %>.HelloWorldSpex do
    @moduledoc \"\"\"
    Hello World spex - demonstrates the testing pattern.

    Spex are integration tests that verify end-to-end behavior.
    This spex tests the color box cycling functionality through the API,
    demonstrating the full flow: API → Core.Manager → Reducer → Mutator
    \"\"\"

    use ExUnit.Case

    alias <%= @mod %>.API

    describe "Color Box Cycling" do
      setup do
        # Ensure Manager is started (it should be in test environment)
        # Get initial state
        initial_state = API.get_state()
        {:ok, initial_state: initial_state}
      end

      test "cycling box 0 changes its color from red to green", %{initial_state: initial} do
        assert Enum.at(initial.boxes, 0) == :red

        # Call API to cycle the color
        {:ok, new_state} = API.cycle_box_color(0)

        assert Enum.at(new_state.boxes, 0) == :green
      end

      test "cycling same box multiple times cycles through colors" do
        # Cycle box 2 (starts as blue)
        {:ok, state1} = API.cycle_box_color(2)
        assert Enum.at(state1.boxes, 2) == :yellow

        {:ok, state2} = API.cycle_box_color(2)
        assert Enum.at(state2.boxes, 2) == :purple

        {:ok, state3} = API.cycle_box_color(2)
        assert Enum.at(state3.boxes, 2) == :orange
      end

      test "cycling different boxes independently" do
        {:ok, state1} = API.cycle_box_color(0)  # red -> green
        {:ok, state2} = API.cycle_box_color(3)  # yellow -> purple

        assert Enum.at(state2.boxes, 0) == :green
        assert Enum.at(state2.boxes, 3) == :purple
      end

      test "state is persisted in Core.Manager" do
        {:ok, _} = API.cycle_box_color(1)

        # Fetch state again - should reflect the change
        state = API.get_state()
        assert Enum.at(state.boxes, 1) == :blue  # was green, now blue
      end
    end

    describe "State Structure" do
      test "state has expected fields" do
        state = API.get_state()

        assert Map.has_key?(state, :initialized)
        assert Map.has_key?(state, :boxes)
        assert is_list(state.boxes)
      end

      test "boxes list has 4 elements" do
        state = API.get_state()
        assert length(state.boxes) == 4
      end
    end
  end
  """)

  embed_template(:test, """
  defmodule <%= @mod %>Test do
    use ExUnit.Case
    doctest <%= @mod %>

    alias <%= @mod %>.Core.{State, Reducer, Mutator}

    describe "Core.State" do
      test "new/0 creates default state with 4 color boxes" do
        state = State.new()
        assert state.initialized == false
        assert length(state.boxes) == 4
        assert state.boxes == [:red, :green, :blue, :yellow]
      end

      test "new/1 accepts options" do
        state = State.new(initialized: true)
        assert state.initialized == true
      end

      test "next_color/1 cycles through colors" do
        assert State.next_color(:red) == :green
        assert State.next_color(:green) == :blue
        assert State.next_color(:magenta) == :red  # wraps around
      end

      test "colors/0 returns list of available colors" do
        colors = State.colors()
        assert is_list(colors)
        assert :red in colors
        assert :blue in colors
      end
    end

    describe "Core.Reducer" do
      test "processes :initialize action" do
        state = State.new()
        new_state = Reducer.process(state, :initialize)
        assert new_state.initialized == true
      end

      test "processes {:cycle_box_color, index} action" do
        state = State.new()
        assert Enum.at(state.boxes, 0) == :red

        new_state = Reducer.process(state, {:cycle_box_color, 0})
        assert Enum.at(new_state.boxes, 0) == :green
      end

      test "returns state unchanged for unknown actions" do
        state = State.new()
        new_state = Reducer.process(state, :unknown_action)
        assert new_state == state
      end
    end

    describe "Core.Mutator" do
      test "mark_initialized sets initialized to true" do
        state = State.new()
        new_state = Mutator.mark_initialized(state)
        assert new_state.initialized == true
      end

      test "cycle_box_color/2 cycles color at index" do
        state = State.new()
        new_state = Mutator.cycle_box_color(state, 1)
        # Box 1 was :green, now should be :blue
        assert Enum.at(new_state.boxes, 1) == :blue
      end

      test "cycle_box_color/2 doesn't affect other boxes" do
        state = State.new()
        new_state = Mutator.cycle_box_color(state, 0)

        # Only box 0 changed
        assert Enum.at(new_state.boxes, 0) == :green
        assert Enum.at(new_state.boxes, 1) == :green
        assert Enum.at(new_state.boxes, 2) == :blue
        assert Enum.at(new_state.boxes, 3) == :yellow
      end
    end
  end
  """)

  embed_template(:renderizer_pattern, ~S"""
  # Scenic Renderizer Pattern

  This document explains the pattern for building renderizers that update Scenic graphs deterministically and efficiently.

  **IMPORTANT FOR AI AGENTS**: When developing GUI features for this application, you MUST follow this pattern. Always update existing graphs in-place rather than rebuilding from scratch.

  ## The Problem

  When state changes in a Scenic application, we need to update the graph to reflect the new state. A naive approach rebuilds the entire graph from scratch on every change:

  ```elixir
  # BAD: Rebuilding from scratch every time
  def handle_info(:state_changed, scene) do
    new_graph = Renderizer.render(Scenic.Graph.build(), state)  # Creates new graph!
    {:noreply, push_graph(scene, new_graph)}
  end
  ```

  This causes problems:
  - **Components respawn** - Each render creates new component instances
  - **Race conditions** - Rapid updates cause components to crash mid-initialization
  - **Lost state** - Component-local state (hover, focus) is lost on recreation
  - **Performance** - Unnecessary work recreating unchanged elements

  ## The Solution: Deterministic In-Place Updates

  The renderizer should take **any graph** (new or existing) and update it to match the desired state:

  ```elixir
  # GOOD: Update existing graph in place
  def handle_info(:state_changed, scene) do
    new_graph = Renderizer.render(scene.assigns.graph, state)  # Reuses existing graph!
    {:noreply, push_graph(scene, new_graph)}
  end
  ```

  ## Core Principles

  ### 1. Check Before Adding Components

  Components (child scenes) should only be added once. Use `Scenic.Graph.get/2` to check if a component exists:

  ```elixir
  defp render_toolbar(graph, state) do
    case Scenic.Graph.get(graph, :toolbar) do
      [] ->
        # Component doesn't exist yet - add it
        graph
        |> Toolbar.add_to_graph(%{frame: frame}, id: :toolbar)

      _existing ->
        # Component already exists - leave it alone
        graph
    end
  end
  ```

  ### 2. Modify Primitives In Place

  For simple primitives (rect, text, line), use `Graph.modify/3` to update properties without recreation:

  ```elixir
  defp update_cursor_position(graph, {x, y}) do
    graph
    |> Graph.modify(:cursor, fn primitive ->
      Scenic.Primitives.update_opts(primitive, translate: {x, y})
    end)
  end
  ```

  ### 3. Smart Diffing for Complex Updates

  When components need updating based on state changes, compare old and new state:

  ```elixir
  defp render_tab_bar(graph, old_state, new_state, frame) do
    needs_update = tabs_changed?(old_state, new_state)

    case {Scenic.Graph.get(graph, :tab_bar), needs_update} do
      {[], _} ->
        # First render - create it
        create_tab_bar(graph, new_state, frame)

      {_existing, false} ->
        # No changes - skip
        graph

      {_existing, true} ->
        # Changed - delete and recreate
        graph
        |> Scenic.Graph.delete(:tab_bar)
        |> create_tab_bar(new_state, frame)
    end
  end

  defp tabs_changed?(nil, _new), do: true
  defp tabs_changed?(old, new) do
    old.tabs != new.tabs or old.active_tab != new.active_tab
  end
  ```

  ### 4. Handle Dynamic Element Collections

  For lists of elements (like drawing strokes), use deterministic IDs and add/remove as needed:

  ```elixir
  defp render_elements(graph, elements) do
    # Get IDs of elements currently in graph
    existing_ids = get_existing_element_ids(graph)
    desired_ids = MapSet.new(elements, & &1.id)

    # Remove elements no longer in state
    graph = Enum.reduce(existing_ids, graph, fn id, g ->
      if id in desired_ids, do: g, else: Scenic.Graph.delete(g, {:element, id})
    end)

    # Add or update elements from state
    Enum.reduce(elements, graph, fn element, g ->
      case Scenic.Graph.get(g, {:element, element.id}) do
        [] -> add_element(g, element)      # New element
        _  -> update_element(g, element)   # Existing element
      end
    end)
  end
  ```

  ## Renderizer Function Signature

  A well-designed renderizer takes the existing graph and returns the updated graph:

  ```elixir
  defmodule MyApp.GUI.Scenes.Root.Renderizer do
    @doc ""\"
    Render/update the graph to match the given state.

    Works with both new graphs (Scenic.Graph.build()) and existing graphs.
    Components are only added once; subsequent calls update in place.
    ""\"
    def render(graph, state) do
      graph
      |> render_background(state)
      |> render_toolbar(state)
      |> render_canvas(state)
      |> render_elements(state)
    end
  end
  ```

  ## Scene Integration

  In your scene, always pass the existing graph:

  ```elixir
  defmodule MyApp.GUI.Scenes.Root do
    use Scenic.Scene

    def init(scene, _params, _opts) do
      state = State.new()

      # First render - start with empty graph
      graph = Renderizer.render(Scenic.Graph.build(), state)

      scene = scene
        |> assign(state: state, graph: graph)
        |> push_graph(graph)

      {:ok, scene}
    end

    def handle_info(:state_changed, scene) do
      new_state = fetch_new_state()

      # Update render - reuse existing graph
      new_graph = Renderizer.render(scene.assigns.graph, new_state)

      scene = scene
        |> assign(state: new_state, graph: new_graph)
        |> push_graph(new_graph)

      {:noreply, scene}
    end
  end
  ```

  ## Z-Order Considerations

  When components overlap, their creation order determines z-order (last added = on top). If you need to recreate a component that affects z-order, delete and recreate ALL overlapping components in the correct order:

  ```elixir
  defp recreate_with_z_order(graph, state) do
    graph
    |> Scenic.Graph.delete(:background_panel)
    |> Scenic.Graph.delete(:content_area)
    |> Scenic.Graph.delete(:floating_toolbar)
    # Recreate in correct z-order (bottom to top)
    |> create_background_panel(state)
    |> create_content_area(state)
    |> create_floating_toolbar(state)
  end
  ```

  ## Summary

  | Scenario | Pattern |
  |----------|---------|
  | Component (child scene) | Check with `Graph.get`, add only if `[]` |
  | Primitive property change | Use `Graph.modify` |
  | Primitive content change | Delete and recreate, or use `Graph.modify` |
  | Dynamic collection | Track IDs, add new, remove stale |
  | Z-order dependent | Delete all, recreate in order |

  The key insight: **the renderizer is a pure function that transforms any graph to match the desired state**. It should work identically whether given an empty graph or one with existing content.
  """)
end
