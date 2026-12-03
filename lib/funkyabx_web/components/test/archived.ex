defmodule FunkyABXWeb.TestArchivedComponent do
  @moduledoc """
  Message shown instead of the test when it's archived or being restored.

  The "request_restore" event is handled by `FunkyABXWeb.TestRestoreHook`,
  which the LiveView must declare with `on_mount FunkyABXWeb.TestRestoreHook`.
  """

  use FunkyABXWeb, :html

  attr :test, :map, required: true

  def notice(assigns) do
    ~H"""
    <div :if={
      @test.deleted_at == nil and @test.archived == true and @test.restore_requested_at == nil
    }>
      <h3 class="mb-3 header-funky" id="test-header" phx-hook="Test" data-testid={@test.id}>
        {@test.title}
      </h3>

      <p>
        {dgettext(
          "test",
          "This test has been archived due to inactivity."
        )}
      </p>

      <button
        type="button"
        id="restore-test-button"
        class="btn btn-primary"
        phx-click="request_restore"
        phx-disable-with={dgettext("test", "Requesting...")}
      >
        <i class="bi bi-file-arrow-up"></i>&nbsp;&nbsp;{dgettext("test", "Restore this test")}
      </button>
    </div>
    <div :if={@test.deleted_at == nil and @test.restore_requested_at != nil}>
      <h3 class="mb-3 header-funky" id="test-header" phx-hook="Test" data-testid={@test.id}>
        {@test.title}
      </h3>

      <p>
        {dgettext(
          "test",
          "This test is currently being retrieved from the archive. Please come back later."
        )}
      </p>
    </div>
    """
  end
end
