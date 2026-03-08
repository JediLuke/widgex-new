# Flx New — Scenic App Generator

This repo generates Scenic applications using the Flamelex ecosystem patterns.

## Architecture Overview

Generated apps follow the **Fluxus** pattern — a unidirectional data flow architecture:

```
User Input → API → Core.Manager (GenServer) → Reducer → Mutator → PubSub broadcast
                                                                          ↓
                              push_graph ← render(state) ← Scene receives :state_changed
```

### Core/GUI separation

- **Core**: Business logic lives in `Core.Manager` (a GenServer). Survives GUI crashes.
- **GUI**: Thin presentation layer. Fetches state from API, renders it, captures input.
- **API**: Stable interface between Core and GUI. Also the public interface for IEx/tests.

### Key modules in generated apps

| Module | Purpose |
|--------|---------|
| `Core.State` | Immutable data struct for application state |
| `Core.Reducer` | Pattern-matches actions, delegates to Mutator |
| `Core.Mutator` | Pure functions: `state → state` (no side effects) |
| `Core.Manager` | GenServer holding canonical state |
| `API` | Public interface: `dispatch` + `broadcast` |
| `GUI.Scenes.Root` | Root scene: init, input handling, rendering |
| `Utils.PubSub` | Registry-based pub/sub for state change broadcasts |

## ScenicDiff — Automatic Graph Reconciliation

**Problem**: Scenic generates random names for components on every `Graph.build()`. When `push_graph` calls `manage_children`, it matches by name — random names mean ALL components restart on every render.

**Solution**: `scenic_diff` replaces random names with deterministic ones based on `{parent_path, module, key}`. Now `manage_children` correctly matches components across renders.

### How to use ScenicDiff

Replace `push_graph` with `ScenicDiff.push`:

```elixir
# BEFORE — every push restarts all child components:
scene = push_graph(scene, graph)

# AFTER — only truly changed components restart:
scene = ScenicDiff.push(scene, graph)
```

### Pure render pattern

With ScenicDiff, write a pure function from state to graph:

```elixir
defp render(state) do
  Graph.build()
  |> text("Hello #{state.name}")
  |> MyComponent.add_to_graph(state.data, id: :my_comp)
end

# In any handler:
graph = render(new_state)
scene = ScenicDiff.push(scene, graph)
```

### Keys for dynamic lists

Use `:key` when rendering lists where items can be added, removed, or reordered:

```elixir
Enum.reduce(items, graph, fn item, g ->
  TodoItem.add_to_graph(g, item.data,
    key: {:todo, item.id},        # ScenicDiff identity (survives reorder)
    id: {:todo_item, item.id}     # Scenic event routing
  )
end)
```

**Without keys**: positional matching. Inserting at the start restarts all subsequent items.
**With keys**: identity matching. Reorder/insert/delete works correctly.

### Key vs Id

- **`:key`** — consumed by ScenicDiff. Determines component identity across renders. Stripped before reaching Scenic.
- **`:id`** — consumed by Scenic. Used for event routing. Preserved as-is.

### Keyed groups

Groups can have keys too. A keyed group's children keep stable names even if the group moves:

```elixir
group(fn g ->
  Header.add_to_graph(g, data)
end, key: :header_panel)
```

## Function Components vs Process Components

### The default: Function Components

Most UI elements should be **function components** — a module with an `add_to_graph/3` function that adds primitives directly to the parent's graph. No GenServer, no process overhead. The parent scene owns all state and handles all input.

```elixir
defmodule MyApp.GUI.Components.Checkbox do
  import Scenic.Primitives

  def add_to_graph(graph, %{checked: checked, label: label}, opts \\ []) do
    graph
    |> group(fn g ->
      g
      |> rrect({20, 20, 3},
        fill: if(checked, do: {80, 140, 220}, else: {70, 70, 75}),
        id: opts[:id],
        input: :cursor_button
      )
      |> text(label, translate: {28, 16}, fill: :white, font_size: 14)
    end, opts)
  end
end
```

Usage in a scene's render function:

```elixir
defp render(state) do
  Graph.build()
  |> Checkbox.add_to_graph(%{checked: state.agreed, label: "I agree"},
    id: :agree_checkbox,
    translate: {40, 100}
  )
end
```

Input is handled in the parent scene:

```elixir
def handle_input({:cursor_button, {:btn_left, 1, _, _}}, :agree_checkbox, scene) do
  # toggle the checkbox state
  {:noreply, scene}
end
```

### When to use Process Components (`use Scenic.Component`)

Reserve process components for things that genuinely need their own lifecycle:

- **Text input** with cursor, selection, blinking caret
- **Animations** that tick independently
- **Async loading** (spinners that animate while fetching data)
- **Complex drag-and-drop** with internal tracking state
- **Third-party widgets** that encapsulate complex behavior

If you're not sure, **start with a function component**. You can always promote to a process component later if needed.

### Key differences

