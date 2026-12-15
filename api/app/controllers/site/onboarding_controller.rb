module Site
  # The first steps after a new account (the app's onboarding screen): the name
  # and the city when Telegram did not give them, then the NTRP level, or three
  # questions for whoever does not know theirs, or "skip". The level is
  # User#declare_level!, the same as PATCH /me/level.
  class OnboardingController < SiteController
    skip_before_action :require_onboarding
    before_action { @bare = true }

    # GET /onboarding — the name first, if Telegram left a gap; then the level.
    def show
      @cities = Cities.for_locale(I18n.locale)
      render needs_profile? ? :profile : :level
    end

    # PATCH /onboarding/profile
    def profile
      attrs = params.fetch(:user, {}).permit(:first_name, :last_name, :city)
      if attrs[:first_name].to_s.strip.empty?
        current_player.errors.add(:first_name, :blank)
      elsif current_player.update(attrs)
        return redirect_to site_onboarding_path, status: :see_other
      end

      @cities = Cities.for_locale(I18n.locale)
      render :profile, status: :unprocessable_entity
    end

    # POST /onboarding/level { level } — "I know my NTRP".
    def level
      level = Ntrp.normalize(params[:level])
      return declared(level) if level

      @error = I18n.t("errors.unknown_level", default: "Unknown level")
      render :level, status: :unprocessable_entity
    end

    # GET /onboarding/questions — three questions instead of a number.
    def questions
    end

    # POST /onboarding/questions { answers: {...} }
    def assess
      answers = params.fetch(:answers, {}).permit(*SelfAssessment::QUESTIONS.keys)
      declared(SelfAssessment.new(answers).level)
    rescue SelfAssessment::InvalidAnswer
      @error = I18n.t("site.onboarding.answer_all")
      render :questions, status: :unprocessable_entity
    end

    # POST /onboarding/skip
    def skip
      current_player.finish_onboarding!
      redirect_to site_onboarding_done_path, status: :see_other
    end

    # GET /onboarding/done
    def done
    end

    private

    def needs_profile?
      current_player.first_name.blank? || current_player.city.blank?
    end

    def declared(level)
      if current_player.declare_level!(level)
        redirect_to site_onboarding_done_path, status: :see_other
      else
        # Real results exist: they know better than an answer.
        current_player.finish_onboarding!
        flash[:notice] = I18n.t("errors.level_locked", default: "Your rating is already based on played matches")
        redirect_to site_onboarding_done_path, status: :see_other
      end
    end
  end
end
