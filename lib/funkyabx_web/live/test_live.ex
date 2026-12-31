defmodule FunkyABXWeb.TestLive do
  require Logger
  use FunkyABXWeb, :live_view

  on_mount FunkyABXWeb.TestRestoreHook

  alias FunkyABXWeb.TestArchivedComponent

  alias Ecto.UUID
  alias FunkyABXWeb.PlayerComponent
  alias FunkyABX.{Utils, Tests, Tracks, Invitations}
  alias FunkyABX.{Test, Invitation}

  @title_max_length 100

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <TestArchivedComponent.notice test={@test} />
      <div :if={@test.archived == false and @test.restore_requested_at == nil}>
        <div :if={@test_already_taken == true} class="alert alert-info mb-4">
          <i class="bi bi-x-circle"></i>&nbsp;&nbsp;
          <span :if={@test.allow_retake == true}>
            {raw(
              dgettext(
                "test",
                "You have already taken this test (or chosen to not take it). What do you to do? <a href=\"%{results_url}\">Check the results</a> or <a href=\"#\" phx-click='[[\"dispatch\",{\"event\":\"delete_test\",\"to\":\"#test-header\"}]]'>delete your previous test and take it again</a>.",
                results_url: ~p"/results/#{@test.slug}" <> Utils.embedize_url(@embed)
              )
            )}
          </span>
          <span :if={@test.allow_retake == false}>
            {raw(
              dgettext(
                "test",
                "You have already taken this test (or chosen to not take it). <a href=\"%{results_url}\">Check the results</a>.",
                results_url: ~p"/results/#{@test.slug}" <> Utils.embedize_url(@embed)
              )
            )}
          </span>
        </div>

        <div :if={@test_closed == true} class="alert alert-info mb-4">
          <i class="bi bi-x-circle"></i>&nbsp;&nbsp; {raw(
            dgettext(
              "test",
              "This test is closed. <a href=\"%{link}\">Check the results</a>.",
              link: ~p"/results/#{@test.slug}" <> Utils.embedize_url(@embed)
            )
          )}
        </div>

        <%= if @test.type != :listening or @embed != :player do %>
          <div class="row" id="test-global" phx-hook="Global">
            <div class="col-12">
              <div class="d-flex justify-content-between">
                <div class="flex-grow-1">
                  <h3
                    class="mb-2 header-funky"
                    id="test-header"
                    phx-hook="Test"
                    data-testid={@test.id}
                  >
                    {if(@test.local, do: dgettext("test", "Local test"), else: @test.title)}
                  </h3>
                  <h5 :if={@test.author != nil} class="header-funky-simple">
                    {dgettext("test", "By %{author}", author: @test.author)}
                  </h5>
                </div>
                <div class="text-end">
                  <div
                    :if={@test.local == false and @test.type != :listening}
                    class="fs-7 text-body-secondary header-texgyreadventor"
                  >
                    {raw(
                      dngettext(
                        "test",
                        "Test taken <strong>%{count}</strong> time",
                        "Test taken <strong>%{count}</strong> times",
                        @test_taken_times
                      )
                    )}
                  </div>

                  <div
                    :if={@test.local == false and @test.view_count != nil}
                    class="fs-7 text-body-secondary header-texgyreadventor"
                  >
                    <small>
                      {raw(
                        dngettext(
                          "test",
                          "Test played <strong>%{count}</strong> time",
                          "Test played <strong>%{count}</strong> times",
                          @test.view_count
                        )
                      )}
                    </small>
                  </div>

                  <div :if={@test.local == false} class="fs-7 text-white-50 header-texgyreadventor">
                    <time title={@test.inserted_at} datetime={@test.inserted_at}>
                      <small>
                        {raw(
                          dgettext(
                            "test",
                            "Test created on <time datetime=\"%{created_at}\">%{created_at_format}</time>",
                            created_at: @test.inserted_at,
                            created_at_format:
                              format_date(@test.inserted_at, timezone: @timezone, format: :short)
                          )
                        )}
                      </small>
                    </time>
                  </div>

                  <div
                    :if={
                      @test.local == false and @test.to_close_at_enabled == true and
                        Tests.is_closed?(@test) == false
                    }
                    class="fs-7 text-white-50 header-texgyreadventor"
                  >
                    <time
                      class="header-texgyreadventor text-white-50"
                      title={@test.to_close_at}
                      datetime={@test.to_close_at}
                    >
                      <small>
                        {raw(
                          dgettext(
                            "test",
                            "Test closing on <time datetime=\"%{to_close_at}\">%{to_close_at_format}</time>",
                            to_close_at: @test.to_close_at,
                            to_close_at_format:
                              format_date_time(@test.to_close_at, timezone: @timezone)
                          )
                        )}
                      </small>
                    </time>
                  </div>
                </div>
              </div>
            </div>
          </div>

          <TestDescriptionComponent.format
            :if={@test.description != nil}
            wrapper_class="mt-2 p-3 test-description"
            description_markdown={@test.description_markdown}
            description={@test.description}
          />

          <div class="fs-8 mt-2 mb-2 cursor-link text-body-secondary" phx-click="toggle_tracklist">
            <%= if @view_tracklist == false do %>
              {dgettext("test", "Tracklist")}
            <% else %>
              {dgettext("test", "Hide tracklist")}
            <% end %>&nbsp;&nbsp;<i class={[
              "bi bi-arrow-right-circle reveal-caret",
              @view_tracklist == true && "is-open"
            ]}></i>
          </div>

          <div class={["reveal", @view_tracklist == true && "is-open"]}>
            <div class="reveal-inner">
              <div class="test-tracklist-bg mb-4 p-3 py-2">
                <div :for={track <- @test.tracks} class="test-tracklist-one">- {track.title}</div>
                <div
                  :if={@test.type != :listening}
                  class="small text-muted"
                >
                  <i class="bi bi-info-circle"></i>&nbsp;&nbsp;{dgettext(
                    "test",
                    "Tracks in the test are in random order"
                  )}
                </div>
              </div>
            </div>
          </div>
        <% end %>

        <.live_component
          module={PlayerComponent}
          id="player"
          rotate={@rotate_init}
          loop={@loop_init}
          test={@test}
          tracks={@tracks}
          current_round={@current_round}
          choices_taken={@choices_taken}
          test_already_taken={@test_already_taken}
          results_mode={@results_mode}
        />

        <%= if @test.type != :listening or @embed != :player do %>
          <div class="mt-3">
            <div class="d-flex flex-row align-items-center justify-content-between">
              <div :if={@test.local == true} class="results-actions">
                <i class="bi bi-arrow-left color-action"></i>&nbsp;<.link
                  navigate={~p"/local_test/edit/#{@test_data}"}
                  replace={true}
                >{dgettext("test", "Go back to the test form")}</.link>
              </div>

              <div :if={@test.local == true} class="results-actions">
                <i class="bi bi-plus color-action"></i>&nbsp;<.link
                  href={~p"/local_test"}
                  class="color-action"
                >{dgettext("test", "Create a new local test")}</.link>
              </div>

              <%= unless @test_params.has_choices == false do %>
                <%= unless @test_already_taken == true or Tests.is_closed?(@test) == true do %>
                  <%= unless @test.local == true do %>
                    <div class="order-1 order-sm-0 px-1">
                      <button
                        phx-click="no_participate"
                        class="btn btn-sm btn-outline-dark"
                        data-confirm={
                          dgettext(
                            "test",
                            "Are you sure you want to check the results? You won't be able to participate afterwards."
                          )
                        }
                      >
                        {dgettext("test", "Check the results without participating")}
                      </button>
                    </div>
                  <% end %>
                  <div
                    :if={@test.type != :listening and @test.local == false}
                    class="order-0 order-sm-1 flex-fill fs-8 text-white-50 text-center"
                  >
                    <i class="bi bi-info-circle"></i>&nbsp;&nbsp;{dgettext(
                      "test",
                      "Tracks are in random order"
                    )}
                  </div>
                  <div class="order-2 text-end px-1">
                    <button
                      :if={@results_mode == false}
                      phx-click="submit"
                      class={"btn btn-primary#{unless (@valid == true), do: " disabled"}"}
                    >
                      {dgettext("test", "Submit my choices")}
                    </button>
                    <.link
                      :if={@results_mode == true}
                      navigate={~p"/local_test/#{@test_data}"}
                      replace={true}
                      class="btn btn-secondary"
                    >
                      {dgettext("test", "Take the test again")}
                    </.link>
                  </div>
                <% else %>
                  <div class="text-end px-1 flex-fill">
                    <button
                      :if={@test.local == false and @test.allow_retake == true}
                      phx-click={JS.dispatch("delete_test", to: "#test-header")}
                      class="btn btn-secondary me-2"
                    >
                      {dgettext("test", "Take the test again")}
                    </button>

                    <.link
                      :if={@test.local == false}
                      href={~p"/results/#{@test.slug}" <> Utils.embedize_url(@embed)}
                      class="btn btn-primary"
                    >
                      {dgettext("test", "Check the results")}
                    </.link>
                  </div>
                <% end %>
              <% end %>

              <div
                :if={@test_params.has_choices == false}
                class={[
                  "px-1",
                  @test.local == false && "w-100 d-flex justify-content-between align-items-center"
                ]}
              >
                <.live_component
                  module={DownloadTestFilesComponent}
                  id="download-files"
                  test={@test}
                  class=""
                />

                <div>
                  <button
                    :if={@test.anonymized_track_title == false}
                    phx-click="hide_and_shuffle_tracks"
                    class="btn btn-sm btn-outline-dark"
                  >
                    {dgettext("test", "Hide titles and shuffle tracks")}
                  </button>
                  <button
                    :if={@test.anonymized_track_title == true}
                    phx-click="hide_and_shuffle_tracks"
                    class="btn btn-sm btn-outline-dark"
                  >
                    {dgettext("test", "Reveal tracks titles")}
                  </button>
                </div>
              </div>
            </div>
          </div>
        <% end %>

        <.live_component
          :if={@test.local == false and @test.type == :listening and @test.allow_comments}
          module={CommentsComponent}
          id="comments-comp"
          user={@current_user}
          test={@test}
          timezone={@timezone}
          ip_address={@ip_address}
        />
      </div>
    </Layouts.app>
    """
  end

  # Local test
  @impl true
  def mount(%{"data" => data} = _params, _session, socket) do
    test_data =
      data
      |> Base.url_decode64!()
      |> Jason.decode!()

    changeset =
      Test.new_local()
      |> Test.changeset_local(test_data)

    {:ok, test} = Ecto.Changeset.apply_action(changeset, :update)

    tracks =
      test.tracks
      |> Tracks.prep_tracks(test)
      |> Tests.prep_tracks(test)

    test_params = Tests.get_test_params(test)

    {:ok,
     socket
     |> assign(%{
       page_title: dgettext("test", "Local test"),
       current_user: nil,
       test_data: data,
       test: test,
       tracks: tracks,
       test_params: test_params,
       current_round: 1,
       changeset: changeset,
       choices_taken: %{},
       valid: false,
       test_already_taken: false,
       results_mode: false,
       view_tracklist: false,
       test_closed: false,
       rotate_init: true,
       loop_init: true,
       embed: nil
     })
     |> push_event("set_warning_local_test_reload", %{set: true})}
  end

  @impl true
  def mount(%{"slug" => slug} = params, session, socket) do
    test = Tests.get_by_slug(slug)
    changeset = Test.changeset(test)
    test_params = Tests.get_test_params(test)
    embed = Map.get(session, "embedded")

    timezone =
      socket
      |> get_connect_params()
      |> timezone_from_params()

    if connected?(socket) do
      FunkyABXWeb.Endpoint.subscribe(test.id)
      Tests.update_last_viewed(test)
    end

    tracks =
      test.tracks
      |> Tracks.prep_tracks(test)
      |> Tests.prep_tracks(test)

    invitation_id =
      params
      |> Map.get("i")
      |> Tests.parse_session_id()

    session_id =
      if invitation_id == nil do
        UUID.generate()
      else
        # not the best place to put that, sure
        spawn(fn ->
          Invitations.clicked(invitation_id, test)
          FunkyABXWeb.Endpoint.broadcast!(test.id, "invitation_viewed", nil)
        end)

        invitation_id
      end

    test_already_taken =
      case Invitations.get_invitation(invitation_id) do
        %Invitation{} = invitation ->
          invitation.test_taken == true

        _ ->
          Map.get(session, "test_taken_" <> slug, false)
      end

    current_user =
      case Map.get(socket.assigns, :current_scope, %{}) do
        %{} = scope -> Map.get(scope, :user, nil)
        _ -> nil
      end

    {:ok,
     assign(socket, %{
       page_title: String.slice(test.title, 0..@title_max_length),
       current_user: current_user,
       timezone: timezone,
       ip_address: Map.get(session, "visitor_ip", nil),
       test: test,
       tracks: tracks,
       test_params: test_params,
       session_id: session_id,
       current_round: 1,
       changeset: changeset,
       choices_taken: %{},
       valid: false,
       flag_display: false,
       test_taken_times: Tests.get_how_many_taken(test),
       test_already_taken: test_already_taken,
       results_mode: false,
       view_tracklist: test.description == nil,
       embed: embed,
       invitation_id: invitation_id,
       rotate_init: Map.get(params, "rotate", "1") == "1",
       loop_init: Map.get(params, "loop", "1") == "1"
     })
     |> then(fn s ->
       if Tests.is_closed?(test) == true do
         link = url(~p"/results/#{s.assigns.test.slug}") <> Utils.embedize_url(embed)

         s
         |> assign(test_closed: true)
         |> put_flash(
           :info,
           dgettext(
             "test",
             "This test is closed. <a href=\"%{link}\">Check the results</a>",
             link: link
           )
           |> raw()
         )
       else
         assign(s, test_closed: false)
       end
     end)
     |> then(fn s ->
       if test_already_taken == true and invitation_id != nil do
         put_flash(
           s,
           :info,
           dgettext(
             "test",
             "Your invitation has already been redeemed. <a href=\"%{link}\">Take the test anonymously instead</a>.",
             link: ~p"/test/#{test.slug}"
           )
           |> raw()
         )
       else
         s
       end
     end)}
  end

  # ---------- PUB/SUB EVENTS ----------

  # Handling flash from children
  @impl true
  def handle_info({:flash, {status, text}}, socket) do
    {:noreply, put_flash(socket, status, text)}
  end

  @impl true
  def handle_info(%{event: "test_taken", payload: _page_id} = _payload, socket) do
    {:noreply,
     socket
     |> put_flash(:info, dgettext("test", "Someone just took this test!"))
     |> assign(:test_taken_times, socket.assigns.test_taken_times + 1)}
  end

  @impl true
  def handle_info(%{event: "test_opened"} = _payload, socket) do
    {:noreply,
     socket
     |> put_flash(:info, dgettext("test", "This test has been reopened."))
     |> redirect(
       to: ~p"/test/#{socket.assigns.test.slug}" <> Utils.embedize_url(socket.assigns.embed)
     )}
  end

  @impl true
  def handle_info(%{event: "test_closed"} = _payload, socket) do
    {:noreply,
     socket
     |> assign(test_closed: true)
     |> put_flash(
       :info,
       dgettext(
         "test",
         "This test is closed. <a href=\"%{link}\">Check the results</a>",
         link:
           ~p"/results/#{socket.assigns.test.slug}" <> Utils.embedize_url(socket.assigns.embed)
       )
       |> raw()
     )
     |> redirect(
       to: ~p"/test/#{socket.assigns.test.slug}" <> Utils.embedize_url(socket.assigns.embed)
     )}
  end

  @impl true
  def handle_info(%{event: "test_deleted"} = _payload, socket) do
    {:noreply,
     socket
     |> put_flash(:error, dgettext("test", "This test has been deleted :("))
     |> redirect(to: ~p"/info")}
  end

  @impl true
  def handle_info(%{event: "test_updated"} = _payload, socket) do
    {:noreply,
     socket
     |> put_flash(
       :info,
       dgettext(
         "test",
         "The page has been reloaded because the test has been updated by its creator."
       )
     )
     |> redirect(
       to: ~p"/test/#{socket.assigns.test.slug}" <> Utils.embedize_url(socket.assigns.embed)
     )}
  end

  # as a LiveComponent can't receive message from PubSub we intercept it there
  @impl true
  def handle_info(%{event: "comment_posted"} = _payload, %{assigns: %{test: test}} = socket) do
    if test.type == :listening and test.allow_comments == true do
      send_update(CommentsComponent, id: "comments-comp", update_comments: true)
    end

    {:noreply, socket}
  end

  @impl true
  def handle_info({:skip_to_results, url} = _payload, socket) do
    {:noreply,
     socket
     |> redirect(to: url)}
  end

  @impl true
  def handle_info({:redirect_results, url} = _payload, socket) do
    {:noreply,
     socket
     |> put_flash(:success, dgettext("test", "Your submission has been registered!"))
     |> redirect(to: url)}
  end

  @impl true
  def handle_info(%{event: _event} = _payload, socket) do
    {:noreply, socket}
  end

  # ---------- FROM COMPONENT ----------

  def handle_info({:update_choices_taken, round, params}, socket) do
    updated_choices_taken_round =
      socket.assigns.choices_taken
      |> Map.get(round, %{})
      |> Map.merge(params)

    updated_choices_taken =
      Map.merge(socket.assigns.choices_taken, %{round => updated_choices_taken_round})

    valid = Tests.is_valid?(socket.assigns.test, round, updated_choices_taken)
    {:noreply, assign(socket, %{choices_taken: updated_choices_taken, valid: valid})}
  end

  # ---------- TEST ----------

  @impl true
  def handle_event("test_already_taken", _params, socket) do
    results_url =
      ~p"/results/#{socket.assigns.test.slug}" <> Utils.embedize_url(socket.assigns.embed)

    text =
      if socket.assigns.test.allow_retake == true do
        # could not find the correct way to have the regular phx-click to be correctly parsed so we pass the "final form"
        dgettext(
          "test",
          "You have already taken this test (or chosen to not take it). What do you to do? <a href=\"%{results_url}\">Check the results</a> or <a href=\"#\" phx-click='[[\"dispatch\",{\"event\":\"delete_test\",\"to\":\"#test-header\"}]]'>delete your previous test and take it again</a>.",
          results_url: results_url
        )
      else
        dgettext(
          "test",
          "You have already taken this test (or chosen to not take it). <a href=\"%{results_url}\">Check the results</a>.",
          results_url: results_url
        )
      end

    {:noreply,
     socket
     |> put_flash(
       :info,
       raw(text)
     )
     |> assign(test_already_taken: true)}
  end

  # When there is more than one round, go to next when valid instead of submit
  @impl true
  def handle_event("submit", _params, %{assigns: %{current_round: current_round}} = socket)
      when current_round < socket.assigns.test.nb_of_rounds do
    with test <- socket.assigns.test,
         choices <- socket.assigns.choices_taken,
         true <- Tests.is_valid?(test, current_round, choices) do
      tracks =
        test.tracks
        |> Tracks.prep_tracks(test)
        |> Tests.prep_tracks(test)

      {:noreply,
       socket
       |> push_event("update_tracks", %{tracks: Tracks.to_json(tracks, test)})
       |> assign(
         current_round: current_round + 1,
         tracks: tracks,
         valid: false
       )}
    else
      _ -> {:noreply, socket}
    end
  end

  # Local test (not abx): display player in results mode instead of going to the results page
  @impl true
  def handle_event(
        "submit",
        _params,
        %{assigns: %{test: test, current_round: current_round, choices_taken: choices}} = socket
      )
      when test.local == true and test.type != :abx do
    if Tests.is_valid?(test, current_round, choices) do
      Logger.info("Test taken (local)")

      {:noreply, assign(socket, results_mode: true)}
    else
      {:noreply, socket}
    end
  end

  # Local abx test
  @impl true
  def handle_event("submit", _params, %{assigns: %{current_round: current_round}} = socket)
      when socket.assigns.test.local == true do
    with test <- socket.assigns.test,
         tracks <- socket.assigns.tracks,
         choices <- socket.assigns.choices_taken,
         true <- Tests.is_valid?(test, current_round, choices) do
      Logger.info("Test taken (local)")

      choices_cleaned =
        choices
        |> Tests.clean_choices(tracks, test)
        |> Jason.encode!()
        |> Base.url_encode64()

      url = ~p"/local_test/results/#{socket.assigns.test_data}/#{choices_cleaned}"

      {:noreply,
       socket
       |> push_navigate(
         to: url,
         redirect: false
       )}
    else
      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event(
        "submit",
        _params,
        %{
          assigns: %{
            current_round: current_round,
            test: test,
            tracks: tracks,
            choices_taken: choices,
            ip_address: ip_address,
            invitation_id: invitation_id,
            session_id: session_id
          }
        } = socket
      ) do
    with true <- Tests.is_valid?(test, current_round, choices),
         invitation <- Invitations.get_invitation(session_id),
         true <- invitation == nil or invitation.test_taken == false do
      Logger.info("Test taken (#{test.slug})")

      choices_cleaned = Tests.clean_choices(choices, tracks, test)

      tracks_order =
        if test.type == :regular do
          tracks
          |> Enum.filter(fn t -> t.reference_track == false end)
          |> Enum.with_index(1)
          |> Enum.reduce(%{}, fn {track, i}, acc ->
            Map.put(acc, track.id, i)
          end)
        end

      Tests.submit(test, choices_cleaned, session_id, ip_address)

      spawn(fn ->
        FunkyABXWeb.Endpoint.broadcast!(test.id, "test_taken", nil)
        FunkyABX.Notifier.Email.test_taken(test)
        Invitations.test_taken(invitation_id, test)
      end)

      Process.send_after(
        self(),
        {:redirect_results,
         ~p"/results/#{socket.assigns.test.slug}" <> Utils.embedize_url(socket.assigns.embed)},
        1000
      )

      {:noreply,
       socket
       |> push_event("store_test", %{
         choices: choices_cleaned,
         session_id: session_id,
         tracks_order: tracks_order
       })
       |> put_flash(:success, dgettext("test", "Your submission has been registered!"))}
    else
      _ ->
        {:noreply,
         put_flash(
           socket,
           :error,
           dgettext("test", "Your test can't be submitted. Please try again or reload the page")
         )}
    end
  end

  @impl true
  def handle_event("no_participate", _params, socket) do
    Process.send_after(
      self(),
      {:skip_to_results,
       ~p"/results/#{socket.assigns.test.slug}" <> Utils.embedize_url(socket.assigns.embed)},
      1000
    )

    {:noreply, push_event(socket, "bypass_test", %{})}
  end

  # ---------- PLAYER SETTINGS ----------

  @impl true
  def handle_event(
        "hide_and_shuffle_tracks",
        _params,
        %{assigns: %{test: test, tracks: tracks}} = socket
      )
      when test.anonymized_track_title == false do
    test = %{test | anonymized_track_title: true}

    tracks =
      tracks
      |> Enum.shuffle()
      |> Enum.sort_by(fn track -> !track.reference_track end)

    send_update_after(
      PlayerComponent,
      [
        id: "player",
        test: test,
        tracks: tracks,
        current_track: nil,
        tracks_loaded: false,
        current_round: socket.assigns.current_round,
        choices_taken: socket.assigns.choices_taken,
        test_already_taken: socket.assigns.test_already_taken
      ],
      250
    )

    # push_event is sent to the player hook
    {:noreply,
     socket
     |> push_event("update_tracks", %{tracks: Tracks.to_json(tracks, test)})
     |> assign(
       test: test,
       tracks: tracks
     )}
  end

  @impl true
  def handle_event(
        "hide_and_shuffle_tracks",
        _params,
        %{assigns: %{test: test}} = socket
      ) do
    test = %{test | anonymized_track_title: false}
    {:noreply, assign(socket, test: test)}
  end

  # ---------- UI ----------

  def handle_event("toggle_tracklist", _value, socket) do
    toggle = !socket.assigns.view_tracklist

    {:noreply, assign(socket, view_tracklist: toggle)}
  end
end
