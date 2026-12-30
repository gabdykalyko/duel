require "swagger_helper"

# "Войти через Telegram", as the clients call it (the behaviour is in
# spec/requests/telegram_login_spec.rb and cookie_session_spec.rb).
RSpec.describe "Sign-in", type: :request do
  let(:telegram_user) { create(:user, telegram_id: 701_001) }

  path "/auth/telegram" do
    get "Whether sign-in can work here, and where the button leads" do
      tags "Sign-in"
      operationId "getTelegramLogin"
      produces "application/json"
      response "200", "the bot" do
        schema type: :object, additionalProperties: false,
               properties: { enabled: { type: :boolean }, bot: { type: :string, nullable: true }, link_prefix: { type: :string, nullable: true } },
               required: %w[enabled bot link_prefix]
        run_test!
      end
    end

    post "Start a sign-in: the t.me link to open" do
      tags "Sign-in"
      operationId "startTelegramLogin"
      consumes "application/json"
      produces "application/json"
      parameter name: :body, in: :body, schema: {
        type: :object,
        properties: {
          accept_terms: { type: :boolean }, device: { type: :string },
          match_code: { type: :boolean, description: "The client can show a code for the person to press in the bot" },
          token: { type: :string, description: "With secret, when the client makes both itself" }, secret: { type: :string }
        },
        required: %w[accept_terms]
      }
      response "201", "started" do
        schema "$ref" => "#/components/schemas/TelegramLoginStart"
        let(:body) { { accept_terms: true, device: "Duel, iPhone" } }
        run_test!
      end
      response "422", "terms not accepted" do
        schema "$ref" => "#/components/schemas/Error"
        let(:body) { { accept_terms: false } }
        run_test!
      end
    end
  end

  shared_context "a confirmed sign-in" do
    let(:login) do
      post "/auth/telegram", params: { accept_terms: true }, as: :json
      started = JSON.parse(response.body)
      TelegramLogin.find_by!(token: started["token"]).confirm_with!("id" => telegram_user.telegram_id)
      started
    end
    let(:body) { { token: login["token"], secret: login["secret"] } }
  end

  path "/auth/telegram/poll" do
    post "The phone app's poll: the JWT in Authorization" do
      tags "Sign-in"
      operationId "pollTelegramLogin"
      consumes "application/json"
      produces "application/json"
      parameter name: :body, in: :body, schema: {
        type: :object, properties: { token: { type: :string }, secret: { type: :string } }, required: %w[token secret]
      }
      response "200", "confirmed: Authorization carries the Bearer token" do
        include_context "a confirmed sign-in"
        schema "$ref" => "#/components/schemas/TelegramLoginPoll"
        header "Authorization", schema: { type: :string }, description: "Bearer <JWT>"
        run_test!
      end
      response "410", "expired, rejected, unknown or a wrong secret" do
        schema "$ref" => "#/components/schemas/TelegramLoginPoll"
        let(:body) { { token: "nope", secret: "nope" } }
        run_test!
      end
    end
  end

  path "/auth/csrf" do
    get "The web build's CSRF token for its session" do
      tags "Sign-in"
      operationId "getCsrf"
      produces "application/json"
      response "200", "the token" do
        schema type: :object, additionalProperties: false, properties: { csrf_token: { type: :string } }, required: %w[csrf_token]
        run_test!
      end
    end
  end

  path "/auth/telegram/session" do
    post "The web build's poll: the session cookie, once" do
      tags "Sign-in"
      operationId "pollTelegramSession"
      description "Needs X-CSRF-Token (GET /auth/csrf) and answers with the session's new CSRF token."
      consumes "application/json"
      produces "application/json"
      parameter name: :body, in: :body, schema: {
        type: :object, properties: { token: { type: :string }, secret: { type: :string } }, required: %w[token secret]
      }
      parameter name: "X-CSRF-Token", in: :header, schema: { type: :string }
      response "200", "confirmed: Set-Cookie carries the session" do
        include_context "a confirmed sign-in"
        let(:"X-CSRF-Token") { "test" } # forgery protection is on; see cookie_session_spec for the check itself
        before { allow_any_instance_of(TelegramLoginsController).to receive(:verified_request?).and_return(true) } # rubocop:disable RSpec/AnyInstance
        schema "$ref" => "#/components/schemas/TelegramLoginPoll"
        run_test!
      end
    end
  end
end
