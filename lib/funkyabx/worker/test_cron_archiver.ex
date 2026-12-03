defmodule FunkyABX.TestCronArchiverWorker do
  import Ecto.Query, only: [from: 2]

  use Oban.Worker,
    queue: :test_archiver,
    unique: [period: 60, states: [:available, :scheduled, :executing]]

  require Logger

  alias FunkyABX.Repo
  alias FunkyABX.Test

  @years_threshold_for_archive 2

  @impl Oban.Worker
  def perform(%Oban.Job{}) do
    if cloud_storage?() do
      tests =
        from(t in Test,
          where:
            is_nil(t.deleted_at) and t.public == false and t.archived == false and
              is_nil(t.restore_requested_at) and
              (is_nil(t.last_viewed_at) or
                 t.last_viewed_at < ago(@years_threshold_for_archive, "year")) and
              t.inserted_at < ago(@years_threshold_for_archive, "year")
        )
        |> Repo.all()

      Logger.info("Test archiver: #{length(tests)} test(s) to archive")

      Enum.each(tests, &FunkyABX.TestArchiveWorker.insert_test_to_archive_queue/1)
    end

    :ok
  end

  defp cloud_storage?() do
    Application.fetch_env!(:funkyabx, :file_module) == FunkyABX.Files.Cloud
  end
end
