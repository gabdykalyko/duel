# Sends push notifications to a player's phones through Expo's Push Service,
# which speaks to APNs and FCM for us: one HTTPS call per batch of up to 100.
# The same shape as dentistry's.
#
# A push carries the kind of event and an id, and nothing personal: no name,
# no message, no phone (STANDARDS §4 and §8). A lock screen is not a private
# place, and the payload passes through Expo, Apple and Google. The app shows
# the rest after the tap, behind the player's own credential.
#
# Tokens Expo reports as DeviceNotRegistered (the app was removed, or the
# token rotated) are deleted, so they are not sent to again.
class PushSender
  ENDPOINT = "https://exp.host/--/api/v2/push/send".freeze
  BATCH = 100

  Message = Data.define(:title, :body, :data)

  # `http` is the seam the specs replace: a callable taking (url, headers,
  # payload) and answering the parsed response.
  def initialize(http: nil, access_token: ENV["EXPO_ACCESS_TOKEN"].presence)
    @http = http || method(:post_json)
    @access_token = access_token
  end

  # The message is built per device, in that device's language.
  def deliver(users, &message_for)
    devices = PushDevice.where(user: users).to_a
    devices.each_slice(BATCH) { |batch| send_batch(batch, &message_for) }
    devices.size
  end

  private

  def send_batch(devices)
    payload = devices.map do |device|
      message = I18n.with_locale(device.locale) { yield(device.locale) }
      { to: device.token, title: message.title, body: message.body, data: message.data, sound: "default" }
    end

    tickets = Array(@http.call(ENDPOINT, headers, payload)["data"])
    forget_unregistered(devices, tickets)
  end

  def headers
    { "Content-Type" => "application/json", "Accept" => "application/json" }
      .merge(@access_token ? { "Authorization" => "Bearer #{@access_token}" } : {})
  end

  # Tickets come back in the order the messages were sent.
  def forget_unregistered(devices, tickets)
    gone = devices.zip(tickets).filter_map do |device, ticket|
      device.id if ticket.is_a?(Hash) && ticket.dig("details", "error") == "DeviceNotRegistered"
    end
    PushDevice.where(id: gone).delete_all if gone.any?
  end

  def post_json(url, headers, payload)
    uri = URI(url)
    request = Net::HTTP::Post.new(uri, headers)
    request.body = payload.to_json
    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 15) do |http|
      http.request(request)
    end
    raise "Expo push answered #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)
  end
end
