# Kazakh mobile numbers reach us written every way a person can write one:
# +7 (777) 123-45-67, 8 777 123 45 67, 77771234567. They are the same account,
# so everything is stored and compared in one shape: +7XXXXXXXXXX.
module PhoneNumber
  COUNTRY_CODE = "7"
  # KZ mobile prefixes are 7XX; the national number is always 10 digits.
  NATIONAL_LENGTH = 10

  module_function

  # Returns the normalised number, or nil if it cannot be one.
  def normalize(raw)
    digits = raw.to_s.gsub(/\D/, "")
    return nil if digits.empty?

    # A leading 8 is the Soviet-era trunk prefix people still write; a leading 7
    # is the country code. Both leave the same ten national digits behind.
    national =
      case digits.length
      when NATIONAL_LENGTH then digits
      when NATIONAL_LENGTH + 1 then digits.start_with?("8", COUNTRY_CODE) ? digits[1..] : nil
      end

    return nil unless national&.length == NATIONAL_LENGTH
    return nil unless national.start_with?("7") # KZ mobiles only

    "+#{COUNTRY_CODE}#{national}"
  end

  def valid?(raw)
    normalize(raw).present?
  end

  # +7 *** *** ** 67 — enough to tell two log lines apart, not enough to call.
  def masked(normalized)
    d = normalized.to_s.delete("^0-9")
    return "?" if d.length < 4
    "+#{d[0]} *** *** ** #{d[-2..]}"
  end

  # +7 777 123 45 67 — for reading back to the person who typed it.
  def format(normalized)
    return nil if normalized.blank?
    d = normalized.delete("^0-9")
    return normalized unless d.length == NATIONAL_LENGTH + 1
    "+#{d[0]} #{d[1..3]} #{d[4..6]} #{d[7..8]} #{d[9..10]}"
  end
end
