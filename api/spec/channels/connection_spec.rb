require "rails_helper"

RSpec.describe ApplicationCable::Connection, type: :channel do
  let(:user) { create(:user) }

  def token_for(user)
    Warden::JWTAuth::UserEncoder.new.call(user, :user, nil).first
  end

  it "opens on the same JWT the REST calls use" do
    connect "/cable?token=#{token_for(user)}"

    expect(connection.current_user).to eq user
  end

  it "also accepts the token in a header, for clients that can send one" do
    connect "/cable", headers: { "Authorization" => "Bearer #{token_for(user)}" }

    expect(connection.current_user).to eq user
  end

  # The web build sends no token: its session cookie comes with the handshake,
  # and warden has the user by the time the connection asks.
  it "opens on the web build's session when there is no token" do
    connect "/cable", env: { "warden" => instance_double(Warden::Proxy, user: user) }

    expect(connection.current_user).to eq user
  end

  it "refuses a socket with no token and no session" do
    connect_env = { "warden" => instance_double(Warden::Proxy, user: nil) }
    expect { connect "/cable", env: connect_env }.to have_rejected_connection
  end

  it "refuses a socket with no token" do
    expect { connect "/cable" }.to have_rejected_connection
  end

  it "refuses a forged token" do
    expect { connect "/cable?token=not.a.jwt" }.to have_rejected_connection
  end

  # A logged-out token must not be able to open a socket that outlives the
  # session it was revoked in.
  it "refuses a token that has been logged out" do
    token = token_for(user)
    payload = Warden::JWTAuth::TokenDecoder.new.call(token)
    JwtDenylist.create!(jti: payload["jti"], exp: Time.at(payload["exp"]))

    expect { connect "/cable?token=#{token}" }.to have_rejected_connection
  end

  it "refuses a token for a user who is gone" do
    token = token_for(user)
    user.destroy!

    expect { connect "/cable?token=#{token}" }.to have_rejected_connection
  end

  it "refuses a token for a suspended player" do
    token = token_for(user)
    user.suspend!("spam")

    expect { connect "/cable?token=#{token}" }.to have_rejected_connection
  end
end
