defmodule FunkyABXWeb.TestRestoreHook do
  @moduledoc """
  Handles the "request_restore" event (archived test) for any LiveView with a @test assign.

  Usage in a LiveView: `on_mount FunkyABXWeb.TestRestoreHook`
  The button is rendered by `FunkyABXWeb.TestArchivedComponent.notice/1`.
  """

  import Phoenix.LiveView, only: [attach_hook: 4, put_flash: 3]
  import Phoenix.Component, only: [assign: 3]
  use Gettext, backend: FunkyABXWeb.Gettext

  alias FunkyABX.Tests

  def on_mount(:default, _params, _session, socket) do
    {:cont, attach_hook(socket, :request_restore, :handle_event, &handle_event/3)}
  end

  defp handle_event("request_restore", _params, %{assigns: %{test: test}} = socket) do
    case Tests.request_restore(test) do
      {:ok, _} ->
        # a restore is in progress either way (requested now or already pending),
        # set it locally to switch the UI to the "being retrieved" message
        restore_requested_at =
          test.restore_requested_at ||
            NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)

        {:halt, assign(socket, :test, %{test | restore_requested_at: restore_requested_at})}

      {:error, _} ->
        {:halt,
         put_flash(
           socket,
           :error,
           dgettext("test", "An error occurred while requesting the restore, please try again.")
         )}
    end
  end

  # any other event goes on to the LiveView's own handle_event/3
  defp handle_event(_event, _params, socket), do: {:cont, socket}
end
