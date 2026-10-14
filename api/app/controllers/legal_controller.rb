# The terms of use and the privacy policy, public: the stores link to them, and
# anybody deciding whether to sign up should be able to read them first.
class LegalController < ApplicationController
  def show
    doc = Legal.document(params[:id], I18n.locale)
    return head :not_found unless doc

    render json: { document: doc }
  end
end
