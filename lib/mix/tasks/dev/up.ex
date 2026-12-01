defmodule Mix.Tasks.Dev.Up do
  use Mix.Task
  @moduledoc "Start this worktree's database and Phoenix server."
  alias Mix.Tasks.Dev.Shared

  @container_id_regex ~r/^[0-9a-fA-F]{12,64}$/
  @ansi_sgr_regex ~r/\e\[[0-9;]*m/

  @shortdoc "Start this worktree's database and Phoenix server"
  def run(_args) do
    Shared.ensure_req_started()
    Mix.Task.run("app.config")
    env = Shared.load_env()
    branch = env["BRANCH"]
    {:ok, port} = Shared.parse_port(env["PORT"], "PORT")
    {:ok, db_port} = Shared.parse_port(env["DB_PORT"], "DB_PORT")
    {:ok, s3_port} = Shared.parse_port(env["S3_PORT"], "S3_PORT")

    env =
      Map.put(env, "DATABASE_URL", "ecto://postgres:postgres@localhost:#{db_port}/tcg_cheap_dev")

    Enum.each(env, fn {key, value} -> System.put_env(key, value) end)
    File.write!(".server.port", "#{port}\n")

    project = Shared.project(branch)
    Shared.compose(["-p", project, "up", "-d"], compose_env(env))
    verify_compose_service(project, env, "postgres")
    wait_for_database(db_port)
    wait_for_s3(s3_port)
    create_public_bucket(project)
    run_setup(env)
    start_server(project, branch, env)
    wait_for_http(port)
    print_endpoints(port, db_port, s3_port)
  end

  defp wait_for_s3(port),
    do:
      wait_until(
        fn ->
          match?(
            {:ok, %{status: 200}},
            Req.get("http://localhost:#{port}/healthz", retry: false, receive_timeout: 1_000)
          )
        end,
        "SeaweedFS"
      )

  # Production photos are in a public bucket read through unsigned URLs;
  # SeaweedFS rejects anonymous reads by default, so allow them here too.
  defp create_public_bucket(project) do
    {ids, 0} =
      Shared.container([
        "ps",
        "-q",
        "--filter",
        "label=com.docker.compose.project=#{project}",
        "--filter",
        "label=com.docker.compose.service=s3"
      ])

    container =
      List.first(compose_container_ids(ids)) ||
        Mix.raise("Compose project #{project} did not start service s3")

    bucket = Application.fetch_env!(:tcg_cheap, :storage)[:services][:s3_public][:opts][:bucket]

    commands =
      "printf '%s\\n' 's3.bucket.create -name #{bucket}' " <>
        "'s3.anonymous.set -bucket #{bucket} -access Read' | weed shell"

    case Shared.container(["exec", container, "sh", "-c", commands]) do
      {_output, 0} ->
        Mix.shell().info("Public bucket #{bucket} ready")

      {output, status} ->
        Mix.raise("unable to create bucket #{bucket} (exit #{status}):\n#{output}")
    end
  end

  # A fresh ParadeDB volume initializes before PostgreSQL listens on TCP;
  # allow two minutes of attempts for that first boot on a busy host.
  defp wait_for_database(port) do
    pg_isready =
      System.find_executable("pg_isready") ||
        Mix.raise("pg_isready was not found; enter the devenv shell first")

    wait_until(
      fn ->
        match?(
          {_, 0},
          System.cmd(pg_isready, ["-h", "localhost", "-p", to_string(port), "-U", "postgres"],
            stderr_to_stdout: true
          )
        )
      end,
      "PostgreSQL",
      120
    )
  end

  defp run_setup(env) do
    {output, status} = System.cmd("mix", ["setup"], env: Map.to_list(env), stderr_to_stdout: true)
    if status != 0, do: Mix.raise("mix setup failed:\n#{output}")
  end

  defp start_server(project, branch, env) do
    if System.find_executable("tmux") do
      start_tmux_server(project, env)
    else
      {output, status} =
        System.cmd(
          "sh",
          [
            "-c",
            "nohup \"$1\" \"$2\" >phoenix-\"$3\".log 2>&1 & echo $!",
            "sh",
            "mix",
            "phx.server",
            Shared.sanitize_branch(branch)
          ],
          env: Map.to_list(runtime_env(env)),
          stderr_to_stdout: true
        )

      if status != 0 do
        Mix.raise("unable to start Phoenix without tmux")
      else
        File.write!(".phoenix.pid", String.trim(output) <> "\n")
      end
    end
  end

  # Phoenix runs on a tmux server of its own, on a socket named after the
  # project. A session takes its server's environment and directory, and the
  # default server belongs to whichever project started it first: its
  # MIX_ARCHIVES can point into another project's worktree, since removed, and
  # then `mix phx.server` stops at the prompt to install Hex. A server started
  # here has this shell's environment and this worktree as its directory.
  defp start_tmux_server(project, env) do
    Shared.stop_tmux(project)

    tmux_env = Enum.flat_map(runtime_env(env), fn {key, value} -> ["-e", "#{key}=#{value}"] end)

    args =
      ["-L", project, "new-session", "-d", "-s", project] ++ tmux_env ++ ["mix", "phx.server"]

    new_tmux_session(project, args, 50)

    Mix.shell().info("Started Phoenix in tmux: tmux -L #{project} attach")
  end

  # `kill-server` returns before the server it stops has exited: until then a
  # new session is refused as a duplicate or dies with that server, so the
  # session is asked for again, 100 ms apart.
  defp new_tmux_session(project, args, attempts) do
    case System.cmd("tmux", args, stderr_to_stdout: true) do
      {_output, 0} ->
        :ok

      {_output, _status} when attempts > 1 ->
        Process.sleep(100)
        new_tmux_session(project, args, attempts - 1)

      {output, _status} ->
        Mix.raise("unable to start tmux session #{project}:\n#{output}")
    end
  end

  # A new worktree compiles everything before Phoenix answers, which on a
  # busy shared host takes minutes, so Phoenix gets 600 attempts, a second
  # apart (more when a request waits for its 5 s timeout).
  defp wait_for_http(port),
    do:
      wait_until(
        fn ->
          match?(
            {:ok, %{status: status}} when status in 200..299,
            Req.get("http://localhost:#{port}/", retry: false, receive_timeout: 5_000)
          )
        end,
        "Phoenix",
        600
      )

  defp verify_compose_service(project, env, service) do
    {output, _status} =
      Shared.compose(["-p", project, "ps", "-q"], compose_env(env))

    if compose_container_ids(output) == [] do
      Mix.raise(
        "Compose project #{project} did not start service #{service}; `compose ps -q` returned no container ID. Output:\n#{output}"
      )
    end
  end

  defp compose_container_ids(output) do
    output = Regex.replace(@ansi_sgr_regex, output, "")

    output
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&Regex.match?(@container_id_regex, &1))
  end

  defp compose_env(env), do: Map.to_list(runtime_env(env))

  defp runtime_env(env) do
    Map.merge(env, %{
      "PATH" => System.get_env("PATH", ""),
      "MIX_TAILWIND_PATH" => System.get_env("MIX_TAILWIND_PATH", ""),
      "MIX_ESBUILD_PATH" => System.get_env("MIX_ESBUILD_PATH", "")
    })
  end

  defp print_endpoints(port, db_port, s3_port) do
    Mix.shell().info("Localhost: http://localhost:#{port}")
    Mix.shell().info("Tidewave: http://localhost:#{port}/tidewave/mcp")
    Mix.shell().info("Database: postgres://localhost:#{db_port}/tcg_cheap_dev")
    Mix.shell().info("S3: http://localhost:#{s3_port}")
  end

  # Services without their own limit get 90 attempts, a second apart: a
  # container on a busy shared host can need more than half a minute to answer.
  defp wait_until(fun, label, attempts \\ 90)
  defp wait_until(_fun, label, 0), do: Mix.raise("timed out waiting for #{label}")

  defp wait_until(fun, label, attempts) do
    if fun.() do
      :ok
    else
      Process.sleep(1_000)
      wait_until(fun, label, attempts - 1)
    end
  end
end
