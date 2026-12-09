defmodule FunkyABX.Download do
  require Logger
  alias Ecto.UUID
  alias FunkyABX.Urls

  @timeout 300_000

  def from_url(url) when is_binary(url) do
    Logger.debug("downloading from url: #{url}")

    file_path = local_path(url)

    clean_url =
      url
      |> filter()
      |> URI.decode()
      |> URI.encode()

    headers = Urls.get_headers_for_url(clean_url)

    clean_url
    |> Req.get(
      headers: headers,
      into: File.stream!(file_path),
      # Retrying would append to the partially written file
      retry: false,
      receive_timeout: @timeout,
      connect_options: [
        timeout: @timeout,
        transport_opts: [verify: :verify_none]
      ]
    )
    |> case do
      {:ok, %Req.Response{status: status} = resp} when status in 200..299 ->
        if audio_response?(resp) do
          {Path.basename(url), file_path}
        else
          Logger.warning(
            "Error (#{url}): not an audio file (#{Enum.join(Req.Response.get_header(resp, "content-type"), ", ")})"
          )

          File.rm(file_path)
          nil
        end

      {:ok, %Req.Response{status: status}} ->
        Logger.warning("Error (#{url}): HTTP status #{status}")
        File.rm(file_path)
        nil

      {:error, exception} ->
        Logger.warning("Error (#{url}): #{Exception.message(exception)}")
        File.rm(file_path)
        nil
    end
  end

  # Hosts often serve audio files as application/octet-stream, binary/octet-stream, etc.
  # so only the content types that are certainly not audio are rejected (web pages, api responses).
  @rejected_content_types ["text/", "application/json", "application/xml", "application/xhtml"]

  defp audio_response?(%Req.Response{} = resp) do
    resp
    |> Req.Response.get_header("content-type")
    |> Enum.all?(fn content_type ->
      content_type = String.downcase(content_type)
      not Enum.any?(@rejected_content_types, &String.starts_with?(content_type, &1))
    end)
  end

  defp local_path(url) when is_binary(url) do
    url
    |> URI.parse()
    |> Map.get(:path, url)
    |> local_path_compose()
  end

  defp local_path_compose(path) do
    path
    |> Path.basename()
    |> (&Path.join([Application.fetch_env!(:funkyabx, :temp_folder), UUID.generate() <> &1])).()
  end

  def clean_url(url) do
    url
    |> URI.parse()
    |> Map.get(:path, url)
  end

  def filter(url) do
    url
    |> dropbox()
  end

  defp dropbox(url) do
    cond do
      String.contains?(url, "dropbox.com") === false -> url
      String.contains?(url, "dl=1") === true -> url
      String.contains?(url, "dl=0") === true -> String.replace(url, "dl=0", "dl=1")
      String.contains?(url, "?") === true -> url <> "&dl=1"
      true -> url <> "?dl=1"
    end
  end
end
