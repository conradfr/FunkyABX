defmodule FunkyABX.Repo.Migrations.AddUserLocale do
  use Ecto.Migration

  def change do
    alter table("users") do
      add :locale, :string, size: 2, null: true
    end
  end
end
