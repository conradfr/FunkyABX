defmodule FunkyABX.TestRestoreWorker do
  import Ecto.Query, only: [from: 2]

  use Oban.Worker,
    queue: :test_archiver,
    unique: [period: 60, states: [:available, :scheduled, :executing]]

  require Logger

  alias FunkyABX.Repo
  alias FunkyABX.Test

  # how long a thawed file stays readable, we only need it until the copy to STANDARD
  @restore_days 2
  @stuck_after_hours 24

  # Restoring from glacier is done in two steps:
  # 1. RestoreObject: async (minutes to hours), gives a temporary readable copy for @restore_days
  # 2. once thawed, CopyObject onto itself with the STANDARD storage class, which is permanent
  # Each run moves every file forward according to its current state, so it's safe to re-run.
  # The state of a file is read from the x-amz-restore header (HEAD), not the listed storage class:
  # a temporarily thawed file is listed as STANDARD on Scaleway (GLACIER on AWS) until it's copied.
  @impl Oban.Worker
  def perform(%Oban.Job{}) do
    if cloud_storage?() do
      from(t in Test,
        where: not is_nil(t.restore_requested_at) and t.archived == true and is_nil(t.deleted_at)
      )
      |> Repo.all()
      |> Enum.each(&restore_test/1)
    end

    :ok
  end

  defp restore_test(%Test{} = test) do
    bucket = Application.fetch_env!(:funkyabx, :bucket)

    statuses =
      bucket
      |> ExAws.S3.list_objects_v2(prefix: test.id <> "/")
      |> ExAws.stream!()
      |> Enum.map(&restore_file(bucket, &1))

    if Enum.all?(statuses, &(&1 == :done)) do
      mark_restored(test)
    else
      warn_if_stuck(test)
    end
  rescue
    e ->
      Logger.warning("Restore of test #{test.id} failed: #{Exception.message(e)}")
  end

  defp mark_restored(%Test{} = test) do
    now = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)

    test
    |> Test.changeset_archived(%{
      archived: false,
      restore_requested_at: nil,
      # avoid the test being archived again right away
      last_viewed_at: now
    })
    |> Repo.update()
    |> case do
      {:ok, test} ->
        # open test pages reload and show the playable test
        FunkyABXWeb.Endpoint.broadcast!(test.id, "test_updated", nil)

        if test.user_id != nil do
          FunkyABX.Notifier.Email.test_restored(test)
        end

      {:error, changeset} ->
        Logger.warning(
          "Restore of test #{test.id} done but update failed: #{inspect(changeset.errors)}"
        )
    end
  end

  # Returns :done | :pending | {:error, reason}
  # A file is :done only when it's not in glacier and not temporarily thawed (no x-amz-restore).
  # After the copy to STANDARD it stays :pending, the next run confirms the header is gone.
  defp restore_file(bucket, %{key: key, storage_class: storage_class}) do
    with {:ok, %{headers: headers}} <- bucket |> ExAws.S3.head_object(key) |> ExAws.request() do
      case {restore_status(headers), storage_class} do
        {:not_requested, "GLACIER"} -> request_restore(bucket, key)
        {:not_requested, _} -> :done
        {:ongoing, _} -> :pending
        {:thawed, _} -> copy_to_standard(bucket, key)
      end
    else
      error -> log_error(key, error)
    end
  end

  # x-amz-restore header: absent if no restore was requested (or it expired),
  # ongoing-request="true" while thawing, ongoing-request="false" once readable
  defp restore_status(headers) do
    case Enum.find(headers, fn {name, _} -> String.downcase(name) == "x-amz-restore" end) do
      nil ->
        :not_requested

      {_, value} ->
        if String.contains?(value, ~s(ongoing-request="false")), do: :thawed, else: :ongoing
    end
  end

  defp request_restore(bucket, key) do
    case bucket |> ExAws.S3.post_object_restore(key, @restore_days) |> ExAws.request() do
      {:ok, _} -> :pending
      # RestoreAlreadyInProgress
      {:error, {:http_error, 409, _}} -> :pending
      error -> log_error(key, error)
    end
  end

  defp copy_to_standard(bucket, key) do
    case bucket
         |> ExAws.S3.put_object_copy(key, bucket, key,
           storage_class: "STANDARD",
           acl: :public_read
         )
         |> ExAws.request() do
      {:ok, _} -> :pending
      error -> log_error(key, error)
    end
  end

  defp warn_if_stuck(%Test{} = test) do
    hours = NaiveDateTime.diff(NaiveDateTime.utc_now(), test.restore_requested_at, :hour)

    if hours >= @stuck_after_hours do
      Logger.warning("Restore of test #{test.id} still in progress after #{hours}h")
    end
  end

  defp log_error(key, error) do
    Logger.warning("Restore of #{key} failed: #{inspect(error)}")
    {:error, error}
  end

  defp cloud_storage?() do
    Application.fetch_env!(:funkyabx, :file_module) == FunkyABX.Files.Cloud
  end
end
