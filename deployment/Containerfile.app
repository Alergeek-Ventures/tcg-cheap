FROM docker.io/hexpm/elixir:1.20.5-erlang-29.1.2-debian-trixie-20261027-slim@sha256:bb266918bb26de22fb02ff19430f47e76331001601df0fc820806c21cd4164e0 AS build

ENV MIX_ENV=prod
WORKDIR /app

# Ortex compiles a Rust NIF; the ort crate links a prebuilt ONNX Runtime,
# downloaded during the cargo build. Rust 1.99 is the newest toolchain
# ortex/ort 2.0.0-rc.8 supports.
RUN apt-get update && apt-get install -y --no-install-recommends build-essential git ca-certificates curl \
    && rm -rf /var/lib/apt/lists/* \
    && curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain 1.99.1
ENV PATH="/root/.cargo/bin:${PATH}"

COPY mix.exs mix.lock ./
RUN mkdir config
COPY config/config.exs config/prod.exs ./config/
RUN mix local.hex --force && mix local.rebar --force \
    && mix deps.get --only prod \
    && mix deps.compile

# The tailwind package's own download allows a chain of two intermediate
# certificates and GitHub's has three, so curl fetches the binary: the version
# in config/config.exs, with the checksum from its release's sha256sums.txt.
ENV MIX_TAILWIND_PATH=/usr/local/bin/tailwindcss
RUN curl --proto '=https' --tlsv1.2 -sSfL -o "$MIX_TAILWIND_PATH" \
      https://github.com/tailwindlabs/tailwindcss/releases/download/v4.3.3/tailwindcss-linux-x64 \
    && echo "dc61b3ac6b8c9ca874c0cc4c57b2409791a64c5540404ca5f5367360babc313a  $MIX_TAILWIND_PATH" | sha256sum -c - \
    && chmod +x "$MIX_TAILWIND_PATH"

COPY lib ./lib
COPY priv ./priv
COPY assets ./assets
RUN mix compile
RUN mix assets.deploy
# Lets Sentry show the source lines around a production stack frame.
RUN mix sentry.package_source_code
COPY config/runtime.exs ./config/
COPY rel ./rel
RUN mix release

FROM docker.io/debian:trixie-slim@sha256:f6b08b09a05725f9431502d3b5714f5c4576e82c1a84fa1debe0c24a7e0c3ec4 AS app

ENV MIX_ENV=prod PHX_SERVER=true PORT=4004 \
    LANG=C.UTF-8 LANGUAGE=C.UTF-8 LC_ALL=C.UTF-8
WORKDIR /app

# libstdc++6/libgcc-s1 are the C++ runtime the ortex NIF links against.
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl libncurses6 libsctp1 openssl libstdc++6 libgcc-s1 \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --system --uid 10001 --create-home --home-dir /home/tcgcheap tcgcheap

COPY --from=build /app/_build/prod/rel/tcg_cheap ./

RUN chown -R tcgcheap:tcgcheap /app
USER tcgcheap

EXPOSE 4004
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD curl --fail --silent "http://127.0.0.1:${PORT:-4004}/health" || exit 1

CMD ["/app/bin/tcg_cheap", "start"]
