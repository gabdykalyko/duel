# "What's new" (Changelog, config/changelog.yml) in the reader's language.
# Public — there is nothing private in it. The site shows the same at
# /whats-new (Site::InfoController).
class ChangelogController < ApplicationController
  def index
    render json: { entries: Changelog.for(I18n.locale) }
  end
end
