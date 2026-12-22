%{
  configs: [
    %{
      name: "default",
      files: %{
        included: ["lib/", "test/", "priv/extractors/"],
        excluded: [~r"/_build/", ~r"/deps/"]
      }
    }
  ]
}
