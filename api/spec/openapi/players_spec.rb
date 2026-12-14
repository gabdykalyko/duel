require "swagger_helper"

# The leaderboard and a player's profile, as the app reads them. The
# behaviour is specified in spec/requests/players_spec.rb; this is the shape.
RSpec.describe "Players", type: :request do
  let(:viewer) { create(:user) }
  let(:Authorization) { auth_headers_for(viewer)["Authorization"] }
  let!(:tennis) { Sport.find_by(slug: "tennis") || create(:sport, slug: "tennis") }

  path "/players" do
    get "The leaderboard" do
      tags "Players"
      produces "application/json"
      operationId "listPlayers"
      security [ { bearer: [] }, { cookie: [] } ]
      parameter name: :sport, in: :query, schema: { type: :string }, required: false, description: "Sport slug; tennis when absent"
      parameter name: :standing, in: :query, schema: { type: :string, enum: %w[ranked calibrating] }, required: false
      parameter name: :level, in: :query, schema: { "$ref" => "#/components/schemas/Level" }, required: false
      parameter name: :city, in: :query, schema: { type: :string }, required: false
      parameter name: :district, in: :query, schema: { type: :string }, required: false
      parameter name: :page, in: :query, schema: { type: :integer }, required: false
      parameter name: :per_page, in: :query, schema: { type: :integer }, required: false

      response "200", "a page of players" do
        schema type: :object, additionalProperties: false,
               properties: {
                 players: { type: :array, items: { "$ref" => "#/components/schemas/PlayerListItem" } },
                 meta: {
                   type: :object, additionalProperties: false,
                   properties: {
                     page: { type: :integer }, per_page: { type: :integer }, total: { type: :integer },
                     total_pages: { type: :integer }, calibrating: { type: :integer },
                     sport: { "$ref" => "#/components/schemas/Sport" },
                     you: { "$ref" => "#/components/schemas/Standing" }
                   },
                   required: %w[page per_page total total_pages calibrating sport you]
                 }
               },
               required: %w[players meta]

        before do
          create(:user).ratings.find_by(sport: tennis).update!(matches_played: 6, mu: 1650)
          viewer.ratings.find_by(sport: tennis).update!(matches_played: 6, mu: 1600)
        end

        run_test! do
          expect(JSON.parse(response.body).dig("meta", "you", "rank")).to eq 2
        end
      end

      response "401", "not signed in" do
        let(:Authorization) { nil }
        run_test!
      end
    end
  end

  path "/players/{id}" do
    get "A player's profile" do
      tags "Players"
      produces "application/json"
      operationId "getPlayer"
      security [ { bearer: [] }, { cookie: [] } ]
      parameter name: :id, in: :path, schema: { type: :integer }
      parameter name: :sport, in: :query, schema: { type: :string }, required: false

      response "200", "the player" do
        schema type: :object, additionalProperties: false,
               properties: {
                 player: { "$ref" => "#/components/schemas/PlayerProfile" },
                 meta: {
                   type: :object, additionalProperties: false,
                   properties: { sport: { "$ref" => "#/components/schemas/Sport" } }, required: %w[sport]
                 }
               },
               required: %w[player meta]
        let(:id) { create(:user, bio: "Левша").id }
        run_test!
      end

      response "404", "no such player, or one the viewer cannot see" do
        let(:id) { 0 }
        run_test!
      end
    end
  end

  path "/i/{token}" do
    get "A player's public card, by the link they handed out" do
      tags "Players"
      produces "application/json"
      operationId "getInvite"
      parameter name: :token, in: :path, schema: { type: :string }

      response "200", "the card" do
        schema type: :object, additionalProperties: false,
               properties: {
                 player: { "$ref" => "#/components/schemas/InviteCard" },
                 meta: {
                   type: :object, additionalProperties: false,
                   properties: { sport: { "$ref" => "#/components/schemas/Sport" } }, required: %w[sport]
                 }
               },
               required: %w[player meta]
        let(:token) { create(:user).invite_token }
        run_test!
      end
    end
  end

  path "/sports" do
    get "The sports" do
      tags "Players"
      produces "application/json"
      operationId "listSports"

      response "200", "every sport" do
        schema type: :object, additionalProperties: false,
               properties: { sports: { type: :array, items: { "$ref" => "#/components/schemas/Sport" } } },
               required: %w[sports]
        run_test!
      end
    end
  end
end
