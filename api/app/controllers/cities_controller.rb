# Public: the sign-up form needs it before anyone has an account.
class CitiesController < ApplicationController
  def index
    render json: { cities: Cities::ALL, default: Cities::DEFAULT }
  end
end
