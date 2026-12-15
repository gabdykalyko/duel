module Site
  # The sign-in page and signing out. The page itself does no signing in: its
  # script (telegram_login_controller.js) runs the same flow as the app against
  # TelegramLoginsController and comes back with the session cookie.
  class SessionsController < SiteController
    skip_before_action :require_player, :require_current_terms, :require_onboarding, only: :new

    # GET /login and /kk/login
    def new
      @next = safe_next(params[:next], SiteNav.home)
      return redirect_to @next if current_player

      @bare = true
      @available = TelegramBot.username.present? || TelegramBot.stand_in?
    end

    # DELETE /logout — ends the session cookie; the landing is next.
    def destroy
      sign_out(:user)
      reset_session
      redirect_to home_path, status: :see_other
    end
  end
end
