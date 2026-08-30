require "rails_helper"

RSpec.describe JwtDenylist, type: :model do
  it "has a valid factory" do
    expect(build(:jwt_denylist)).to be_valid
  end

  it "uses the denylist revocation strategy devise-jwt expects" do
    expect(described_class.ancestors).to include(Devise::JWT::RevocationStrategies::Denylist)
  end

  it "revokes a token so the same jti cannot be reused" do
    payload = { "jti" => "abc-123", "exp" => 1.day.from_now.to_i }

    described_class.revoke_jwt(payload, create(:user))

    expect(described_class.jwt_revoked?(payload, create(:user))).to be true
  end
end
