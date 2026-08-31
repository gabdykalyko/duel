# Public: the sign-up form needs it before anyone has an account.
class CitiesController < ApplicationController
  def index
    render json: { cities: Cities.for_locale(I18n.locale), default: Cities::DEFAULT }
  end
end
