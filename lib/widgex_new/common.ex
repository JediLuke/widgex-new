defmodule WidgexNew.Common do
  @moduledoc """
  Shared utilities for widgex_new generators.
  """

  @scenic_version "0.11"
  @elixir_version "1.14"

  def scenic_version, do: @scenic_version
  def elixir_version, do: @elixir_version

  @doc """
  Validates the Elixir version meets minimum requirements.
  """
  def elixir_version_check! do
    unless Version.match?(System.version(), ">= #{@elixir_version}.0") do
      Mix.raise("""
      widgex.new requires Elixir #{@elixir_version} or later.
      You have #{System.version()}.
      """)
    end
  end

  @doc """
  Validates the application name.
  """
  def check_application_name!(name, inferred?) do
    unless name =~ ~r/^[a-z][a-z0-9_]*$/ do
      extra =
        if inferred? do
          ". The application name is inferred from the path, if you'd like to " <>
            "explicitly name the application pass the --app NAME option."
        else
          ""
        end

      Mix.raise("""
      Application name must start with a letter and have only lowercase
      letters, numbers, and underscores, got: #{inspect(name)}#{extra}
      """)
    end

    if name in ~w(elixir scenic flamelex fluxus widgex) do
      Mix.raise("""
      Application name cannot be #{name}. Please choose another name.
      """)
    end
  end

  @doc """
  Validates the module name is a valid Elixir module.
  """
  def check_module_name_validity!(name) do
    unless name =~ ~r/^[A-Z][A-Za-z0-9]*(\.[A-Z][A-Za-z0-9]*)*$/ do
      Mix.raise("""
      Module name must be a valid Elixir alias (e.g., Foo.Bar), got: #{inspect(name)}
      """)
    end
  end

  @doc """
  Checks if the module already exists.
  """
  def check_module_name_availability!(name) do
    module = Module.concat([name])

    if Code.ensure_loaded?(module) do
      Mix.raise("""
      Module #{inspect(module)} already exists. Please choose a different module name.
      """)
    end
  end

  @doc """
  Checks that the given path's parent directory exists.
  """
  def check_directory_existence!(path) do
    parent = Path.dirname(path)

    unless File.exists?(parent) do
      Mix.raise("""
      Cannot create project at #{inspect(path)}.
      The parent directory #{inspect(parent)} does not exist.
      """)
    end
  end

  @doc """
  Returns the .formatter.exs content.
  """
  def formatter do
    """
    [
      inputs: ["{mix,.formatter}.exs", "{config,lib,test}/**/*.{ex,exs}"],
      import_deps: [:scenic]
    ]
    """
  end

  @doc """
  Returns the .gitignore content.
  """
  def gitignore do
    """
    # The directory Mix will write compiled artifacts to.
    /_build/

    # If you run "mix test --cover", coverage assets end up here.
    /cover/

    # The directory Mix downloads your dependencies sources to.
    /deps/

    # Where third-party dependencies like ExDoc output generated docs.
    /doc/

    # If the VM crashes, it generates a dump, let's ignore it too.
    erl_crash.dump

    # Also ignore archive artifacts (built via "mix archive.build").
    *.ez

    # Ignore package tarball (built via "mix hex.build").
    #{String.replace("<app>", "<app>", "<app>")}*.tar

    # Temporary files
    /tmp/

    # IDE and editor files
    .idea/
    *.swp
    *.swo
    *~
    .vscode/
    .elixir_ls/
    """
  end
end
