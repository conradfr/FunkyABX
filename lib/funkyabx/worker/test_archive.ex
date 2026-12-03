defmodule FunkyABX.TestArchiveWorker do
  import Ecto.Query, warn: false, only: [from: 2]
  use Oban.Worker, queue: :test_archiver

  alias __MODULE__
  alias FunkyABX.Repo
  alias FunkyABX.Test

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"id" => id} = _args}) do
    with %Test{} = test <- Repo.get(Test, id),
         false <- test.public,
         false <- test.archived,
         nil <- test.deleted_at,
         nil <- test.restore_requested_at,
         true <- cloud_storage?() do
      archive_files(test.id)

      test
      |> Test.changeset_archived(%{archived: true})
      |> Repo.update()

      :ok
    else
      _ ->
        :ok
    end
  end

  defp cloud_storage?() do
    Application.fetch_env!(:funkyabx, :file_module) == FunkyABX.Files.Cloud
  end

  # Glacier is a storage class, not a bucket: copy each object onto itself
  # with the GLACIER storage class. The ACL is not kept by CopyObject so it's set again.
  # Already archived objects are skipped so an Oban retry resumes where it failed.
  defp archive_files(test_id) do
    bucket = Application.fetch_env!(:funkyabx, :bucket)

    bucket
    |> ExAws.S3.list_objects_v2(prefix: test_id <> "/")
    |> ExAws.stream!()
    |> Stream.reject(&(&1.storage_class == "GLACIER"))
    |> Enum.each(fn %{key: key} ->
      bucket
      |> ExAws.S3.put_object_copy(key, bucket, key,
        storage_class: "GLACIER",
        acl: :public_read
      )
      |> ExAws.request!()
    end)
  end

  def insert_test_to_archive_queue(%Test{} = test) do
    remove_test_from_archiving_queue(test)

    %{id: test.id}
    |> TestArchiveWorker.new(scheduled_in: 1, tags: [test.id])
    |> Oban.insert()
  end

  def remove_test_from_archiving_queue(%Test{} = test) do
    Oban.Job
    |> Ecto.Query.where(worker: "FunkyABX.TestArchiveWorker")
    |> Ecto.Query.where(fragment("? = ANY (tags)", ^test.id))
    |> Oban.cancel_all_jobs()
  end
end
