defmodule Gamio.Extract.BuiltinElixir.SourceFormsTest do
  use ExUnit.Case, async: true

  import Gamio.Test.ExtractHelpers

  test "definitions and modules below if and for are recorded, quoted ones are not" do
    records =
      extract_source("""
      defmodule Forms do
        if true do
          @doc "Conditional."
          def conditional(a, b), do: a || b
        else
          def fallback, do: :ok
        end

        for name <- [:x, :y] do
          def fixed(unquote(name)), do: unquote(name)
        end

        defmacro __using__(_opts) do
          quote do
            def injected, do: :ok
          end
        end

        quote do
          def quoted, do: :ok
        end

        if true do
          defmodule Inner do
            def work, do: :ok
          end
        end
      end

      if true do
        defmodule Guarded do
          @moduledoc "Guarded."
          def work, do: :ok
        end
      end
      """)

    units = units_by_name(records)
    assert Map.keys(units) == ["Forms", "Forms.Inner", "Guarded"]
    assert {units["Guarded"]["loc"], units["Guarded"]["documented"]} == {4, true}

    symbols = symbols(records)

    assert Map.keys(symbols) == [
             "Forms.Inner.work/0",
             "Forms.__using__/1",
             "Forms.conditional/2",
             "Forms.fallback/0",
             "Forms.fixed/1",
             "Guarded.work/0"
           ]

    assert symbols["Forms.conditional/2"]["documented"]
    refute symbols["Forms.fallback/0"]["documented"]
    assert records_named(records, "unresolved") == []
  end

  test "a name computed at compile time is unresolved with its source line" do
    records =
      extract_source("""
      defmodule Computed do
        for name <- [:a, :b] do
          def unquote(name)(x), do: x
          def unquote(name), do: :ok
        end

        def known, do: :ok

        for name <- [One, Two] do
          defmodule unquote(name) do
            def lost, do: :ok
          end
        end
      end
      """)

    assert Map.keys(units_by_name(records)) == ["Computed"]
    assert Map.keys(symbols(records)) == ["Computed.known/0"]

    assert for(
             record <- records_named(records, "unresolved"),
             do: {record["phase"], record["line"], record["ref"], record["reason"]}
           ) == [
             {"source", 3, "def unquote(name)(x), do: x",
              "definition name is computed at compile time"},
             {"source", 4, "def unquote(name), do: :ok",
              "definition name is computed at compile time"},
             {"source", 10, "defmodule unquote(name) do",
              "module name is computed at compile time"}
           ]

    assert phase_view(records)["source"]["counts"]["unresolved"] == 3
  end

  test "module names from __MODULE__, a list of types and an atom, and operators are recorded" do
    records =
      extract_source("""
      defprotocol Shape do
        def area(value)
      end

      defimpl Shape, for: [Integer, Atom] do
        def area(_value), do: @for
      end

      defmodule Outer do
        defstruct [:size]

        defmodule __MODULE__.Part do
          def left <~> right, do: {left, right}
        end

        defimpl Shape, for: __MODULE__ do
          def area(outer), do: outer.size
        end
      end

      defmodule :plain do
        def work, do: :ok
      end
      """)

    kinds = Map.new(units_by_name(records), fn {name, unit} -> {name, unit["kind"]} end)

    assert kinds == %{
             "Shape" => "protocol",
             "Shape.Integer" => "impl",
             "Shape.Atom" => "impl",
             "Shape.Outer" => "impl",
             "Outer" => "module",
             "Outer.Part" => "module",
             "plain" => "module"
           }

    assert Map.keys(symbols(records)) == [
             "Outer.Part.<~>/2",
             "Shape.Atom.area/1",
             "Shape.Integer.area/1",
             "Shape.Outer.area/1",
             "Shape.area/1",
             "plain.work/0"
           ]

    assert records_named(records, "unresolved") == []
  end

  test "a piped case counts its clauses like a plain one" do
    records =
      extract_source("""
      defmodule Cases do
        def plain(x) do
          case x do
            1 -> :a
            2 -> :b
            _ -> :c
          end
        end

        def piped(x) do
          x
          |> case do
            1 -> :a
            2 -> :b
            _ -> :c
          end
        end

        def names(case, for, cond), do: {case, for, cond}
      end
      """)

    symbols = symbols(records)
    assert symbols["Cases.plain/1"]["complexity"] == 4
    assert symbols["Cases.piped/1"]["complexity"] == 4
    assert symbols["Cases.names/3"]["complexity"] == 1
  end

  test "sigils, interpolation and calls document; false and metadata do not" do
    records =
      extract_source(~S'''
      defmodule Docs do
        @moduledoc ~S"""
        Raw \d+.
        """

        @doc ~S"Sigil."
        def sigil, do: :ok

        @doc "Interpolated #{1 + 1}."
        def interpolated, do: :ok

        @doc String.trim(" Called. ")
        def called, do: :ok

        @doc false
        def hidden, do: :ok

        @doc since: "1.0.0"
        def metadata, do: :ok
      end

      defmodule Hidden do
        @moduledoc false
      end
      ''')

    units = units_by_name(records)
    assert {units["Docs"]["documented"], units["Hidden"]["documented"]} == {true, false}

    assert Map.new(symbols(records), fn {name, symbol} -> {name, symbol["documented"]} end) == %{
             "Docs.sigil/0" => true,
             "Docs.interpolated/0" => true,
             "Docs.called/0" => true,
             "Docs.hidden/0" => false,
             "Docs.metadata/0" => false
           }
  end

  test "a callback is documented and typed by its behaviour or protocol, a helper is not" do
    records =
      extract_source("""
      defmodule Server do
        @behaviour GenServer

        @impl true
        def init(arg), do: {:ok, arg}

        @impl GenServer
        def handle_info(_message, state), do: {:noreply, state}

        def helper, do: :ok

        @impl false
        def other, do: :ok
      end

      defimpl String.Chars, for: Server do
        def to_string(server), do: name(server)
        defp name(_server), do: "server"
      end
      """)

    flags =
      Map.new(symbols(records), fn {name, symbol} ->
        {name, {symbol["documented"], symbol["specced"]}}
      end)

    assert flags == %{
             "Server.init/1" => {true, true},
             "Server.handle_info/2" => {true, true},
             "Server.helper/0" => {false, false},
             "Server.other/0" => {false, false},
             "String.Chars.Server.to_string/1" => {true, true},
             "String.Chars.Server.name/1" => {false, false}
           }
  end

  # Records only what `source` defines: the sample project's own files are removed.
  defp extract_source(source) do
    root = project(:single_project, false)
    File.rm_rf!(Path.join(root, "lib"))
    write_extra(root, "lib/forms.ex", source)
    extract(root, "out.jsonl", phases: ["source"])
  end

  defp symbols(records) do
    records
    |> records_named("symbol")
    |> Map.new(&{"#{&1["unit"]}.#{&1["name"]}/#{&1["arity"]}", &1})
  end
end
