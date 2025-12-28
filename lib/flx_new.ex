defmodule FlxNew do
  @moduledoc """
  FlxNew provides Mix tasks for generating Flamelex-compatible Scenic applications.

  ## Installation

      mix archive.install hex flx_new

  ## Usage

      mix flx.new my_app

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
