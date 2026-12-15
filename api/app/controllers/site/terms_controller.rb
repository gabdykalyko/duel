module Site
  # The terms changed since this player accepted them (Legal::VERSION): the
  # app's TermsGate, as a page. The documents stay readable at /terms and
  # /privacy.
  class TermsController < SiteController
    skip_before_action :require_current_terms, :require_onboarding

    # GET /terms/accept
    def show
      @next = safe_next(params[:next], SiteNav.home)
      return redirect_to @next if Legal.current?(current_player)

      @bare = true
    end

    # PATCH /terms/accept — the version must be the one the page showed.
    def update
      @next = safe_next(params[:next], SiteNav.home)
      unless params[:version] == Legal::VERSION
        @bare = true
        flash.now[:alert] = I18n.t("auth.terms_outdated")
        return render :show, status: :unprocessable_entity
      end

      current_player.update!(terms_accepted_at: Time.current, terms_version: Legal::VERSION) unless Legal.current?(current_player)
      redirect_to @next, status: :see_other
    end
  end
end
