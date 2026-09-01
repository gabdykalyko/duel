require "rails_helper"

RSpec.describe "Profile photo", type: :request do
  let(:user)    { create(:user) }
  let(:headers) { auth_headers_for(user) }

  # A one-pixel PNG, written to disk so the request goes through the same
  # multipart path a phone uses.
  def upload(bytes, filename, declared_type)
    file = Tempfile.new([ "upload", File.extname(filename) ], binmode: true)
    file.write(bytes)
    file.rewind
    Rack::Test::UploadedFile.new(file.path, declared_type, original_filename: filename)
  end

  let(:png_bytes) do
    Base64.decode64(
      "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
    )
  end

  it "accepts a real image" do
    post "/me/photo", params: { photo: upload(png_bytes, "me.png", "image/png") }, headers: headers

    expect(response).to have_http_status(:ok)
    expect(user.reload.photo).to be_attached
  end

  it "refuses a file that is not an image" do
    post "/me/photo", params: { photo: upload("%PDF-1.4 not a photo", "cv.pdf", "application/pdf") }, headers: headers

    expect(response).to have_http_status(:unprocessable_entity)
    expect(user.reload.photo).not_to be_attached
  end

  # The declared content type is a header the uploader writes.
  it "refuses a file that only claims to be an image" do
    post "/me/photo", params: { photo: upload("#!/bin/sh\necho hi", "me.png", "image/png") }, headers: headers

    expect(response).to have_http_status(:unprocessable_entity)
    expect(user.reload.photo).not_to be_attached
  end

  it "refuses an image past the size cap" do
    oversized = png_bytes + ("\0" * (User::PHOTO_MAX_BYTES + 1))

    post "/me/photo", params: { photo: upload(oversized, "huge.png", "image/png") }, headers: headers

    expect(response).to have_http_status(:unprocessable_entity)
    expect(json["errors"].join).to include("5")
    expect(user.reload.photo).not_to be_attached
  end

  it "leaves no blob behind when it refuses" do
    expect {
      post "/me/photo", params: { photo: upload("not a photo", "cv.pdf", "application/pdf") }, headers: headers
    }.not_to change(ActiveStorage::Blob, :count)
  end

  it "still asks for a file" do
    post "/me/photo", params: {}, headers: headers

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it "answers in the player's language" do
    user.update!(locale: "ru")

    post "/me/photo", params: { photo: upload("%PDF", "cv.pdf", "application/pdf") }, headers: headers

    expect(json["errors"].join).to include("Это не фотография")
  end

  # Avo's file field attaches straight to the record, so the model has to
  # refuse the same things on its own.
  describe "the model backstop" do
    it "refuses a blob that is not an image" do
      user.photo.attach(io: StringIO.new("%PDF-1.4"), filename: "cv.pdf", content_type: "application/pdf")

      expect(user).to be_invalid
      expect(user.errors[:photo].join).not_to include("Translation missing")
    end

    it "refuses a blob past the size cap" do
      user.photo.attach(io: StringIO.new(png_bytes), filename: "me.png", content_type: "image/png")
      user.photo.blob.update_column(:byte_size, User::PHOTO_MAX_BYTES + 1)

      expect(user.reload).to be_invalid
    end
  end
end
