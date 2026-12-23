defmodule Gamio.Ports.Image do
  @moduledoc "The behaviour for writing a picture file from DOT text; implemented by `Gamio.Image.Graphviz`."

  @doc """
  Writes the picture that the DOT text describes to a path, in the format
  `dot`, `svg` or `png`, or returns the sentence that says why it cannot.
  """
  @callback write(source :: String.t(), path :: String.t(), format :: String.t()) ::
              :ok | {:error, String.t()}
end
