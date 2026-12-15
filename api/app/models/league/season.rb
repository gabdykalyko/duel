# A season of a flex league in one city (UTR Flex, Ultimate Tennis): players
# sign up, the operator splits them by rating into small divisions, and every
# pair in a division plays once before the end, at a time they arrange.
#
# The operator runs it from Avo: split!, then start!, which creates one
# accepted challenge per pair. Those challenges are the whole fixture list —
# arranging, reminders, recording and confirming a match all work as they do
# for any other game, and a league match moves ratings like any other.
#
# finish! closes the season CLOSE_AFTER the last day, so a result reported at
# the deadline has time to be confirmed. LeagueSeasonCloseJob runs it, and
# OverdueSweepJob runs it again if that job was lost.
module League
  class Season < ApplicationRecord
    belongs_to :sport
    has_many :divisions, -> { order(:position) }, class_name: "League::Division", dependent: :destroy
    has_many :entries, class_name: "League::Entry", dependent: :destroy

    enum :status, { registration: 0, active: 1, finished: 2 }, prefix: true

    CLOSE_AFTER = 72.hours
    DIVISION_SIZES = (3..8)

    validates :name, :city, :starts_at, :ends_at, presence: true
    validates :city, inclusion: { in: Cities::ALL }, allow_blank: true
    validates :division_size, inclusion: { in: DIVISION_SIZES }
    validate :ends_after_it_starts

    scope :current, -> { where(status: [ :registration, :active ]) }
    scope :due_to_close, -> { status_active.where(ends_at: ...(Time.current - CLOSE_AFTER)) }

    class NotReady < StandardError; end

    # What a player sees on the league page: seasons open or in play in any
    # city, and the last finished one they played in, so their final place
    # stays visible. Tables and entries come along.
    def self.shown_to(user, sport:)
      ids = where(sport: sport).current.pluck(:id)
      last_played = where(sport: sport).status_finished
                                       .joins(:entries).where(league_entries: { user_id: user.id })
                                       .order(finished_at: :desc).first
      ids << last_played.id if last_played

      where(id: ids).includes(:entries, divisions: { entries: { user: { photo_attachment: :blob } } })
                    .order(:status, :starts_at)
    end

    # Signing up stays open until the season starts; after that, leaving
    # would break the tables. False when it is too late.
    def withdraw(user)
      return false unless status_registration?

      entries.where(user: user).destroy_all
      true
    end

    def closes_at = ends_at + CLOSE_AFTER

    # Played in a division, so this season has numbers for `user`.
    def in_a_division?(user)
      entries.where(user: user).where.not(division_id: nil).exists?
    end

    # The card behind a link for WhatsApp or Telegram, once the season is
    # over and the place is final; nil before that or with no league match.
    # Asking again gives the same link. The API and the site both call it.
    def recap_card_for(user)
      return nil unless status_finished? && in_a_division?(user)

      share = RecapShare.find_or_create_by!(user: user, league_season: self) { |s| s.year = ends_at.year }
      card = YearCard.new(share)
      card.recap[:matches].zero? ? nil : card
    rescue ActiveRecord::RecordNotUnique
      retry
    end

    # Strongest first, in groups as even as the numbers allow: 11 players at
    # size 5 make 4 + 4 + 3, not 5 + 5 + 1. Can be run again until the start.
    def split!
      raise NotReady, "only before the season starts" unless status_registration?

      ranked = entries.includes(:user).to_a.sort_by { |e| -e.user.rating_for(sport).mu }
      raise NotReady, "fewer than two players" if ranked.size < 2

      count = (ranked.size / division_size.to_f).ceil
      transaction do
        entries.update_all(division_id: nil)
        divisions.destroy_all
        groups = ranked.each_with_index.group_by { |_, i| i * count / ranked.size }
        groups.each do |position, members|
          division = divisions.create!(name: ("A".ord + position).chr, position: position)
          League::Entry.where(id: members.map { |e, _| e.id }).update_all(division_id: division.id)
        end
      end
      divisions.reload
    end

    # One accepted challenge per pair in every division, and the season is on.
    def start!
      transaction do
        lock!
        raise NotReady, "already started" unless status_registration?
        raise NotReady, "split the players into divisions first" if divisions.empty? || entries.where(division_id: nil).exists?

        now = Time.current
        divisions.includes(entries: :user).each do |division|
          division.entries.map(&:user).combination(2) do |a, b|
            Challenge.create!(challenger: a, opponent: b, sport: sport, status: :accepted,
                              proposed_at: now, accepted_at: now, league_division: division)
          end
        end
        update!(status: :active, starts_at: [ starts_at, now ].min)
      end

      entries.includes(:user, :division).find_each do |entry|
        Notification.create_safely(entry.user, :league_started, {
          season_id:     id,
          season_name:   name,
          division_name: entry.division.name,
          opponents:     entry.division.entries.size - 1,
          ends_at:       ends_at.iso8601
        })
      end
      LeagueSeasonCloseJob.set(wait_until: closes_at).perform_later(id)
      true
    end

    # Unplayed pairings lapse, places are fixed from the table, everyone hears
    # where they finished. `force` lets the operator close early from Avo.
    def finish!(force: false)
      finished = transaction do
        lock!
        next false unless status_active?
        next false unless force || Time.current >= closes_at

        Challenge.where(league_division_id: divisions.select(:id), status: [ :pending, :accepted ])
                 .where.missing(:match).update_all(status: Challenge.statuses[:expired], updated_at: Time.current)

        divisions.each do |division|
          League::Standings.new(division).rows.each_with_index do |row, i|
            row.entry.update!(final_place: i + 1)
          end
        end
        update!(status: :finished, finished_at: Time.current)
        true
      end
      return false unless finished

      entries.includes(:user, :division).where.not(division_id: nil).find_each do |entry|
        Notification.create_safely(entry.user, :league_finished, {
          season_id:     id,
          season_name:   name,
          division_name: entry.division.name,
          place:         entry.final_place,
          players:       entry.division.entries.size
        })
      end
      true
    end

    private

    def ends_after_it_starts
      return if starts_at.blank? || ends_at.blank?
      errors.add(:ends_at, :after_start) unless ends_at > starts_at
    end
  end
end
