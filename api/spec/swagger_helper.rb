require "rails_helper"

# The API's contract, generated from the request specs in spec/openapi
# (`bin/rails rswag:specs:swaggerize` writes swagger/openapi.yaml, which is
# committed). The app's types come from that file (openapi-typescript →
# mobile/lib/api/schema.d.ts), so no client writes a response type by hand
# (STANDARDS §8, docs/decisions.md "The API's contract is OpenAPI"). CI fails
# when either generated file is out of date.
#
# Schemas are strict (additionalProperties: false): a field added to a
# response without being added here fails its spec, so the contract cannot
# fall behind the code.
RSpec.configure do |config|
  config.openapi_root = Rails.root.join("swagger").to_s
  config.openapi_format = :yaml
  config.openapi_strict_schema_validation = false

  nullable = ->(schema) { schema.merge(nullable: true) }
  level = { type: :string, enum: Ntrp::LEVELS }

  config.openapi_specs = {
    "openapi.yaml" => {
      openapi: "3.0.3",
      info: {
        title: "Duel API",
        version: "1",
        description: "The JSON API the Duel app calls (iOS, Android and its web build). " \
                     "In production it lives under /api (https://duel.hokage.dev/api)."
      },
      # The specs call the API at its root, as development does; production
      # serves it under /api, and each client sets its own base URL.
      servers: [ { url: "{base}", variables: { base: { default: "", description: "\"/api\" in production" } } } ],
      components: {
        securitySchemes: {
          # The phone app: a JWT from POST /auth/telegram/poll, kept in expo-secure-store.
          bearer: { type: :http, scheme: :bearer, bearerFormat: "JWT" },
          # The web build: the session cookie from POST /auth/telegram/session,
          # with X-CSRF-Token on every change.
          cookie: { type: :apiKey, in: :cookie, name: "_duel_session" }
        },
        schemas: {
          Error: {
            type: :object,
            properties: { error: { type: :string }, code: { type: :string } },
            required: %w[error]
          },
          Level: level,
          Sport: {
            type: :object, additionalProperties: false,
            properties: {
              id: { type: :integer }, slug: { type: :string }, active: { type: :boolean },
              name: { type: :string },
              name_translations: { type: :object, additionalProperties: { type: :string } }
            },
            required: %w[id slug active name name_translations]
          },
          PublicUser: {
            type: :object, additionalProperties: false,
            description: "Anything that shows another player (PublicUserSerializer). `phone` is present only " \
                         "on GET /players/:id, and only when the player shares it with the viewer.",
            properties: {
              id: { type: :integer },
              first_name: nullable.({ type: :string }), last_name: nullable.({ type: :string }),
              full_name: nullable.({ type: :string }), bio: nullable.({ type: :string }),
              city: nullable.({ type: :string }), district: nullable.({ type: :string }),
              photo_url: nullable.({ type: :string }), deleted: { type: :boolean },
              phone: { type: :string }
            },
            required: %w[id first_name last_name full_name bio city district photo_url deleted]
          },
          Turnout: {
            type: :object, additionalProperties: false,
            properties: { attended: { type: :integer }, missed: { type: :integer } },
            required: %w[attended missed]
          },
          CourtRegular: {
            type: :object, additionalProperties: false,
            properties: { court_id: { type: :integer }, label: { type: :string }, matches: { type: :integer } },
            required: %w[court_id label matches]
          },
          PlayerListItem: {
            type: :object, additionalProperties: false,
            properties: {
              rank: nullable.({ type: :integer }), score: nullable.({ type: :number }),
              provisional: { type: :boolean }, matches_to_calibrate: { type: :integer },
              confidence: { type: :string, enum: %w[low medium high] },
              reliability: { type: :integer }, even_match: { type: :boolean },
              matches_played: { type: :integer }, level: nullable.(level),
              user: { "$ref" => "#/components/schemas/PublicUser" }
            },
            required: %w[rank score provisional matches_to_calibrate confidence reliability even_match matches_played level user]
          },
          Neighbour: {
            type: :object, additionalProperties: false,
            properties: {
              rank: { type: :integer }, score: { type: :number }, gap: { type: :number },
              user: { "$ref" => "#/components/schemas/PublicUser" }
            },
            required: %w[rank score gap user]
          },
          Standing: {
            type: :object, additionalProperties: false, nullable: true,
            description: "The viewer's own place, and who is just above and below. Null while calibrating or hidden.",
            properties: {
              rank: { type: :integer }, score: { type: :number },
              ahead: nullable.({ "$ref" => "#/components/schemas/Neighbour" }),
              behind: nullable.({ "$ref" => "#/components/schemas/Neighbour" })
            },
            required: %w[rank score ahead behind]
          },
          PlayerProfile: {
            type: :object, additionalProperties: false,
            properties: {
              rank: nullable.({ type: :integer }), score: nullable.({ type: :number }),
              provisional: { type: :boolean }, matches_to_calibrate: { type: :integer },
              confidence: { type: :string, enum: %w[low medium high] },
              reliability: { type: :integer }, even_match: { type: :boolean },
              win_chance: nullable.({ type: :integer }),
              turnout: { "$ref" => "#/components/schemas/Turnout" },
              regular_at: { type: :array, items: { "$ref" => "#/components/schemas/CourtRegular" } },
              matches_played: { type: :integer }, level: nullable.(level),
              user: { "$ref" => "#/components/schemas/PublicUser" }
            },
            required: %w[rank score provisional matches_to_calibrate confidence reliability even_match win_chance
                         turnout regular_at matches_played level user]
          },
          InviteCard: {
            type: :object, additionalProperties: false,
            properties: {
              score: nullable.({ type: :number }), provisional: { type: :boolean },
              matches_to_calibrate: { type: :integer }, matches_played: { type: :integer },
              user: { "$ref" => "#/components/schemas/PublicUser" }
            },
            required: %w[score provisional matches_to_calibrate matches_played user]
          },
          TelegramLoginStart: {
            type: :object, additionalProperties: false,
            properties: {
              url: { type: :string }, token: { type: :string },
              secret: nullable.({ type: :string, description: "Only when the server made it (the client sent none)." }),
              expires_in: { type: :integer },
              code: { type: :string, description: "Two digits to show; only with match_code or TELEGRAM_CODE_REQUIRED." }
            },
            required: %w[url token secret expires_in]
          },
          TelegramLoginPoll: {
            type: :object,
            properties: {
              status: { type: :string, enum: %w[pending confirmed rejected expired suspended] },
              user: { type: :object, description: "The signed-in player (UserSerializer), on confirmed." },
              new_user: { type: :boolean },
              csrf_token: { type: :string, description: "The web build's new CSRF token (session poll only)." },
              error: { type: :string }
            },
            required: %w[status]
          }
        }
      }
    }
  }
end
