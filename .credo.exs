%{
  configs: [
    %{
      name: "default",
      files: %{included: ["lib/"], excluded: ["_build/", "deps/"]},
      # On a busy machine Credo skips files it cannot parse in its default 5 s and still exits 0.
      parse_timeout: 120_000,
      plugins: [{AshCredo, []}]
    }
  ]
}
