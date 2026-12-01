defmodule Mix.Tasks.Dev.Shared do
  @moduledoc "Shared, deliberately small primitives for the local lifecycle tasks."

  @compose_file "local/compose.yml"
  @non_word ~r/[^a-z0-9]+/
  @ansi_sgr ~r/\e\[[0-9;]*m/
  @dotenv_assignment ~r/^\s*(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/

  def sanitize_branch(branch) when is_binary(branch) do
    branch
    |> String.trim()
    |> String.downcase()
    |> String.replace(@non_word, "-")
    |> String.trim("-")
    |> case do
      "" -> "main"
      value -> String.slice(value, 0, 40)
    end
  end

  def sanitize_branch(_), do: "main"

  defp worktree_id(branch) do
    branch = String.trim(branch)

    if branch == "main" do
      "main"
    else
      sanitized = sanitize_branch(branch)
      hash = :crypto.hash(:sha256, branch) |> Base.encode16(case: :lower) |> String.slice(0, 8)
      "#{sanitized}-#{hash}"
    end
  end

  defp parse_dotenv(content) do
    content
    |> String.split("\n")
    |> Enum.reduce(%{}, &parse_dotenv_line/2)
  end

  defp parse_dotenv_line(line, acc) do
    line = String.trim(line)

    if line == "" or String.starts_with?(line, "#") do
      acc
    else
      parse_dotenv_assignment(line, acc)
    end
  end

  defp parse_dotenv_assignment(line, acc) do
    case Regex.run(@dotenv_assignment, line, capture: :all_but_first) do
      [key, value] -> Map.put(acc, key, unquote_value(value))
      _ -> acc
    end
  end

  def parse_port(value, name \\ "port") do
    case Integer.parse(to_string(value)) do
      {port, ""} when port in 1..65_535 -> {:ok, port}
      _ -> {:error, "#{name} must be an integer between 1 and 65535"}
    end
  end

  def load_env do
    values =
      case File.read(".env.local") do
        {:ok, content} -> parse_dotenv(content)
        _ -> defaults()
      end

    values = Map.merge(defaults(), values)

    values =
      case System.get_env("BRANCH") do
        nil -> values
        branch -> Map.put(values, "BRANCH", branch)
      end

    File.write!(
      ".env.local",
      Enum.map_join(values, "\n", fn {key, value} -> "#{key}=#{value}" end) <> "\n"
    )

    Enum.each(values, fn {key, value} -> System.put_env(key, value) end)
    values
  end

  defp defaults do
    branch = System.get_env("BRANCH", "main")
    db_port = System.get_env("DB_PORT", "5436")
    port = System.get_env("PORT", "4004")
    s3_port = System.get_env("S3_PORT", "8333")

    %{
      "PORT" => port,
      "DB_PORT" => db_port,
      "S3_PORT" => s3_port,
      # The local SeaweedFS keys (local/compose.yml), not secrets.
      "AWS_ACCESS_KEY_ID" => "test",
      "AWS_SECRET_ACCESS_KEY" => "test",
      "BRANCH" => branch,
      "DATABASE_URL" => "ecto://postgres:postgres@localhost:#{db_port}/tcg_cheap_dev"
    }
  end

  defp compose_runtime do
    cond do
      executable?("distrobox-host-exec") and executable?("podman") ->
        {"distrobox-host-exec", ["podman"]}

      executable?("podman") ->
        {"podman", []}

      executable?("docker") ->
        {"docker", []}

      true ->
        {:error,
         "No container runtime found (need distrobox-host-exec + podman, podman, or docker)"}
    end
  end

  def compose(args, env \\ []) do
    case compose_runtime() do
      {runtime, prefix} when is_binary(runtime) ->
        {output, status} =
          System.cmd(runtime, prefix ++ ["compose", "-f", @compose_file] ++ args,
            env: Enum.into(env, []),
            stderr_to_stdout: true
          )

        if status != 0, do: Mix.raise("compose command failed (exit #{status}):\n#{output}")
        {output, status}

      {:error, message} ->
        Mix.raise(message)
    end
  end

  @doc """
  The compose project of this worktree's containers, else the name derived from
  BRANCH. BRANCH can change after `dev.up` (a renamed branch, a BRANCH
  variable), so the containers are found by the compose file directory that
  compose labels them with.
  """
  def project(branch), do: container_project() || "tcg-cheap-#{worktree_id(branch)}"

  defp container_project do
    working_dir = Path.expand(Path.dirname(@compose_file))

    case container([
           "ps",
           "--all",
           "--filter",
           "label=com.docker.compose.project.working_dir=#{working_dir}",
           "--format",
           ~s({{.Label "com.docker.compose.project"}})
         ]) do
      {output, 0} ->
        output
        |> String.replace(@ansi_sgr, "")
        |> String.split("\n", trim: true)
        |> Enum.find(&String.starts_with?(&1, "tcg-cheap-"))

      {output, status} ->
        Mix.raise("listing containers failed (exit #{status}):\n#{output}")
    end
  end

  @doc "Runs the container runtime itself (`podman ps`, `podman exec`, …)."
  def container(args) do
    case compose_runtime() do
      {runtime, prefix} when is_binary(runtime) ->
        System.cmd(runtime, prefix ++ args, stderr_to_stdout: true)

      {:error, message} ->
        Mix.raise(message)
    end
  end

  @doc """
  Stops the tmux server Phoenix runs on, named after the project, and the
  session of that name (`=`: that exact name, not a prefix of another
  worktree's) that a `dev.up` from before those servers left on the default
  server.
  """
  def stop_tmux(project) do
    System.cmd("tmux", ["-L", project, "kill-server"], stderr_to_stdout: true)
    System.cmd("tmux", ["kill-session", "-t", "=" <> project], stderr_to_stdout: true)
    :ok
  end

  def ensure_req_started do
    case Application.ensure_all_started(:req) do
      {:ok, _apps} -> :ok
      {:error, reason} -> Mix.raise("unable to start HTTP client: #{inspect(reason)}")
    end
  end

  defp executable?(name), do: System.find_executable(name) != nil

  defp unquote_value(value) do
    value = String.trim(value)

    if String.length(value) >= 2 and String.first(value) in ["\"", "'"] and
         String.last(value) == String.first(value), do: String.slice(value, 1..-2//1), else: value
  end
end
