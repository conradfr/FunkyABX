defmodule FunkyABX.Repo.Migrations.AddRestoreRequestedAt do
  use Ecto.Migration

  def change do
    alter table("test") do
      add :restore_requested_at, :naive_datetime, null: true
    end
  end
end
