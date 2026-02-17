# widgex_new

A Mix archive generator for scaffolding [Scenic](https://hexdocs.pm/scenic) applications that follow Widgex patterns from the Flamelex ecosystem.

Generated apps come with:

- **Fluxus state management** - state/reducer/mutator pattern for predictable state flow
- **Renderizer pattern** - deterministic Scenic graph building from state (docs included)
- **Auto-recompile & hot reload** - scenes reload automatically on file save in dev
- **Dual-mode startup** - run standalone or embedded inside Flamelex
- **Core/GUI separation** - business logic in Core (survives GUI crashes), thin GUI layer
- **PubSub event system** - Registry-based pub/sub for decoupled communication
- **API layer** - stable public interface for programmatic access
- **Component generator** - `mix widgex.gen.component` scaffolds new components with the full pattern
- **Tests & specs** - unit tests for pure logic, integration specs for end-to-end flows

## Installation

```bash
# From source
cd widgex_new
mix compile && mix archive.build && mix archive.install

# Eventually from Hex
mix archive.install hex widgex_new
```

## Usage

```bash
# Create a new app
mix widgex.new my_app

# With explicit names
mix widgex.new my_app --app my_app --module MyApp

# Inside a generated app, scaffold a new component
mix widgex.gen.component ColorPicker
```

## Generated Structure

```
my_app/
├── config/              # Scenic viewport config, per-env settings
├── lib/
│   ├── app.ex           # Dual-mode startup (standalone or embedded)
│   ├── api/             # Public API layer
│   ├── core/            # Business logic
│   │   ├── exec/        # GenServer processes (Manager, Supervisor)
│   │   └── core_proc/   # Pure logic (State, Reducer, Mutator)
│   ├── gui/             # Scenic GUI
│   │   ├── scenes/      # Scenes with renderizer + input handler
│   │   └── components/  # Reusable components
│   └── utils/           # PubSub, helpers
├── spex/                # Integration specs
└── test/                # Unit tests
```

## Data Flow

```
User Input → UserInputHandler → API → Core.Manager → Reducer → Mutator
                                                         ↓
                              push_graph ← Renderizer ← PubSub broadcast
```

## Auto-Reload in Dev

Generated apps include hot reload out of the box. When running with `iex -S mix`:

- File changes trigger automatic recompilation via `exsync`
- Scenic scenes reload automatically via `scenic_live_reload`
- A reload button in the UI provides manual trigger
- `MyApp.API.hot_reload()` available from IEx

## Part of the Flamelex Ecosystem

`widgex_new` generates apps compatible with [Flamelex](https://github.com/JediLuke/flamelex), a programmable desktop environment built on Scenic. Generated apps can run standalone or be embedded into Flamelex by setting:

```elixir
config :my_app, :start_as_embedded, true
```

## License

MIT - see [LICENSE](LICENSE)
