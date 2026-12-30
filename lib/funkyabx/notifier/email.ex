defmodule FunkyABX.Notifier.Email do
  import Swoosh.Email
  use FunkyABXWeb, :verified_routes
  use Gettext, backend: FunkyABXWeb.Gettext

  alias FunkyABX.{Repo, Mailer}
  alias FunkyABX.{Test, Contact, Invitation, Comment}
  alias FunkyABX.Accounts.User

  @default_locale "en"

  # todo queue etc

  def test_taken(%Test{} = test) do
    with true <- test.email_notification,
         test <- Repo.preload(test, [:user]),
         %User{} = user <- test.user do
      url = FunkyABXWeb.Endpoint.url() <> ~p"/results/#{test.slug}"

      with_locale(user.locale, fn ->
        deliver(
          user.email,
          dgettext("email", "Test taken - %{title}", title: test.title),
          """
          #{dgettext("email", "Hi %{email},", email: user.email)}

          #{dgettext("email", "Someone completed your test %{title}!", title: test.title)}

          #{dgettext("email", "You can check the results here: %{url}", url: url)}

          #{dgettext("email", "If you don't want to receive this email you can uncheck the \"%{option}\" option when editing the test.", option: dgettext("test", "Notify me by email when a test is taken"))}

          #{dgettext("email", "Regards,")}
          FunkyABX
          """
        )
      end)
    else
      _ -> false
    end
  end

  def comment_posted(%Test{} = test, %Comment{} = comment) do
    with true <- test.email_notification_comments,
         %Test{} = test <- Repo.preload(test, [:user]),
         %Comment{} = comment <- Repo.preload(comment, [:user]),
         %User{} = user <- test.user,
         # don't notify the owner of their own comment
         true <- comment.user == nil or user.id != comment.user.id do
      url =
        if test.type == :listening do
          FunkyABXWeb.Endpoint.url() <> ~p"/test/#{test.slug}"
        else
          FunkyABXWeb.Endpoint.url() <> ~p"/results/#{test.slug}"
        end

      with_locale(user.locale, fn ->
        deliver(
          user.email,
          dgettext("email", "Comment posted - %{title}", title: test.title),
          """
          #{dgettext("email", "Hi %{email},", email: user.email)}

          #{dgettext("email", "Someone posted a comment on your test %{title}!", title: test.title)}

          ----------

          #{dgettext("email", "Name:")}
          #{comment.author}

          #{dgettext("email", "Comment:")}
          #{comment.comment}

          ----------

          #{dgettext("email", "You can check the comments here: %{url}", url: url)}

          #{dgettext("email", "If you don't want to receive this email you can uncheck the \"%{option}\" option when editing the test.", option: dgettext("test", "Notify me by email when someone post a comment on a test"))}

          #{dgettext("email", "Regards,")}
          FunkyABX
          """
        )
      end)
    else
      _ -> false
    end
  end

  def test_invitation(%Invitation{} = invitation, _socket_or_conn) do
    test = Repo.preload(invitation.test, [:user])

    test_url =
      FunkyABXWeb.Endpoint.url() <>
        ~p"/test/#{invitation.test.slug}?i=#{ShortUUID.encode!(invitation.id)}"

    # the language of the invitee is unknown, use the one of the test creator
    with_locale(test.user.locale, fn ->
      deliver(
        invitation.name_or_email,
        dgettext("email", "Blind test invitation: %{title}", title: test.title),
        """
        #{dgettext("email", "Hi %{email},", email: invitation.name_or_email)}

        #{dgettext("email", "You have been invited by %{inviter} to take the blind audio test: %{title}", inviter: test.user.email, title: test.title)}

        #{dgettext("email", "Click here to take the test: %{url}", url: test_url)}

        #{dgettext("email", "Regards,")}
        FunkyABX
        """
      )
    end)
  end

  def test_restored(%Test{} = test) do
    with test <- Repo.preload(test, [:user]),
         %User{} = user <- test.user do
      url = FunkyABXWeb.Endpoint.url() <> ~p"/test/#{test.slug}"

      with_locale(user.locale, fn ->
        deliver(
          user.email,
          dgettext("email", "Test restored - %{title}", title: test.title),
          """
          #{dgettext("email", "Hi %{email},", email: user.email)}

          #{dgettext("email", "Your test %{title} has been restored from the archive, following a request by you or someone else.", title: test.title)}

          #{dgettext("email", "Your test is now accessible again, at %{url}", url: url)}

          #{dgettext("email", "Regards,")}
          FunkyABX
          """
        )
      end)
    else
      _ -> false
    end
  end

  def contact(%Contact{} = contact) do
    message = """
    Hi,

    Someone sent a message !

    Name: #{contact.name}
    #{unless contact.email == nil, do: "Email: " <> contact.email, else: ""}

    Message:
    #{contact.message}

    Regards,
    FunkyABX
    """

    deliver(
      Application.fetch_env!(:funkyabx, :email_to),
      "FunkyABX - Contact form",
      message
    )
  end

  def with_locale(locale, fun) do
    Gettext.with_locale(FunkyABXWeb.Gettext, locale || @default_locale, fun)
  end

  defp get_from() do
    {"FunkyABX", Application.fetch_env!(:funkyabx, :email_from)}
  end

  # Delivers the email using the application mailer.
  def deliver(recipient, subject, body, body_html \\ nil) do
    email =
      new()
      |> to(recipient)
      |> from(get_from())
      |> subject(subject)
      |> text_body(body)

    email =
      case body_html do
        nil ->
          email

        _ ->
          email
          |> html_body(body_html)
      end

    with {:ok, _metadata} <- Mailer.deliver(email) do
      {:ok, email}
    else
      _ -> {:error, nil}
    end
  end
end
