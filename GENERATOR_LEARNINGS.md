# WidgexNew Generator Learnings

This document captures lessons learned from developing and testing the `widgex_new` generator through the creation of the Glyphex demo app.

## What Is WidgexNew?

`widgex_new` is a Mix archive that generates Flamelex-compatible Scenic applications. It's installed globally and invoked via:

```bash
mix widgex.new my_app --app my_app --module MyApp
```

The generator creates a complete, runnable Scenic application with:
- Fluxus-style state management (state/reducer/mutator pattern)
- Dual-mode startup (standalone or embedded in Flamelex)
- Interactive demo (color boxes + keyboard display)
- Core/GUI separation
- PubSub event system
- API layer
- Tests and specs

## Key Architectural Decisions

### 1. Core/GUI Separation

```
lib/
├── api/           # Stable public interface
├── core/          # Business logic (survives GUI crashes)
│   ├── exec/      # GenServer processes
│   └── core_proc/ # Pure logic (state/reducer/mutator)
└── gui/           # Thin presentation layer
    ├── scenes/
    └── components/
```

**Why this matters:**
- GUI can crash and restart without losing state
- State lives in `Core.Manager` (a GenServer)
- GUI just renders state and captures input
- Ready to embed in Flamelex (Flamelex manages viewport, app provides scenes)

### 2. Data Flow Pattern

```
User Input (click/key)
    ↓
GUI.UserInputHandler captures event
    ↓
API.some_action() called
    ↓
Core.Manager.dispatch({:action, data})
    ↓
Core.Reducer pattern matches → Core.Mutator transforms
    ↓
PubSub.broadcast(:state_changed)
    ↓
GUI receives :state_changed message
    ↓
GUI fetches new state from API.get_state()
    ↓
Renderizer builds new graph
    ↓
push_graph(new_graph)
```

### 3. Dual-Mode Startup

```elixir
# In App.start/2
defp gui_children do
  if start_as_embedded?() do
    []  # Flamelex manages Scenic
  else
    [{Scenic, [scenic_config()]}]  # Standalone mode
  end
end
```

Config toggle: `config :my_app, :start_as_embedded, true`

## Critical Scenic Lessons

### Input Must Be Explicitly Requested

**This was the biggest gotcha.** Without calling `request_input/2`, the scene receives NO input events:

```elixir
def init(scene, _params, _opts) do
  # ... setup ...

  # CRITICAL: Must call this to receive input!
  request_input(scene, [:cursor_button, :cursor_pos, :key, :codepoint, :viewport])

  {:ok, scene}
end
```

### Window Close Behavior

The `on_close` driver option controls what happens when clicking the window X button:

```elixir
drivers: [
  [
    module: Scenic.Driver.Local,
    name: :my_app_driver,
    on_close: :stop_system,  # Cleanly stops the app
    window: [title: "MyApp", resizeable: true]
  ]
]
```

Valid options: `:restart`, `:stop_driver`, `:stop_viewport`, `:stop_system`, `:halt_system`

### handle_info Needs @impl GenServer

Scenic.Scene is built on GenServer, but `handle_info` isn't a Scenic callback:

```elixir
@impl GenServer  # Not @impl Scenic.Scene!
def handle_info(:state_changed, scene) do
  # ...
end
```

## Generator Template Tips

### EEx Escaping in Heredocs

When generating config files that use `#{Mix.env()}`, escape to prevent compile-time evaluation:

```elixir
# In template:
import_config "\#{Mix.env()}.exs"
# NOT: import_config "#{Mix.env()}.exs"  # Would evaluate when building generator!
```

### Module Attribute Interpolation

Use `<%= @mod %>` for module names, `<%= @app %>` for atom/app names:

```elixir
defmodule <%= @mod %>.Core.State do  # MyApp.Core.State
  # ...
end

config :<%= @app %>, :viewport  # config :my_app, :viewport
```

## What the Demo App Demonstrates

The generated app includes a working demo that proves the architecture:

1. **Color Boxes** - Click to cycle through 8 colors
   - Tests: mouse input, hit testing, state mutation, re-render

2. **Keyboard Display** - Shows last 10 characters typed
   - Tests: keyboard input, list mutation, text rendering

3. **Window Close** - X button cleanly stops the app
   - Tests: driver configuration

## Testing Strategy

### Unit Tests (test/)
Test pure logic in isolation:
- `Core.State` - struct creation, helper functions
- `Core.Reducer` - action handling
- `Core.Mutator` - state transformations

### Integration Specs (spec/)
Test the full flow through the API:
- API calls modify state correctly
- State changes persist in Manager
- Multiple operations work together

Run all: `mix test`

## Port Allocation (for Development)

When running multiple Flamelex ecosystem apps simultaneously:

| App | scenic_mcp Port | TideWave Port |
|-----|-----------------|---------------|
| Flamelex | 9999 | - |
| QuillEx | 9997 | 4101 |
| scenic-widget-contrib | 9996 | 4102 |
| New flx apps | 9990 | 4100 |

## Next Steps: Embedding in Flamelex

To embed a generated app in Flamelex:

1. Set config: `config :my_app, :start_as_embedded, true`
2. Add app to Flamelex's supervision tree
3. Create a wrapper component in Flamelex that hosts the app's root scene
4. Wire up RadixState integration (if needed)

## Apps Being Developed with WidgexNew

1. **Glyphex** - Whiteboard/sketching app (test case for generator)
2. **Merlinex** - Combined Memelex+Quickwilver UI (next test case)

## Regenerating an App

If you update the generator templates:

```bash
# Rebuild generator
cd widgex_new
mix compile && mix archive.build && mix archive.install --force

# Regenerate app (backup custom files first!)
cd ..
cp my_app/VISION.md /tmp/  # etc.
rm -rf my_app
mix widgex.new my_app --app my_app --module MyApp
cd my_app
cp /tmp/VISION.md .  # restore custom files
mix deps.get
mix test
mix scenic.run
```

## File Reference

Key generator files:
- `widgex_new/lib/mix/tasks/widgex.new.ex` - Main generator with all templates
- `widgex_new/lib/widgex_new/common.ex` - Shared utilities and validations

Key generated files:
- `lib/app.ex` - Application entry with dual-mode startup
- `lib/core/exec/core_manager.ex` - GenServer holding canonical state
- `lib/gui/scenes/root/root_scene.ex` - Main scene with input/render
- `config/config.exs` - Scenic viewport and driver config
