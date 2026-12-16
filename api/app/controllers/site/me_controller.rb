module Site
  # The profile (the app's me.tsx): photo, name and the rest, privacy,
  # language, the invite link, ratings, the year in numbers, my courts, the
  # players this one blocked, writing to the developer, signing out and
  # deleting the account. Every rule is the API's: User's validations
  # (PATCH /me), User.photo_upload_error, User#follow_court, #unblock!,
  # RecapShare.year_card_for, Conversation.open_support_for, AccountDeletion.
  class MeController < SiteController
    PROFILE = %i[first_name last_name city district phone bio locale
                 show_in_leaderboard show_full_name show_phone_to_opponents show_city show_district].freeze

    before_action { @section = :profile }
    limit_per_player :share_recap, to: 30, within: 1.hour
    limit_per_player :follow, to: 60, within: 1.hour
    limit_per_player :update, to: 30, within: 1.hour

    def show
      load_page
    end

    # PATCH /me — the edit form, the privacy toggles and the language, each
    # sending only its own fields.
    def update
      if current_player.update(params.require(:user).permit(*PROFILE))
        flash[:notice] = t("site.me.saved")
        redirect_to site_me_path(anchor: params[:section].presence), status: :see_other
      else
        @editing = true
        load_page
        render :show, status: :unprocessable_entity
      end
    end

    # POST /me/photo
    def photo
      error = User.photo_upload_error(params[:photo])
      return back_with(alert: error, fallback: site_me_path) if error

      current_player.photo.attach(params[:photo])
      redirect_to site_me_path, status: :see_other
    end

    # DELETE /me/photo
    def remove_photo
      current_player.photo.purge if current_player.photo.attached?
      redirect_to site_me_path, status: :see_other
    end

    # POST /me/courts/:id
    def follow
      follow = current_player.follow_court(Court.active.find(params[:id]))
      flash[:alert] = follow.errors.full_messages.to_sentence unless follow.persisted?
      redirect_to site_me_path(anchor: "courts"), status: :see_other
    end

    # DELETE /me/courts/:id
    def unfollow
      current_player.unfollow_court!(params[:id])
      redirect_to site_me_path(anchor: "courts"), status: :see_other
    end

    # DELETE /me/blocks/:user_id
    def unblock
      current_player.unblock!(params[:user_id])
      redirect_to site_me_path(anchor: "blocked"), notice: t("site.me.unblocked"), status: :see_other
    end

    # POST /me/recap/share — the link for WhatsApp or Telegram, shown under the numbers.
    def share_recap
      card = RecapShare.year_card_for(current_player, Time.zone.today.year)
      return back_with(alert: t("errors.invalid_state"), fallback: site_me_path) unless card

      flash[:shared] = { "url" => card.share.url, "message" => card.message }
      redirect_to site_me_path(anchor: "recap"), status: :see_other
    end

    # POST /support — "Write to the developer": the conversation, opened.
    def support
      convo = Conversation.open_support_for(current_player)
      redirect_to site_chat_path(convo), status: :see_other
    rescue ActionRefused => e
      back_with(alert: e.message_for_people, fallback: site_me_path)
    end

    # DELETE /me — at once, as in the app: AccountDeletion, then the session goes.
    def destroy
      AccountDeletion.call(current_player)
      sign_out(:user)
      reset_session
      flash[:notice] = t("auth.deleted")
      redirect_to site_login_path, status: :see_other
    end

    private

    def load_page
      @cities = Cities.for_locale(I18n.locale)
      @courts = Court.active.in_city(current_player.city).order(:name).to_a
      @followed = current_player.court_follows.pluck(:court_id).to_set
      @blocked = current_player.blocked_users.to_a
      @ratings = current_player.ratings.includes(:sport).to_a
      @recap = Recap.new(current_player, year: Time.zone.today.year, sport: tennis).to_h.with_indifferent_access
      @shared = flash[:shared]
      contact = User.support_contact
      @support = contact.present? && contact.id != current_player.id
      @invite = "#{request.base_url}#{'/kk' if I18n.locale == :kk}/i/#{current_player.invite_token}"
    end
  end
end
