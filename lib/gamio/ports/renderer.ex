defmodule Gamio.Renderer do
  @moduledoc """
  The port every text renderer implements: it turns one data map into
  text. Renderers are pure text composition over data; they run no code
  and no shell command.
  """

  @callback render(map()) :: String.t()
end
