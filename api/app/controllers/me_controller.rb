class MeController < ApplicationController
  before_action :authenticate_user!
  include PerPlayerLimits
  limit_per_player :share_recap, to: 30, within: 1.hour

  def show
    render json: { user: UserSerializer.new(current_user).serializable_hash }
  end

  def update
    if current_user.update(me_params)
      render json: { user: UserSerializer.new(current_user).serializable_hash }
    else
      render json: { errors: current_user.errors.full_messages }, status: :unprocessable_entity
    end
  end

  # Accepting the current terms and privacy policy, when they changed since
  # sign-in. The version must be the one the client showed.
  def accept_terms
    unless params[:version] == Legal::VERSION
      return render json: { error: I18n.t("auth.terms_outdated") }, status: :unprocessable_entity
    end

    current_user.update!(terms_accepted_at: Time.current, terms_version: Legal::VERSION) unless Legal.current?(current_user)
    render json: { user: UserSerializer.new(current_user).serializable_hash }
  end

  # The stores require it, and so does the person: an account can be closed
  # from inside the app, at once, without writing to anybody. Every token this
  # account holds stops working with it.
  def destroy
    AccountDeletion.call(current_user)
    reset_session unless bearer_request? # the web build's cookie goes with the account
    render json: { message: I18n.t("auth.deleted") }
  end

  # The year in numbers (Recap); the current year unless asked for another.
  def recap
    sport = Sport.find_by!(slug: params[:sport] || "tennis")
    year = params[:year].presence&.to_i || Time.zone.today.year
    render json: { recap: Recap.new(current_user, year: year, sport: sport).to_h }
  end

  # A link to this year's numbers for WhatsApp or Telegram; asking again
  # returns the same link.
  def share_recap
    year = params[:year].presence&.to_i || Time.zone.today.year
    share = RecapShare.find_or_create_by!(user: current_user, year: year, league_season_id: nil)
    card = YearCard.new(share)
    return render json: { error: I18n.t("errors.invalid_state") }, status: :unprocessable_entity if card.recap[:matches].zero?

    render json: { share: { url: share.url, image_url: "#{share.url}/card.png", message: card.message } }
  rescue ActiveRecord::RecordNotUnique
    retry
  end

  def upload_photo
    error = photo_upload_error(params[:photo])
    return render(json: { errors: [ error ] }, status: :unprocessable_entity) if error

    current_user.photo.attach(params[:photo])
    render json: { user: UserSerializer.new(current_user).serializable_hash }
  end

  # PATCH /me/level — the onboarding self-assessment.
  #
  # It seeds where the search for your level starts; it is not a rating and it
  # is refused once real results exist, because by then the results know better.
  def set_level
    sport  = Sport.find_by!(slug: params[:sport] || "tennis")
    rating = current_user.rating_for(sport)
    level  = assessed_level || Ntrp.normalize(params[:level])

    unless level
      return render json: { error: I18n.t("errors.unknown_level", default: "Unknown level") },
                    status: :unprocessable_entity
    end

    unless rating.apply_self_declared_level!(level)
      return render json: { error: I18n.t("errors.level_locked", default: "Your rating is already based on played matches") },
                    status: :unprocessable_entity
    end

    current_user.update!(onboarded_at: Time.current) if current_user.onboarded_at.nil?
    render json: {
      rating: RatingSerializer.new(rating.reload).serializable_hash,
      user:   UserSerializer.new(current_user.reload).serializable_hash
    }
  rescue SelfAssessment::InvalidAnswer => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  # Skipping is a real answer: the rating stays at the default 1500 with the
  # deviation wide open, and we stop asking.
  def skip_onboarding
    current_user.update!(onboarded_at: Time.current) if current_user.onboarded_at.nil?
    render json: { user: UserSerializer.new(current_user).serializable_hash }
  end

  def remove_photo
    current_user.photo.purge if current_user.photo.attached?
    render json: { user: UserSerializer.new(current_user).serializable_hash }
  end

  private

  # Checked before attaching, so a rejected upload never becomes a blob in
  # storage. User validates the same rules again for every other way in.
  def photo_upload_error(upload)
    return I18n.t("errors.photo_required") if upload.blank? || !upload.respond_to?(:tempfile)

    if upload.size.to_i > User::PHOTO_MAX_BYTES
      return I18n.t("errors.photo_too_large", max: User::PHOTO_MAX_BYTES / 1.megabyte)
    end

    # What the file is, not what the request claimed — the browser-declared
    # content type is a header anyone can write by hand.
    type = Marcel::MimeType.for(upload.tempfile, name: upload.original_filename)
    return I18n.t("errors.photo_unsupported_type") unless User::PHOTO_CONTENT_TYPES.include?(type)

    nil
  end

  def assessed_level
    answers = params[:answers]
    return nil if answers.blank?
    SelfAssessment.new(answers.permit(*SelfAssessment::QUESTIONS.keys)).level
  end

  def me_params
    params.require(:user).permit(
      :first_name, :last_name, :locale, :city, :district,
      :gender, :dob, :bio, :phone,
      :show_in_leaderboard, :show_full_name, :show_phone_to_opponents,
      :show_city, :show_district
    )
  end
end
