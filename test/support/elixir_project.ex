defmodule Gamio.Test.ElixirProject do
  @moduledoc "Generates dep-free Mix projects on disk for extractor and collect tests."

  alias Gamio.Test.Sandbox

  @gitignore "/_build/\n/.gamio/\n"
  @lock "%{}\n"

  @single_mix ~S"""
  defmodule SampleApp.MixProject do
    use Mix.Project

    def project do
      [
        app: :sample_app,
        version: "0.1.0",
        elixir: "~> 1.18",
        start_permanent: Mix.env() == :prod,
        deps: []
      ]
    end

    def application do
      [extra_applications: []]
    end
  end
  """

  @single_files %{
    "lib/sample_app.ex" => ~S"""
    defmodule SampleApp do
      @moduledoc "Sample application."
    end
    """,
    "lib/sample_app/accounts.ex" => ~S"""
    defmodule SampleApp.Accounts do
      @moduledoc "Sample accounts."

      @doc "Creates a user."
      @spec create_user(map()) :: {:ok, map()} | {:error, atom()}
      def create_user(attrs) do
        if attrs == %{} do
          {:error, :empty}
        else
          {:ok, %{user: helper(attrs)}}
        end
      end

      def validate(user) when is_map(user) do
        :ok
      end

      def validate(_user) do
        :error
      end

      @doc false
      defp helper(attrs) do
        normalize(attrs)
      end

      defp normalize(attrs) do
        attrs
      end
    end
    """,
    "lib/sample_app/greeter.ex" => ~S"""
    defmodule SampleApp.Greeter do
      @moduledoc "Sample greeter."

      @spec greet(String.t(), String.t()) :: String.t()
      def greet(name, greeting \\ "hello") do
        greeting <> " " <> name
      end
    end
    """,
    "lib/sample_app/macros.ex" => ~S"""
    defmodule SampleApp.Macros do
      @moduledoc "Sample macros."

      defmacro twice(expr) do
        quote do
          {unquote(expr), unquote(expr)}
        end
      end
    end
    """,
    "lib/sample_app/repo.ex" => ~S"""
    defmodule SampleApp.Repo do
      @moduledoc "Sample repo."

      defstruct [:url]

      @doc "Inserts a row."
      def insert(_row) do
        :ok
      end
    end
    """,
    "lib/sample_app/worker.ex" => ~S"""
    defmodule SampleApp.Worker do
      @moduledoc "Sample worker."

      use GenServer

      @impl true
      def init(arg) do
        {:ok, arg}
      end
    end
    """
  }

  @umbrella_files %{
    "mix.exs" => ~S"""
    defmodule SampleUmbrella.MixProject do
      use Mix.Project

      def project do
        [
          apps_path: "apps",
          version: "0.1.0",
          elixir: "~> 1.18",
          start_permanent: Mix.env() == :prod,
          deps: []
        ]
      end
    end
    """,
    "apps/sample_a/mix.exs" => ~S"""
    defmodule SampleA.MixProject do
      use Mix.Project

      def project do
        [
          app: :sample_a,
          version: "0.1.0",
          elixir: "~> 1.18",
          start_permanent: Mix.env() == :prod,
          deps: []
        ]
      end

      def application do
        [extra_applications: []]
      end
    end
    """,
    "apps/sample_a/lib/sample_a.ex" => ~S"""
    defmodule SampleA do
      @moduledoc "Sample A."

      def hello do
        SampleB.hello()
      end
    end
    """,
    "apps/sample_b/mix.exs" => ~S"""
    defmodule SampleB.MixProject do
      use Mix.Project

      def project do
        [
          app: :sample_b,
          version: "0.1.0",
          elixir: "~> 1.18",
          start_permanent: Mix.env() == :prod,
          deps: [{:sample_a, in_umbrella: true}]
        ]
      end

      def application do
        [extra_applications: []]
      end
    end
    """,
    "apps/sample_b/lib/sample_b.ex" => ~S"""
    defmodule SampleB do
      @moduledoc "Sample B."

      def hello do
        SampleA.hello()
      end
    end
    """
  }

  @dep_files %{
    "dep_app/mix.exs" => ~S"""
    defmodule DepApp.MixProject do
      use Mix.Project

      def project do
        [
          app: :dep_app,
          version: "0.1.0",
          elixir: "~> 1.18",
          start_permanent: Mix.env() == :prod,
          deps: []
        ]
      end

      def application do
        [extra_applications: []]
      end
    end
    """,
    "dep_app/lib/dep_app.ex" => ~S"""
    defmodule DepApp do
      @moduledoc "Sample dependency."

      def ping do
        :pong
      end
    end
    """
  }

  @runtime ~S"""
  import Config

  _ = System.fetch_env!("GAMIO_TEST_MISSING_ENV")
  """

  @doc "Writes the single-app project into `root`."
  @spec single_project(String.t()) :: :ok
  def single_project(root) do
    write_files(root, Map.merge(@single_files, base_files(@single_mix)))
  end

  @ecto_files %{
    "lib/sample_app/blog/author.ex" => ~S"""
    defmodule SampleApp.Blog.Author do
      @moduledoc "Sample author."
      use Ecto.Schema

      alias SampleApp.Blog.Post
      alias SampleApp.Blog.Comment

      schema "authors" do
        has_many :posts, Post
        has_many :comments, through: [:posts, :comments]
      end
    end
    """,
    "lib/sample_app/blog/post.ex" => ~S"""
    defmodule SampleApp.Blog.Post do
      @moduledoc "Sample post."
      use Ecto.Schema

      alias SampleApp.Blog.Comment

      schema "posts" do
        belongs_to :author, SampleApp.Blog.Author
        has_many :comments, Comment
      end
    end
    """,
    "lib/sample_app/blog/comment.ex" => ~S"""
    defmodule SampleApp.Blog.Comment do
      @moduledoc "Sample comment."
      use Ecto.Schema

      schema "comments" do
        belongs_to :post, SampleApp.Blog.Post
      end
    end
    """
  }

  @doc """
  Writes the single-app project plus three Ecto schema files. Ecto is not a
  dependency: the files are read as source and never compiled.
  """
  @spec ecto_project(String.t()) :: :ok
  def ecto_project(root) do
    files = Map.merge(@single_files, base_files(@single_mix))
    write_files(root, Map.merge(files, @ecto_files))
  end

  @doc "Writes the two-child umbrella project into `root`."
  @spec umbrella_project(String.t()) :: :ok
  def umbrella_project(root) do
    write_files(root, Map.merge(@umbrella_files, shared_files()))
  end

  @doc "Writes the single-app project with a path dependency on `dep_app/`."
  @spec path_dep_project(String.t()) :: :ok
  def path_dep_project(root) do
    mix = String.replace(@single_mix, "deps: []", ~S(deps: [{:dep_app, path: "dep_app"}]))
    files = @single_files |> Map.merge(@dep_files) |> Map.merge(base_files(mix))
    write_files(root, files)
  end

  @doc "Writes the single-app project plus a `config/runtime.exs` that needs a missing variable."
  @spec runtime_project(String.t()) :: :ok
  def runtime_project(root) do
    files = Map.merge(@single_files, base_files(@single_mix))
    write_files(root, Map.put(files, "config/runtime.exs", @runtime))
  end

  @doc "Compiles the project in `root` with `mix compile`; raises with the output on failure."
  @spec compile_project(String.t()) :: :ok
  def compile_project(root) do
    case System.cmd("mix", ["compile"], cd: root, stderr_to_stdout: true) do
      {_output, 0} -> :ok
      {output, _status} -> raise RuntimeError, output
    end
  end

  @export_script ~S"""
  Mix.ensure_application!(:tools)
  {:ok, _pid} = :cover.start()

  for beam <- Enum.sort(Path.wildcard(Path.join([Mix.Project.app_path(), "ebin", "*.beam"]))) do
    {:ok, _module} = :cover.compile_beam(String.to_charlist(beam))
  end

  SampleApp.Accounts.create_user(%{id: 1})
  :ok = :cover.export(String.to_charlist(System.fetch_env!("GAMIO_COVER_OUT")))
  """

  @doc "Compiles the fixture and exports Erlang cover data for one call to `out_path`."
  @spec export_coverage(String.t(), String.t()) :: :ok
  def export_coverage(root, out_path) do
    :ok = compile_project(root)
    script = Path.join(Path.dirname(out_path), "gamio_export_coverage.exs")
    File.write!(script, @export_script)

    case System.cmd("mix", ["run", "--no-start", script],
           cd: root,
           env: [{"GAMIO_COVER_OUT", out_path}],
           stderr_to_stdout: true
         ) do
      {_output, 0} -> :ok
      {output, status} -> raise "coverage export failed with status #{status}: #{output}"
    end
  end

  @doc "Stages every file in `root` and commits it."
  @spec track(String.t()) :: :ok
  def track(root) do
    {_output, 0} = System.cmd("git", ["add", "-A"], cd: root)
    Sandbox.commit(root)
  end

  defp base_files(mix) do
    Map.merge(shared_files(), %{"mix.exs" => mix, "config/config.exs" => "import Config\n"})
  end

  defp shared_files do
    %{".gitignore" => @gitignore, "mix.lock" => @lock}
  end

  defp write_files(root, files) do
    for {relative, content} <- files do
      path = Path.join(root, relative)
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, content)
    end

    :ok
  end
end
