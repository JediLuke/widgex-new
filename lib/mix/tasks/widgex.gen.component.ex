defmodule Mix.Tasks.Widgex.Gen.Component do
  @shortdoc "Generates a new component in an existing widgex application"

  @moduledoc """
  Generates a new Scenic component with the Fluxus pattern.

  ## Usage

      mix widgex.gen.component ComponentName

  ## Arguments

    * `ComponentName` - CamelCase name for the component (e.g., ColorPicker)

  ## Generated Structure

  Creates the following files:

      lib/gui/components/color_picker/
      ├── color_picker.ex           # Main Scenic.Component
      ├── color_picker_state.ex     # Component state struct
      ├── color_picker_reducer.ex   # Input handling
      ├── color_picker_mutator.ex   # State transforms
      └── color_picker_renderizer.ex # Graph building

      spex/components/
      └── color_picker_spex.exs     # Component tests

  ## Example

      $ mix widgex.gen.component ColorPicker

  This will generate a ColorPicker component at:

      lib/gui/components/color_picker/

  """

  use Mix.Task
  import Mix.Generator

  @impl Mix.Task
  def run(argv) do
    case argv do
      [] ->
        Mix.raise("Expected component name. Usage: mix widgex.gen.component ComponentName")

      [component_name | _] ->
        with {:ok, app, mod} <- detect_widgex_app(),
             {:ok, snake_name} <- validate_component_name(component_name) do
          generate_component(app, mod, component_name, snake_name)
        else
          {:error, reason} ->
            Mix.raise(reason)
        end
    end
  end

  # Detect the current widgex app by reading mix.exs
  defp detect_widgex_app do
    mix_file = Path.join(File.cwd!(), "mix.exs")

    unless File.exists?(mix_file) do
      {:error, "Not in a Mix project directory (no mix.exs found)"}
    else
      # Check for widgex app structure
      gui_dir = Path.join([File.cwd!(), "lib", "gui"])

      unless File.exists?(gui_dir) do
        {:error, "Not a widgex application (no lib/gui directory found)"}
      else
        # Extract app name from mix.exs
        content = File.read!(mix_file)

        case Regex.run(~r/app:\s*:(\w+)/, content) do
          [_, app] ->
            mod = Macro.camelize(app)
            {:ok, app, mod}

          nil ->
            {:error, "Could not detect app name from mix.exs"}
        end
      end
    end
  end

  defp validate_component_name(name) do
    # Convert to snake_case for file names
    snake_name =
      name
      |> Macro.underscore()
      |> String.replace(~r/[^a-z0-9_]/, "_")

    cond do
      String.length(snake_name) == 0 ->
        {:error, "Component name cannot be empty"}

      String.match?(snake_name, ~r/^[0-9]/) ->
        {:error, "Component name cannot start with a number"}

      String.contains?(snake_name, "__") ->
        {:error, "Component name cannot contain consecutive underscores"}

      true ->
        {:ok, snake_name}
    end
  end

  defp generate_component(app, mod, _component_name, snake_name) do
    component_mod = Macro.camelize(snake_name)
    component_dir = Path.join([File.cwd!(), "lib", "gui", "components", snake_name])
    spex_dir = Path.join([File.cwd!(), "spex", "components"])

    # Check if component already exists
    if File.exists?(component_dir) do
      Mix.raise("Component directory already exists: #{component_dir}")
    end

    assigns = [
      app: app,
      mod: mod,
      component_mod: component_mod,
      snake_name: snake_name
    ]

    # Create directories
    create_directory(component_dir)
    create_directory(spex_dir)

    # Create component files
    create_file(
      Path.join(component_dir, "#{snake_name}.ex"),
      component_template(assigns)
    )

    create_file(
      Path.join(component_dir, "#{snake_name}_state.ex"),
      state_template(assigns)
    )

    create_file(
      Path.join(component_dir, "#{snake_name}_reducer.ex"),
      reducer_template(assigns)
    )

    create_file(
      Path.join(component_dir, "#{snake_name}_mutator.ex"),
      mutator_template(assigns)
    )

    create_file(
      Path.join(component_dir, "#{snake_name}_renderizer.ex"),
      renderizer_template(assigns)
    )

    # Create spex file
    create_file(
      Path.join(spex_dir, "#{snake_name}_spex.exs"),
      spex_template(assigns)
    )

    print_success_message(component_mod, snake_name)
  end

  defp print_success_message(component_mod, snake_name) do
    Mix.shell().info("""

    Component #{component_mod} created!

    Files generated:
      * lib/gui/components/#{snake_name}/#{snake_name}.ex
      * lib/gui/components/#{snake_name}/#{snake_name}_state.ex
      * lib/gui/components/#{snake_name}/#{snake_name}_reducer.ex
      * lib/gui/components/#{snake_name}/#{snake_name}_mutator.ex
      * lib/gui/components/#{snake_name}/#{snake_name}_renderizer.ex
      * spex/components/#{snake_name}_spex.exs

    Usage in a scene:

        alias YourApp.GUI.Components.#{component_mod}

        graph
        |> #{component_mod}.add_to_graph(
          %{frame: %{pin: {100, 100}, size: {200, 100}}},
          id: :my_#{snake_name}
        )

    Run tests:

        mix test spex/components/#{snake_name}_spex.exs

    """)
  end

  # ============================================================================
  # Templates
  # ============================================================================

  embed_template(:component, """
  defmodule <%= @mod %>.GUI.Components.<%= @component_mod %> do
    @moduledoc \"\"\"
    A <%= @component_mod %> component.

    ## Usage

        graph
        |> <%= @mod %>.GUI.Components.<%= @component_mod %>.add_to_graph(
          %{frame: %{pin: {100, 100}, size: {200, 100}}},
          id: :my_<%= @snake_name %>
        )

    ## Events

    Sends to parent:
    - `{:<%= @snake_name %>_clicked, component_id}` - When clicked
    \"\"\"

    use Scenic.Component, has_children: false
    require Logger

    alias <%= @mod %>.GUI.Components.<%= @component_mod %>.{State, Reducer, Renderizer}
    alias Scenic.Graph

    @impl Scenic.Component
    def validate(%{frame: %{pin: _, size: _}} = data) do
      {:ok, data}
    end

    def validate(_) do
      {:error, "<%= @component_mod %> requires a map with :frame (containing :pin and :size)"}
    end

    @impl Scenic.Scene
    def init(scene, data, _opts) do
      state = State.new(data)
      graph = Renderizer.render(Graph.build(), state)

      scene =
        scene
        |> assign(state: state, graph: graph)
        |> push_graph(graph)

      # Request input events
      request_input(scene, [:cursor_pos, :cursor_button])

      Logger.debug("<%= @component_mod %> initialized")

      {:ok, scene}
    end

    @impl Scenic.Scene
    def handle_input(input, _context, scene) do
      state = scene.assigns.state

      case Reducer.process_input(state, input) do
        {:noop, ^state} ->
          # State unchanged
          {:noreply, scene}

        {:noop, new_state} ->
          # State changed, re-render
          update_scene(scene, new_state)

        {:event, event_data, new_state} ->
          # Send event to parent and update
          send_parent_event(scene, event_data)
          update_scene(scene, new_state)
      end
    end

    defp update_scene(scene, new_state) do
      graph = Renderizer.render(Graph.build(), new_state)
      scene = assign(scene, state: new_state, graph: graph) |> push_graph(graph)
      {:noreply, scene}
    end
  end
  """)

  embed_template(:state, """
  defmodule <%= @mod %>.GUI.Components.<%= @component_mod %>.State do
    @moduledoc \"\"\"
    State for <%= @component_mod %> component.

    Contains the data structure and pure query functions.
    \"\"\"

    defstruct [
      :frame,
      hovered: false,
      active: false
    ]

    @doc \"\"\"
    Create a new state from initialization data.
    \"\"\"
    def new(%{frame: frame}) do
      %__MODULE__{
        frame: frame,
        hovered: false,
        active: false
      }
    end

    @doc \"\"\"
    Check if a point is inside the component bounds.
    \"\"\"
    def point_inside?(%__MODULE__{frame: frame}, {px, py}) do
      {x, y} = frame.pin
      {w, h} = frame.size
      px >= x and px <= x + w and py >= y and py <= y + h
    end

    @doc \"\"\"
    Get the component bounds.
    \"\"\"
    def get_bounds(%__MODULE__{frame: frame}) do
      {x, y} = frame.pin
      {w, h} = frame.size
      %{left: x, top: y, width: w, height: h}
    end
  end
  """)

  embed_template(:reducer, """
  defmodule <%= @mod %>.GUI.Components.<%= @component_mod %>.Reducer do
    @moduledoc \"\"\"
    Input handling for <%= @component_mod %>.

    Processes user input and returns state transitions.
    All functions are pure - no side effects.
    \"\"\"

    alias <%= @mod %>.GUI.Components.<%= @component_mod %>.{State, Mutator}

    @doc \"\"\"
    Process user input.

    Returns:
    - `{:noop, state}` - State may have changed, no external event
    - `{:event, event_data, state}` - Send event to parent + new state
    \"\"\"
    def process_input(%State{} = state, {:cursor_pos, coords}) do
      handle_hover(state, coords)
    end

    def process_input(%State{} = state, {:cursor_button, {:btn_left, 1, _, coords}}) do
      handle_click(state, coords)
    end

    def process_input(state, _input) do
      {:noop, state}
    end

    defp handle_hover(state, coords) do
      should_hover = State.point_inside?(state, coords)

      if state.hovered != should_hover do
        {:noop, Mutator.set_hovered(state, should_hover)}
      else
        {:noop, state}
      end
    end

    defp handle_click(state, coords) do
      if State.point_inside?(state, coords) do
        new_state = Mutator.toggle_active(state)
        event_data = {:<%= @snake_name %>_clicked, new_state.active}
        {:event, event_data, new_state}
      else
        {:noop, state}
      end
    end
  end
  """)

  embed_template(:mutator, """
  defmodule <%= @mod %>.GUI.Components.<%= @component_mod %>.Mutator do
    @moduledoc \"\"\"
    Pure state mutations for <%= @component_mod %>.

    All functions take state and return new state.
    No side effects.
    \"\"\"

    alias <%= @mod %>.GUI.Components.<%= @component_mod %>.State

    @doc \"\"\"
    Set the hovered state.
    \"\"\"
    def set_hovered(%State{} = state, hovered) when is_boolean(hovered) do
      %{state | hovered: hovered}
    end

    @doc \"\"\"
    Toggle the active state.
    \"\"\"
    def toggle_active(%State{} = state) do
      %{state | active: !state.active}
    end

    @doc \"\"\"
    Set the active state.
    \"\"\"
    def set_active(%State{} = state, active) when is_boolean(active) do
      %{state | active: active}
    end
  end
  """)

  embed_template(:renderizer, """
  defmodule <%= @mod %>.GUI.Components.<%= @component_mod %>.Renderizer do
    @moduledoc \"\"\"
    Rendering for <%= @component_mod %>.

    Builds the Scenic graph from state.
    Pure function - takes state, returns graph.
    \"\"\"

    import Scenic.Primitives

    alias <%= @mod %>.GUI.Components.<%= @component_mod %>.State

    @default_color :cornflower_blue
    @active_color :dark_sea_green
    @hover_border_color :light_sky_blue
    @border_color :gray
    @text_color :white
    @border_width 2

    @doc \"\"\"
    Render the component graph from state.
    \"\"\"
    def render(graph, %State{} = state) do
      graph
      |> render_background(state)
      |> render_border(state)
      |> render_label(state)
      |> render_status(state)
    end

    defp render_background(graph, %State{frame: frame, active: active}) do
      {x, y} = frame.pin
      {w, h} = frame.size
      fill_color = if active, do: @active_color, else: @default_color

      graph
      |> rect({w, h},
        id: :<%= @snake_name %>_background,
        fill: fill_color,
        translate: {x, y}
      )
    end

    defp render_border(graph, %State{frame: frame, hovered: hovered}) do
      {x, y} = frame.pin
      {w, h} = frame.size
      stroke_color = if hovered, do: @hover_border_color, else: @border_color

      graph
      |> rect({w, h},
        id: :<%= @snake_name %>_border,
        stroke: {@border_width, stroke_color},
        translate: {x, y}
      )
    end

    defp render_label(graph, %State{frame: frame}) do
      {x, y} = frame.pin
      {w, _h} = frame.size

      graph
      |> text("<%= @component_mod %>",
        id: :<%= @snake_name %>_label,
        translate: {x + w / 2, y + 30},
        fill: @text_color,
        font_size: 20,
        text_align: :center
      )
    end

    defp render_status(graph, %State{frame: frame, active: active}) do
      {x, y} = frame.pin
      {w, h} = frame.size
      status_text = if active, do: "Active (click to toggle)", else: "Click to activate"

      graph
      |> text(status_text,
        id: :<%= @snake_name %>_status,
        translate: {x + w / 2, y + h - 15},
        fill: @text_color,
        font_size: 14,
        text_align: :center
      )
    end
  end
  """)

  embed_template(:spex, """
  defmodule <%= @mod %>.Components.<%= @component_mod %>Spex do
    @moduledoc \"\"\"
    Spex tests for <%= @component_mod %> component.

    Tests the component's state management and rendering.
    \"\"\"

    use ExUnit.Case

    alias <%= @mod %>.GUI.Components.<%= @component_mod %>.{State, Reducer, Mutator}

    describe "State" do
      test "new/1 creates state from frame data" do
        frame = %{pin: {100, 100}, size: {200, 100}}
        state = State.new(%{frame: frame})

        assert state.frame == frame
        assert state.hovered == false
        assert state.active == false
      end

      test "point_inside?/2 detects hits" do
        frame = %{pin: {100, 100}, size: {200, 100}}
        state = State.new(%{frame: frame})

        # Inside
        assert State.point_inside?(state, {150, 150}) == true
        assert State.point_inside?(state, {100, 100}) == true
        assert State.point_inside?(state, {300, 200}) == true

        # Outside
        assert State.point_inside?(state, {50, 50}) == false
        assert State.point_inside?(state, {350, 150}) == false
      end
    end

    describe "Mutator" do
      test "set_hovered/2 updates hover state" do
        state = State.new(%{frame: %{pin: {0, 0}, size: {100, 100}}})

        new_state = Mutator.set_hovered(state, true)
        assert new_state.hovered == true

        new_state = Mutator.set_hovered(new_state, false)
        assert new_state.hovered == false
      end

      test "toggle_active/1 toggles active state" do
        state = State.new(%{frame: %{pin: {0, 0}, size: {100, 100}}})
        assert state.active == false

        state = Mutator.toggle_active(state)
        assert state.active == true

        state = Mutator.toggle_active(state)
        assert state.active == false
      end
    end

    describe "Reducer" do
      test "process_input handles hover enter" do
        frame = %{pin: {100, 100}, size: {200, 100}}
        state = State.new(%{frame: frame})

        {:noop, new_state} = Reducer.process_input(state, {:cursor_pos, {150, 150}})
        assert new_state.hovered == true
      end

      test "process_input handles hover exit" do
        frame = %{pin: {100, 100}, size: {200, 100}}
        state = %{State.new(%{frame: frame}) | hovered: true}

        {:noop, new_state} = Reducer.process_input(state, {:cursor_pos, {50, 50}})
        assert new_state.hovered == false
      end

      test "process_input handles click inside" do
        frame = %{pin: {100, 100}, size: {200, 100}}
        state = State.new(%{frame: frame})

        {:event, {:<%= @snake_name %>_clicked, true}, new_state} =
          Reducer.process_input(state, {:cursor_button, {:btn_left, 1, [], {150, 150}}})

        assert new_state.active == true
      end

      test "process_input ignores click outside" do
        frame = %{pin: {100, 100}, size: {200, 100}}
        state = State.new(%{frame: frame})

        {:noop, ^state} =
          Reducer.process_input(state, {:cursor_button, {:btn_left, 1, [], {50, 50}}})
      end
    end
  end
  """)
end
