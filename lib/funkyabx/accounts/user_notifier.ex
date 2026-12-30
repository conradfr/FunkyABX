defmodule FunkyABX.Accounts.UserNotifier do
  use Gettext, backend: FunkyABXWeb.Gettext

  alias FunkyABX.Notifier.Email

  #  @doc """
  #  Deliver instructions to update a user email.
  #  """
  #  def deliver_update_email_instructions(user, url) do
  #    Email.deliver(user.email, "Update email instructions", """
  #      Hi #{user.email},
  #
  #      You can change your email by visiting the URL below:
  #
  #      #{url}
  #
  #      If you didn't request this change, please ignore this.
  #
  #      Regards,
  #      FunkyABX
  #    """)
  #  end

  @doc """
  Deliver instructions to log in with a magic link.
  """
  def deliver_login_instructions(user, url) do
    Email.deliver(user.email, dgettext("user", "Log in instructions"), """
      #{dgettext("user", "Hi %{email},", email: user.email)}

      #{dgettext("user", "Your account on FunkyABX has been registered.")}

      #{dgettext("user", "You can log in using your email and password, or use the link below:")}
      #{url}

      #{dgettext("user", "Regards,")}
      FunkyABX
    """)
  end

  def deliver_magic_link_instructions(user, url) do
    Email.deliver(user.email, dgettext("user", "Log in instructions"), """
      #{dgettext("user", "Hi %{email},", email: user.email)}

      #{dgettext("user", "You can log into your account by visiting the URL below:")}

      #{url}

      #{dgettext("user", "If you didn't request this email, please ignore this.")}

      #{dgettext("user", "Regards,")}
      FunkyABX
    """)
  end

  #  defp deliver_confirmation_instructions(user, url) do
  #    Email.deliver(user.email, "Confirmation instructions", """
  #      Hi #{user.email},
  #
  #      You can confirm your account by visiting the URL below:
  #
  #      #{url}
  #
  #      If you didn't create an account with us, please ignore this.
  #
  #      Regards,
  #      FunkyABX
  #    """)
  #  end

  @doc """
  Deliver account deleted email
  """
  def deliver_account_deleted(email) do
    Email.deliver(email, "FunkyABX - Account deleted", """
      Hi #{email},

      As requested, your account has been successfully deleted.

      Regards,
      FunkyABX
    """)
  end
end
