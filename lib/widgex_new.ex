defmodule WidgexNew do
  @moduledoc """
  WidgexNew provides Mix tasks for generating Scenic applications using Widgex patterns.

  ## Installation

      mix archive.install hex widgex_new

  ## Usage

      mix widgex.new my_app

  This generates a new Scenic application with:
  - Fluxus-style state management (state/reducer/mutator pattern)
  - Dual-mode startup (standalone or embedded in Flamelex)
  - Widgex layout system integration
  - PubSub event system
  - API layer skeleton
  """

  @version Mix.Project.config()[:version]

  def version, do: @version
end
