class NotificationSerializer
  include Alba::Resource

  # href: where reading it leads (Notification#href), the same on the site.
  attributes :id, :kind, :data, :read_at, :created_at, :href
end
