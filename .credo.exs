%{
  configs: [
    %{
      name: "default",
      files: %{
        included: ["lib/", "test/", "priv/extractors/", "credo/"],
        excluded: [~r"/_build/", ~r"/deps/"]
      },
      requires: ["credo/checks/layer_rules.ex"],
      checks: %{extra: [{Gamio.Credo.LayerRules, []}]}
    }
  ]
}
