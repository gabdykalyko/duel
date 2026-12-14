require "rails_helper"

RSpec.describe TelegramPhotoJob do
  let(:user) { create(:user) }
  let(:png) { file_fixture_png }

  def file_fixture_png
    # The smallest PNG there is: 1×1, transparent.
    Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==")
  end

  def photos(sizes)
    allow(TelegramBot).to receive(:call).with("getUserProfilePhotos", user_id: user.telegram_id, limit: 1)
                                        .and_return("ok" => true, "result" => { "photos" => sizes ? [ sizes ] : [] })
  end

  it "gives a new account the Telegram photo, at a size fit for an avatar" do
    photos([ { "file_id" => "small", "width" => 160, "height" => 160 },
             { "file_id" => "mid", "width" => 640, "height" => 640 },
             { "file_id" => "big", "width" => 1280, "height" => 1280 } ])
    allow(TelegramBot).to receive(:download).with("mid", max_bytes: User::PHOTO_MAX_BYTES).and_return(png)

    described_class.perform_now(user.id)

    expect(user.reload.photo).to be_attached
    expect(user.photo.blob.content_type).to eq "image/png"
  end

  it "starts without one when the person has none or hides it" do
    photos(nil)
    described_class.perform_now(user.id)
    expect(user.reload.photo).not_to be_attached
  end

  it "takes nothing that is not an image, whatever Telegram calls it" do
    photos([ { "file_id" => "mid", "width" => 640, "height" => 640 } ])
    allow(TelegramBot).to receive(:download).and_return("<html>not a photo</html>")

    described_class.perform_now(user.id)
    expect(user.reload.photo).not_to be_attached
  end

  it "never replaces a photo the player chose" do
    user.photo.attach(io: StringIO.new(png), filename: "mine.png", content_type: "image/png")
    expect(TelegramBot).not_to receive(:download)

    described_class.perform_now(user.id)
  end

  it "shrugs off Telegram being down" do
    allow(TelegramBot).to receive(:call).and_raise(TelegramBot::Failed, "getUserProfilePhotos: timeout")
    expect { described_class.perform_now(user.id) }.not_to raise_error
  end
end