| | Function Component | Process Component |
|---|---|---|
| What it is | A module with `add_to_graph/3` | A GenServer (`use Scenic.Component`) |
| State | Lives in parent scene assigns | Has its own assigns |
| Input | Routed to parent via `:id` | Handled in own `handle_input` |
| Process cost | Zero (just primitives) | One GenServer per instance |
| Use ScenicDiff `:key`? | No (not a Component primitive) | Yes (stabilizes process identity) |

## GUI Development Principles

### Treat it like a SPA

A Scenic app is a **self-contained frontend application**. Design accordingly:

1. **Local UI state stays local.** Input buffers, hover states, scroll positions, animations — these live in scene assigns, NOT in Core. If the backend becomes slow, typing and scrolling must still work.

2. **Never block the render loop on backend calls.** If `API.get_state()` might be slow, cache the last-known state and update async. The GUI should always be responsive.

3. **Prefer function components.** Most UI elements don't need their own process. Use function components (plain modules with `add_to_graph/3`) by default. Only use `Scenic.Component` (process components) when you need independent state, animations, or async behavior. When you do use process components, use ScenicDiff to avoid unnecessary restarts.

4. **Batch state updates.** Multiple rapid changes should ideally coalesce into one re-render, not trigger N separate `push_graph` calls.

### Common performance pitfalls

| Problem | Cause | Fix |
|---------|-------|-----|
| UI freezes when backend is busy | Synchronous `API.get_state()` in render | Cache state, update async |
| Components flash/flicker | Components restarting on every render | Use ScenicDiff |
| Lag when typing | Re-rendering entire graph per keystroke | Keep input buffer in local assigns |
| Slow scrolling | Rebuilding entire list on scroll | Only render visible items |
| Components lose hover/focus state | Process killed and restarted | Use ScenicDiff + `:key` |

### Input handling

Scenic has two input delivery mechanisms. **Do not mix them for the same input type** or events will be delivered twice.

**`request_input/2`** — delivers ALL events of that type to the scene, regardless of what's under the cursor. Use for non-positional input (keyboard, viewport resize).

**`input:` on primitives** — delivers events only when the cursor is over that primitive, with the primitive's `:id` as the context. Use for clicks, hover, and any positional interaction.

```elixir
def init(scene, _params, _opts) do
  # Only request non-positional input types
  request_input(scene, [:key, :codepoint, :viewport])
  {:ok, scene}
end
```

For clickable elements, add `input: :cursor_button` and an `:id` to the primitive:

```elixir
|> rrect({100, 40, 6},
  fill: :blue,
  id: :my_button,
  input: :cursor_button
)
```

Then handle in the scene with the `:id` as the second argument:

```elixir
def handle_input({:cursor_button, {:btn_left, 1, _, _}}, :my_button, scene) do
  # button was clicked (action 1 = press)
  {:noreply, scene}
end
```

**WARNING:** If you use both `request_input(scene, [:cursor_button])` AND `input: :cursor_button` on primitives, every click will be delivered **twice** — once from hit-testing and once from the request. For toggles, this means the action fires and immediately reverses itself.

### Component update lifecycle

When ScenicDiff keeps a component alive across renders, Scenic sends it:

```elixir
{:_update_, new_params, new_opts}
```

Handle this in your component to update its local state and re-render:

```elixir
@impl GenServer
def handle_info({:_update_, new_data, _opts}, scene) do
  graph = render_graph(new_data)
  scene = scene |> assign(data: new_data) |> push_graph(graph)
  {:noreply, scene}
end
```

## Project Structure (generated apps)

```
lib/
├── app.ex                     # Application entry (dual-mode startup)
├── assets.ex                  # Static asset management
├── api/                       # Public API layer
├── core/
│   ├── exec/                  # GenServer processes
│   │   ├── core_supervisor.ex
│   │   └── core_manager.ex
│   └── core_proc/             # Pure logic (no processes)
│       ├── core_state.ex
│       ├── core_reducer.ex
│       └── core_mutator.ex
├── gui/
│   ├── scenes/
│   │   └── root/
│   │       └── root_scene.ex  # Main scene
│   └── components/            # Reusable components
└── utils/
    └── pubsub.ex              # PubSub via Registry
```

## Dependencies

```elixir
{:scenic, "~> 0.12"},
{:scenic_driver_local, "~> 0.12"},
{:scenic_diff, path: "../scenic_diff"},   # Graph reconciliation
```

## Font setup (Scenic 0.12)

Scenic 0.12 requires fonts in your app's `assets/fonts/` directory. Copy from scenic:

```bash
cp path/to/scenic/assets/fonts/roboto*.ttf assets/fonts/
```

If using a path dependency for scenic (not hex), the automatic font resolution via `{:scenic, "assets"}` won't work because path deps don't appear in `deps/`.

## Testing

- **Unit tests** (`test/`): Test pure logic — State, Reducer, Mutator
- **Integration specs** (`spex/`): Test through the API layer
- Set `config :my_app, :start_as_embedded, true` in `config/test.exs` to skip starting Scenic viewport in tests
